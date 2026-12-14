import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/ecopoint.dart';
import 'ecopoint_demo_data.dart';
import 'local_store.dart';
import 'prototype_session.dart';

class EcopointRepository extends ChangeNotifier {
  EcopointRepository({required this.session, required this.store});
  final PrototypeSession session;
  final LocalStore store;
  static const storageKey = 'ecoquest_ecopoints_v1';
  List<Ecopoint> _points = [];
  Future<void>? _loading;
  Future<void> _pending = Future.value();
  Future<void> _favoritePending = Future.value();
  bool _loaded = false;
  List<Ecopoint> get points => List.unmodifiable(_points);
  Ecopoint? findById(String id) =>
      _points.where((point) => point.id == id).firstOrNull;

  Future<void> load() {
    if (_loaded) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    final raw = await store.read(storageKey);
    final loaded = raw == null
        ? List<Ecopoint>.of(EcopointDemoData.points)
        : (jsonDecode(raw) as List)
              .map((json) => Ecopoint.fromJson(json as Map<String, dynamic>))
              .toList();
    for (final point in loaded) {
      _validate(point);
    }
    if (loaded.map((p) => p.id).toSet().length != loaded.length) {
      throw const FormatException('Identificadores de ecopuntos duplicados.');
    }
    _points = loaded;
    _loaded = true;
    notifyListeners();
  }

  static String _normalize(String value) {
    var text = value.trim().toLowerCase();
    const accents = 'áéíóúüñ';
    const replacements = 'aeiouun';
    for (var i = 0; i < accents.length; i++) {
      text = text.replaceAll(accents[i], replacements[i]);
    }
    return text;
  }

  List<Ecopoint> search({
    String query = '',
    Set<RecyclingMaterial> materials = const {},
    bool onlyActive = false,
  }) {
    final term = _normalize(query);
    return List.unmodifiable(
      _points.where(
        (point) =>
            (!onlyActive || point.isActive) &&
            (term.isEmpty ||
                _normalize('${point.name} ${point.address}').contains(term)) &&
            (materials.isEmpty ||
                materials.any(point.acceptedMaterials.contains)),
      ),
    );
  }

  void _requireAdmin() {
    if (!session.isAdmin) {
      throw StateError('Solo el administrador puede gestionar ecopuntos.');
    }
  }

  void _validate(Ecopoint point) {
    if (point.name.trim().isEmpty ||
        point.address.trim().isEmpty ||
        point.openingHours.trim().isEmpty ||
        point.description.trim().isEmpty ||
        point.dailyOpeningHours.keys.any((day) => day < 1 || day > 7) ||
        point.ecoPointsPerKg.entries.any(
          (entry) =>
              !point.acceptedMaterials.contains(entry.key) ||
              !entry.value.isFinite ||
              entry.value < 0,
        ) ||
        point.acceptedMaterials.isEmpty ||
        !point.latitude.isFinite ||
        point.latitude < -90 ||
        point.latitude > 90 ||
        !point.longitude.isFinite ||
        point.longitude < -180 ||
        point.longitude > 180) {
      throw ArgumentError('Completa los campos y utiliza coordenadas válidas.');
    }
  }

  Future<void> _mutate(List<Ecopoint> Function() update) {
    _requireAdmin();
    final operation = _pending.then((_) async {
      _requireAdmin();
      await load();
      _requireAdmin();
      final next = update();
      await store.write(
        storageKey,
        jsonEncode(next.map((p) => p.toJson()).toList()),
      );
      _points = next;
      notifyListeners();
    });
    _pending = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> create(Ecopoint point) => _mutate(() {
    _validate(point);
    if (point.id.isEmpty || _points.any((p) => p.id == point.id)) {
      throw ArgumentError('Identificador de ecopunto inválido.');
    }
    return [..._points, point];
  });

  Future<void> update(Ecopoint point) => updateSection(point.id, (_) => point);

  /// Aplica cambios sobre la versión más reciente dentro de la cola de escritura.
  /// Conserva los campos de otras secciones y valida el rol también al guardar.
  Future<void> updateSection(String id, Ecopoint Function(Ecopoint) edit) =>
      _mutate(() {
        final existing = findById(id);
        if (existing == null) throw StateError('El ecopunto ya no existe.');
        final point = edit(existing);
        if (point.id != id) {
          throw ArgumentError('No se puede cambiar el identificador.');
        }
        _validate(point);
        final updated = existing.copyWith(
          name: point.name,
          address: point.address,
          latitude: point.latitude,
          longitude: point.longitude,
          acceptedMaterials: point.acceptedMaterials,
          openingHours: point.openingHours,
          description: point.description,
          isActive: point.isActive,
          photoPath: point.photoPath,
          clearPhoto: point.photoPath == null,
          dailyOpeningHours: point.dailyOpeningHours,
          ecoPointsPerKg: point.ecoPointsPerKg,
          recommendations: point.recommendations,
        );
        return _points.map((p) => p.id == point.id ? updated : p).toList();
      });

  Future<void> delete(String id) => _mutate(() {
    if (!_points.any((p) => p.id == id)) {
      throw StateError('El ecopunto ya no existe.');
    }
    return _points.where((p) => p.id != id).toList();
  });

  Future<Set<String>> favorites() async {
    final user = session.user;
    if (user == null) return {};
    final raw = await store.read('ecoquest_favorites_${user.id}');
    return raw == null ? {} : (jsonDecode(raw) as List).cast<String>().toSet();
  }

  Future<Set<String>> toggleFavorite(String id) {
    final user = session.user;
    if (user == null) {
      return Future.error(StateError('Inicia sesión para guardar favoritos.'));
    }
    final operation = _favoritePending.then((_) async {
      void authorize() {
        if (session.user?.id != user.id) {
          throw StateError(
            'La sesión cambió. Vuelve a intentar guardar el favorito.',
          );
        }
      }

      authorize();
      final saved = await favorites();
      authorize();
      if (!saved.remove(id)) saved.add(id);
      await store.write(
        'ecoquest_favorites_${user.id}',
        jsonEncode(saved.toList()),
      );
      return saved;
    });
    _favoritePending = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }
}
