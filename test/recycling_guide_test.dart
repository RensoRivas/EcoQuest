import 'package:ecoquest/screens/recycling_guide_screen.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/recycling_guide_data.dart';
import 'package:ecoquest/theme/app_theme.dart';
import 'package:ecoquest/widgets/recycling_category_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_screen_test.dart' show openHome, tapVisible, selectTab;
import 'support/prototype_test_services.dart';

Future<void> openGuide(WidgetTester tester, AppServices services) async {
  await tester.pumpWidget(
    AppScope(
      services: services,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SafeArea(
            child: RecyclingGuideScreen(onBack: () {}, onProfile: () {}),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Categorías 2-2-1, contenido dinámico y navegación de ciudadano',
    (tester) async {
      await openHome(tester);
      await tapVisible(tester, find.byKey(const ValueKey('shortcut-guide')));
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Cusco Sostenible'), findsOneWidget);
      expect(find.byTooltip('Editar educación ambiental'), findsNothing);
      expect(find.text('Ver recomendaciones de preparación'), findsNothing);
      final plastic = find.byKey(const ValueKey('guide-plastic'));
      final paper = find.byKey(const ValueKey('guide-paper'));
      final cardboard = find.byKey(const ValueKey('guide-cardboard'));
      final glass = find.byKey(const ValueKey('guide-glass'));
      final metal = find.byKey(const ValueKey('guide-metal'));
      expect(tester.getTopLeft(plastic).dy, tester.getTopLeft(paper).dy);
      expect(tester.getTopLeft(cardboard).dy, tester.getTopLeft(glass).dy);
      expect(
        tester.getSize(metal).width,
        greaterThan(tester.getSize(plastic).width * 1.9),
      );
      expect(tester.widget<RecyclingCategoryCard>(plastic).selected, isTrue);
      for (final guide in RecyclingGuideData.categories) {
        await tapVisible(
          tester,
          find.byKey(ValueKey('guide-${guide.material.name}')),
        );
        expect(
          find.byWidgetPredicate(
            (widget) => widget is RecyclingCategoryCard && widget.selected,
          ),
          findsOneWidget,
        );
        expect(find.text(guide.description), findsOneWidget);
        for (final waste in guide.accepted) {
          expect(find.text(waste.name), findsOneWidget);
          expect(find.text(waste.description), findsOneWidget);
        }
        for (final warning in guide.warnings) {
          expect(find.text('• $warning'), findsOneWidget);
        }
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(RecyclingGuideScreen), findsNothing);
      await tapVisible(tester, find.byKey(const ValueKey('shortcut-guide')));
      await selectTab(tester, 'Recompensas');
      expect(find.byType(RecyclingGuideScreen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Administrador edita, cancela y previsualiza sin cambiar de rol',
    (tester) async {
      final services = testServices(admin: true);
      await openGuide(tester, services);
      expect(find.text('Modo administrador'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Editar educación ambiental'));
      await tester.enterText(
        find.byType(TextFormField).first,
        'Título cancelado',
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Título cancelado'), findsNothing);
      await tapVisible(tester, find.byTooltip('Editar educación ambiental'));
      await tester.enterText(
        find.byType(TextFormField).first,
        'Recicla en Cusco',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Recicla en Cusco'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Agregar residuo'));
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Envase de prueba',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'Limpio y seco');
      await tester.enterText(find.byType(TextFormField).at(2), 'PET 1');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Envase de prueba'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Editar residuo 3'));
      await tester.enterText(
        find.byType(TextFormField).first,
        'Envase editado',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Envase editado'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Editar residuo 3'));
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar').last);
      await tester.pumpAndSettle();
      expect(find.text('Envase editado'), findsNothing);
      await tapVisible(tester, find.byTooltip('Agregar advertencia'));
      await tester.enterText(find.byType(TextFormField), 'Advertencia local');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('• Advertencia local'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Editar advertencia 3'));
      await tester.enterText(find.byType(TextFormField), 'Advertencia editada');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('• Advertencia editada'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Editar advertencia 3'));
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar').last);
      await tester.pumpAndSettle();
      expect(find.text('• Advertencia editada'), findsNothing);
      await tapVisible(
        tester,
        find.byTooltip('Editar descripción de Plástico'),
      );
      await tester.enterText(
        find.byType(TextFormField).last,
        'Descripción actualizada',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Ver como ciudadano'));
      expect(find.byTooltip('Editar educación ambiental'), findsNothing);
      expect(find.byTooltip('Agregar residuo'), findsNothing);
      expect(services.session.isAdmin, isTrue);
      await openGuide(tester, testServices());
      expect(find.text('Recicla en Cusco'), findsOneWidget);
      expect(find.text('Descripción actualizada'), findsOneWidget);
      expect(find.byTooltip('Editar descripción de Plástico'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Perder el rol deshabilita un editor abierto', (tester) async {
    final services = testServices(admin: true);
    await openGuide(tester, services);
    await tapVisible(tester, find.byTooltip('Editar educación ambiental'));
    services.session.signOut();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Guardar'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Editar educación ambiental'), findsNothing);
  });

  for (final size in [
    const Size(320, 568),
    const Size(412, 915),
    const Size(1024, 768),
  ]) {
    testWidgets('Guía adaptable con texto ampliado a $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await openHome(tester, textScale: 1.5);
      await tapVisible(tester, find.byKey(const ValueKey('shortcut-guide')));
      final barPosition = tester.getTopLeft(find.byType(NavigationBar));
      for (final guide in RecyclingGuideData.categories) {
        await tapVisible(
          tester,
          find.byKey(ValueKey('guide-${guide.material.name}')),
        );
        await tester.ensureVisible(find.text('• ${guide.warnings.last}'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(tester.getTopLeft(find.byType(NavigationBar)), barPosition);
      await tapVisible(tester, find.byTooltip('Volver al inicio'));
      expect(find.byType(RecyclingGuideScreen), findsNothing);
    });
  }
}
