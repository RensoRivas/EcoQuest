import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';

/// Contrato compartido: producción usa SupabaseSession, sin cuentas simuladas.
abstract class PrototypeSession extends ChangeNotifier {
  AppUser? get user;
  bool get isAdmin => user?.isAdmin ?? false;
  DateTime? get startedAt;
  DateTime? get passwordChangedAt;
  bool get loading => false;
  bool get requiresPasswordSetup => false;
  String? get error => null;
  FutureOr<bool> signIn(String email, String password);
  FutureOr<AppUser?> register({
    required String name,
    required String email,
    required String password,
  });
  FutureOr<void> signOut();
  FutureOr<void> changePassword({
    required String expectedUserId,
    required String currentPassword,
    required String newPassword,
    String? nonce,
  });
  void applyProfile({
    required String expectedUserId,
    required String name,
    required String? photoPath,
  });
  Future<void> restore() async {}
  Future<void> requestRecovery(String email) async =>
      throw StateError('Recuperación no disponible.');
  Future<void> requestReauthentication() async =>
      throw StateError('Reautenticación no disponible.');
  Future<void> setInitialPassword(String password, {String? nonce}) async =>
      throw StateError('Enlace de autenticación requerido.');
}
