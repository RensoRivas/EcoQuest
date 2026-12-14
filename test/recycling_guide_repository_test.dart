import 'dart:convert';

import 'package:ecoquest/models/recycling_guide.dart';
import 'package:ecoquest/services/local_store.dart';

import 'support/fake_session.dart';

import 'package:ecoquest/services/recycling_guide_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class GuideMemoryStore implements LocalStore {
  final values = <String, String>{};
  bool fail = false;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    if (fail) throw StateError('Disco no disponible');
    values[key] = value;
  }
}

void main() {
  late GuideMemoryStore store;
  late PrototypeSession session;
  late RecyclingGuideRepository repository;
  setUp(() {
    store = GuideMemoryStore();
    session = PrototypeSession()..signIn('admin@ecoquest.com', 'Admin123');
    repository = RecyclingGuideRepository(session: session, store: store);
  });

  test(
    'Ediciones concurrentes se combinan y persisten para el ciudadano',
    () async {
      await repository.load();
      await Future.wait([
        repository.update(
          (doc) => doc.copyWith(educationTitle: 'Cusco recicla'),
          editingAllowed: () => true,
        ),
        repository.update(
          (doc) => doc.copyWith(
            categories: [
              doc.categories.first.copyWith(
                accepted: [
                  const GuideWaste(
                    name: 'Botella',
                    description: 'Vacía y seca',
                    classification: 'PET 1',
                  ),
                ],
                warnings: ['No mezclar'],
              ),
              ...doc.categories.skip(1),
            ],
          ),
          editingAllowed: () => true,
        ),
      ]);
      session.signIn('alex@ecoquest.com', 'Ecoquest123');
      final restored = RecyclingGuideRepository(session: session, store: store);
      await restored.load();
      expect(restored.document.educationTitle, 'Cusco recicla');
      expect(
        restored.document.categories.first.accepted.single.classification,
        'PET 1',
      );
      expect(restored.document.categories.first.warnings, ['No mezclar']);
    },
  );

  test('Ciudadano y vista de ciudadano no pueden escribir', () async {
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    await expectLater(
      repository.update(
        (doc) => doc.copyWith(educationTitle: 'No autorizado'),
        editingAllowed: () => true,
      ),
      throwsStateError,
    );
    session.signIn('admin@ecoquest.com', 'Admin123');
    await expectLater(
      repository.update((doc) => doc, editingAllowed: () => false),
      throwsStateError,
    );
    expect(store.values, isEmpty);
  });

  test('Fallo de guardado conserva el contenido y permite reintento', () async {
    await repository.load();
    final original = repository.document;
    store.fail = true;
    await expectLater(
      repository.update(
        (doc) => doc.copyWith(educationTitle: 'Nuevo título'),
        editingAllowed: () => true,
      ),
      throwsStateError,
    );
    expect(repository.document, same(original));
    store.fail = false;
    await repository.update(
      (doc) => doc.copyWith(educationTitle: 'Nuevo título'),
      editingAllowed: () => true,
    );
    expect(repository.document.educationTitle, 'Nuevo título');
  });

  test(
    'Datos dañados no se sobrescriben y validación rechaza campos vacíos',
    () async {
      store.values[RecyclingGuideRepository.storageKey] = 'contenido inválido';
      await expectLater(repository.load(), throwsFormatException);
      await expectLater(
        repository.update((doc) => doc, editingAllowed: () => true),
        throwsFormatException,
      );
      expect(
        store.values[RecyclingGuideRepository.storageKey],
        'contenido inválido',
      );
      store.values.clear();
      await repository.load();
      await expectLater(
        repository.update(
          (doc) => doc.copyWith(educationTitle: ' '),
          editingAllowed: () => true,
        ),
        throwsFormatException,
      );
      expect(store.values, isEmpty);
      final json = jsonDecode(
        jsonEncode(repository.document.toJson()),
      ) as Map<String, dynamic>;
      expect(GuideDocument.fromJson(json).categories.length, 5);
    },
  );
}
