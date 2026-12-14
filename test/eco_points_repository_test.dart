import 'dart:convert';

import 'package:ecoquest/models/collection.dart';
import 'package:ecoquest/models/eco_points.dart';
import 'package:ecoquest/services/collection_repository.dart';
import 'package:ecoquest/services/eco_points_repository.dart';

import 'support/fake_session.dart';

import 'package:flutter_test/flutter_test.dart';

import 'collection_repository_test.dart' show CollectionMemoryStore;

void main() {
  late CollectionMemoryStore store;
  late PrototypeSession session;
  late CollectionRepository collection;
  late EcoPointsRepository points;
  late DateTime time;
  setUp(() {
    store = CollectionMemoryStore();
    session = PrototypeSession()..signIn('alex@ecoquest.com', 'Ecoquest123');
    time = DateTime(2030, 1, 2, 8);
    collection = CollectionRepository(
      session: session,
      store: store,
      now: () => time,
    );
    points = EcoPointsRepository(
      session: session,
      store: store,
      collection: collection,
    );
  });
  tearDown(() => points.dispose());
  Future<CollectionRequest> create() async {
    await collection.load();
    return collection.create(
      material: CollectionMaterial.plastic,
      address: 'Av. Cultura 123',
      slotId: collection.slots.first.id,
    );
  }

  Future<void> complete(CollectionRequest request, {double kg = 2.5}) async {
    session.signIn('admin@ecoquest.com', 'Admin123');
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
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
  }

  test(
    'Saldo inicial cero; pendientes y canceladas no acreditan puntos',
    () async {
      await points.load();
      expect(points.summary.available, 0);
      final request = await create();
      expect(points.summary.inProcess, 1);
      expect(points.summary.historical, 0);
      session.signIn('admin@ecoquest.com', 'Admin123');
      await collection.changeStatus(
        request.id,
        CollectionStatus.cancelled,
        cancellationReason: 'Sin acceso',
        editingAllowed: () => true,
      );
      session.signIn('alex@ecoquest.com', 'Ecoquest123');
      expect(points.summary.inProcess, 0);
      expect(points.movements(), isEmpty);
    },
  );

  test(
    'Validación notifica saldo y proyecta un único movimiento persistente',
    () async {
      await points.load();
      var changes = 0;
      points.addListener(() => changes++);
      final request = await create();
      await complete(request);
      expect(points.summary.available, 25);
      expect(points.summary.historical, 25);
      expect(points.summary.validatedActivities, 1);
      expect(points.summary.weightKg, 2.5);
      expect(points.movements().single.id, 'collection:${request.id}');
      expect(changes, greaterThan(0));
      await points.load();
      await collection.load();
      expect(points.movements().length, 1);
      final restoredCollection = CollectionRepository(
        session: session,
        store: store,
        now: () => time,
      );
      final restored = EcoPointsRepository(
        session: session,
        store: store,
        collection: restoredCollection,
      );
      await restored.load();
      expect(restored.summary.available, 25);
      expect(restored.movements().length, 1);
      restored.dispose();
    },
  );

  test('Tarifas existentes configurables no alteran puntos históricos ni datos antiguos', () async {
    final request = await create();
    await complete(request);
    session.signIn('admin@ecoquest.com', 'Admin123');
    await collection.updateRates({
      for (final material in CollectionMaterial.values)
        material: material == CollectionMaterial.plastic
            ? 20
            : collection.pointsPerKg(material),
    }, editingAllowed: () => true);
    final saved = jsonDecode(
      store.values[CollectionRepository.storageKey]!,
    ) as Map<String, dynamic>;
    (saved['requests'] as List).first.remove('validatedRate');
    store.values[CollectionRepository.storageKey] = jsonEncode(saved);
    final restoredCollection = CollectionRepository(
      session: session,
      store: store,
      now: () => time,
    );
    await restoredCollection.load();
    expect(restoredCollection.pointsPerKg(CollectionMaterial.plastic), 20);
    expect(restoredCollection.find(request.id)!.awardedPoints, 25);
    expect(restoredCollection.find(request.id)!.validatedRate, 10);
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    time = DateTime(2030, 1, 2, 8);
    final next = await restoredCollection.create(
      material: CollectionMaterial.plastic,
      address: 'Otra dirección 456',
      slotId: restoredCollection.slots.first.id,
    );
    session.signIn('admin@ecoquest.com', 'Admin123');
    await restoredCollection.changeStatus(
      next.id,
      CollectionStatus.confirmed,
      editingAllowed: () => true,
    );
    await restoredCollection.changeStatus(
      next.id,
      CollectionStatus.onTheWay,
      editingAllowed: () => true,
    );
    time = next.slot.startsAt.add(const Duration(minutes: 1));
    await restoredCollection.complete(next.id, 2.5, editingAllowed: () => true);
    expect(restoredCollection.find(next.id)!.awardedPoints, 50);
    expect(restoredCollection.find(request.id)!.awardedPoints, 25);
  });

  test(
    'Histórico y saldo disponible difieren ante movimientos de salida',
    () async {
      final request = await create();
      await complete(request);
      store.values[EcoPointsRepository.storageKey] = jsonEncode({
        'version': 1,
        'settings': EcoPointsSettings.defaults.toJson(),
        'redemptions': [
          PointsRedemption(
            id: 'canje-futuro-1',
            ownerId: 'demo-alex',
            title: 'Canje registrado',
            points: 10,
            date: time,
          ).toJson(),
        ],
      });
      await points.load();
      expect(points.summary.historical, 25);
      expect(points.summary.redeemed, 10);
      expect(points.summary.available, 15);
      expect(points.movements().map((m) => m.points), containsAll([25, -10]));
      expect(points.summary.level.name, 'Semilla Verde');
    },
  );

  test(
    'Permisos y aislamiento en configuración e historial de ciudadanos',
    () async {
      final request = await create();
      await complete(request);
      await points.load();
      await expectLater(
        points.updateSettings(
          (s) => s.copyWith(motivation: 'No autorizado'),
          editingAllowed: () => true,
        ),
        throwsStateError,
      );
      await expectLater(
        collection.updateRates({
          for (final m in CollectionMaterial.values) m: 1,
        }, editingAllowed: () => true),
        throwsStateError,
      );
      session.signIn('admin@ecoquest.com', 'Admin123');
      expect(points.movements(allCitizens: true).length, 1);
      expect(points.summary.available, 0);
      await expectLater(
        points.updateSettings((s) => s, editingAllowed: () => false),
        throwsStateError,
      );
      session.register(
        name: 'Otra cuenta',
        email: 'otra@demo.com',
        password: 'Demo1234!',
      );
      session.signIn('otra@demo.com', 'Demo1234!');
      expect(points.movements(allCitizens: true), isEmpty);
      expect(points.summary.available, 0);
    },
  );

  test('Edición persistente de niveles e información se combina sin perder cambios', () async {
    await points.load();
    session.signIn('admin@ecoquest.com', 'Admin123');
    await Future.wait([
      points.updateSettings(
        (s) => s.copyWith(motivation: 'Vamos Cusco'),
        editingAllowed: () => true,
      ),
      points.updateSettings(
        (s) => s.copyWith(
          levels: const [
            GamificationLevel(name: 'Inicio Verde', minimumPoints: 0),
            GamificationLevel(name: 'Nivel dos', minimumPoints: 20),
          ],
        ),
        editingAllowed: () => true,
      ),
    ]);
    final restored = EcoPointsRepository(
      session: session,
      store: store,
      collection: collection,
    );
    await restored.load();
    expect(restored.settings.motivation, 'Vamos Cusco');
    expect(restored.summary.level.name, 'Inicio Verde');
    restored.dispose();
    await expectLater(
      points.updateSettings(
        (s) => s.copyWith(
          levels: const [
            GamificationLevel(name: 'Inválido', minimumPoints: 10),
          ],
        ),
        editingAllowed: () => true,
      ),
      throwsFormatException,
    );
  });

  test('Fallo de escritura conserva configuración y datos dañados no se reemplazan', () async {
    await points.load();
    session.signIn('admin@ecoquest.com', 'Admin123');
    store.fail = true;
    await expectLater(
      points.updateSettings(
        (s) => s.copyWith(motivation: 'No guardado'),
        editingAllowed: () => true,
      ),
      throwsStateError,
    );
    expect(points.settings.motivation, EcoPointsSettings.defaults.motivation);
    store.fail = false;
    store.values[EcoPointsRepository.storageKey] = 'datos dañados';
    final restored = EcoPointsRepository(
      session: session,
      store: store,
      collection: collection,
    );
    await expectLater(restored.load(), throwsFormatException);
    expect(store.values[EcoPointsRepository.storageKey], 'datos dañados');
    restored.dispose();
  });
}
