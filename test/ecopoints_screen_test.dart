import 'support/fake_session.dart';

import 'package:ecoquest/screens/ecopoints_screen.dart';
import 'package:ecoquest/screens/ecopoint_form_screen.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/location_service.dart';
import 'package:ecoquest/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_map/flutter_map.dart';

import 'support/prototype_test_services.dart';

class FailingTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      const AssetImage('assets/images/tesela_inexistente_para_prueba.png');
}

class FakeLocation extends LocationService {
  FakeLocation({this.denied = false});
  final bool denied;
  @override
  Future<LatLng> currentPosition() async {
    if (denied) {
      throw const LocationFailure(
        'No otorgaste permiso de ubicación. Puedes seguir explorando Cusco.',
      );
    }
    return const LatLng(-13.5168, -71.9787);
  }
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openPoints(
  WidgetTester tester,
  AppServices services, {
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
        home: EcopointsScreen(onProfile: () {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Un error de teselas ofrece reintento y conserva los datos locales',
    (tester) async {
      final services = AppServices(
        session: PrototypeSession(),
        tileProviderFactory: FailingTileProvider.new,
      );
      services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
      await openPoints(tester, services);
      expect(
        find.text('No se pudo cargar el mapa. Revisa tu conexión.'),
        findsOneWidget,
      );
      expect(find.text('3 ecopuntos encontrados'), findsOneWidget);
      await tapVisible(tester, find.text('Reintentar'));
      expect(find.text('3 ecopuntos encontrados'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'El ciudadano consulta, busca y filtra sin controles administrativos',
    (tester) async {
      final services = testServices();
      await openPoints(tester, services);
      expect(find.byTooltip('Registrar ecopunto'), findsNothing);
      expect(find.text('Editar'), findsNothing);
      expect(find.text('Eliminar'), findsNothing);
      expect(find.text('3 ecopuntos encontrados'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'wanchaq');
      await tester.pumpAndSettle();
      expect(find.text('1 ecopuntos encontrados'), findsOneWidget);
      expect(find.text('Ecopunto Wanchaq (simulado)'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'inexistente');
      await tester.pumpAndSettle();
      expect(
        find.text('No hay ecopuntos que coincidan con tu búsqueda o filtros.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      await tapVisible(tester, find.widgetWithText(FilterChip, 'Vidrio'));
      expect(find.text('1 ecopuntos encontrados'), findsOneWidget);
      await tapVisible(tester, find.text('Ver información'));
      expect(
        find.text('Horario: Lunes a sábado, 8:00 a 17:00 (simulado)'),
        findsOneWidget,
      );
      expect(
        find.text('Ecopunto simulado, no verificado para uso real.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Favoritos y filtro de estado funcionan', (tester) async {
    final services = testServices();
    await openPoints(tester, services);
    await tapVisible(tester, find.byTooltip('Agregar a favoritos'));
    expect(await services.ecopoints.favorites(), {'demo-san-pedro'});
    await tapVisible(tester, find.byTooltip('Filtros'));
    await tester.tap(find.text('Solo favoritos'));
    await tester.tap(find.text('Solo activos'));
    await tapVisible(tester, find.text('Aplicar filtros'));
    expect(find.text('1 ecopuntos encontrados'), findsOneWidget);
    expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);
  });

  testWidgets('Admin registra, edita y elimina con confirmación', (
    tester,
  ) async {
    final services = testServices(admin: true);
    await openPoints(tester, services);
    await tester.tap(find.byTooltip('Registrar ecopunto'));
    await tester.pumpAndSettle();
    expect(find.byType(EcopointFormScreen), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'Punto de prueba');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Calle de prueba 123',
    );
    await tapVisible(tester, find.widgetWithText(FilterChip, 'Vidrio'));
    await tester.enterText(find.byType(TextFormField).at(4), '9:00 a 16:00');
    await tester.enterText(
      find.byType(TextFormField).at(5),
      'Descripción del punto de prueba',
    );
    await tapVisible(tester, find.text('Guardar ecopunto'));
    expect(services.ecopoints.points.last.name, 'Punto de prueba');
    await tapVisible(tester, find.text('Editar'));
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Punto actualizado',
    );
    await tapVisible(tester, find.text('Guardar ecopunto'));
    expect(services.ecopoints.points.last.name, 'Punto actualizado');
    await tapVisible(tester, find.text('Eliminar'));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(services.ecopoints.points.last.name, 'Punto actualizado');
    await tapVisible(tester, find.text('Eliminar'));
    await tester.tap(find.widgetWithText(TextButton, 'Eliminar').last);
    await tester.pumpAndSettle();
    expect(
      services.ecopoints.points.any((p) => p.name == 'Punto actualizado'),
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'El formulario administrativo bloquea al ciudadano incluso por acceso directo',
    (tester) async {
      await tester.pumpWidget(
        AppScope(
          services: testServices(),
          child: MaterialApp(home: const EcopointFormScreen()),
        ),
      );
      expect(find.text('Acceso restringido'), findsOneWidget);
      expect(find.text('Guardar ecopunto'), findsNothing);
    },
  );

  testWidgets(
    'Pulsar el mapa y elegir ubicación actualiza las coordenadas del formulario',
    (tester) async {
      final services = testServices(admin: true);
      await openPoints(tester, services);
      final map = find.byKey(const ValueKey('ecopoints-map'));
      await tester.ensureVisible(map);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(map) + const Offset(80, 170));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(
        find.text('Ubicación seleccionada. Pulsa + para registrarla.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Registrar ecopunto'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Seleccionar ubicación en el mapa'));
      await tester.tapAt(
        tester.getTopLeft(find.byKey(const ValueKey('ecopoints-map'))) +
            const Offset(160, 180),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Usar esta ubicación'));
      expect(find.byType(EcopointFormScreen), findsOneWidget);
      final latitude = tester
          .widget<TextFormField>(find.byType(TextFormField).at(2))
          .controller!
          .text;
      expect(double.tryParse(latitude), isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Solo muestra distancias después de obtener la ubicación', (
    tester,
  ) async {
    final services = AppServices(
      session: PrototypeSession(),
      location: FakeLocation(),
      tileProviderFactory: TestTileProvider.new,
    );
    services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
    await openPoints(tester, services);
    expect(find.textContaining('en línea recta'), findsNothing);
    await tapVisible(tester, find.byTooltip('Mi ubicación'));
    expect(find.textContaining('en línea recta'), findsOneWidget);
  });

  testWidgets(
    'Permiso rechazado muestra explicación y permite seguir usando el mapa',
    (tester) async {
      final services = AppServices(
        session: PrototypeSession(),
        location: FakeLocation(denied: true),
        tileProviderFactory: TestTileProvider.new,
      );
      services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
      await openPoints(tester, services);
      await tapVisible(tester, find.byTooltip('Mi ubicación'));
      expect(
        find.text(
          'No otorgaste permiso de ubicación. Puedes seguir explorando Cusco.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('en línea recta'), findsNothing);
      expect(find.byKey(const ValueKey('ecopoints-map')), findsOneWidget);
    },
  );

  testWidgets(
    'Vista móvil pequeña con teclado y texto ampliado sin desbordamientos',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await openPoints(tester, testServices(), textScale: 1.5);
      await tester.enterText(find.byType(TextField), 'san pedro');
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Ver información'));
      expect(tester.takeException(), isNull);
    },
  );
}
