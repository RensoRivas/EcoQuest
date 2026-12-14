import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

class ReauthenticationRequired implements Exception {
  const ReauthenticationRequired();
}

String authErrorMessage(Object error) {
  if (error is StateError) return error.message.toString();
  if (error is TimeoutException) {
    return 'La conexión tardó demasiado. Revisa Internet e inténtalo de nuevo.';
  }
  if (error is AuthException) {
    final code =
        error.code == 'access_denied' && error.statusCode == 'otp_expired'
        ? 'otp_expired'
        : error.code;
    return switch (code) {
      'invalid_credentials' => 'Correo o contraseña incorrectos.',
      'email_not_confirmed' =>
        'Confirma tu correo electrónico antes de iniciar sesión.',
      'user_already_exists' || 'email_exists' => 'No se pudo registrar el correo. Intenta iniciar sesión o recuperar tu contraseña.',
      'weak_password' =>
        'Usa al menos 8 caracteres, mayúscula, minúscula, número y símbolo.',
      'same_password' => 'La nueva contraseña debe ser diferente de la actual.',
      'reauthentication_needed' || 'reauth_nonce_missing' =>
        'Confirma el código de reautenticación enviado a tu correo.',
      'reauthentication_not_valid' =>
        'El código de reautenticación no es válido o ha caducado.',
      'otp_expired' ||
      'invite_not_found' ||
      'flow_state_expired' ||
      'flow_state_not_found' => 'El enlace no es válido o ha caducado. Solicita uno nuevo y ábrelo en el dispositivo correspondiente.',
      'over_request_rate_limit' || 'over_email_send_rate_limit' =>
        'Demasiados intentos. Espera unos minutos y vuelve a intentarlo.',
      'user_banned' =>
        'Tu cuenta no está habilitada. Contacta al administrador.',
      'current_password_invalid' => 'La contraseña actual no es correcta.',
      _ =>
        error.statusCode == '429'
            ? 'Demasiados intentos. Inténtalo más tarde.'
            : 'No se pudo completar la autenticación. Verifica tu conexión y vuelve a intentarlo.',
    };
  }
  if (error is PostgrestException) {
    return 'No se pudo verificar tu perfil y permisos. Revisa tu conexión e inténtalo de nuevo.';
  }
  return 'No se pudo conectar con EcoQuest. Revisa tu conexión a Internet e inténtalo de nuevo.';
}
