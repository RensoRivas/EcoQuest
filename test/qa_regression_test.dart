import 'dart:convert';

import 'package:ecoquest/services/ecopoint_repository.dart';

import 'package:ecoquest/models/eco_points.dart';
import 'package:ecoquest/services/collection_repository.dart';
import 'package:ecoquest/services/eco_points_repository.dart';

import 'support/fake_session.dart';

import 'package:flutter_test/flutter_test.dart';

import 'collection_repository_test.dart' show CollectionMemoryStore;

void main() {
  test(
    'QA: registro rechaza entradas inválidas también al invocar el servicio',
    () {
      for (final invalid in [
        ('', 'persona@qa.test', 'Valida123'),
        ('Persona', 'sin-correo', 'Valida123'),
        ('Persona', 'persona@qa.test', 'corta'),
      ]) {
        final session = PrototypeSession();
        expect(
          () => session.register(
            name: invalid.$1,
            email: invalid.$2,
            password: invalid.$3,
          ),
          throwsStateError,
        );
      }
    },
  );
  test(
    'QA: historial con débitos superiores a créditos se rechaza al cargar',
    () async {
      final store = CollectionMemoryStore();
      final session = PrototypeSession()
        ..signIn('alex@ecoquest.com', 'Ecoquest123');
      final raw = jsonEncode({
        'version': 1,
        'settings': EcoPointsSettings.defaults.toJson(),
        'redemptions': [
          PointsRedemption(
            id: 'legacy-invalido',
            ownerId: 'demo-alex',
            title: 'Canje inconsistente',
            points: 1,
            date: DateTime.utc(2026),
          ).toJson(),
        ],
      });
      store.values[EcoPointsRepository.storageKey] = raw;
      final collection = CollectionRepository(session: session, store: store);
      final points = EcoPointsRepository(
        session: session,
        store: store,
        collection: collection,
      );
      await expectLater(points.load(), throwsFormatException);
      expect(store.values[EcoPointsRepository.storageKey], raw);
      points.dispose();
    },
  );
  test('QA: favoritos concurrentes conservan ambas modificaciones', () async {
    final session = PrototypeSession()
      ..signIn('alex@ecoquest.com', 'Ecoquest123');
    final repository = EcopointRepository(
      session: session,
      store: CollectionMemoryStore(),
    );
    await repository.load();
    final ids = repository.points.take(2).map((p) => p.id).toList();
    await Future.wait([for (final id in ids) repository.toggleFavorite(id)]);
    expect(await repository.favorites(), containsAll(ids));
  });
}
