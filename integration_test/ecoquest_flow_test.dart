import 'dart:convert';
import 'dart:io';

import 'package:ecoquest/main.dart';
import 'package:ecoquest/models/collection.dart';
import 'package:ecoquest/models/eco_points.dart';
import 'package:ecoquest/models/recycling_guide.dart';
import 'package:ecoquest/routes/app_routes.dart';
import 'package:ecoquest/widgets/recycling_category_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/qa_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android: registro, roles, ecopunto, guía, recolección, puntos, canje y perfil',
    (tester) async {
      final clock = QaClock(collectionNow());
      final services = qaServices(clock);
      final store = QaNativeStore();
      debugPrint('QA_PROCESS_PID:$pid');
      await tester.pumpWidget(EcoQuestApp(services: services));
      await qaSettle(tester);
      await qaTap(tester, find.text('Regístrate'));
      await qaEnter(
        tester,
        qaLoginField('Nombres y apellidos'),
        'Persona QA temporal',
      );
      await qaEnter(
        tester,
        qaLoginField('Correo electrónico'),
        'registro.$qaRunId@qa.test',
      );
      await qaEnter(tester, qaLoginField('Contraseña'), 'RegistroQA123');
      await qaEnter(
        tester,
        qaLoginField('Confirmar contraseña'),
        'RegistroQA123',
      );
      await qaTap(tester, find.text('Crear cuenta'));
      await qaTap(tester, find.text('Inicia sesión'));
      await qaLogin(tester, 'registro.$qaRunId@qa.test', 'RegistroQA123');
      expect(services.session.isAdmin, isFalse);
      await qaTab(tester, 'Recompensas');
      await qaTap(tester, find.text('Canjear recompensas'));
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('redeem-reward-bag')),
            )
            .onPressed,
        isNull,
      );
      await expectLater(
        services.ecoPoints.redeem(
          rewardId: 'reward-bag',
          expectedCost: 100,
          operationId: 'qa-insufficient',
        ),
        throwsStateError,
      );
      await expectLater(
        services.ecoPoints.redeem(
          rewardId: 'reward-plant',
          expectedCost: 150,
          operationId: 'qa-no-stock',
        ),
        throwsStateError,
      );
      await qaLogout(tester);
      await qaLogin(tester, 'admin@ecoquest.com', 'Admin123');
      await services.collection.load();
      final slot = services.collection.slots.first;
      await services.collection.saveSlot(
        CollectionSlot(
          id: slot.id,
          date: slot.date,
          sector: slot.sector,
          startMinute: slot.startMinute,
          endMinute: slot.endMinute,
          capacity: 1,
        ),
        editingId: slot.id,
        editingAllowed: () => true,
      );
      await qaTab(tester, 'Ecopuntos');
      await qaTap(tester, find.byTooltip('Registrar ecopunto'));
      await qaEnter(tester, qaLoginField('Nombre del ecopunto'), 'Punto QA');
      await qaEnter(
        tester,
        qaLoginField('Dirección'),
        'Dirección QA de prueba 123',
      );
      await qaEnter(tester, qaLoginField('Latitud'), '-13.52000');
      await qaEnter(tester, qaLoginField('Longitud'), '-71.97000');
      await qaTap(tester, find.widgetWithText(FilterChip, 'Plástico'));
      await qaEnter(
        tester,
        qaLoginField('Horario de atención'),
        'Lunes a viernes, 09:00 a 17:00',
      );
      await qaEnter(
        tester,
        qaLoginField('Descripción'),
        'Ecopunto creado durante la auditoría Android.',
      );
      await qaTap(tester, find.text('Seleccionar fotografía'));
      await qaTap(tester, find.text('Guardar ecopunto'));
      await qaWait(
        tester,
        find.text('Encuentra lugares para reciclar en Cusco'),
      );
      final point = services.ecopoints.points.singleWhere(
        (p) => p.name == 'Punto QA',
      );
      expect(await File(point.photoPath!).exists(), isTrue);
      expect(point.latitude, -13.52);
      await qaEnter(tester, find.byType(TextField).first, 'Punto QA');
      await qaTap(tester, find.text('Ver información'));
      await qaTap(tester, find.byTooltip('Editar Información general'));
      await qaEnter(
        tester,
        qaLoginField('Nombre del ecopunto'),
        'Punto QA editado',
      );
      await qaTap(tester, find.text('Guardar cambios'));
      expect(services.ecopoints.findById(point.id)!.name, 'Punto QA editado');
      await qaTab(tester, 'Inicio');
      await qaTap(tester, find.byKey(const ValueKey('shortcut-guide')));
      await qaTap(tester, find.byTooltip('Editar educación ambiental'));
      await qaEnter(
        tester,
        find.byType(TextFormField).first,
        'Educación QA persistente',
      );
      await qaTap(tester, find.text('Guardar'));
      expect(
        services.recyclingGuide.document.educationTitle,
        'Educación QA persistente',
      );
      await qaLogout(tester);
      await qaLogin(tester, 'alex@ecoquest.com', 'Ecoquest123');
      await qaTab(tester, 'Ecopuntos');
      expect(find.byTooltip('Registrar ecopunto'), findsNothing);
      expect(() => services.ecopoints.update(point), throwsStateError);
      await qaEnter(tester, find.byType(TextField).first, 'Punto QA editado');
      await qaTap(tester, find.text('Ver información'));
      expect(find.byTooltip('Editar Información general'), findsNothing);
      await qaTap(tester, find.byTooltip('Agregar a favoritos'));
      expect(await services.ecopoints.favorites(), contains(point.id));
      await qaTab(tester, 'Inicio');
      await qaTap(tester, find.byKey(const ValueKey('shortcut-guide')));
      expect(find.text('Educación QA persistente'), findsOneWidget);
      expect(find.byTooltip('Editar educación ambiental'), findsNothing);
      for (final material in GuideMaterial.values) {
        final key = find.byKey(ValueKey('guide-${material.name}'));
        await qaTap(tester, key);
        expect(tester.widget<RecyclingCategoryCard>(key).selected, isTrue);
      }
      await qaTab(tester, 'Recolección');
      await qaEnter(
        tester,
        find.byKey(const ValueKey('collection-address')),
        'QA Av. Cultura 123',
      );
      await qaTap(
        tester,
        find.byKey(const ValueKey('open-collection-schedule')),
      );
      final day = find.byKey(
        ValueKey('collection-day-${collectionDateKey(slot.date)}'),
      );
      if (day.evaluate().isEmpty) {
        await qaTap(tester, find.byTooltip('Mes siguiente'));
      }
      await qaTap(tester, day);
      await qaTap(tester, find.byKey(ValueKey('collection-slot-${slot.id}')));
      await qaTap(
        tester,
        find.byKey(const ValueKey('confirm-collection-schedule')),
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('collection-address')),
            )
            .controller!
            .text,
        'QA Av. Cultura 123',
      );
      await qaTap(tester, find.byKey(const ValueKey('register-collection')));
      expect(
        services.collection.visibleRequests().single.status,
        CollectionStatus.pending,
      );
      final request = services.collection.visibleRequests().single;
      await expectLater(
        services.collection.create(
          material: CollectionMaterial.paper,
          address: 'Otra dirección QA',
          slotId: slot.id,
        ),
        throwsStateError,
      );
      expect(services.collection.remaining(services.collection.slots.first), 0);
      await qaTab(tester, 'Perfil');
      await qaTap(tester, find.byTooltip('Editar perfil'));
      await qaEnter(
        tester,
        find.byKey(const ValueKey('profile-name')),
        'Ciudadano QA',
      );
      await qaTap(tester, find.text('Cambiar fotografía'));
      await qaTap(tester, find.text('Guardar'));
      final avatar = services.session.user!.photoPath!;
      expect(await File(avatar).exists(), isTrue);
      await qaTap(tester, find.text('Cambiar contraseña'));
      await qaEnter(tester, qaLoginField('Contraseña actual'), 'Ecoquest123');
      await qaEnter(tester, qaLoginField('Nueva contraseña'), 'NuevaQA456');
      await qaEnter(
        tester,
        qaLoginField('Confirmar nueva contraseña'),
        'NuevaQA456',
      );
      await qaTap(tester, find.text('Guardar contraseña'));
      await qaLogout(tester);
      await qaLogin(tester, 'admin@ecoquest.com', 'Admin123');
      await qaTab(tester, 'Recolección');
      await qaTap(tester, find.text('Mis solicitudes'));
      await qaTap(tester, find.text('Ver detalle'));
      await qaTap(tester, find.text('Confirmar solicitud'));
      await qaTap(tester, find.text('Guardar'));
      await qaTap(tester, find.text('Marcar En camino'));
      await qaTap(tester, find.text('Guardar'));
      clock.value = slot.startsAt.add(const Duration(minutes: 1));
      await qaTap(tester, find.text('Completar y validar peso'));
      await qaEnter(
        tester,
        find.byKey(const ValueKey('collection-weight')),
        '100',
      );
      await qaTap(tester, find.text('Guardar'));
      expect(services.collection.find(request.id)!.validated, isTrue);
      await expectLater(
        services.collection.complete(
          request.id,
          100,
          editingAllowed: () => true,
        ),
        throwsStateError,
      );
      await qaLogout(tester);
      await qaLogin(tester, 'alex@ecoquest.com', 'NuevaQA456');
      await qaWait(tester, find.byKey(const ValueKey('eco-points-balance')));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('eco-points-balance')))
            .data,
        '1000',
      );
      await qaTab(tester, 'Recompensas');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('eco-points-balance')))
            .data,
        '1000',
      );
      Navigator.of(tester.element(find.text('Mis EcoPuntos'))).pushNamed(
        AppRoutes.pointsHistory,
        arguments: const PointsHistoryArguments(allCitizens: true),
      );
      await qaSettle(tester);
      expect(
        find.text(
          'Se requieren permisos de administrador para consultar las actividades de ciudadanos.',
        ),
        findsOneWidget,
      );
      await qaTap(tester, find.byTooltip('Volver'));
      await qaTap(tester, find.text('Canjear recompensas'));
      await qaTap(tester, find.byKey(const ValueKey('redeem-reward-bag')));
      await qaTap(
        tester,
        find.byKey(const ValueKey('confirm-reward-redemption')),
      );
      expect(services.ecoPoints.summary.available, 900);
      expect(services.ecoPoints.rewards().first.stock, 14);
      final receipt = services.ecoPoints.redemptions().single;
      final replay = await services.ecoPoints.redeem(
        rewardId: receipt.rewardId!,
        expectedCost: receipt.points,
        operationId: receipt.operationId!,
      );
      expect(replay.id, receipt.id);
      expect(services.ecoPoints.redemptions().length, 1);
      await qaTap(tester, find.text('Ver historial de actividades'));
      expect(find.text('-100 EcoPuntos'), findsOneWidget);
      expect(find.text('+1000 EcoPuntos'), findsOneWidget);
      final snapshot = {
        'pid': pid,
        'available': services.ecoPoints.summary.available,
        'historical': services.ecoPoints.summary.historical,
        'stock': services.ecoPoints.rewards().first.stock,
        'request': request.id,
        'receipt': receipt.id,
        'point': point.id,
        'avatar': avatar,
        'pointPhoto': point.photoPath,
        'profileName': services.session.user!.name,
        'guideTitle': services.recyclingGuide.document.educationTitle,
      };
      await store.write('audit_snapshot', jsonEncode(snapshot));
      debugPrint('QA_SNAPSHOT:${jsonEncode(snapshot)}');
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
