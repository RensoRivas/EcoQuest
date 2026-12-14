abstract final class AuthConfig {
  static const url = 'https://stbdmqbhjwwzixivehdn.supabase.co';
  // Clave publicable; la autorización pertenece a RLS y las RPC del servidor.
  static const publicKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_gepCO3wLmPwfA6peNXxiew_31VAPMNF',
  );
  static const callback = 'ecoquest://auth-callback';
}
