import 'dart:convert';

import 'package:ecoquest/models/collection.dart';
import 'package:ecoquest/models/reward.dart';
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
  Future<void> credit({double kg = 100, bool adminOwner = false}) async {
    if (adminOwner) session.signIn('admin@ecoquest.com', 'Admin123');
    await points.load();
    final request = await collection.create(
      material: CollectionMaterial.plastic,
      address: 'Av. Cultura 123',
      slotId: collection.slots.first.id,
    );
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
    if (!adminOwner) session.signIn('alex@ecoquest.com', 'Ecoquest123');
  }

  Future<Reward> bag() async {
    await points.load();
    return points.rewards().firstWhere((r) => r.id == 'reward-bag');
  }

  test(
    'Catálogo inicial exacto y saldo cero sin actividades ficticias',
    () async {
      await points.load();
      expect(points.rewards().map((r) => r.cost), [100, 250, 500, 150]);
      expect(points.rewards().map((r) => r.stock), [15, 8, 5, 0]);
      expect(points.summary.available, 0);
      expect(points.movements(), isEmpty);
      await expectLater(
        points.redeem(
          rewardId: 'reward-bag',
          expectedCost: 100,
          operationId: 'insuficiente',
        ),
        throwsStateError,
      );
      await expectLater(
        points.redeem(
          rewardId: 'reward-plant',
          expectedCost: 150,
          operationId: 'agotada',
        ),
        throwsStateError,
      );
    },
  );

  test('Canje atómico, código único y reintentos idempotentes', () async {
    await credit();
    final receipts = await Future.wait([
      points.redeem(
        rewardId: 'reward-bag',
        expectedCost: 100,
        operationId: 'misma-operacion',
      ),
      points.redeem(
        rewardId: 'reward-bag',
        expectedCost: 100,
        operationId: 'misma-operacion',
      ),
    ]);
    expect(receipts[0].id, receipts[1].id);
    expect(points.redemptions().length, 1);
    expect((await bag()).stock, 14);
    expect(points.summary.historical, 1000);
    expect(points.summary.available, 900);
    final other = await points.redeem(
      rewardId: 'reward-bottle',
      expectedCost: 250,
      operationId: 'segunda-operacion',
    );
    expect(other.id, isNot(receipts.first.id));
    expect(points.summary.available, 650);
    expect(points.movements().where((m) => m.points < 0).length, 2);
    final restored = EcoPointsRepository(
      session: session,
      store: store,
      collection: collection,
    );
    await restored.load();
    expect(restored.summary.available, 650);
    expect(restored.redemptions().length, 2);
    expect(restored.rewards().first.stock, 14);
    restored.dispose();
  });

  test(
    'Escritura fallida no separa stock y saldo, reintento crea un solo canje',
    () async {
      await credit();
      store.fail = true;
      await expectLater(
        points.redeem(
          rewardId: 'reward-bag',
          expectedCost: 100,
          operationId: 'reintento',
        ),
        throwsStateError,
      );
      expect(points.summary.available, 1000);
      expect((await bag()).stock, 15);
      expect(points.redemptions(), isEmpty);
      store.fail = false;
      final receipt = await points.redeem(
        rewardId: 'reward-bag',
        expectedCost: 100,
        operationId: 'reintento',
      );
      expect(receipt.id, 'CAN-000001');
      expect(points.summary.available, 900);
      expect((await bag()).stock, 14);
      final raw = jsonDecode(
        store.values[EcoPointsRepository.storageKey]!,
      ) as Map<String, dynamic>;
      expect((raw['redemptions'] as List).length, 1);
      expect((raw['rewards'] as List).first['stock'], 14);
    },
  );

  test('Última unidad y saldo no pueden gastarse dos veces en operaciones concurrentes', () async {
    await credit(kg: 10);
    session.signIn('admin@ecoquest.com', 'Admin123');
    final original = await bag();
    await points.saveReward(
      original.copyWith(stock: 1),
      expectedRevision: original.revision,
      editingAllowed: () => true,
    );
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    final results = await Future.wait([
      points
          .redeem(
            rewardId: original.id,
            expectedCost: 100,
            operationId: 'primera',
          )
          .then<Object>((r) => r, onError: (Object e) => e),
      points
          .redeem(
            rewardId: original.id,
            expectedCost: 100,
            operationId: 'segunda',
          )
          .then<Object>((r) => r, onError: (Object e) => e),
    ]);
    expect(results.whereType<StateError>().length, 1);
    expect(points.redemptions().length, 1);
    expect(points.summary.available, 0);
    expect((await bag()).stock, 0);
  });

  test('Edición obsoleta no restaura stock; precio e inactividad se validan al confirmar', () async {
    await credit();
    final old = await bag();
    await points.redeem(
      rewardId: old.id,
      expectedCost: 100,
      operationId: 'canje-1',
    );
    session.signIn('admin@ecoquest.com', 'Admin123');
    await expectLater(
      points.saveReward(
        old.copyWith(name: 'Edición vieja'),
        expectedRevision: old.revision,
        editingAllowed: () => true,
      ),
      throwsStateError,
    );
    final current = await bag();
    await points.saveReward(
      current.copyWith(cost: 110),
      expectedRevision: current.revision,
      editingAllowed: () => true,
    );
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    await expectLater(
      points.redeem(
        rewardId: old.id,
        expectedCost: 100,
        operationId: 'precio-viejo',
      ),
      throwsStateError,
    );
    expect(points.summary.available, 900);
    session.signIn('admin@ecoquest.com', 'Admin123');
    final changed = await bag();
    await points.saveReward(
      changed.copyWith(active: false),
      expectedRevision: changed.revision,
      editingAllowed: () => true,
    );
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    expect(points.rewards().any((r) => r.id == old.id), isFalse);
    await expectLater(
      points.redeem(
        rewardId: old.id,
        expectedCost: 110,
        operationId: 'inactiva',
      ),
      throwsStateError,
    );
  });

  test(
    'Permisos, aislamiento y entrega idempotente sin otro descuento',
    () async {
      await credit();
      final receipt = await points.redeem(
        rewardId: 'reward-bag',
        expectedCost: 100,
        operationId: 'entrega',
      );
      final reward = await bag();
      await expectLater(
        points.saveReward(
          reward,
          expectedRevision: reward.revision,
          editingAllowed: () => true,
        ),
        throwsStateError,
      );
      await expectLater(
        points.confirmDelivery(receipt.id, editingAllowed: () => true),
        throwsStateError,
      );
      session.register(
        name: 'Otra cuenta',
        email: 'otra@demo.com',
        password: 'Demo1234!',
      );
      session.signIn('otra@demo.com', 'Demo1234!');
      expect(points.redemptions(allCitizens: true), isEmpty);
      expect(points.summary.available, 0);
      await expectLater(
        points.redeem(
          rewardId: 'reward-bag',
          expectedCost: 100,
          operationId: 'entrega',
        ),
        throwsStateError,
      );
      session.signIn('admin@ecoquest.com', 'Admin123');
      expect(points.redemptions(allCitizens: true).length, 1);
      await expectLater(
        points.confirmDelivery(receipt.id, editingAllowed: () => false),
        throwsStateError,
      );
      await points.confirmDelivery(receipt.id, editingAllowed: () => true);
      await points.confirmDelivery(receipt.id, editingAllowed: () => true);
      expect(points.redemptions(allCitizens: true).single.delivered, isTrue);
      session.signIn('alex@ecoquest.com', 'Ecoquest123');
      expect(points.summary.available, 900);
      expect(points.movements().where((m) => m.points < 0).length, 1);
    },
  );

  test('Configuración y canje concurrentes preservan ambos cambios', () async {
    await credit(adminOwner: true);
    await Future.wait([
      points.updateSettings(
        (s) => s.copyWith(motivation: 'Mensaje persistente'),
        editingAllowed: () => true,
      ),
      points.redeem(
        rewardId: 'reward-bag',
        expectedCost: 100,
        operationId: 'config-y-canje',
      ),
    ]);
    final restored = EcoPointsRepository(
      session: session,
      store: store,
      collection: collection,
    );
    await restored.load();
    expect(restored.settings.motivation, 'Mensaje persistente');
    expect(restored.summary.available, 900);
    expect(restored.redemptions().length, 1);
    restored.dispose();
  });

  test('Crear, editar y desactivar recompensa persiste sin alterar productos anteriores', () async {
    await points.load();
    session.signIn('admin@ecoquest.com', 'Admin123');
    final reward = await points.saveReward(
      const Reward(
        id: '',
        name: 'Nueva recompensa',
        description: 'Producto de prueba',
        category: 'Naturaleza',
        cost: 40,
        stock: 3,
        photoPath: 'assets/images/rewards/ornamental_plant.jpg',
      ),
      editingAllowed: () => true,
    );
    expect(reward.id, startsWith('RWD-'));
    final edited = await points.saveReward(
      reward.copyWith(name: 'Nombre actualizado', active: false),
      expectedRevision: reward.revision,
      editingAllowed: () => true,
    );
    final restored = EcoPointsRepository(
      session: session,
      store: store,
      collection: collection,
    );
    await restored.load();
    expect(restored.rewards().length, 5);
    expect(restored.rewards().last.name, edited.name);
    expect(restored.rewards().first.stock, 15);
    restored.dispose();
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    expect(points.rewards().length, 4);
  });
}
