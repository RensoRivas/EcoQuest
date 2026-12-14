import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class PasswordSetupStore {
  Future<String?> setupUser();
  Future<void> saveSetupUser(String? id);
  Future<void> clearSession();
}

class SecureAuthStorage extends LocalStorage implements PasswordSetupStore {
  const SecureAuthStorage({this.storage = const FlutterSecureStorage()});
  final FlutterSecureStorage storage;
  static const sessionKey = 'ecoquest_cloud_auth_v1';
  static const setupKey = 'ecoquest_cloud_password_setup_v1';
  @override
  Future<void> clearSession() async {
    await removePersistedSession();
    await saveSetupUser(null);
  }

  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;
  @override
  Future<String?> accessToken() => storage.read(key: sessionKey);
  @override
  Future<void> persistSession(String persistSessionString) =>
      storage.write(key: sessionKey, value: persistSessionString);
  @override
  Future<void> removePersistedSession() => storage.delete(key: sessionKey);
  @override
  Future<String?> setupUser() => storage.read(key: setupKey);
  @override
  Future<void> saveSetupUser(String? id) => id == null
      ? storage.delete(key: setupKey)
      : storage.write(key: setupKey, value: id);
}

class SecurePkceStorage extends GotrueAsyncStorage {
  const SecurePkceStorage({this.storage = const FlutterSecureStorage()});
  final FlutterSecureStorage storage;
  String _key(String key) => 'ecoquest_pkce_$key';
  @override
  Future<String?> getItem({required String key}) =>
      storage.read(key: _key(key));
  @override
  Future<void> setItem({required String key, required String value}) =>
      storage.write(key: _key(key), value: value);
  @override
  Future<void> removeItem({required String key}) =>
      storage.delete(key: _key(key));
}
