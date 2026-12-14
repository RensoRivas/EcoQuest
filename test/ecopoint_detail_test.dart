import 'support/fake_session.dart';

import 'dart:convert';

import 'package:ecoquest/models/ecopoint.dart';
import 'package:ecoquest/screens/ecopoint_detail_screen.dart';
import 'package:ecoquest/screens/ecopoints_screen.dart';
import 'package:ecoquest/screens/ecopoint_form_screen.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/ecopoint_repository.dart';
import 'package:ecoquest/services/ecopoint_share_service.dart';
import 'package:ecoquest/services/ecopoint_photo_service.dart';
import 'package:ecoquest/services/home_demo_data.dart';
import 'package:ecoquest/theme/app_theme.dart';
import 'package:ecoquest/widgets/ecopoints_map.dart';
import 'package:ecoquest/widgets/ecopoint_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/prototype_test_services.dart';

class FakeSharing extends EcopointShareService {
  Ecopoint? received;
  @override
  Future<void> share(Ecopoint point, {Rect? origin}) async {
    received = point;
  }
}

class FakePhotos extends EcopointPhotoService {
  bool chosen = false;
  @override
  Future<String?> choose() async {
    chosen = true;
    return 'foto-seleccionada.jpg';
  }

  @override
  Future<String> persist(String sourcePath) async => 'foto-persistente.jpg';
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openDetail(
  WidgetTester tester,
  AppServices services, {
  String id = 'demo-san-pedro',
  LatLng? location,
  VoidCallback? onBack,
  VoidCallback? onMap,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    AppScope(
      services: services,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: EcopointDetailScreen(
          ecopointId: id,
          userLocation: location,
          onBack: onBack ?? () {},
          onViewMap: onMap ?? () {},
          onProfile: () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'El detalle carga por id, muestra secciones y no ofrece administración al ciudadano',
    (tester) async {
      final services = testServices();
      await openDetail(tester, services);
      expect(find.text('Detalle del ecopunto'), findsOneWidget);
      expect(find.text('Ecopunto San Pedro (simulado)'), findsOneWidget);
      for (final title in [
        'Acerca del ecopunto',
        'Horario de atención',
        'Materiales aceptados',
        'Recomendaciones antes de tu visita',
        'Ubicación exacta',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('Lunes a viernes'), findsOneWidget);
      expect(find.text('Sábados'), findsOneWidget);
      expect(find.text('Domingos'), findsOneWidget);
      expect(find.text('20 EcoPuntos/kg'), findsOneWidget);
      expect(
        find.text('Imagen provisional · Sin fotografía registrada'),
        findsOneWidget,
      );
      expect(
        find.text('Ecopunto simulado, no verificado para uso real.'),
        findsOneWidget,
      );
      expect(find.text('Editar'), findsNothing);
      expect(find.text('Eliminar'), findsNothing);
      expect(find.byTooltip('Registrar ecopunto'), findsNothing);
      expect(find.textContaining('en línea recta'), findsNothing);
      final map = tester.widget<EcopointsMap>(find.byType(EcopointsMap));
      expect(map.selectedId, 'demo-san-pedro');
      expect(map.points.single.id, 'demo-san-pedro');
      expect(HomeDemoData.dashboard.points, 350);
    },
  );

  testWidgets(
    'Favorito persiste por usuario y se refleja al volver a Ecopuntos',
    (tester) async {
      final services = testServices();
      await tester.pumpWidget(
        AppScope(
          services: services,
          child: MaterialApp(
            theme: AppTheme.light,
            home: EcopointsScreen(onProfile: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Ver información'));
      expect(find.byType(EcopointDetailScreen), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Agregar a favoritos'));
      expect(await services.ecopoints.favorites(), {'demo-san-pedro'});
      await tapVisible(tester, find.byTooltip('Volver a Ecopuntos'));
      expect(find.byType(EcopointDetailScreen), findsNothing);
      expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);
      await tapVisible(tester, find.text('Ver información'));
      expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Quitar de favoritos'));
      expect(await services.ecopoints.favorites(), isEmpty);
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      expect(await services.ecopoints.favorites(), isEmpty);
    },
  );

  testWidgets(
    'El botón de mapa regresa, centra y selecciona el mismo ecopunto',
    (tester) async {
      final services = testServices();
      await tester.pumpWidget(
        AppScope(
          services: services,
          child: MaterialApp(
            theme: AppTheme.light,
            home: EcopointsScreen(onProfile: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'san blas');
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Ver información'));
      expect(find.text('Inactivo'), findsOneWidget);
      await tapVisible(tester, find.text('Ver ubicación en el mapa'));
      expect(find.byType(EcopointDetailScreen), findsNothing);
      final map = tester.widget<EcopointsMap>(find.byType(EcopointsMap));
      expect(map.selectedId, 'demo-san-blas');
      expect(map.focus, const LatLng(-13.5146, -71.9740));
      expect(find.text('3 ecopuntos encontrados'), findsOneWidget);
    },
  );

  testWidgets(
    'Compartir usa los datos del repositorio y declara los ejemplos simulados',
    (tester) async {
      final sharing = FakeSharing();
      final services = AppServices(
        session: PrototypeSession(),
        sharing: sharing,
        tileProviderFactory: TestTileProvider.new,
      );
      services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
      await openDetail(tester, services, id: 'demo-wanchaq');
      await tapVisible(tester, find.byTooltip('Compartir ecopunto'));
      expect(sharing.received!.id, 'demo-wanchaq');
      final sharedText = sharing.textFor(sharing.received!);
      expect(sharedText, contains('Ecopunto y horarios simulados'));
      expect(sharedText, contains('openstreetmap.org'));
      expect(sharedText, contains('-13.5292'));
    },
  );

  testWidgets(
    'El detalle refleja cambios y eliminación desde el repositorio compartido',
    (tester) async {
      final services = testServices();
      await openDetail(tester, services);
      final point = services.ecopoints.findById('demo-san-pedro')!;
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      await services.ecopoints.update(
        point.copyWith(
          name: 'Punto actualizado',
          description: 'Nueva descripción',
          dailyOpeningHours: {1: '9:00 a 12:00', 6: 'Cerrado'},
          ecoPointsPerKg: {RecyclingMaterial.glass: 32.5},
          recommendations: ['Lleva tus residuos separados.'],
          isActive: false,
        ),
      );
      services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
      await tester.pumpAndSettle();
      expect(find.text('Punto actualizado'), findsOneWidget);
      expect(find.text('Nueva descripción'), findsOneWidget);
      expect(find.text('32.5 EcoPuntos/kg'), findsOneWidget);
      expect(find.text('Lleva tus residuos separados.'), findsOneWidget);
      expect(find.text('Inactivo'), findsOneWidget);
      expect(find.text('9:00 a 12:00'), findsOneWidget);
      expect(find.text('Editar'), findsNothing);
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      await services.ecopoints.delete(point.id);
      await tester.pumpAndSettle();
      expect(find.text('Este ecopunto ya no está disponible.'), findsOneWidget);
    },
  );

  testWidgets('Registros antiguos no reciben horarios ni tarifas inventados', (
    tester,
  ) async {
    final services = testServices();
    await services.ecopoints.load();
    final old = services.ecopoints.findById('demo-san-pedro')!.toJson();
    for (final key in [
      'photoPath',
      'dailyOpeningHours',
      'ecoPointsPerKg',
      'recommendations',
    ]) {
      old.remove(key);
    }
    SharedPreferences.setMockInitialValues({
      EcopointRepository.storageKey: jsonEncode([old]),
    });
    final restored = testServices();
    await openDetail(tester, restored);
    expect(find.text('No registrado'), findsNWidgets(3));
    expect(find.text('EcoPuntos/kg no configurados'), findsNWidgets(3));
    expect(find.text('No se han registrado recomendaciones.'), findsOneWidget);
    expect(
      find.text('Horario: Lunes a sábado, 8:00 a 17:00 (simulado)'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Una ubicación disponible permite calcular distancia sin tiempo de caminata',
    (tester) async {
      await openDetail(
        tester,
        testServices(),
        location: const LatLng(-13.5168, -71.9787),
      );
      expect(find.textContaining('en línea recta'), findsOneWidget);
      expect(find.textContaining('minutos'), findsNothing);
    },
  );

  testWidgets('Identificador inexistente muestra estado vacío y regreso', (
    tester,
  ) async {
    var returned = false;
    await openDetail(
      tester,
      testServices(),
      id: 'no-existe',
      onBack: () => returned = true,
    );
    expect(find.text('Este ecopunto ya no está disponible.'), findsOneWidget);
    await tapVisible(tester, find.text('Volver al mapa'));
    expect(returned, isTrue);
  });

  testWidgets(
    'Admin edita fotografía, días, tarifas y recomendaciones sin perder el registro',
    (tester) async {
      final photos = FakePhotos();
      final services = AppServices(
        session: PrototypeSession(),
        photos: photos,
        tileProviderFactory: TestTileProvider.new,
      );
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      await services.ecopoints.load();
      final original = services.ecopoints.findById('demo-san-pedro')!;
      await tester.pumpWidget(
        AppScope(
          services: services,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => EcopointFormScreen(point: original),
                    ),
                  ),
                  child: const Text('Abrir editor'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir editor'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Seleccionar fotografía'));
      expect(photos.chosen, isTrue);
      final monday = find.descendant(
        of: find.byKey(const ValueKey('day-hours-1')),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(monday, '9:00 a 13:00');
      final glass = find.descendant(
        of: find.byKey(const ValueKey('rate-glass')),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(glass, '-1');
      await tapVisible(tester, find.text('Guardar ecopunto'));
      expect(find.text('Usa un número mayor o igual a cero.'), findsOneWidget);
      expect(
        services.ecopoints.findById(original.id)!.photoPath,
        original.photoPath,
      );
      await tester.enterText(glass, '27.5');
      await tester.enterText(
        find.byKey(const ValueKey('recommendations-field')),
        'Recomendación A\nRecomendación B',
      );
      await tapVisible(tester, find.text('Guardar ecopunto'));
      final updated = services.ecopoints.findById(original.id)!;
      expect(updated.photoPath, 'foto-persistente.jpg');
      expect(updated.dailyOpeningHours[1], '9:00 a 13:00');
      expect(updated.ecoPointsPerKg[RecyclingMaterial.glass], 27.5);
      expect(updated.recommendations, ['Recomendación A', 'Recomendación B']);
      expect(updated.createdAt, original.createdAt);
      final fresh = AppServices(
        session: PrototypeSession(),
        tileProviderFactory: TestTileProvider.new,
      );
      fresh.session.signIn('alex@ecoquest.com', 'Ecoquest123');
      await fresh.ecopoints.load();
      expect(
        fresh.ecopoints
            .findById(original.id)!
            .ecoPointsPerKg[RecyclingMaterial.glass],
        27.5,
      );
    },
  );

  testWidgets(
    'Fotografía inexistente usa marcador y pantalla pequeña no desborda',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final services = testServices(admin: true);
      await services.ecopoints.load();
      await services.ecopoints.update(
        services.ecopoints
            .findById('demo-san-pedro')!
            .copyWith(photoPath: 'foto-inexistente.jpg'),
      );
      services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
      await openDetail(tester, services, textScale: 1.5);
      expect(find.byType(EcopointPhoto), findsOneWidget);
      await tapVisible(tester, find.text('Ver ubicación en el mapa'));
      expect(tester.takeException(), isNull);
    },
  );
}
