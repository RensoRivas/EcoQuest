import 'package:ecoquest/models/collection.dart';
import 'package:ecoquest/services/collection_repository.dart';
import 'package:ecoquest/services/local_store.dart';

import 'support/fake_session.dart';

import 'package:flutter_test/flutter_test.dart';

class CollectionMemoryStore implements LocalStore {
  final values = <String, String>{};
  bool fail = false;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    if (fail) throw StateError('Sin almacenamiento');
    values[key] = value;
  }
}

void main() {
  late CollectionMemoryStore store;
  late PrototypeSession session;
  late CollectionRepository repository;
  late DateTime time;
  setUp(() {
    store = CollectionMemoryStore();
    session = PrototypeSession()..signIn('alex@ecoquest.com', 'Ecoquest123');
    time = DateTime(2030, 1, 2, 8);
    repository = CollectionRepository(
      session: session,
      store: store,
      now: () => time,
    );
  });
  Future<CollectionRequest> create({String address = 'Av. Cultura 123'}) async {
    await repository.load();
    return repository.create(
      material: CollectionMaterial.plastic,
      address: address,
      slotId: repository.slots.first.id,
    );
  }

  test(
    'Registro pendiente, persistencia, aislamiento y orden de historial',
    () async {
      final first = await create();
      time = time.add(const Duration(minutes: 1));
      final second = await create(address: 'Calle Lima 456');
      expect(first.status, CollectionStatus.pending);
      expect(first.awardedPoints, isNull);
      final restored = CollectionRepository(
        session: session,
        store: store,
        now: () => time,
      );
      await restored.load();
      expect(restored.visibleRequests().map((r) => r.id), [
        second.id,
        first.id,
      ]);
      session.register(
        name: 'Otra persona',
        email: 'otra@demo.com',
        password: 'Demo1234!',
      );
      session.signIn('otra@demo.com', 'Demo1234!');
      expect(restored.visibleRequests(), isEmpty);
      expect(restored.find(first.id), isNull);
      session.signIn('admin@ecoquest.com', 'Admin123');
      expect(restored.visibleRequests().length, 2);
      expect(restored.visibleRequests(asCitizen: true), isEmpty);
    },
  );

  test('Doble registro concurrente no duplica la solicitud', () async {
    await repository.load();
    final results = await Future.wait([
      create().then<Object>((r) => r, onError: (Object e) => e),
      create().then<Object>((r) => r, onError: (Object e) => e),
    ]);
    expect(results.whereType<CollectionRequest>().length, 1);
    expect(results.whereType<StateError>().length, 1);
    expect(repository.visibleRequests().length, 1);
  });

  test(
    'Reservas serializadas respetan cupos y cancelación libera la plaza',
    () async {
      await repository.load();
      session.signIn('admin@ecoquest.com', 'Admin123');
      final slot = repository.slots.first;
      await repository.saveSlot(
        CollectionSlot(
          id: slot.id,
          date: slot.date,
          sector: slot.sector,
          startMinute: slot.startMinute,
          endMinute: slot.endMinute,
          capacity: 1,
        ),
        editingId: slot.id,
        editingAllowed: () => true,
      );
      final results = await Future.wait([
        create(address: 'Dirección uno')
            .then<Object>((r) => r, onError: (Object e) => e),
        create(address: 'Dirección dos')
            .then<Object>((r) => r, onError: (Object e) => e),
      ]);
      expect(results.whereType<CollectionRequest>().length, 1);
      expect(repository.remaining(repository.slots.first), 0);
      final request = results.whereType<CollectionRequest>().single;
      await expectLater(
        repository.saveSlot(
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
        ),
        throwsStateError,
      );
      await expectLater(
        repository.changeStatus(
          request.id,
          CollectionStatus.cancelled,
          editingAllowed: () => true,
          cancellationReason: ' ',
        ),
        throwsStateError,
      );
      await repository.changeStatus(
        request.id,
        CollectionStatus.cancelled,
        editingAllowed: () => true,
        cancellationReason: 'Fuera de cobertura',
      );
      expect(repository.remaining(repository.slots.first), 1);
      await create();
      expect(repository.remaining(repository.slots.first), 0);
    },
  );

  test('Permisos del ciudadano, vista previa y sesión revocada', () async {
    final request = await create();
    await expectLater(
      repository.changeStatus(
        request.id,
        CollectionStatus.confirmed,
        editingAllowed: () => true,
      ),
      throwsStateError,
    );
    session.signIn('admin@ecoquest.com', 'Admin123');
    await expectLater(
      repository.changeStatus(
        request.id,
        CollectionStatus.confirmed,
        editingAllowed: () => false,
      ),
      throwsStateError,
    );
    final action = repository.changeStatus(
      request.id,
      CollectionStatus.confirmed,
      editingAllowed: () => true,
    );
    session.signOut();
    await expectLater(action, throwsStateError);
    expect(repository.visibleRequests(), isEmpty);
  });

  test(
    'Completar requiere peso, fecha y estado válidos y asigna puntos una vez',
    () async {
      final request = await create();
      session.signIn('admin@ecoquest.com', 'Admin123');
      await expectLater(
        repository.complete(request.id, 2, editingAllowed: () => true),
        throwsStateError,
      );
      await repository.changeStatus(
        request.id,
        CollectionStatus.confirmed,
        editingAllowed: () => true,
      );
      await repository.changeStatus(
        request.id,
        CollectionStatus.onTheWay,
        editingAllowed: () => true,
      );
      await expectLater(
        repository.complete(request.id, 2, editingAllowed: () => true),
        throwsStateError,
      );
      time = request.slot.startsAt.add(const Duration(minutes: 1));
      for (final weight in [0.0, -1.0, double.nan, double.infinity, 10001.0]) {
        await expectLater(
          repository.complete(request.id, weight, editingAllowed: () => true),
          throwsStateError,
        );
      }
      final results = await Future.wait([
        repository
            .complete(request.id, 2.5, editingAllowed: () => true)
            .then<Object?>((_) => null, onError: (Object e) => e),
        repository
            .complete(request.id, 2.5, editingAllowed: () => true)
            .then<Object?>((_) => null, onError: (Object e) => e),
      ]);
      expect(results.whereType<StateError>().length, 1);
      final validated = repository.find(request.id)!;
      expect(validated.validated, isTrue);
      expect(validated.awardedPoints, 25);
      await expectLater(
        repository.changeStatus(
          request.id,
          CollectionStatus.cancelled,
          cancellationReason: 'Duplicada',
          editingAllowed: () => true,
        ),
        throwsStateError,
      );
      session.signIn('alex@ecoquest.com', 'Ecoquest123');
      final restored = CollectionRepository(
        session: session,
        store: store,
        now: () => time,
      );
      await restored.load();
      expect(restored.find(request.id)!.awardedPoints, 25);
    },
  );

  test(
    'Horarios pasados, agotados, deshabilitados y superpuestos se rechazan',
    () async {
      await repository.load();
      final slot = repository.slots.first;
      session.signIn('admin@ecoquest.com', 'Admin123');
      await repository.saveSlot(
        CollectionSlot(
          id: slot.id,
          date: slot.date,
          sector: slot.sector,
          startMinute: slot.startMinute,
          endMinute: slot.endMinute,
          capacity: 5,
          enabled: false,
        ),
        editingId: slot.id,
        editingAllowed: () => true,
      );
      await expectLater(create(), throwsStateError);
      final other = repository.slots[1];
      await expectLater(
        repository.saveSlot(
          CollectionSlot(
            id: CollectionSlot.identifier(
              other.date,
              other.sector,
              other.startMinute + 5,
              other.endMinute,
            ),
            date: other.date,
            sector: other.sector,
            startMinute: other.startMinute + 5,
            endMinute: other.endMinute,
            capacity: 3,
          ),
          editingAllowed: () => true,
        ),
        throwsStateError,
      );
      time = slot.startsAt.add(const Duration(days: 40));
      await expectLater(create(), throwsStateError);
    },
  );

  test(
    'Fallos de escritura conservan cupos y permiten reintento sin duplicar',
    () async {
      await repository.load();
      store.fail = true;
      await expectLater(create(), throwsStateError);
      expect(repository.visibleRequests(), isEmpty);
      expect(repository.remaining(repository.slots.first), 5);
      store.fail = false;
      final request = await create();
      expect(request.id, 'REC-000001');
    },
  );

  test('Datos locales dañados no se sobrescriben', () async {
    store.values[CollectionRepository.storageKey] = 'json roto';
    await expectLater(repository.load(), throwsFormatException);
    await expectLater(create(), throwsFormatException);
    expect(store.values[CollectionRepository.storageKey], 'json roto');
  });
}
