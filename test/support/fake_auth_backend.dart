import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ecoquest/services/auth_backend.dart';
import 'package:ecoquest/services/secure_auth_storage.dart';

User identity({String id = 'user-a', bool confirmed = true}) => User.fromJson({
  'id': id,
  'aud': 'authenticated',
  'email': 'citizen@example.test',
  'app_metadata': <String, dynamic>{},
  'user_metadata': {'role': 'admin'},
  'created_at': '2026-01-01T00:00:00Z',
  if (confirmed) 'email_confirmed_at': '2026-01-01T00:00:00Z',
})!;
Session sdkSession(User u) => Session(
  accessToken: 'test-only-token',
  refreshToken: 'test-only-refresh',
  tokenType: 'bearer',
  expiresIn: 3600,
  user: u,
);

class SetupMemory implements PasswordSetupStore {
  String? id;
  @override
  Future<void> clearSession() async {
    id = null;
  }

  @override
  Future<String?> setupUser() async => id;
  @override
  Future<void> saveSetupUser(String? value) async {
    id = value;
  }
}

class FakeAuthBackend implements AuthBackend {
  final events = StreamController<AuthState>.broadcast(sync: true);
  User? account;
  String serverRole = 'citizen', status = 'active';
  String? recovered, registeredEmail, registeredName, lastNonce, lastCurrent;
  int updates = 0, verifications = 0, reauths = 0;
  bool emitUserUpdated = false;
  Object? profileFailure, verifyFailure, updateFailure, logoutFailure;
  Completer<Map<String, dynamic>>? delayedProfile;
  @override
  Stream<AuthState> get changes => events.stream;
  @override
  User? get currentUser => account;
  @override
  Future<AuthResponse> signIn(String email, String password) async {
    account ??= identity();
    return AuthResponse(user: account, session: sdkSession(account!));
  }

  void emit(AuthChangeEvent type) {
    events.add(AuthState(type, account == null ? null : sdkSession(account!)));
  }

  @override
  Future<AuthResponse> register(
    String name,
    String email,
    String password,
  ) async {
    registeredName = name;
    registeredEmail = email;
    return AuthResponse(user: identity(), session: null);
  }

  @override
  Future<Map<String, dynamic>> profile(String id) async {
    if (profileFailure != null) throw profileFailure!;
    if (delayedProfile != null) return delayedProfile!.future;
    return {'id': id, 'display_name': 'Nombre verificado', 'status': status};
  }

  @override
  Future<String> role(String id) async => serverRole;
  @override
  Future<void> signOut() async {
    account = null;
    emit(AuthChangeEvent.signedOut);
    if (logoutFailure != null) throw logoutFailure!;
  }

  @override
  Future<void> recover(String email) async {
    recovered = email;
  }

  @override
  Future<void> reauthenticate() async {
    reauths++;
  }

  @override
  Future<void> verifyPassword(
    String email,
    String password,
    String expectedId,
  ) async {
    verifications++;
    if (verifyFailure != null) throw verifyFailure!;
  }

  @override
  Future<void> updatePassword(
    String password, {
    String? currentPassword,
    String? nonce,
  }) async {
    if (updateFailure != null) throw updateFailure!;
    updates++;
    lastCurrent = currentPassword;
    lastNonce = nonce;
    if (emitUserUpdated) emit(AuthChangeEvent.userUpdated);
  }
}
