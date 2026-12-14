import 'package:ecoquest/routes/app_routes.dart';
import 'package:ecoquest/services/home_demo_data.dart';
import 'package:ecoquest/theme/app_theme.dart';
import 'package:ecoquest/widgets/home_shortcuts.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/prototype_test_services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> openHome(WidgetTester tester, {double textScale = 1}) async {
  final services = testServices();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      initialRoute: AppRoutes.home,
      routes: AppRoutes.routes,
      builder: (context, child) => AppScope(
        services: services,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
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

Future<void> selectTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'El detalle conserva la barra inferior y el botón Atrás vuelve al mapa',
    (tester) async {
      await openHome(tester);
      await selectTab(tester, 'Ecopuntos');
      await tapVisible(tester, find.text('Ver información'));
      expect(find.text('Detalle del ecopunto'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Detalle del ecopunto'), findsNothing);
      expect(
        find.text('Encuentra lugares para reciclar en Cusco'),
        findsOneWidget,
      );
      await tapVisible(tester, find.text('Ver información'));
      await selectTab(tester, 'Inicio');
      expect(find.text('¡Hola, Alex! 👋'), findsOneWidget);
    },
  );
  testWidgets('Inicio presenta datos demostrativos y progreso de EcoPuntos', (
    tester,
  ) async {
    await openHome(tester);
    expect(find.text('¡Hola, Alex! 👋'), findsOneWidget);
    expect(find.text('Cusco, Perú'), findsNWidgets(2));
    expect(find.text('Aire puro andino'), findsOneWidget);
    expect(
      find.text('Prototipo · EcoPuntos y datos ambientales demostrativos'),
      findsOneWidget,
    );
    expect(find.text('Mis EcoPuntos'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('+0 esta semana'), findsOneWidget);
    expect(find.text('0/100 puntos históricos'), findsOneWidget);
    expect(find.text('Semilla Verde'), findsOneWidget);
    expect(find.text('Próximo nivel: Brote Sostenible'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.0,
    );
    expect(
      find.descendant(
        of: find.byType(HomeShortcuts),
        matching: find.byType(InkWell),
      ),
      findsNWidgets(4),
    );
    await tester.ensureVisible(find.text('1,240 kg evitados'));
    await tester.pumpAndSettle();
    expect(find.text('CO₂ reducido este mes en Cusco'), findsOneWidget);
    expect(find.text(HomeDemoData.dashboard.tipTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Las cinco opciones mantienen la barra y resaltan el destino', (
    tester,
  ) async {
    await openHome(tester);
    final labels = [
      'Inicio',
      'Ecopuntos',
      'Recolección',
      'Recompensas',
      'Perfil',
    ];
    for (var index = 1; index < labels.length; index++) {
      await selectTab(tester, labels[index]);
      if (index == 1) {
        expect(
          find.text('Encuentra lugares para reciclar en Cusco'),
          findsOneWidget,
        );
      } else if (index == 4) {
        expect(find.text('Rol: Ciudadano'), findsOneWidget);
      } else if (index == 2) {
        expect(find.text('Solicitar recolección'), findsOneWidget);
      } else {
        expect(find.text('Mis EcoPuntos'), findsOneWidget);
      }
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        index,
      );
      expect(
        find.text(labels[index]),
        (index == 2 || index == 3) ? findsOneWidget : findsNWidgets(2),
      );
    }
    await selectTab(tester, 'Inicio');
    expect(find.text('¡Hola, Alex! 👋'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
  });

  testWidgets('Los cuatro accesos abren los módulos correspondientes', (
    tester,
  ) async {
    await openHome(tester);
    for (final module in ['ecopoints', 'collection', 'rewards']) {
      await tapVisible(tester, find.byKey(ValueKey('shortcut-$module')));
      expect(
        find.text(
          module == 'ecopoints'
              ? 'Encuentra lugares para reciclar en Cusco'
              : module == 'collection'
              ? 'Solicitar recolección'
              : 'Mis EcoPuntos',
        ),
        findsOneWidget,
      );
      await selectTab(tester, 'Inicio');
    }
    await tapVisible(tester, find.byKey(const ValueKey('shortcut-guide')));
    expect(find.text('Guía de reciclaje'), findsOneWidget);
    expect(find.text('Pequeñas acciones, grandes cambios'), findsOneWidget);
    await tester.tap(find.byTooltip('Volver al inicio'));
    await tester.pumpAndSettle();
    expect(find.text('¡Hola, Alex! 👋'), findsOneWidget);
  });

  testWidgets(
    'La tarjeta de puntos y el perfil del encabezado abren destinos',
    (tester) async {
      await openHome(tester);
      await tapVisible(tester, find.text('Ver recompensas'));
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        3,
      );
      await selectTab(tester, 'Inicio');
      await tapVisible(tester, find.byTooltip('Abrir perfil'));
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        4,
      );
    },
  );

  testWidgets(
    'Útil alterna el corazón y conserva el estado al cambiar de pestaña',
    (tester) async {
      await openHome(tester);
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
      await tapVisible(tester, find.text('Útil'));
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      await selectTab(tester, 'Perfil');
      await selectTab(tester, 'Inicio');
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      await tapVisible(tester, find.text('Útil'));
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    },
  );

  for (final size in [const Size(320, 568), const Size(412, 915)]) {
    testWidgets(
      'Inicio adaptable con texto ampliado en ${size.width.toInt()} px y barra fija',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await openHome(tester, textScale: 1.5);
        expect(tester.takeException(), isNull);
        final barPosition = tester.getTopLeft(find.byType(NavigationBar));
        await tester.ensureVisible(find.text('1,240 kg evitados'));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.byType(NavigationBar)), barPosition);
        await tapVisible(tester, find.text('Útil'));
        expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
        await selectTab(tester, 'Ecopuntos');
        expect(
          find.text('Encuentra lugares para reciclar en Cusco'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
