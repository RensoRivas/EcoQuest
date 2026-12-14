import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ecoquest/services/auth_callback.dart';
import 'package:ecoquest/services/auth_errors.dart';
import 'package:ecoquest/services/secure_auth_storage.dart';
import 'package:ecoquest/services/supabase_session.dart';

import 'support/fake_auth_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeAuthBackend backend;
  late SetupMemory store;
  late AuthCallback link;
  late SupabaseSession session;
  setUp(() {
    backend = FakeAuthBackend();
    store = SetupMemory();
    link = AuthCallback();
    session = SupabaseSession(
      backend: backend,
      callback: link,
      setupStore: store,
    );
  });
  tearDown(() async {
    session.dispose();
    link.dispose();
    await backend.events.close();
  });
  Future<void> signedIn() async {
    await session.signIn(' CITIZEN@example.test ', 'ignored');
  }

  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test(
    'Uses verified database identity; ignores forged admin metadata',
    () async {
      await signedIn();
      expect(session.user!.name, 'Nombre verificado');
      expect(session.isAdmin, isFalse);
    },
  );
  test('Admin is granted only from the server role', () async {
    backend.serverRole = 'admin';
    await signedIn();
    expect(session.isAdmin, isTrue);
  });
  test('Profile network failure fails closed', () async {
    backend.profileFailure = const PostgrestException(message: 'offline');
    await expectLater(signedIn(), throwsA(isA<PostgrestException>()));
    expect(session.user, isNull);
    expect(session.error, isNotNull);
  });
  test('Inactive account is rejected', () async {
    backend.status = 'disabled';
    await expectLater(signedIn(), throwsStateError);
    expect(session.user, isNull);
  });
  test('Unknown server role is rejected', () async {
    backend.serverRole = 'owner';
    await expectLater(signedIn(), throwsStateError);
    expect(session.isAdmin, isFalse);
  });
  test('Unconfirmed email cannot enter the app', () async {
    backend.account = identity(confirmed: false);
    await expectLater(signedIn(), throwsStateError);
    expect(session.user, isNull);
  });
  test('Signup sends normalized identity and waits for confirmation', () async {
    await session.register(
      name: ' Ana ',
      email: ' ANA@example.test ',
      password: 'NuevaClave1!',
    );
    expect(backend.registeredEmail, 'ana@example.test');
    expect(backend.registeredName, 'Ana');
    expect(session.user, isNull);
  });
  test(
    'Signup rejects a password missing a symbol before any request',
    () async {
      await expectLater(
        session.register(
          name: 'Ana',
          email: 'a@example.test',
          password: 'NuevaClave1',
        ),
        throwsStateError,
      );
      expect(backend.registeredEmail, isNull);
    },
  );
  test('Recovery validates and normalizes email', () async {
    await session.requestRecovery(' A@example.test ');
    expect(backend.recovered, 'a@example.test');
    await expectLater(session.requestRecovery('invalid'), throwsStateError);
  });
  test(
    'Recovery event routes to password setup and binds durable marker',
    () async {
      backend.account = identity();
      backend.emit(AuthChangeEvent.passwordRecovery);
      await settle();
      expect(session.requiresPasswordSetup, isTrue);
      expect(store.id, 'user-a');
    },
  );
  test('Invite link does not trust URI until a verified SDK event', () async {
    expect(
      link.accepts(
        Uri.parse('ecoquest://auth-callback#access_token=fake&type=invite'),
      ),
      isTrue,
    );
    expect(session.user, isNull);
    expect(session.loading, isTrue);
    backend.account = identity();
    backend.emit(AuthChangeEvent.signedIn);
    await settle();
    expect(session.requiresPasswordSetup, isTrue);
    expect(session.user!.id, 'user-a');
  });
  test(
    'A new callback hides an existing account until SDK verification',
    () async {
      await signedIn();
      link.accepts(Uri.parse('ecoquest://auth-callback?code=fake'));
      expect(session.user, isNull);
      expect(session.loading, isTrue);
      backend.events.addError(
        const AuthException('expired', code: 'otp_expired'),
      );
      await settle();
      expect(session.user, isNull);
      expect(session.loading, isFalse);
      expect(session.error, contains('caducado'));
    },
  );
  test(
    'Pending setup survives restart and remains bound to one user',
    () async {
      store.id = 'user-a';
      await signedIn();
      expect(session.requiresPasswordSetup, isTrue);
    },
  );
  test('Another users marker does not force password setup', () async {
    store.id = 'another-user';
    await signedIn();
    expect(session.requiresPasswordSetup, isFalse);
  });
  test(
    'Password change verifies current password and forwards current/nonce',
    () async {
      await signedIn();
      await session.changePassword(
        expectedUserId: 'user-a',
        currentPassword: 'ActualClave1!',
        newPassword: 'NuevaClave2!',
        nonce: '12345678',
      );
      expect(backend.verifications, 1);
      expect(backend.updates, 1);
      expect(backend.lastCurrent, 'ActualClave1!');
      expect(backend.lastNonce, '12345678');
      expect(session.passwordChangedAt, isNotNull);
    },
  );
  test('Wrong current password blocks update', () async {
    await signedIn();
    backend.verifyFailure = const AuthException(
      'no',
      code: 'invalid_credentials',
    );
    await expectLater(
      session.changePassword(
        expectedUserId: 'user-a',
        currentPassword: 'bad',
        newPassword: 'NuevaClave2!',
      ),
      throwsA(isA<AuthException>()),
    );
    expect(backend.updates, 0);
  });
  test('Mismatched account cannot update another account password', () async {
    await signedIn();
    await expectLater(
      session.changePassword(
        expectedUserId: 'another',
        currentPassword: 'ActualClave1!',
        newPassword: 'NuevaClave2!',
      ),
      throwsStateError,
    );
    expect(backend.verifications, 0);
  });
  test('Server reauthentication requirement is preserved', () async {
    await signedIn();
    backend.updateFailure = const AuthException(
      'reauth',
      code: 'reauthentication_needed',
    );
    await expectLater(
      session.changePassword(
        expectedUserId: 'user-a',
        currentPassword: 'ActualClave1!',
        newPassword: 'NuevaClave2!',
      ),
      throwsA(isA<ReauthenticationRequired>()),
    );
    await session.requestReauthentication();
    expect(backend.reauths, 1);
    expect(session.passwordChangedAt, isNull);
  });
  test('Initial/recovery password does not require an old password', () async {
    backend.account = identity();
    backend.emit(AuthChangeEvent.passwordRecovery);
    await settle();
    await session.setInitialPassword('NuevaClave1!');
    expect(backend.verifications, 0);
    expect(backend.updates, 1);
    expect(session.requiresPasswordSetup, isFalse);
    expect(store.id, isNull);
  });
  test(
    'Ordinary login cannot bypass current password with setup API',
    () async {
      await signedIn();
      await expectLater(
        session.setInitialPassword('NuevaClave1!'),
        throwsStateError,
      );
      expect(backend.updates, 0);
    },
  );
  test('Logout removes identity and setup marker', () async {
    await signedIn();
    store.id = 'user-a';
    await session.signOut();
    expect(session.user, isNull);
    expect(session.startedAt, isNull);
    expect(store.id, isNull);
  });
  test('Logout network failure never restores admin identity', () async {
    backend.serverRole = 'admin';
    await signedIn();
    backend.logoutFailure = const AuthException('offline');
    await expectLater(session.signOut(), throwsA(isA<AuthException>()));
    expect(session.isAdmin, isFalse);
    expect(session.user, isNull);
  });
  test('In-flight profile cannot resurrect a logged-out account', () async {
    backend.account = identity();
    backend.delayedProfile = Completer();
    final restore = session.restore();
    await session.signOut();
    backend.delayedProfile!.complete({
      'id': 'user-a',
      'display_name': 'Old',
      'status': 'active',
    });
    await restore;
    expect(session.user, isNull);
  });
  test(
    'Callback filter rejects other schemes, hosts and malformed fragments',
    () {
      for (final uri in [
        'other://auth-callback?code=x',
        'ecoquest://wrong?code=x',
        'ecoquest://auth-callback/other?code=x',
        'ecoquest://auth-callback#%',
        'ecoquest://auth-callback',
      ]) {
        expect(link.accepts(Uri.parse(uri)), isFalse);
      }
    },
  );
  test('Spanish error messages never echo server details or tokens', () {
    expect(
      authErrorMessage(
        const AuthException(
          'private server details',
          code: 'access_denied',
          statusCode: 'otp_expired',
        ),
      ),
      contains('caducado'),
    );
    expect(
      authErrorMessage(const AuthException('PRIVATE_TOKEN', code: 'unknown')),
      isNot(contains('PRIVATE_TOKEN')),
    );
    expect(
      authErrorMessage(const AuthException('x', code: 'invalid_credentials')),
      'Correo o contraseña incorrectos.',
    );
    expect(authErrorMessage(TimeoutException('private')), contains('tardó'));
  });
  test(
    'A refresh of the previous session cannot complete an incoming invite',
    () async {
      await signedIn();
      link.accepts(
        Uri.parse('ecoquest://auth-callback#access_token=fake&type=invite'),
      );
      backend.emit(AuthChangeEvent.tokenRefreshed);
      await settle();
      expect(session.user, isNull);
      expect(session.loading, isTrue);
      backend.account = identity(id: 'invited-user');
      backend.emit(AuthChangeEvent.signedIn);
      await settle();
      expect(session.user!.id, 'invited-user');
      expect(session.requiresPasswordSetup, isTrue);
    },
  );
  test('UserUpdated during password setup cannot restore the completed setup marker', () async {
    backend.account = identity();
    backend.emit(AuthChangeEvent.passwordRecovery);
    await settle();
    backend.emitUserUpdated = true;
    await session.setInitialPassword('NuevaClave1!');
    await settle();
    expect(store.id, isNull);
    expect(session.requiresPasswordSetup, isFalse);
  });
  testWidgets(
    'Callback timeout stops waiting and exposes a safe connection error',
    (tester) async {
      link.accepts(Uri.parse('ecoquest://auth-callback?code=not-a-real-code'));
      await tester.pump(const Duration(seconds: 31));
      expect(session.loading, isFalse);
      expect(session.user, isNull);
      expect(session.error, contains('tardó'));
    },
  );
  test(
    'Secure session and PKCE stores persist/read/remove independently',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      const secure = SecureAuthStorage();
      const pkce = SecurePkceStorage();
      await secure.initialize();
      expect(await secure.hasAccessToken(), isFalse);
      await secure.persistSession('test-session');
      await secure.saveSetupUser('user-a');
      await pkce.setItem(key: 'verifier', value: 'test-verifier');
      expect(await secure.accessToken(), 'test-session');
      expect(await pkce.getItem(key: 'verifier'), 'test-verifier');
      await secure.removePersistedSession();
      expect(await secure.hasAccessToken(), isFalse);
      expect(await secure.setupUser(), 'user-a');
      await secure.saveSetupUser(null);
      await pkce.removeItem(key: 'verifier');
      expect(await pkce.getItem(key: 'verifier'), isNull);
    },
  );
}
