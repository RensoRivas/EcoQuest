import '../test/support/fake_session.dart';

import 'dart:convert';
import 'dart:io';

import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/ecopoint_photo_service.dart';
import 'package:ecoquest/widgets/ecopoint_photo.dart';
import 'package:ecoquest/widgets/ecopoints_map.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'support/qa_harness.dart' show QaNativeStore, qaRunId;

/// Conserva las peticiones HTTPS y decodificación reales; solo observa resultados.
class ObservedNetworkTiles extends NetworkTileProvider {
  ObservedNetworkTiles()
    : super(
        headers: {'User-Agent': 'EcoQuest/1.0 (com.example.ecoquest; QA)'},
        cachingProvider: const DisabledMapCachingProvider(),
      );
  int loaded = 0;
  int failed = 0;
  @override
  ImageProvider getImageWithCancelLoadingSupport(
    TileCoordinates coordinates,
    TileLayer options,
    Future<void> cancelLoading,
  ) {
    final provider = super.getImageWithCancelLoadingSupport(
      coordinates,
      options,
      cancelLoading,
    );
    final stream = provider.resolve(ImageConfiguration.empty);
    late ImageStreamListener listener;
    listener = ImageStreamListener(
      (image, synchronousCall) {
        if (image.image.width >= 256 && image.image.height >= 256) loaded++;
        image.dispose();
        stream.removeListener(listener);
      },
      onError: (Object error, StackTrace? stack) {
        failed++;
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return provider;
  }
}

Future<void> waitUntil(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 180 && !ready(); i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
  expect(ready(), isTrue);
}

Future<void> hostSignal(WidgetTester tester, String name) async {
  final directory = await getApplicationSupportDirectory();
  final file = File('${directory.path}/qa_${qaRunId}_$name');
  debugPrint('QA_HOST_WAIT:$name');
  for (var i = 0; i < 180 && !await file.exists(); i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
  expect(await file.exists(), isTrue, reason: 'Falta señal del host: $name');
}

Widget photoApp(String path) => MaterialApp(
  home: Scaffold(
    body: Center(child: EcopointPhoto(path: path)),
  ),
);

Future<void> verifyPhoto(WidgetTester tester, String path) async {
  await tester.pumpWidget(photoApp(path));
  await tester.pumpAndSettle();
  final context = tester.element(find.byType(EcopointPhoto));
  Object? decodeError;
  await precacheImage(
    FileImage(File(path)),
    context,
    onError: (error, stack) => decodeError = error,
  );
  await tester.pumpAndSettle();
  expect(decodeError, isNull);
  expect(find.byType(RawImage), findsOneWidget);
  expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
  expect(
    find.text('Imagen provisional · Sin fotografía registrada'),
    findsNothing,
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android: galería real, copia y visualización de fotografía', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('Auditoría de galería real'))),
      ),
    );
    await tester.pumpAndSettle();
    debugPrint('QA_GALLERY_WAIT');
    final photos = EcopointPhotoService();
    final selected = await photos.choose();
    expect(selected, isNotNull);
    final saved = await photos.persist(selected!);
    expect(saved, isNot(selected));
    expect(await File(saved).length(), greaterThan(10000));
    await verifyPhoto(tester, saved);
    await QaNativeStore().write('native_photo', jsonEncode({'path': saved}));
    debugPrint(
      'QA_NATIVE_PHOTO:${jsonEncode({'selected': selected, 'saved': saved, 'bytes': await File(saved).length(), 'decoded': true})}',
    );
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('Android: teselas HTTPS OSM y coordenadas de ecopuntos', (
    tester,
  ) async {
    final tiles = ObservedNetworkTiles();
    final services = AppServices(
      session: PrototypeSession(),
      store: QaNativeStore(),
      tileProviderFactory: () => tiles,
    );
    await services.ecopoints.load();
    String? selected;
    await tester.pumpWidget(
      AppScope(
        services: services,
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                height: 500,
                child: EcopointsMap(
                  points: services.ecopoints.points,
                  onSelect: (point) => selected = point.id,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await waitUntil(tester, () => tiles.loaded > 0);
    final markers = tester
        .widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers;
    expect(markers.length, services.ecopoints.points.length);
    for (var i = 0; i < markers.length; i++) {
      final point = services.ecopoints.points[i];
      expect(markers[i].point.latitude, point.latitude);
      expect(markers[i].point.longitude, point.longitude);
    }
    final point = services.ecopoints.points.first;
    await tester.tap(find.byKey(ValueKey('marker-${point.id}')));
    await tester.pump();
    expect(selected, point.id);
    expect(
      find.text('No se pudo cargar el mapa. Revisa tu conexión.'),
      findsNothing,
    );
    debugPrint(
      'QA_OSM_ONLINE:${jsonEncode({'decodedTiles': tiles.loaded, 'markers': markers.length, 'source': 'https://tile.openstreetmap.org', 'cacheDisabled': true})}',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Android: sin Internet conserva datos, avisa del mapa y permite reintentar',
    (tester) async {
      await hostSignal(tester, 'offline');
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      final tiles = <ObservedNetworkTiles>[];
      final services = AppServices(
        session: PrototypeSession(),
        store: QaNativeStore(),
        tileProviderFactory: () {
          final provider = ObservedNetworkTiles();
          tiles.add(provider);
          return provider;
        },
      );
      services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
      await Future.wait([
        services.ecopoints.load(),
        services.recyclingGuide.load(),
        services.collection.load(),
        services.ecoPoints.load(),
      ]);
      final point = services.ecopoints.points.first;
      await services.ecopoints.toggleFavorite(point.id);
      expect(await services.ecopoints.favorites(), contains(point.id));
      expect(services.recyclingGuide.document.categories.length, 5);
      await tester.pumpWidget(
        AppScope(
          services: services,
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  height: 500,
                  child: EcopointsMap(points: services.ecopoints.points),
                ),
              ),
            ),
          ),
        ),
      );
      await waitUntil(
        tester,
        () => find
            .text('No se pudo cargar el mapa. Revisa tu conexión.')
            .evaluate()
            .isNotEmpty,
      );
      expect(tiles.first.loaded, 0);
      expect(tiles.first.failed, greaterThan(0));
      expect(find.byKey(ValueKey('marker-${point.id}')), findsOneWidget);
      debugPrint(
        'QA_OSM_OFFLINE:${jsonEncode({'errors': tiles.first.failed, 'markersPreserved': true, 'guideCategories': 5, 'favoriteSaved': true})}',
      );
      await hostSignal(tester, 'online');
      await tester.tap(find.text('Reintentar'));
      await waitUntil(tester, () => tiles.length > 1 && tiles.last.loaded > 0);
      expect(
        find.text('No se pudo cargar el mapa. Revisa tu conexión.'),
        findsNothing,
      );
      debugPrint('QA_OSM_RECOVERED:${tiles.last.loaded}');
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
