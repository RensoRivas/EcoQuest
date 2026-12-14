import 'package:ecoquest/services/prototype_session.dart' as contract;

import 'package:ecoquest/models/app_user.dart';
import 'package:ecoquest/core/validators.dart';

/// AUTENTICACIÓN EXCLUSIVA DEL PROTOTIPO. No apta para producción.
/// Las credenciales de prueba son públicas; la sesión y los registros nuevos
/// existen solo en memoria. Nunca se escriben contraseñas en preferencias.
class PrototypeSession extends contract.PrototypeSession {
  final Map<String, (AppUser, String)> _accounts = {
    'admin@ecoquest.com': (
      const AppUser(
        id: 'demo-admin',
        name: 'Administrador',
        email: 'admin@ecoquest.com',
        role: UserRole.admin,
      ),
      'Admin123',
    ),
    'alex@ecoquest.com': (
      const AppUser(id: 'demo-alex', name: 'Alex', email: 'alex@ecoquest.com'),
      'Ecoquest123',
    ),
  };
  AppUser? _user;
  DateTime? _startedAt;
  final Map<String, DateTime> _passwordChanges = {};
  @override
  AppUser? get user => _user;
  @override
  bool get isAdmin => _user?.isAdmin ?? false;
  @override
  DateTime? get startedAt => _startedAt;
  @override
  DateTime? get passwordChangedAt => _passwordChanges[_user?.id];

  @override
  bool signIn(String email, String password) {
    final account = _accounts[email.trim().toLowerCase()];
    if (account == null || account.$2 != password) return false;
    _user = account.$1;
    _startedAt = DateTime.now().toUtc();
    notifyListeners();
    return true;
  }

  @override
  AppUser register({
    required String name,
    required String email,
    required String password,
  }) {
    final validationError =
        Validators.fullName(name) ??
        Validators.email(email) ??
        Validators.registerPassword(password);
    if (validationError != null) throw StateError(validationError);
    final normalized = email.trim().toLowerCase();
    if (_accounts.containsKey(normalized)) {
      throw StateError('Este correo ya está registrado en el prototipo.');
    }
    final user = AppUser(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      email: normalized,
    );
    _accounts[normalized] = (user, password);
    return user;
  }

  @override
  void signOut() {
    _user = null;
    _startedAt = null;
    notifyListeners();
  }

  /// Aplica únicamente el perfil de la cuenta autenticada, sin aceptar un rol.
  @override
  void applyProfile({
    required String expectedUserId,
    required String name,
    required String? photoPath,
  }) {
    final current = _user;
    if (current == null || current.id != expectedUserId) return;
    final account = _accounts[current.email];
    if (account == null || account.$1.id != current.id) return;
    if (current.name == name && current.photoPath == photoPath) return;
    final updated = current.withProfile(name: name, photoPath: photoPath);
    _accounts[current.email] = (updated, account.$2);
    _user = updated;
    notifyListeners();
  }

  /// Mantiene el alcance de autenticación en memoria del prototipo existente.
  /// No escribe contraseñas ni verificadores en preferencias.
  @override
  void changePassword({
    required String expectedUserId,
    required String currentPassword,
    required String newPassword,
    String? nonce,
  }) {
    final current = _user;
    if (current == null || current.id != expectedUserId) {
      throw StateError('Inicia sesión con la cuenta que deseas actualizar.');
    }
    final account = _accounts[current.email];
    if (account == null ||
        account.$1.id != current.id ||
        account.$2 != currentPassword) {
      throw StateError('La contraseña actual no es correcta.');
    }
    final error = Validators.registerPassword(newPassword);
    if (error != null) throw StateError(error);
    if (newPassword == currentPassword) {
      throw StateError('La nueva contraseña debe ser diferente de la actual.');
    }
    _accounts[current.email] = (current, newPassword);
    _passwordChanges[current.id] = DateTime.now().toUtc();
    notifyListeners();
  }
}
