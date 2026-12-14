import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import 'local_store.dart';
import 'prototype_session.dart';

class ProfileRepository extends ChangeNotifier {
  ProfileRepository({required this.session, required this.store}) {
    session.addListener(_sessionChanged);
    _sessionChanged();
  }
  final PrototypeSession session;
  final LocalStore store;
  static const storageKey = 'ecoquest_profiles_v1';
  Map<String, UserProfile> _profiles = {};
  bool _loaded = false;
  Future<void>? _loading;
  Future<void> _pending = Future.value();
  String? _restoreError;
  String? get restoreError => _restoreError;
  bool _disposed = false;
  UserProfile? get current => _profiles[session.user?.id];

  void _sessionChanged() {
    if (_disposed) return;
    notifyListeners();
    unawaited(
      restoreCurrent().catchError((Object _) {
        if (_disposed) return;
        _restoreError = 'No se pudo recuperar el perfil guardado. Los datos locales se conservan.';
        notifyListeners();
      }),
    );
  }

  Future<void> load() {
    if (_loaded) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    final raw = await store.read(storageKey);
    final profiles = <String, UserProfile>{};
    if (raw != null) {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['version'] != 1) {
        throw const FormatException('Versión del perfil no compatible.');
      }
      for (final entry in (json['profiles'] as Map<String, dynamic>).entries) {
        final profile = UserProfile.fromJson(
          entry.value as Map<String, dynamic>,
        );
        if (profile.userId != entry.key) {
          throw const FormatException('Identidad de perfil no válida.');
        }
        _validate(profile);
        profiles[entry.key] = profile;
      }
    }
    _profiles = Map.unmodifiable(profiles);
    _loaded = true;
    _restoreError = null;
  }

  Future<void> restoreCurrent() async {
    final userId = session.user?.id;
    if (userId == null) return;
    await load();
    if (_disposed || session.user?.id != userId) return;
    _restoreError = null;
    final profile = _profiles[userId];
    if (profile != null) {
      session.applyProfile(
        expectedUserId: userId,
        name: profile.name,
        photoPath: profile.photoPath,
      );
    }
  }

  Future<void> save({
    required String expectedUserId,
    required String name,
    required String? photoPath,
  }) {
    final operation = _pending.then((_) async {
      void authorize() {
        if (_disposed || session.user?.id != expectedUserId) {
          throw StateError(
            'La sesión cambió. Vuelve a abrir la edición de tu perfil.',
          );
        }
      }

      authorize();
      await load();
      authorize();
      final profile = UserProfile(
        userId: expectedUserId,
        name: name.trim().replaceAll(RegExp(r'\s+'), ' '),
        photoPath: photoPath,
        updatedAt: DateTime.now().toUtc(),
      );
      _validate(profile);
      final next = {..._profiles, expectedUserId: profile};
      await store.write(
        storageKey,
        jsonEncode({
          'version': 1,
          'profiles': {
            for (final entry in next.entries) entry.key: entry.value.toJson(),
          },
        }),
      );
      _profiles = Map.unmodifiable(next);
      _restoreError = null;
      if (_disposed) return;
      session.applyProfile(
        expectedUserId: expectedUserId,
        name: profile.name,
        photoPath: profile.photoPath,
      );
      notifyListeners();
    });
    _pending = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  static void _validate(UserProfile profile) {
    if (profile.userId.isEmpty ||
        profile.name.trim().isEmpty ||
        profile.name.length > 100 ||
        (profile.photoPath != null && profile.photoPath!.trim().isEmpty)) {
      throw const FormatException(
        'Completa un nombre de hasta 100 caracteres y una fotografía válida.',
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    session.removeListener(_sessionChanged);
    super.dispose();
  }
}
