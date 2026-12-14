import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/validators.dart';
import '../models/app_user.dart';
import 'auth_backend.dart';
import 'auth_callback.dart';
import 'auth_errors.dart';
import 'prototype_session.dart';
import 'secure_auth_storage.dart';

class SupabaseSession extends PrototypeSession {
  SupabaseSession({
    required this.backend,
    required this.callback,
    required this.setupStore,
  }) {
    callback.addListener(_linkReceived);
    _subscription = backend.changes.listen(_authChanged, onError: _streamError);
  }
  final AuthBackend backend;
  final AuthCallback callback;
  final PasswordSetupStore setupStore;
  late final StreamSubscription<AuthState> _subscription;
  AppUser? _user;
  bool _loading = false, _setup = false, _disposed = false;
  String? _error;
  DateTime? _startedAt, _changedAt;
  int _generation = 0;
  Timer? _callbackTimeout;
  bool _deferredSetup = false;
  bool _passwordUpdating = false;
  @override
  AppUser? get user => _user;
  @override
  bool get loading => _loading || callback.awaitingExchange;
  @override
  bool get requiresPasswordSetup => _setup;
  @override
  String? get error => _error;
  @override
  DateTime? get startedAt => _startedAt;
  @override
  DateTime? get passwordChangedAt => _changedAt;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _linkReceived() {
    _callbackTimeout?.cancel();
    _callbackTimeout = Timer(const Duration(seconds: 30), () {
      if (callback.awaitingExchange) {
        _streamError(TimeoutException('auth callback'));
      }
    });
    _generation++;
    _user = null;
    _error = null;
    _setup = false;
    _notify();
  }

  void _streamError(Object error, [StackTrace? stack]) {
    _callbackTimeout?.cancel();
    _deferredSetup = callback.passwordSetup;
    _generation++;
    callback.consumed();
    _user = null;
    _loading = false;
    _setup = false;
    _error = authErrorMessage(error);
    _notify();
  }

  void _authChanged(AuthState state) {
    if (_passwordUpdating && state.event == AuthChangeEvent.userUpdated) {
      return;
    }
    if (state.event == AuthChangeEvent.signedOut) {
      _callbackTimeout?.cancel();
      _deferredSetup = false;
      _generation++;
      _user = null;
      _setup = false;
      _startedAt = null;
      _changedAt = null;
      callback.consumed();
      _loading = false;
      _notify();
      return;
    }
    if (state.session == null) return;
    if (callback.awaitingExchange &&
        state.event != AuthChangeEvent.signedIn &&
        state.event != AuthChangeEvent.passwordRecovery) {
      return;
    }
    _callbackTimeout?.cancel();
    if (state.event == AuthChangeEvent.passwordRecovery ||
        callback.passwordSetup ||
        _deferredSetup) {
      _setup = true;
    }
    // A callback can arrive while the app holds another account. No screen may
    // reuse that account while the SDK validates the incoming session.
    callback.consumed();
    _deferredSetup = false;
    unawaited(
      restore().catchError((Object e) {
        _streamError(e);
      }),
    );
  }

  @override
  Future<void> restore() {
    if (callback.awaitingExchange) return Future.value();
    return _restore();
  }

  Future<void> _restore() async {
    final generation = ++_generation;
    final authUser = backend.currentUser;
    if (authUser == null) {
      _user = null;
      _loading = false;
      _notify();
      return;
    }
    _loading = true;
    _error = null;
    _notify();
    try {
      final profile = await backend
          .profile(authUser.id)
          .timeout(const Duration(seconds: 20));
      final role = await backend
          .role(authUser.id)
          .timeout(const Duration(seconds: 20));
      final pending = await setupStore.setupUser();
      if (_disposed ||
          generation != _generation ||
          backend.currentUser?.id != authUser.id) {
        return;
      }
      if (profile['id'] != authUser.id ||
          profile['status'] != 'active' ||
          !['admin', 'citizen'].contains(role)) {
        throw StateError(
          'Tu cuenta no está habilitada. Contacta al administrador.',
        );
      }
      if (authUser.emailConfirmedAt == null) {
        throw StateError(
          'Confirma tu correo electrónico antes de iniciar sesión.',
        );
      }
      _setup = _setup || pending == authUser.id;
      if (_setup) await setupStore.saveSetupUser(authUser.id);
      if (_disposed ||
          generation != _generation ||
          backend.currentUser?.id != authUser.id) {
        return;
      }
      _user = AppUser(
        id: authUser.id,
        name: profile['display_name'] as String,
        email: authUser.email ?? '',
        role: role == 'admin' ? UserRole.admin : UserRole.citizen,
      );
      _startedAt ??= DateTime.now().toUtc();
    } catch (e) {
      if (generation == _generation) {
        _user = null;
        _error = authErrorMessage(e);
        rethrow;
      }
    } finally {
      if (generation == _generation) {
        _loading = false;
        _notify();
      }
    }
  }

  @override
  Future<bool> signIn(String email, String password) async {
    _deferredSetup = false;
    _setup = false;
    callback.consumed();
    _callbackTimeout?.cancel();
    _error = null;
    await backend
        .signIn(email.trim().toLowerCase(), password)
        .timeout(const Duration(seconds: 25));
    await restore();
    return _user != null;
  }

  @override
  Future<AppUser?> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final error =
        Validators.fullName(name) ??
        Validators.email(email) ??
        Validators.registerPassword(password);
    if (error != null) throw StateError(error);
    await backend
        .register(name.trim(), email.trim().toLowerCase(), password)
        .timeout(const Duration(seconds: 25));
    // Signup with confirmations enabled does not grant an authenticated app session.
    return null;
  }

  @override
  Future<void> requestRecovery(String email) async {
    final error = Validators.email(email);
    if (error != null) throw StateError(error);
    await backend
        .recover(email.trim().toLowerCase())
        .timeout(const Duration(seconds: 25));
  }

  @override
  Future<void> requestReauthentication() =>
      backend.reauthenticate().timeout(const Duration(seconds: 25));
  Future<void> _updatePassword(
    String password, {
    String? currentPassword,
    String? nonce,
  }) async {
    _passwordUpdating = true;
    try {
      await backend
          .updatePassword(
            password,
            currentPassword: currentPassword,
            nonce: nonce,
          )
          .timeout(const Duration(seconds: 25));
    } on AuthException catch (e) {
      if ([
        'reauthentication_needed',
        'reauth_nonce_missing',
      ].contains(e.code)) {
        throw const ReauthenticationRequired();
      }
      rethrow;
    } finally {
      _passwordUpdating = false;
    }
  }

  @override
  Future<void> changePassword({
    required String expectedUserId,
    required String currentPassword,
    required String newPassword,
    String? nonce,
  }) async {
    final current = _user;
    if (current == null || current.id != expectedUserId || _setup) {
      throw StateError('La sesión cambió. Vuelve a iniciar sesión.');
    }
    final error = Validators.registerPassword(newPassword);
    if (error != null) throw StateError(error);
    if (currentPassword.isEmpty) {
      throw StateError('Ingresa tu contraseña actual.');
    }
    if (currentPassword == newPassword) {
      throw StateError('La nueva contraseña debe ser diferente de la actual.');
    }
    await backend
        .verifyPassword(current.email, currentPassword, expectedUserId)
        .timeout(const Duration(seconds: 25));
    if (_user?.id != expectedUserId ||
        backend.currentUser?.id != expectedUserId) {
      throw StateError('La sesión cambió. Vuelve a iniciar sesión.');
    }
    await _updatePassword(
      newPassword,
      currentPassword: currentPassword,
      nonce: nonce,
    );
    if (_user?.id == expectedUserId) {
      _changedAt = DateTime.now().toUtc();
      _notify();
    }
  }

  @override
  Future<void> setInitialPassword(String password, {String? nonce}) async {
    final id = _user?.id;
    if (!_setup || id == null || backend.currentUser?.id != id) {
      throw StateError('Abre un enlace válido de invitación o recuperación.');
    }
    final error = Validators.registerPassword(password);
    if (error != null) throw StateError(error);
    await _updatePassword(password, nonce: nonce);
    if (_user?.id != id || backend.currentUser?.id != id) {
      throw StateError('La sesión cambió.');
    }
    await setupStore.saveSetupUser(null);
    _setup = false;
    _changedAt = DateTime.now().toUtc();
    _notify();
  }

  @override
  Future<void> signOut() async {
    _callbackTimeout?.cancel();
    _deferredSetup = false;
    // Always clear the app identity immediately. SDK local signout clears the
    // persisted session; failures are surfaced and never restore an old role.
    _generation++;
    _user = null;
    _setup = false;
    _startedAt = null;
    _changedAt = null;
    _loading = false;
    _error = null;
    callback.consumed();
    _notify();
    try {
      await backend.signOut().timeout(const Duration(seconds: 25));
    } finally {
      await setupStore.clearSession();
    }
  }

  @override
  void applyProfile({
    required String expectedUserId,
    required String name,
    required String? photoPath,
  }) {
    if (_user?.id != expectedUserId) return;
    if (_user!.name == name && _user!.photoPath == photoPath) return;
    _user = _user!.withProfile(name: name, photoPath: photoPath);
    _notify();
  }

  @override
  void dispose() {
    _callbackTimeout?.cancel();
    _disposed = true;
    _generation++;
    callback.removeListener(_linkReceived);
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
