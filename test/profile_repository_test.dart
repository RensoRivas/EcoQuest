import 'dart:convert';

import 'package:ecoquest/services/profile_repository.dart';

import 'support/fake_session.dart';

import 'package:flutter_test/flutter_test.dart';

import 'collection_repository_test.dart' show CollectionMemoryStore;

void main() {
  late CollectionMemoryStore store;
  late PrototypeSession session;
  late ProfileRepository profiles;
  setUp(() {
    store = CollectionMemoryStore();
    session = PrototypeSession();
    profiles = ProfileRepository(session: session, store: store);
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
  });
  tearDown(() => profiles.dispose());

  test('Nombre y fotografía sobreviven una nueva sesión sin cambiar identidad ni rol', () async {
    await profiles.save(
      expectedUserId: 'demo-alex',
      name: '  Ana   Quispe  ',
      photoPath: '/foto-local.jpg',
    );
    expect(session.user!.name, 'Ana Quispe');
    expect(session.user!.role.name, 'citizen');
    final fresh = PrototypeSession()
      ..signIn('alex@ecoquest.com', 'Ecoquest123');
    final restored = ProfileRepository(session: fresh, store: store);
    await restored.restoreCurrent();
    expect(fresh.user!.name, 'Ana Quispe');
    expect(fresh.user!.photoPath, '/foto-local.jpg');
    expect(fresh.user!.id, 'demo-alex');
    expect(fresh.user!.email, 'alex@ecoquest.com');
    expect(fresh.isAdmin, isFalse);
    restored.dispose();
  });
  test('Perfiles aislados y permiso limitado a la cuenta activa', () async {
    await profiles.save(
      expectedUserId: 'demo-alex',
      name: 'Ciudadana QA',
      photoPath: null,
    );
    await expectLater(
      profiles.save(
        expectedUserId: 'demo-admin',
        name: 'No autorizado',
        photoPath: null,
      ),
      throwsStateError,
    );
    session.signIn('admin@ecoquest.com', 'Admin123');
    await profiles.restoreCurrent();
    expect(session.user!.name, 'Administrador');
    await profiles.save(
      expectedUserId: 'demo-admin',
      name: 'Admin QA',
      photoPath: null,
    );
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    await profiles.restoreCurrent();
    expect(session.user!.name, 'Ciudadana QA');
    expect(session.isAdmin, isFalse);
    final pending = profiles.save(
      expectedUserId: 'demo-alex',
      name: 'Descartado',
      photoPath: null,
    );
    session.signOut();
    await expectLater(pending, throwsStateError);
  });
  test('Fallo de escritura conserva el perfil y permite reintentar', () async {
    await profiles.restoreCurrent();
    store.fail = true;
    await expectLater(
      profiles.save(
        expectedUserId: 'demo-alex',
        name: 'Sin guardar',
        photoPath: null,
      ),
      throwsStateError,
    );
    expect(session.user!.name, 'Alex');
    expect(store.values, isEmpty);
    store.fail = false;
    await profiles.save(
      expectedUserId: 'demo-alex',
      name: 'Guardado',
      photoPath: null,
    );
    expect(session.user!.name, 'Guardado');
  });
  test('JSON dañado se conserva y los nombres vacíos se rechazan', () async {
    await profiles.restoreCurrent();
    await expectLater(
      profiles.save(expectedUserId: 'demo-alex', name: ' ', photoPath: null),
      throwsFormatException,
    );
    final otherSession = PrototypeSession();
    store.values[ProfileRepository.storageKey] = '{roto';
    final corrupted = ProfileRepository(session: otherSession, store: store);
    otherSession.signIn('alex@ecoquest.com', 'Ecoquest123');
    await expectLater(corrupted.restoreCurrent(), throwsFormatException);
    expect(store.values[ProfileRepository.storageKey], '{roto');
    expect(otherSession.user!.name, 'Alex');
    corrupted.dispose();
  });
  test('Un rol añadido al JSON no concede permisos administrativos', () async {
    final otherSession = PrototypeSession();
    store.values[ProfileRepository.storageKey] = jsonEncode({
      'version': 1,
      'profiles': {
        'demo-alex': {
          'userId': 'demo-alex',
          'name': 'Ciudadano',
          'photoPath': null,
          'role': 'admin',
          'updatedAt': DateTime.utc(2026, 1, 1).toIso8601String(),
        },
      },
    });
    final restored = ProfileRepository(session: otherSession, store: store);
    otherSession.signIn('alex@ecoquest.com', 'Ecoquest123');
    await restored.restoreCurrent();
    expect(otherSession.isAdmin, isFalse);
    expect(otherSession.user!.name, 'Ciudadano');
    restored.dispose();
  });
  test('Contraseña verifica clave actual, validación y cuenta; alcance solo de ejecución', () async {
    expect(
      () => session.changePassword(
        expectedUserId: 'demo-alex',
        currentPassword: 'Incorrecta123',
        newPassword: 'NuevaClave456!',
      ),
      throwsStateError,
    );
    expect(
      () => session.changePassword(
        expectedUserId: 'demo-admin',
        currentPassword: 'Ecoquest123',
        newPassword: 'NuevaClave456!',
      ),
      throwsStateError,
    );
    expect(
      () => session.changePassword(
        expectedUserId: 'demo-alex',
        currentPassword: 'Ecoquest123',
        newPassword: 'corta',
      ),
      throwsStateError,
    );
    session.changePassword(
      expectedUserId: 'demo-alex',
      currentPassword: 'Ecoquest123',
      newPassword: 'NuevaClave456!',
    );
    await profiles.save(
      expectedUserId: 'demo-alex',
      name: 'Nombre actualizado',
      photoPath: null,
    );
    session.signOut();
    expect(session.startedAt, isNull);
    expect(session.signIn('alex@ecoquest.com', 'Ecoquest123'), isFalse);
    expect(session.signIn('alex@ecoquest.com', 'NuevaClave456!'), isTrue);
    expect(session.user!.name, 'Nombre actualizado');
    expect(store.values.values.join(), isNot(contains('NuevaClave456!')));
    expect(
      PrototypeSession().signIn('alex@ecoquest.com', 'Ecoquest123'),
      isTrue,
    );
  });
}
