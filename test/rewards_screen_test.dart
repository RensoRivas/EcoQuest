import 'dart:io';

import 'package:ecoquest/models/collection.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/ecopoint_photo_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'eco_points_screen_test.dart' show openPointsApp, seedCredit;
import 'home_screen_test.dart' show tapVisible, selectTab;
import 'support/prototype_test_services.dart';

class RewardGalleryPhotos extends EcopointPhotoService {
  int chosen = 0;
  int persisted = 0;
  @override
  Future<String?> choose() async {
    chosen++;
    return 'assets/images/rewards/reusable_bag.jpg';
  }

  @override
  Future<String> persist(String sourcePath) async {
    persisted++;
    return File(sourcePath).absolute.path;
  }
}

Finder field(String label) => find.byKey(ValueKey('reward-field-$label'));
Future<void> openCatalog(
  WidgetTester tester,
  AppServices services, {
  double scale = 1,
}) async {
  await openPointsApp(tester, services, scale: scale);
  await selectTab(tester, 'Recompensas');
  await tapVisible(tester, find.text('Canjear recompensas'));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Las cuatro fotografías JPEG existen y contienen imágenes reales', () {
    for (final name in [
      'reusable_bag',
      'reusable_bottle',
      'recycling_kit',
      'ornamental_plant',
    ]) {
      final bytes = File('assets/images/rewards/$name.jpg').readAsBytesSync();
      expect(bytes.length, greaterThan(10000));
      expect(bytes.take(3), [0xFF, 0xD8, 0xFF]);
    }
  });

  testWidgets(
    'Cuatro productos, cuadrícula de dos columnas y controles deshabilitados sin puntos',
    (tester) async {
      final services = testServices();
      await openCatalog(tester, services);
      expect(find.text('Recompensas'), findsNWidgets(2));
      expect(find.text('Bolsa reutilizable'), findsOneWidget);
      expect(find.text('Planta ornamental'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Bolsa reutilizable')).dy,
        tester.getTopLeft(find.text('Botella reutilizable')).dy,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('redeem-reward-bag')),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('redeem-reward-plant')),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('Agregar recompensa'), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('reward-filter-enoughPoints')),
      );
      expect(find.text('Bolsa reutilizable'), findsNothing);
      await selectTab(tester, 'Inicio');
      expect(find.text('¡Hola, Alex! 👋'), findsOneWidget);
    },
  );

  testWidgets(
    'Confirmación, cancelación y canje actualizan saldo, stock e historial',
    (tester) async {
      final services = testServices();
      await seedCredit(services, kg: 100);
      await openCatalog(tester, services);
      await tapVisible(tester, find.byKey(const ValueKey('redeem-reward-bag')));
      expect(
        find.textContaining('Saldo restante: 900 EcoPuntos'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(services.ecoPoints.summary.available, 1000);
      expect(services.ecoPoints.redemptions(), isEmpty);
      await tapVisible(tester, find.byKey(const ValueKey('redeem-reward-bag')));
      await tester.tap(find.byKey(const ValueKey('confirm-reward-redemption')));
      await tester.pumpAndSettle();
      expect(services.ecoPoints.summary.available, 900);
      expect(services.ecoPoints.rewards().first.stock, 14);
      expect(find.textContaining('¡Canje exitoso!'), findsOneWidget);
      await tapVisible(tester, find.text('Ver historial de actividades'));
      expect(find.text('-100 EcoPuntos'), findsOneWidget);
      expect(find.text('CAN-000001'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      await selectTab(tester, 'Inicio');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('eco-points-balance')))
            .data,
        '900',
      );
      await selectTab(tester, 'Recompensas');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('eco-points-balance')))
            .data,
        '900',
      );
      expect(
        services.ecoPoints.movements().where((m) => m.points < 0).length,
        1,
      );
    },
  );

  testWidgets(
    'Crear recompensa reutiliza galería y persistencia del servicio de fotos',
    (tester) async {
      final photos = RewardGalleryPhotos();
      final services = AppServices(
        session: testServices(admin: true).session,
        photos: photos,
      );
      await openCatalog(tester, services);
      await tapVisible(tester, find.byKey(const ValueKey('add-reward')));
      await tapVisible(
        tester,
        find.text('Seleccionar fotografía desde galería'),
      );
      await tester.enterText(field('Nombre'), 'Producto de prueba');
      await tester.enterText(field('Descripción'), 'Descripción de prueba');
      await tester.enterText(field('Categoría'), 'Accesorios');
      await tester.enterText(field('Costo en EcoPuntos'), '80');
      await tester.enterText(field('Stock disponible'), '4');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(photos.chosen, 1);
      expect(photos.persisted, 1);
      expect(services.ecoPoints.rewards().last.name, 'Producto de prueba');
      expect(
        services.ecoPoints.rewards().last.photoPath,
        File('assets/images/rewards/reusable_bag.jpg').absolute.path,
      );
      await tapVisible(tester, find.byTooltip('Editar Producto de prueba'));
      await tester.enterText(field('Nombre'), 'Producto actualizado');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byType(Switch));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(services.ecoPoints.rewards().last.active, isFalse);
      await tapVisible(tester, find.text('Ver como ciudadano'));
      expect(find.text('Producto actualizado'), findsNothing);
      expect(find.text('Agregar recompensa'), findsNothing);
      expect(services.session.isAdmin, isTrue);
      expect(photos.persisted, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Administrador consulta canjes y confirma entrega sin otro descuento',
    (tester) async {
      final services = testServices();
      await seedCredit(services, kg: 100);
      await services.ecoPoints.load();
      await services.ecoPoints.redeem(
        rewardId: 'reward-bag',
        expectedCost: 100,
        operationId: 'ui-delivery',
      );
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      await openPointsApp(tester, services);
      await selectTab(tester, 'Recompensas');
      await tapVisible(tester, find.text('Gestión de recompensas'));
      expect(
        find.text(
          'CAN-000001\n${collectionDateLabel(services.ecoPoints.redemptions(allCitizens: true).single.date)}\n100 EcoPuntos',
        ),
        findsOneWidget,
      );
      await tapVisible(tester, find.text('Confirmar entrega'));
      await tester.tap(find.widgetWithText(TextButton, 'Confirmar entrega'));
      await tester.pumpAndSettle();
      expect(
        services.ecoPoints.redemptions(allCitizens: true).single.delivered,
        isTrue,
      );
      services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
      await tester.pumpAndSettle();
      expect(services.ecoPoints.summary.available, 900);
      expect(
        find.text('Esta opción requiere permisos de administrador.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Pérdida de rol bloquea el editor abierto sin guardar', (
    tester,
  ) async {
    final services = testServices(admin: true);
    await openCatalog(tester, services);
    await tapVisible(tester, find.byTooltip('Editar Bolsa reutilizable'));
    await tester.enterText(field('Nombre'), 'Cambio sin permiso');
    services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Guardar'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(services.ecoPoints.rewards().first.name, 'Bolsa reutilizable');
  });

  testWidgets(
    'Historial filtra por estado y mes/año usando los registros locales',
    (tester) async {
      final services = testServices();
      await seedCredit(services, kg: 100);
      await openPointsApp(tester, services);
      await selectTab(tester, 'Recompensas');
      await tapVisible(
        tester,
        find.text('Ver historial completo de actividades'),
      );
      expect(find.text('1 registro encontrado'), findsOneWidget);
      expect(find.text('100.0 kg verificados'), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('history-filter-pending')),
      );
      expect(find.text('0 registros encontrados'), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('history-filter-verified')),
      );
      expect(find.text('1 registro encontrado'), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('history-period-picker')),
      );
      final year = services.collection.now().year - 5;
      await tester.tap(find.byType(DropdownButtonFormField<int>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('$year').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aplicar'));
      await tester.pumpAndSettle();
      expect(find.text('0 registros encontrados'), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('history-period-picker')),
      );
      await tester.tap(find.text('Todos'));
      await tester.pumpAndSettle();
      expect(find.text('1 registro encontrado'), findsOneWidget);
      await tapVisible(tester, find.text('Ver mis recompensas'));
      expect(find.text('Explora nuestras recompensas'), findsOneWidget);
    },
  );

  for (final size in [
    const Size(320, 568),
    const Size(412, 915),
    const Size(1024, 768),
  ]) {
    testWidgets('Catálogo e historial adaptables con texto ampliado en $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await openCatalog(tester, testServices(), scale: 1.5);
      await tapVisible(tester, find.text('Ver historial de actividades'));
      expect(find.text('Historial de actividades'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
