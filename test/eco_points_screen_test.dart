import 'package:ecoquest/models/collection.dart';
import 'package:ecoquest/routes/app_routes.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/collection_repository.dart';
import 'package:ecoquest/services/local_store.dart';
import 'package:ecoquest/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_screen_test.dart' show tapVisible, selectTab;
import 'support/prototype_test_services.dart';

Future<void> openPointsApp(
  WidgetTester tester,
  AppServices services, {
  double scale = 1,
}) async {
  await tester.pumpWidget(
    AppScope(
      services: services,
      child: MaterialApp(
        theme: AppTheme.light,
        routes: AppRoutes.routes,
        initialRoute: AppRoutes.home,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> seedCredit(AppServices services, {double kg = 2.5}) async {
  var time = collectionNow().subtract(const Duration(days: 3));
  time = DateTime(time.year, time.month, time.day, 8);
  final collection = CollectionRepository(
    session: services.session,
    store: PreferencesStore(),
    now: () => time,
  );
  await collection.load();
  final request = await collection.create(
    material: CollectionMaterial.plastic,
    address: 'Av. Cultura 123',
    slotId: collection.slots.first.id,
  );
  services.session.signIn('admin@ecoquest.com', 'Admin123');
  await collection.changeStatus(
    request.id,
    CollectionStatus.confirmed,
    editingAllowed: () => true,
  );
  await collection.changeStatus(
    request.id,
    CollectionStatus.onTheWay,
    editingAllowed: () => true,
  );
  time = request.slot.startsAt.add(const Duration(minutes: 1));
  await collection.complete(request.id, kg, editingAllowed: () => true);
  services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'Saldo real cero, contenido compacto y destinos preparados sin canjes',
    (tester) async {
      final services = testServices();
      await openPointsApp(tester, services);
      expect(find.text('350'), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('eco-points-balance')))
            .data,
        '0',
      );
      await selectTab(tester, 'Recompensas');
      expect(find.text('Mis EcoPuntos'), findsOneWidget);
      expect(find.text('Gamificación Sostenible · Cusco'), findsOneWidget);
      expect(
        find.text('Tu próxima acción puede ser el comienzo'),
        findsOneWidget,
      );
      expect(find.text('Modo administrador'), findsNothing);
      await tapVisible(tester, find.text('Canjear recompensas'));
      expect(find.text('Explora nuestras recompensas'), findsOneWidget);
      expect(services.ecoPoints.summary.available, 0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapVisible(
        tester,
        find.text('Ver historial completo de actividades'),
      );
      expect(find.text('Historial de actividades'), findsOneWidget);
      expect(find.text('No hay actividades para mostrar.'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byTooltip('Volver al inicio'));
      expect(find.text('¡Hola, Alex! 👋'), findsOneWidget);
    },
  );

  testWidgets(
    'Saldo sincronizado con Inicio, actividades verificadas e historial único',
    (tester) async {
      final services = testServices();
      await seedCredit(services);
      await openPointsApp(tester, services);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('eco-points-balance')))
            .data,
        '25',
      );
      await selectTab(tester, 'Recompensas');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('eco-points-balance')))
            .data,
        '25',
      );
      expect(find.text('Reciclaje de plástico'), findsOneWidget);
      expect(find.text('+25 EcoPuntos'), findsOneWidget);
      expect(find.text('✓ Validada'), findsOneWidget);
      await tapVisible(
        tester,
        find.text('Ver historial completo de actividades'),
      );
      expect(find.text('+25 EcoPuntos'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await selectTab(tester, 'Inicio');
      expect(services.ecoPoints.movements().length, 1);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('eco-points-balance')))
            .data,
        '25',
      );
    },
  );

  testWidgets(
    'Administrador edita información y tarifas existentes; previsualización conserva rol',
    (tester) async {
      final services = testServices(admin: true);
      await openPointsApp(tester, services);
      await selectTab(tester, 'Recompensas');
      expect(find.text('Modo administrador'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Editar contenido informativo'));
      await tester.enterText(
        find.byType(TextFormField).first,
        'Mensaje actualizado de Cusco',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Mensaje actualizado de Cusco'), findsOneWidget);
      await tapVisible(tester, find.text('Puntos por material'));
      await tester.enterText(find.byType(TextFormField).first, '15');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(services.collection.pointsPerKg(CollectionMaterial.plastic), 15);
      await tapVisible(tester, find.text('Configurar niveles'));
      await tester.enterText(
        find.byType(TextFormField).first,
        'Semilla Cusqueña',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Semilla Cusqueña'), findsOneWidget);
      await tapVisible(tester, find.text('Ver como ciudadano'));
      expect(find.text('Configurar niveles'), findsNothing);
      expect(find.text('Puntos por material'), findsNothing);
      expect(services.session.isAdmin, isTrue);
      await tapVisible(tester, find.text('Volver a administrador'));
      await tapVisible(tester, find.text('Gestión de recompensas'));
      expect(find.text('No hay canjes registrados.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Rutas administrativas protegen el historial de otros ciudadanos',
    (tester) async {
      final services = testServices();
      await seedCredit(services);
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      await openPointsApp(tester, services);
      await selectTab(tester, 'Recompensas');
      await tapVisible(tester, find.text('Actividades de ciudadanos'));
      expect(find.text('Reciclaje de plástico'), findsOneWidget);
      services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
      await tester.pumpAndSettle();
      expect(find.text('Reciclaje de plástico'), findsNothing);
      expect(
        find.text(
          'Se requieren permisos de administrador para consultar las actividades de ciudadanos.',
        ),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Mis EcoPuntos')))
          .pushNamed(AppRoutes.rewardsManagement);
      await tester.pumpAndSettle();
      expect(
        find.text('Esta opción requiere permisos de administrador.'),
        findsOneWidget,
      );
    },
  );

  for (final size in [
    const Size(320, 568),
    const Size(412, 915),
    const Size(1024, 768),
  ]) {
    testWidgets('Mis EcoPuntos adaptable a $size con texto ampliado', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await openPointsApp(tester, testServices(), scale: 1.5);
      await selectTab(tester, 'Recompensas');
      final positions = [
        for (final text in [
          'Puntos obtenidos',
          'Actividades validadas',
          'Actividades en proceso',
        ])
          tester.getTopLeft(find.text(text)),
      ];
      expect(positions[0].dy, positions[1].dy);
      expect(positions[1].dy, positions[2].dy);
      await tapVisible(
        tester,
        find.text('Ver historial completo de actividades'),
      );
      expect(find.text('Historial de actividades'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
