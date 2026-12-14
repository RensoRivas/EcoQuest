import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'native_media_network_test.dart' show verifyPhoto;
import 'support/qa_harness.dart' show QaNativeStore;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android: foto elegida en galería persiste y se muestra al reiniciar',
    (tester) async {
      final raw = await QaNativeStore().read('native_photo');
      expect(raw, isNotNull);
      final path = (jsonDecode(raw!) as Map<String, dynamic>)['path'] as String;
      expect(await File(path).exists(), isTrue);
      await verifyPhoto(tester, path);
      debugPrint(
        'QA_GALLERY_RESTART:${jsonEncode({'path': path, 'decoded': true, 'bytes': await File(path).length()})}',
      );
      expect(tester.takeException(), isNull);
    },
  );
}
