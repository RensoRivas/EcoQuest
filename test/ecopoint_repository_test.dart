import 'package:ecoquest/models/app_user.dart';
import 'package:ecoquest/models/ecopoint.dart';
import 'package:ecoquest/services/ecopoint_repository.dart';
import 'package:ecoquest/services/local_store.dart';

import 'support/fake_session.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Ecopoint samplePoint() => Ecopoint(
  id: 'test-point',
  name: 'Centro de reciclaje',
  address: 'Av. Cusco 123',
  latitude: -13.52,
  longitude: -71.98,
  acceptedMaterials: {RecyclingMaterial.glass},
  openingHours: '8:00 a 17:00',
  description: 'Centro local de prueba',
  isActive: true,
  createdAt: DateTime.utc(2026, 12, 1),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrototypeSession session;
  late EcopointRepository repository;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    session = PrototypeSession();
    repository = EcopointRepository(
      session: session,
      store: PreferencesStore(),
    );
  });

  test(
    'Las cuentas simuladas tienen roles distintos y rechazan claves erróneas',
    () {
      expect(session.signIn('admin@ecoquest.com', 'incorrecta'), isFalse);
      expect(session.user, isNull);
      expect(session.signIn('admin@ecoquest.com', 'Admin123'), isTrue);
      expect(session.user!.role, UserRole.admin);
      session.signOut();
      expect(session.signIn(' ALEX@ECOQUEST.COM ', 'Ecoquest123'), isTrue);
      expect(session.user!.role, UserRole.citizen);
      expect(session.user!.name, 'Alex');
    },
  );

  test('Los nuevos registros son ciudadanos y solo existen en memoria', () {
    final user = session.register(
      name: 'Ana Quispe',
      email: 'ana@ejemplo.com',
      password: 'Clave123!',
    );
    expect(user.role, UserRole.citizen);
    expect(session.signIn(user.email, 'Clave123!'), isTrue);
    expect(PrototypeSession().signIn(user.email, 'Clave123!'), isFalse);
    expect(
      () => session.register(
        name: 'Otro',
        email: 'admin@ecoquest.com',
        password: 'Otra1234!',
      ),
      throwsStateError,
    );
  });

  test(
    'Registro, edición y eliminación persisten entre repositorios',
    () async {
      session.signIn('admin@ecoquest.com', 'Admin123');
      final point = samplePoint();
      await repository.create(point);
      final restored = EcopointRepository(
        session: session,
        store: PreferencesStore(),
      );
      await restored.load();
      expect(restored.points.last.name, point.name);
      expect(restored.points.last.createdAt, point.createdAt);
      await restored.update(
        point.copyWith(
          name: 'Centro actualizado',
          isActive: false,
          acceptedMaterials: {RecyclingMaterial.metal},
        ),
      );
      final afterEdit = EcopointRepository(
        session: session,
        store: PreferencesStore(),
      );
      await afterEdit.load();
      expect(afterEdit.points.last.name, 'Centro actualizado');
      expect(afterEdit.points.last.isActive, isFalse);
      expect(afterEdit.points.last.acceptedMaterials, {
        RecyclingMaterial.metal,
      });
      await afterEdit.delete(point.id);
      final afterDelete = EcopointRepository(
        session: session,
        store: PreferencesStore(),
      );
      await afterDelete.load();
      expect(afterDelete.points.any((p) => p.id == point.id), isFalse);
    },
  );

  test(
    'Ciudadano y sesión vacía no pueden escribir en el repositorio',
    () async {
      expect(() => repository.create(samplePoint()), throwsStateError);
      session.signIn('alex@ecoquest.com', 'Ecoquest123');
      expect(() => repository.create(samplePoint()), throwsStateError);
      expect(() => repository.update(samplePoint()), throwsStateError);
      expect(() => repository.delete('demo-san-pedro'), throwsStateError);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    },
  );

  test('Un ciudadano ve los puntos registrados por el administrador del dispositivo', () async {
    session.signIn('admin@ecoquest.com', 'Admin123');
    await repository.create(samplePoint());
    session.signOut();
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    final citizenRepository = EcopointRepository(
      session: session,
      store: PreferencesStore(),
    );
    await citizenRepository.load();
    expect(citizenRepository.points.last.id, 'test-point');
  });

  test(
    'Búsqueda por nombre o dirección, materiales combinados y estado',
    () async {
      await repository.load();
      expect(repository.search(query: 'san pedro').single.id, 'demo-san-pedro');
      expect(repository.search(query: 'WANCHAQ').single.id, 'demo-wanchaq');
      expect(
        repository.search(query: 'Zona de San Blas').single.id,
        'demo-san-blas',
      );
      expect(
        repository.search(materials: {RecyclingMaterial.glass}).single.id,
        'demo-san-pedro',
      );
      expect(
        repository
            .search(
              materials: {RecyclingMaterial.glass, RecyclingMaterial.metal},
            )
            .length,
        2,
      );
      expect(repository.search(query: 'san blas', onlyActive: true), isEmpty);
      expect(repository.search(query: 'inexistente'), isEmpty);
    },
  );

  test(
    'No reemplaza datos corruptos por ejemplos ni guarda contraseñas',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(EcopointRepository.storageKey, '{inválido');
      await expectLater(repository.load(), throwsFormatException);
      expect(prefs.getString(EcopointRepository.storageKey), '{inválido');
      session.signIn('admin@ecoquest.com', 'Admin123');
      await prefs.remove(EcopointRepository.storageKey);
      await repository.create(samplePoint());
      final raw = prefs.getString(EcopointRepository.storageKey)!;
      expect(raw.contains('Admin123'), isFalse);
      expect(raw.contains('password'), isFalse);
    },
  );

  test(
    'Valida coordenadas y materiales también fuera de la interfaz',
    () async {
      session.signIn('admin@ecoquest.com', 'Admin123');
      await expectLater(
        repository.create(samplePoint().copyWith(latitude: 91)),
        throwsArgumentError,
      );
      await expectLater(
        repository.create(samplePoint().copyWith(longitude: double.nan)),
        throwsArgumentError,
      );
      await expectLater(
        repository.create(samplePoint().copyWith(acceptedMaterials: {})),
        throwsArgumentError,
      );
      await repository.create(samplePoint());
      await expectLater(repository.create(samplePoint()), throwsArgumentError);
    },
  );

  test('Escrituras simultáneas conservan ambos cambios', () async {
    session.signIn('admin@ecoquest.com', 'Admin123');
    await Future.wait([
      repository.create(samplePoint()),
      repository.create(samplePoint().copyWith(id: 'second')),
    ]);
    expect(
      repository.points
          .where((p) => ['test-point', 'second'].contains(p.id))
          .length,
      2,
    );
  });

  test('Favoritos persistentes separados por usuario', () async {
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    await repository.toggleFavorite('demo-san-pedro');
    expect(await repository.favorites(), {'demo-san-pedro'});
    session.signIn('admin@ecoquest.com', 'Admin123');
    expect(await repository.favorites(), isEmpty);
    session.signIn('alex@ecoquest.com', 'Ecoquest123');
    expect(await repository.favorites(), {'demo-san-pedro'});
    await repository.toggleFavorite('demo-san-pedro');
    expect(await repository.favorites(), isEmpty);
  });
}
