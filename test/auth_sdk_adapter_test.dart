import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ecoquest/services/auth_backend.dart';
import 'package:ecoquest/services/auth_config.dart';
import 'package:ecoquest/services/auth_callback.dart';
import 'package:ecoquest/services/supabase_session.dart';

import 'support/fake_auth_backend.dart' show identity, SetupMemory;

class PkceMemory extends GotrueAsyncStorage {
  final values = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => values[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    values.remove(key);
  }
}

void main() {
  late SupabaseClient client;
  late SupabaseAuthBackend backend;
  late List<http.Request> requests;
  final user = identity();
  Map<String, dynamic> token() => {
    'access_token': 'test-only-access-token',
    'refresh_token': 'test-only-refresh',
    'expires_in': 3600,
    'token_type': 'bearer',
    'user': user.toJson(),
  };
  http.Response reply(Object data, [int status = 200]) => http.Response(
    jsonEncode(data),
    status,
    headers: {'content-type': 'application/json'},
    request: requests.last,
  );
  SupabaseClient mockClient() => SupabaseClient(
    'https://sdk-test.invalid',
    'sb_publishable_test_only',
    httpClient: MockClient((req) async {
      requests.add(req);
      final p = req.url.path;
      if (p.endsWith('/token')) return reply(token());
      if (p.endsWith('/signup')) return reply(user.toJson());
      if (p.endsWith('/user')) return reply(user.toJson());
      if (p.endsWith('/profiles')) {
        return reply({
          'id': user.id,
          'display_name': 'Nombre remoto',
          'status': 'active',
        });
      }
      if (p.endsWith('/user_roles')) return reply({'role': 'citizen'});
      return reply({});
    }),
    authOptions: AuthClientOptions(
      autoRefreshToken: false,
      pkceAsyncStorage: PkceMemory(),
    ),
  );
  setUp(() {
    requests = [];
    client = mockClient();
    backend = SupabaseAuthBackend(client, verifierFactory: mockClient);
  });
  tearDown(() async {
    await client.dispose();
  });
  test('SDK login uses password endpoint and public api key', () async {
    await backend.signIn('citizen@example.test', 'ActualClave1!');
    final req = requests.single;
    expect(req.url.queryParameters['grant_type'], 'password');
    expect(jsonDecode(req.body)['email'], 'citizen@example.test');
    expect(req.headers['apikey'], 'sb_publishable_test_only');
  });
  test(
    'SDK signup sends only name metadata and exact confirmation redirect',
    () async {
      await backend.register('Ana', 'citizen@example.test', 'NuevaClave1!');
      final req = requests.single;
      final body = jsonDecode(req.body);
      expect(body['data'], {'full_name': 'Ana'});
      expect(req.url.queryParameters['redirect_to'], AuthConfig.callback);
    },
  );
  test(
    'SDK recovery uses configured deep link without an authenticated session',
    () async {
      await backend.recover('citizen@example.test');
      final req = requests.single;
      expect(req.url.path, endsWith('/recover'));
      expect(req.url.queryParameters['redirect_to'], AuthConfig.callback);
      expect(jsonDecode(req.body)['email'], 'citizen@example.test');
    },
  );
  test(
    'SDK profile and role requests use ecoquest schema and exact identity',
    () async {
      await backend.profile(user.id);
      await backend.role(user.id);
      expect(requests.length, 2);
      for (final req in requests) {
        expect(req.headers['accept-profile'], 'ecoquest');
        expect(
          req.url.queryParameters['id'] ?? req.url.queryParameters['user_id'],
          'eq.${user.id}',
        );
      }
    },
  );
  test(
    'SDK password update sends current password and reauthentication nonce',
    () async {
      await backend.signIn('citizen@example.test', 'ActualClave1!');
      requests.clear();
      await backend.updatePassword(
        'NuevaClave1!',
        currentPassword: 'ActualClave1!',
        nonce: '12345678',
      );
      final req = requests.single;
      expect(req.method, 'PUT');
      expect(jsonDecode(req.body), {
        'password': 'NuevaClave1!',
        'current_password': 'ActualClave1!',
        'nonce': '12345678',
      });
    },
  );
  test(
    'SDK sends reauthentication only through its authenticated endpoint',
    () async {
      await backend.signIn('citizen@example.test', 'ActualClave1!');
      requests.clear();
      await backend.reauthenticate();
      expect(requests.single.url.path, endsWith('/reauthenticate'));
      expect(
        requests.single.headers['authorization'],
        contains('test-only-access-token'),
      );
    },
  );
  test(
    'Ephemeral current-password verification never signs out the main client',
    () async {
      await backend.signIn('citizen@example.test', 'ActualClave1!');
      final mainSession = client.auth.currentSession;
      requests.clear();
      await backend.verifyPassword(
        'citizen@example.test',
        'ActualClave1!',
        user.id,
      );
      expect(client.auth.currentSession, same(mainSession));
      expect(requests.where((r) => r.url.path.endsWith('/token')).length, 1);
      expect(
        requests
            .where((r) => r.url.path.endsWith('/logout'))
            .single
            .url
            .queryParameters['scope'],
        'local',
      );
    },
  );
  test(
    'SDK logout clears its own session and requests local scope only',
    () async {
      await backend.signIn('citizen@example.test', 'ActualClave1!');
      requests.clear();
      await backend.signOut();
      expect(client.auth.currentSession, isNull);
      expect(requests.single.url.queryParameters['scope'], 'local');
    },
  );
  for (final type in ['signup', 'invite', 'recovery']) {
    test(
      'SDK validates the $type callback and controller selects the matching flow',
      () async {
        final callback = AuthCallback();
        final controller = SupabaseSession(
          backend: backend,
          callback: callback,
          setupStore: SetupMemory(),
        );
        try {
          final uri = Uri.parse(
            'ecoquest://auth-callback#access_token=test-only-access-token&refresh_token=test-only-refresh&expires_in=3600&token_type=bearer&type=$type',
          );
          expect(callback.accepts(uri), isTrue);
          expect(controller.user, isNull);
          final response = await client.auth.getSessionFromUrl(uri);
          await Future<void>.delayed(Duration.zero);
          await controller.restore();
          expect(response.redirectType, type);
          expect(controller.user!.id, user.id);
          expect(controller.requiresPasswordSetup, type != 'signup');
        } finally {
          controller.dispose();
          callback.dispose();
        }
      },
    );
  }
  test(
    'SDK exchanges PKCE code using its verifier without real HTTP',
    () async {
      await backend.register('Ana', 'citizen@example.test', 'NuevaClave1!');
      requests.clear();
      await client.auth.getSessionFromUrl(
        Uri.parse('ecoquest://auth-callback?code=test-only-code'),
      );
      final req = requests.single;
      expect(req.url.queryParameters['grant_type'], 'pkce');
      expect(jsonDecode(req.body)['auth_code'], 'test-only-code');
      expect(jsonDecode(req.body)['code_verifier'], isNotEmpty);
    },
  );
}
