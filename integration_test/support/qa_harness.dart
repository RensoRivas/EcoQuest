import '../../test/support/fake_session.dart';

import 'dart:io';

import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/ecopoint_photo_service.dart';
import 'package:ecoquest/services/local_store.dart';
import 'package:ecoquest/widgets/login_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

const qaRunId = String.fromEnvironment('QA_RUN_ID');

class QaNativeStore implements LocalStore {
  final _store = PreferencesStore();
  String get prefix {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(qaRunId)) {
      throw StateError(
        'Proporciona QA_RUN_ID para aislar los datos de auditoría.',
      );
    }
    return 'ecoquest_qa_${qaRunId}_';
  }

  @override
  Future<String?> read(String key) => _store.read('$prefix$key');
  @override
  Future<void> write(String key, String value) =>
      _store.write('$prefix$key', value);
}

class QaClock {
  QaClock(this.value);
  DateTime value;
  DateTime call() => value;
}

class QaTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      const AssetImage('assets/images/login_banner.png');
}

/// Solo sustituye el selector interactivo del sistema. persist() es el servicio real.
class QaNativePhotos extends EcopointPhotoService {
  Future<String?>? _source;
  @override
  Future<String?> choose() => _source ??= _prepare();
  Future<String?> _prepare() async {
    final directory = await getTemporaryDirectory();
    final bytes = await rootBundle.load(
      'assets/images/rewards/reusable_bag.jpg',
    );
    final source = File('${directory.path}/ecoquest_qa_$qaRunId.jpg');
    await source.writeAsBytes(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    return source.path;
  }
}

AppServices qaServices(QaClock clock) => AppServices(
  session: PrototypeSession(),
  store: QaNativeStore(),
  collectionClock: clock.call,
  photos: QaNativePhotos(),
  tileProviderFactory: QaTiles.new,
);

Future<void> qaSettle(WidgetTester tester) async => tester.pumpAndSettle(
  const Duration(milliseconds: 150),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 30),
);
Future<void> qaWait(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(finder, findsWidgets);
}

Future<void> qaTap(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await qaSettle(tester);
  await qaWait(tester, finder);
  await tester.ensureVisible(finder);
  await qaSettle(tester);
  await tester.tap(finder);
  await qaSettle(tester);
}

Future<void> qaEnter(WidgetTester tester, Finder finder, String value) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await qaSettle(tester);
  await qaWait(tester, finder);
  await tester.ensureVisible(finder);
  await qaSettle(tester);
  await tester.enterText(finder, value);
  await qaSettle(tester);
}

Finder qaLoginField(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is LoginField && w.label == label),
  matching: find.byType(TextFormField),
);
Future<void> qaTab(WidgetTester tester, String label) => qaTap(
  tester,
  find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
);
Future<void> qaLogin(WidgetTester tester, String email, String password) async {
  await qaWait(tester, find.text('Iniciar sesión'));
  await qaEnter(tester, qaLoginField('Correo electrónico'), email);
  await qaEnter(tester, qaLoginField('Contraseña'), password);
  await qaTap(tester, find.text('Iniciar sesión'));
  await qaWait(tester, find.byType(NavigationBar));
}

Future<void> qaLogout(WidgetTester tester) async {
  await qaTab(tester, 'Perfil');
  await qaTap(tester, find.byKey(const ValueKey('profile-sign-out')));
  await qaWait(tester, find.text('Bienvenido a EcoQuest'));
}
