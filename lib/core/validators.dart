abstract final class Validators {
  static bool hasMinimumLength(String value) => value.length >= 8;
  static bool hasUppercase(String value) => RegExp(r'[A-Z]').hasMatch(value);
  static bool hasLowercase(String value) => RegExp(r'[a-z]').hasMatch(value);
  static bool hasSymbol(String value) => value
      .split('')
      .any(
        (character) =>
            r'''!@#$%^&*()_+-=[]{};'\:"|<>?,./`~'''.contains(character),
      );
  static bool hasNumber(String value) => RegExp(r'[0-9]').hasMatch(value);

  static String? fullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Ingresa tus nombres y apellidos.';
    }
    return null;
  }

  static String? registerPassword(String? value) {
    final requiredError = password(value);
    if (requiredError != null) return requiredError;
    if (!hasUppercase(value!)) return 'Incluye al menos una mayúscula.';
    if (!hasNumber(value)) return 'Incluye al menos un número.';
    if (!hasLowercase(value)) return 'Incluye al menos una minúscula.';
    if (!hasSymbol(value)) return 'Incluye al menos un símbolo.';
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Confirma tu contraseña.';
    if (value != password) return 'Las contraseñas no coinciden.';
    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Ingresa tu correo electrónico.';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Ingresa un correo electrónico válido.';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Ingresa tu contraseña.';
    }
    if (value.length < 8) return 'Usa al menos 8 caracteres.';
    return null;
  }
}
