import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_config.dart';

abstract interface class AuthBackend {
  Stream<AuthState> get changes;
  User? get currentUser;
  Future<AuthResponse> signIn(String email, String password);
  Future<AuthResponse> register(String name, String email, String password);
  Future<Map<String, dynamic>> profile(String id);
  Future<String> role(String id);
  Future<void> signOut();
  Future<void> recover(String email);
  Future<void> reauthenticate();
  Future<void> verifyPassword(String email, String password, String expectedId);
  Future<void> updatePassword(
    String password, {
    String? currentPassword,
    String? nonce,
  });
}

class SupabaseAuthBackend implements AuthBackend {
  SupabaseAuthBackend(this.client, {this.verifierFactory});
  final SupabaseClient client;
  final SupabaseClient Function()? verifierFactory;
  @override
  Stream<AuthState> get changes => client.auth.onAuthStateChange;
  @override
  User? get currentUser => client.auth.currentUser;
  @override
  Future<AuthResponse> signIn(String email, String password) =>
      client.auth.signInWithPassword(email: email, password: password);
  @override
  Future<AuthResponse> register(String name, String email, String password) =>
      client.auth.signUp(
        email: email,
        password: password,
        data: {'full_name': name},
        emailRedirectTo: AuthConfig.callback,
      );
  @override
  Future<Map<String, dynamic>> profile(String id) => client
      .schema('ecoquest')
      .from('profiles')
      .select('id,display_name,status')
      .eq('id', id)
      .single();
  @override
  Future<String> role(String id) async =>
      (await client
              .schema('ecoquest')
              .from('user_roles')
              .select('role')
              .eq('user_id', id)
              .single())['role']
          as String;
  @override
  Future<void> signOut() => client.auth.signOut(scope: SignOutScope.local);
  @override
  Future<void> recover(String email) =>
      client.auth.resetPasswordForEmail(email, redirectTo: AuthConfig.callback);
  @override
  Future<void> reauthenticate() => client.auth.reauthenticate();
  @override
  Future<void> updatePassword(
    String password, {
    String? currentPassword,
    String? nonce,
  }) async {
    await client.auth.updateUser(
      UserAttributes(
        password: password,
        currentPassword: currentPassword,
        nonce: nonce,
      ),
    );
  }

  @override
  Future<void> verifyPassword(
    String email,
    String password,
    String expectedId,
  ) async {
    final verifier =
        verifierFactory?.call() ??
        SupabaseClient(
          AuthConfig.url,
          AuthConfig.publicKey,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        );
    try {
      final response = await verifier.auth.signInWithPassword(
        email: email,
        password: password,
      );
      if (response.user?.id != expectedId) {
        throw StateError('La sesión cambió. Vuelve a iniciar sesión.');
      }
    } finally {
      try {
        if (verifier.auth.currentSession != null) {
          await verifier.auth.signOut(scope: SignOutScope.local);
        }
      } finally {
        await verifier.dispose();
      }
    }
  }
}
