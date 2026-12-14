import 'dart:io';

import 'package:ecoquest/models/collection.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/ecopoint_photo_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'eco_points_screen_test.dart' show openPointsApp, seedCredit;
import 'home_screen_test.dart' show tapVisible, selectTab;
import 'support/prototype_test_services.dart';

class QaProfilePhotos extends EcopointPhotoService {
  int saves = 0;
  @override
  Future<String?> choose() async =>
      File('assets/images/rewards/reusable_bag.jpg').absolute.path;
  @override
  Future<String> persist(String sourcePath) async {
    saves++;
    return sourcePath;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'Perfil ciudadano refleja saldo validado, guarda nombre y foto, conserva rol',
    (tester) async {
      final photos = QaProfilePhotos();
      final services = AppServices(
        session: testServices().session,
        photos: photos,
      );
      await seedCredit(services, kg: 10);
      await openPointsApp(tester, services);
      await selectTab(tester, 'Perfil');
      expect(find.text('Rol: Ciudadano'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Editar perfil'));
      await tester.enterText(
        find.byKey(const ValueKey('profile-name')),
        'Ciudadana QA',
      );
      await tapVisible(tester, find.text('Cambiar fotografía'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(services.session.user!.name, 'Ciudadana QA');
      expect(services.session.isAdmin, isFalse);
      expect(photos.saves, 1);
      expect(services.profiles.current!.photoPath, isNotNull);
      await selectTab(tester, 'Inicio');
      expect(find.text('¡Hola, Ciudadana! 👋'), findsOneWidget);
      await selectTab(tester, 'Perfil');
      await tapVisible(tester, find.byTooltip('Editar perfil'));
      await tester.enterText(
        find.byKey(const ValueKey('profile-name')),
        'Cancelado',
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(services.session.user!.name, 'Ciudadana QA');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Administrador muestra indicadores globales y permisos sin cambiar su rol',
    (tester) async {
      final services = testServices(admin: true);
      await services.collection.load();
      await services.collection.create(
        material: CollectionMaterial.paper,
        address: 'Dirección QA 123',
        slotId: services.collection.slots.first.id,
      );
      await openPointsApp(tester, services);
      await selectTab(tester, 'Perfil');
      expect(find.text('Ecopuntos registrados'), findsOneWidget);
      expect(find.text('Solicitudes pendientes'), findsOneWidget);
      expect(find.text('${services.ecopoints.points.length}'), findsOneWidget);
      expect(find.text('Permisos administrativos'), findsOneWidget);
      expect(find.text('EcoPuntos disponibles'), findsNothing);
      expect(find.text('Rol: Administrador'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Cambio de contraseña verifica clave y confirmación, cierre regresa al acceso',
    (tester) async {
      final services = testServices();
      await openPointsApp(tester, services);
      await selectTab(tester, 'Perfil');
      await tapVisible(tester, find.text('Cambiar contraseña'));
      await tester.enterText(find.byType(TextFormField).at(0), 'Incorrecta123');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'NuevaClave456!',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'Diferente456');
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pumpAndSettle();
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'NuevaClave456!',
      );
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pumpAndSettle();
      expect(find.text('La contraseña actual no es correcta.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(0), 'Ecoquest123');
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const ValueKey('profile-sign-out')));
      expect(services.session.user, isNull);
      expect(find.text('Bienvenido a EcoQuest'), findsOneWidget);
      expect(
        services.session.signIn('alex@ecoquest.com', 'NuevaClave456!'),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
  for (final admin in [false, true]) {
    for (final size in [
      const Size(320, 568),
      const Size(412, 915),
      const Size(1024, 768),
    ]) {
      testWidgets('Perfil $admin adaptable a $size con texto ampliado', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await openPointsApp(tester, testServices(admin: admin), scale: 1.5);
        await selectTab(tester, 'Perfil');
        await tapVisible(tester, find.byTooltip('Editar perfil'));
        expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text('Cambiar contraseña'));
        expect(find.text('Guardar contraseña'), findsOneWidget);
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('profile-sign-out')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
