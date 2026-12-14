import 'support/fake_session.dart';

import 'package:ecoquest/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/prototype_test_services.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppServices.instance = AppServices(session: PrototypeSession());
  });

  testWidgets('Credenciales erróneas no permiten acceder al inicio', (
    tester,
  ) async {
    await tester.pumpWidget(const EcoQuestApp());
    await tester.enterText(
      find.byType(TextFormField).first,
      'alex@ecoquest.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'Incorrecta123');
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
    expect(AppServices.instance.session.user, isNull);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets(
    'Admin conserva rol en navegación y cerrar sesión permite entrar como ciudadano',
    (tester) async {
      final services = testServices();
      services.session.signOut();
      await tester.pumpWidget(EcoQuestApp(services: services));
      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@ecoquest.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'Admin123');
      await tester.ensureVisible(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();
      expect(find.text('¡Hola, Administrador! 👋'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Ecopuntos'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Registrar ecopunto'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Perfil'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Rol: Administrador'), findsOneWidget);
      await tester.ensureVisible(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(services.session.user, isNull);
      await tester.enterText(
        find.byType(TextFormField).first,
        'alex@ecoquest.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'Ecoquest123');
      await tester.ensureVisible(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Ecopuntos'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Registrar ecopunto'), findsNothing);
      expect(find.text('Editar'), findsNothing);
    },
  );
  testWidgets('Muestra el formulario y valida campos vacíos', (tester) async {
    await tester.pumpWidget(const EcoQuestApp());
    expect(find.text('EcoQuest'), findsOneWidget);
    expect(find.text('Bienvenido a EcoQuest'), findsOneWidget);
    expect(
      find.text('Recicla, participa y transforma tu ciudad'),
      findsOneWidget,
    );
    expect(find.text('correo@ejemplo.com'), findsOneWidget);
    expect(find.text('Ingresa tu correo electrónico.'), findsNothing);
    expect(find.text('Ingresa tu contraseña.'), findsNothing);
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa tu correo electrónico.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña.'), findsOneWidget);
  });

  testWidgets('Permite mostrar y ocultar la contraseña', (tester) async {
    await tester.pumpWidget(const EcoQuestApp());
    await tester.enterText(find.byType(TextFormField).last, 'clave123');
    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isTrue,
    );
    await tester.ensureVisible(find.byTooltip('Mostrar contraseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isFalse,
    );
    await tester.ensureVisible(find.byTooltip('Ocultar contraseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ocultar contraseña'));
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isTrue,
    );
  });

  testWidgets('El formulario válido permite el acceso simulado al inicio', (
    tester,
  ) async {
    await tester.pumpWidget(const EcoQuestApp());
    await tester.enterText(
      find.byType(TextFormField).first,
      'alex@ecoquest.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'Ecoquest123');
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('¡Hola, Alex! 👋'), findsOneWidget);
    expect(find.text('Bienvenido a EcoQuest'), findsNothing);
  });

  testWidgets('Se adapta a pantalla pequeña y teclado visible', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(const EcoQuestApp());
    await tester.showKeyboard(find.byType(TextFormField).last);
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Ingresa tu contraseña.'), findsOneWidget);
  });

  testWidgets('Valida solo el campo editado antes de enviar', (tester) async {
    await tester.pumpWidget(const EcoQuestApp());
    await tester.enterText(find.byType(TextFormField).first, 'correo-inválido');
    await tester.pumpAndSettle();
    expect(find.text('Ingresa un correo electrónico válido.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña.'), findsNothing);
  });

  testWidgets('Recuperación valida el correo y permite navegar al registro', (
    tester,
  ) async {
    await tester.pumpWidget(const EcoQuestApp());
    await tester.ensureVisible(find.text('¿Olvidé mi contraseña?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('¿Olvidé mi contraseña?'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa tu correo electrónico.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Regístrate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Regístrate'));
    await tester.pumpAndSettle();
    expect(find.text('Crea tu cuenta'), findsOneWidget);
    expect(find.text('Ingresa tu correo electrónico.'), findsNothing);
    expect(find.text('Ingresa tu contraseña.'), findsNothing);
    await tester.tap(find.byTooltip('Volver al inicio de sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenido a EcoQuest'), findsOneWidget);
    await tester.ensureVisible(find.text('Regístrate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Regístrate'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Inicia sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inicia sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenido a EcoQuest'), findsOneWidget);
  });
}
