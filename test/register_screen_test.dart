import 'support/fake_session.dart';

import 'package:ecoquest/routes/app_routes.dart';
import 'package:ecoquest/widgets/password_requirements.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ecoquest/theme/app_theme.dart';
import 'package:ecoquest/services/app_services.dart';

Future<void> openRegister(WidgetTester tester) async {
  final services = AppServices(session: PrototypeSession());
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      initialRoute: AppRoutes.register,
      routes: AppRoutes.routes,
      builder: (context, child) => AppScope(services: services, child: child!),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder field(int index) => find.byType(TextFormField).at(index);
Finder metIndicators() => find.descendant(
  of: find.byType(PasswordRequirements),
  matching: find.byIcon(Icons.check_circle_rounded),
);

void main() {
  testWidgets(
    'Registro sin errores iniciales y validación de campos obligatorios',
    (tester) async {
      await openRegister(tester);
      expect(find.text('Cusco Circular'), findsOneWidget);
      expect(find.text('Economía Circular Urbana'), findsOneWidget);
      expect(find.text('Ej. Ana María Quispe'), findsOneWidget);
      expect(find.text('Requerido'), findsOneWidget);
      expect(find.text('Ingresa tus nombres y apellidos.'), findsNothing);
      expect(find.text('Ingresa tu correo electrónico.'), findsNothing);
      expect(find.text('Ingresa tu contraseña.'), findsNothing);
      expect(find.text('Confirma tu contraseña.'), findsNothing);
      await tapVisible(tester, find.text('Crear cuenta'));
      expect(find.text('Ingresa tus nombres y apellidos.'), findsOneWidget);
      expect(find.text('Ingresa tu correo electrónico.'), findsOneWidget);
      expect(find.text('Ingresa tu contraseña.'), findsOneWidget);
      expect(find.text('Confirma tu contraseña.'), findsOneWidget);
    },
  );

  testWidgets('Los indicadores se actualizan al escribir y borrar', (
    tester,
  ) async {
    await openRegister(tester);
    expect(metIndicators(), findsNothing);
    await tester.enterText(field(2), 'abcdefgh');
    await tester.pumpAndSettle();
    expect(metIndicators(), findsNWidgets(2));
    await tester.enterText(field(2), 'Abcdefgh');
    await tester.pumpAndSettle();
    expect(metIndicators(), findsNWidgets(3));
    await tester.enterText(field(2), 'Abcdefg1');
    await tester.pumpAndSettle();
    expect(metIndicators(), findsNWidgets(4));
    await tester.enterText(field(2), '');
    await tester.pumpAndSettle();
    expect(metIndicators(), findsNothing);
    expect(find.text('Confirma tu contraseña.'), findsNothing);
  });

  testWidgets('Rechaza correo inválido sin validar campos sin interacción', (
    tester,
  ) async {
    await openRegister(tester);
    await tester.enterText(field(1), 'correo@');
    await tester.pumpAndSettle();
    expect(find.text('Ingresa un correo electrónico válido.'), findsOneWidget);
    expect(find.text('Ingresa tus nombres y apellidos.'), findsNothing);
    expect(find.text('Ingresa tu contraseña.'), findsNothing);
  });

  testWidgets('Revalida confirmación al cambiar la contraseña original', (
    tester,
  ) async {
    await openRegister(tester);
    await tester.enterText(field(2), 'Clave123!');
    await tester.enterText(field(3), 'Otra1234!');
    await tester.pumpAndSettle();
    expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
    await tester.enterText(field(3), 'Clave123!');
    await tester.pumpAndSettle();
    expect(find.text('Las contraseñas no coinciden.'), findsNothing);
    await tester.enterText(field(2), 'Clave456!');
    await tester.pumpAndSettle();
    expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
  });

  testWidgets('Muestra y oculta ambas contraseñas por separado', (
    tester,
  ) async {
    await openRegister(tester);
    await tapVisible(tester, find.byTooltip('Mostrar contraseña'));
    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(2)).obscureText,
      isFalse,
    );
    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(3)).obscureText,
      isTrue,
    );
    await tapVisible(
      tester,
      find.byTooltip('Mostrar confirmación de contraseña'),
    );
    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(3)).obscureText,
      isFalse,
    );
    await tapVisible(tester, find.byTooltip('Ocultar contraseña'));
    await tapVisible(
      tester,
      find.byTooltip('Ocultar confirmación de contraseña'),
    );
    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(2)).obscureText,
      isTrue,
    );
    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(3)).obscureText,
      isTrue,
    );
  });

  testWidgets('Datos válidos muestran integración pendiente sin crear cuenta', (
    tester,
  ) async {
    await openRegister(tester);
    await tester.enterText(field(0), 'Ana María Quispe');
    await tester.enterText(field(1), 'ana@ejemplo.com');
    await tester.enterText(field(2), 'Clave123!');
    await tester.enterText(field(3), 'Clave123!');
    await tapVisible(tester, find.text('Crear cuenta'));
    expect(
      find.text(
        'Si el registro procede, recibirás un correo para confirmar tu cuenta. Abre el enlace en este dispositivo.',
      ),
      findsOneWidget,
    );
    expect(find.text('Crea tu cuenta'), findsOneWidget);
  });

  testWidgets(
    'Pantalla pequeña con teclado y texto ampliado sin desbordamientos',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          initialRoute: AppRoutes.register,
          routes: AppRoutes.routes,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.showKeyboard(field(3));
      await tapVisible(tester, find.text('Crear cuenta'));
      expect(tester.takeException(), isNull);
      expect(find.text('Confirma tu contraseña.'), findsOneWidget);
      await tapVisible(tester, find.text('Inicia sesión'));
      expect(find.text('Bienvenido a EcoQuest'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
