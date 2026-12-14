import 'package:ecoquest/main.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/auth_callback.dart';
import 'package:ecoquest/services/supabase_session.dart';
import 'package:ecoquest/theme/app_theme.dart';
import 'package:ecoquest/widgets/profile_password_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/fake_auth_backend.dart';
import 'support/prototype_test_services.dart' show TestTileProvider;

void main() {
  late FakeAuthBackend backend;
  late SupabaseSession session;
  late AuthCallback callback;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeAuthBackend();
    callback = AuthCallback();
    session = SupabaseSession(
      backend: backend,
      callback: callback,
      setupStore: SetupMemory(),
    );
  });
  tearDown(() async {
    session.dispose();
    callback.dispose();
    await backend.events.close();
  });
  Future<void> open(WidgetTester tester) async {
    final services = AppServices(
      session: session,
      tileProviderFactory: TestTileProvider.new,
    );
    await tester.pumpWidget(EcoQuestApp(services: services));
    await tester.pumpAndSettle();
  }

  Future<void> click(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Login uses the real-session controller and opens home after verified profile',
    (tester) async {
      await open(tester);
      await tester.enterText(
        find.byType(TextFormField).first,
        'citizen@example.test',
      );
      await tester.enterText(find.byType(TextFormField).last, 'ActualClave1!');
      await click(tester, 'Iniciar sesión');
      expect(session.user!.id, 'user-a');
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Modo administrador'), findsNothing);
    },
  );
  testWidgets(
    'Forgot password sends the entered email through the Auth controller',
    (tester) async {
      await open(tester);
      await tester.enterText(
        find.byType(TextFormField).first,
        'citizen@example.test',
      );
      await click(tester, '¿Olvidé mi contraseña?');
      expect(backend.recovered, 'citizen@example.test');
      expect(
        find.text(
          'Si el correo está registrado, recibirás un enlace para recuperar tu contraseña.',
        ),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'Recovery callback requires a new password before home is shown',
    (tester) async {
      await open(tester);
      await tester.runAsync(() async {
        backend.account = identity();
        backend.emit(AuthChangeEvent.passwordRecovery);
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('Establecer contraseña'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Contraseña actual'), findsNothing);
      await tester.enterText(find.byType(TextFormField).at(0), 'NuevaClave1!');
      await tester.enterText(find.byType(TextFormField).at(1), 'NuevaClave1!');
      await click(tester, 'Guardar contraseña');
      expect(backend.updates, 1);
      expect(find.byType(NavigationBar), findsOneWidget);
    },
  );
  testWidgets(
    'Profile password form asks for nonce after server reauthentication requirement',
    (tester) async {
      await session.signIn('citizen@example.test', 'ActualClave1!');
      backend.updateFailure = const AuthException(
        'reauth',
        code: 'reauthentication_needed',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ProfilePasswordDialog(session: session, userId: 'user-a'),
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField).at(0), 'ActualClave1!');
      await tester.enterText(find.byType(TextFormField).at(1), 'NuevaClave1!');
      await tester.enterText(find.byType(TextFormField).at(2), 'NuevaClave1!');
      await click(tester, 'Guardar contraseña');
      expect(backend.reauths, 1);
      expect(find.text('Código de reautenticación'), findsOneWidget);
      expect(backend.updates, 0);
    },
  );
  testWidgets(
    'Small screen with scaled text keeps the recovery form scrollable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await open(tester);
      await tester.runAsync(() async {
        backend.account = identity();
        backend.emit(AuthChangeEvent.passwordRecovery);
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsWidgets);
    },
  );
}
