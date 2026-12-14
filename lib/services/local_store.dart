import 'package:shared_preferences/shared_preferences.dart';

abstract interface class LocalStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

/// Persistencia local del prototipo sin cifrado propio. Incluye perfiles,
/// direcciones y coordenadas de solicitudes; nunca guarda contraseñas.
class PreferencesStore implements LocalStore {
  @override
  Future<String?> read(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String key, String value) async {
    final saved = await (await SharedPreferences.getInstance()).setString(
      key,
      value,
    );
    if (!saved) {
      throw StateError('No se pudieron guardar los datos en el dispositivo.');
    }
  }
}
