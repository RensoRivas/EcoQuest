import 'dart:convert';
import 'dart:io';

import 'package:ecoquest/main.dart';
import 'package:ecoquest/models/collection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/qa_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android: datos y fotografías persisten tras reiniciar el proceso',
    (tester) async {
      final store = QaNativeStore();
      final raw = await store.read('audit_snapshot');
      expect(
        raw,
        isNotNull,
        reason:
            'Ejecuta primero ecoquest_flow_test.dart con el mismo QA_RUN_ID.',
      );
      final snapshot = jsonDecode(raw!) as Map<String, dynamic>;
      expect(
        pid,
        isNot(snapshot['pid']),
        reason: 'La comprobación requiere un proceso Android nuevo.',
      );
      final clock = QaClock(collectionNow());
      final services = qaServices(clock);
      expect(
        services.session.signIn('registro.$qaRunId@qa.test', 'RegistroQA123'),
        isFalse,
      );
      expect(
        services.session.signIn('alex@ecoquest.com', 'NuevaQA456'),
        isFalse,
      );
      await tester.pumpWidget(EcoQuestApp(services: services));
      await qaSettle(tester);
      await qaLogin(tester, 'alex@ecoquest.com', 'Ecoquest123');
      await Future.wait([
        services.ecoPoints.load(),
        services.ecopoints.load(),
        services.recyclingGuide.load(),
        services.profiles.restoreCurrent(),
      ]);
      await qaSettle(tester);
      expect(services.session.user!.name, 'Ciudadano QA');
      expect(services.session.isAdmin, isFalse);
      expect(services.ecoPoints.summary.available, 900);
      expect(services.ecoPoints.summary.historical, 1000);
      expect(services.ecoPoints.rewards().first.stock, 14);
      expect(services.ecoPoints.redemptions().single.id, snapshot['receipt']);
      expect(
        services.collection.visibleRequests().single.status,
        CollectionStatus.completed,
      );
      expect(services.collection.visibleRequests().single.weightKg, 100);
      final point = services.ecopoints.findById(snapshot['point'] as String)!;
      expect(point.name, 'Punto QA editado');
      expect(point.latitude, -13.52);
      expect(point.longitude, -71.97);
      expect(await services.ecopoints.favorites(), contains(point.id));
      expect(
        services.recyclingGuide.document.educationTitle,
        'Educación QA persistente',
      );
      expect(services.session.user!.photoPath, snapshot['avatar']);
      for (final path in [
        snapshot['avatar'] as String,
        snapshot['pointPhoto'] as String,
      ]) {
        final file = File(path);
        expect(await file.exists(), isTrue);
        final bytes = await file.readAsBytes();
        expect(bytes.length, greaterThan(10000));
        expect(bytes.take(3), [255, 216, 255]);
      }
      await qaWait(tester, find.byKey(const ValueKey('eco-points-balance')));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('eco-points-balance')))
            .data,
        '900',
      );
      await qaTab(tester, 'Perfil');
      expect(find.text('Rol: Ciudadano'), findsOneWidget);
      final restoredName = services.session.user!.name;
      await qaLogout(tester);
      expect(services.session.user, isNull);
      debugPrint(
        'QA_RESTART_PROOF:${jsonEncode({'firstPid': snapshot['pid'], 'newPid': pid, 'available': 900, 'stock': 14, 'photosExist': true, 'profile': restoredName, 'simulationCredentialsReset': true})}',
      );
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
