import 'package:ecoquest/models/collection.dart';
import 'package:ecoquest/screens/collection_screen.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/location_service.dart';
import 'package:ecoquest/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_screen_test.dart' show openHome, tapVisible, selectTab;
import 'support/prototype_test_services.dart';

class CollectionTestLocation extends LocationService {
  @override
  Future<LatLng> currentPosition() async => const LatLng(-13.52, -71.97);
}

Future<void> openCollection(
  WidgetTester tester,
  AppServices services, {
  double scale = 1,
}) async {
  await tester.pumpWidget(
    AppScope(
      services: services,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: SafeArea(
            child: CollectionScreen(onHome: () {}, onProfile: () {}),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> schedule(WidgetTester tester, CollectionSlot slot) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tapVisible(
    tester,
    find.byKey(const ValueKey('open-collection-schedule')),
  );
  final day = find.byKey(
    ValueKey('collection-day-${collectionDateKey(slot.date)}'),
  );
  for (var i = 0; i < 2 && day.evaluate().isEmpty; i++) {
    await tapVisible(tester, find.byTooltip('Mes siguiente'));
  }
  await tapVisible(tester, day);
  await tapVisible(tester, find.byKey(ValueKey('collection-slot-${slot.id}')));
  await tapVisible(
    tester,
    find.byKey(const ValueKey('confirm-collection-schedule')),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Acceso desde Inicio y barra inferior mantiene navegación', (
    tester,
  ) async {
    await openHome(tester);
    await tapVisible(tester, find.byKey(const ValueKey('shortcut-collection')));
    expect(find.text('Solicitar recolección'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    await selectTab(tester, 'Inicio');
    await selectTab(tester, 'Recolección');
    expect(find.text('Solicitar recolección'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Solicitar recolección'), findsNothing);
  });

  testWidgets(
    'Valida campos, conserva formulario al programar y registra pendiente',
    (tester) async {
      final services = testServices();
      await openCollection(tester, services);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('register-collection')),
      );
      expect(services.collection.visibleRequests(), isEmpty);
      await tester.ensureVisible(
        find.byKey(const ValueKey('collection-address')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('collection-address')),
        'Av. Cultura 123',
      );
      await schedule(tester, services.collection.slots.first);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('collection-address')),
            )
            .controller!
            .text,
        'Av. Cultura 123',
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey('register-collection')),
      );
      expect(find.text('Mis solicitudes'), findsOneWidget);
      expect(find.text('REC-000001'), findsOneWidget);
      expect(find.text('Pendiente de confirmación'), findsOneWidget);
      expect(find.textContaining('+10 EcoPuntos'), findsNothing);
      expect(
        services.collection.visibleRequests().single.status,
        CollectionStatus.pending,
      );
      await tapVisible(tester, find.text('Nueva solicitud'));
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('collection-address')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Ubicación usa el servicio existente y permite volver a dirección manual',
    (tester) async {
      final services = AppServices(
        session: testServices().session,
        location: CollectionTestLocation(),
      );
      await openCollection(tester, services);
      await tapVisible(tester, find.text('Usar mi ubicación'));
      expect(
        find.textContaining('Ubicación seleccionada: -13.52000, -71.97000'),
        findsOneWidget,
      );
      await schedule(tester, services.collection.slots.first);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('register-collection')),
      );
      expect(services.collection.visibleRequests().single.latitude, -13.52);
      expect(
        services.collection.visibleRequests().single.address,
        contains('Ubicación GPS'),
      );
    },
  );

  testWidgets('Calendario deshabilita agotados y la confirmación sin horario', (
    tester,
  ) async {
    final services = testServices(admin: true);
    await services.collection.load();
    final slot = services.collection.slots.first;
    await services.collection.saveSlot(
      CollectionSlot(
        id: slot.id,
        date: slot.date,
        sector: slot.sector,
        startMinute: slot.startMinute,
        endMinute: slot.endMinute,
        capacity: 0,
      ),
      editingId: slot.id,
      editingAllowed: () => true,
    );
    await openCollection(tester, services);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('open-collection-schedule')),
    );
    final day = find.byKey(
      ValueKey('collection-day-${collectionDateKey(slot.date)}'),
    );
    if (day.evaluate().isEmpty) {
      await tapVisible(tester, find.byTooltip('Mes siguiente'));
    }
    await tapVisible(tester, day);
    final exhausted = find.byKey(ValueKey('collection-slot-${slot.id}'));
    expect(tester.widget<InkWell>(exhausted).onTap, isNull);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('confirm-collection-schedule')),
          )
          .onPressed,
      isNull,
    );
    expect(find.text('Agotado'), findsOneWidget);
    final now = services.collection.now();
    if (now.day > 1 && slot.date.month == now.month) {
      final past = find.byKey(
        ValueKey(
          'collection-day-${collectionDateKey(DateTime(now.year, now.month, now.day - 1))}',
        ),
      );
      expect(tester.widget<InkWell>(past).onTap, isNull);
    }
  });

  testWidgets(
    'Administrador gestiona estados y cancelación; vista ciudadana no altera rol',
    (tester) async {
      final services = testServices();
      await services.collection.load();
      final request = await services.collection.create(
        material: CollectionMaterial.paper,
        address: 'Calle Cusco 456',
        slotId: services.collection.slots.first.id,
      );
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      await openCollection(tester, services);
      await tapVisible(tester, find.text('Mis solicitudes'));
      expect(find.text(request.id), findsOneWidget);
      await tapVisible(tester, find.text('Ver detalle'));
      await tapVisible(tester, find.text('Confirmar solicitud'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(
        services.collection.find(request.id)!.status,
        CollectionStatus.confirmed,
      );
      await tapVisible(tester, find.text('Marcar En camino'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(
        services.collection.find(request.id)!.status,
        CollectionStatus.onTheWay,
      );
      await tapVisible(tester, find.text('Cancelar solicitud'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Indica el motivo de cancelación'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('collection-cancel-reason')),
        'Acceso no disponible',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(
        services.collection.find(request.id)!.cancellationReason,
        'Acceso no disponible',
      );
      expect(services.collection.find(request.id)!.awardedPoints, isNull);
      await tapVisible(tester, find.text('Ver como ciudadano'));
      expect(services.session.isAdmin, isTrue);
      expect(find.text('Configurar disponibilidad'), findsNothing);
      expect(find.text(request.id), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Configuración de cupos persiste y pérdida de rol bloquea el editor',
    (tester) async {
      final services = testServices(admin: true);
      await openCollection(tester, services);
      final slot = services.collection.slots.first;
      await tapVisible(tester, find.text('Configurar disponibilidad'));
      final day = find.byKey(
        ValueKey('collection-day-${collectionDateKey(slot.date)}'),
      );
      if (day.evaluate().isEmpty) {
        await tapVisible(tester, find.byTooltip('Mes siguiente'));
      }
      await tapVisible(tester, day);
      await tapVisible(
        tester,
        find.byTooltip('Editar horario ${slot.timeLabel}'),
      );
      await tester.enterText(find.byType(TextFormField), '7');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(services.collection.slots.first.capacity, 7);
      await tapVisible(
        tester,
        find.byTooltip('Editar horario ${slot.timeLabel}'),
      );
      services.session.signOut();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Guardar'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Cancelar'));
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
    testWidgets('Pantallas adaptables con texto ampliado en $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final services = testServices();
      await openCollection(tester, services, scale: 1.5);
      await tester.enterText(
        find.byKey(const ValueKey('collection-address')),
        'Av. Prueba 123',
      );
      await schedule(tester, services.collection.slots.first);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('register-collection')),
      );
      await tapVisible(tester, find.text('Ver detalle'));
      expect(find.text('Detalle de solicitud'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
