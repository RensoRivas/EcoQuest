import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Diagnóstico Android: proveedor combinado frente a GPS nativo', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pumpAndSettle();
    final report = <String, Object?>{
      'enabled': await Geolocator.isLocationServiceEnabled(),
      'permission': (await Geolocator.checkPermission()).name,
    };
    try {
      final fused = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      report['fused'] = [fused.latitude, fused.longitude];
    } on TimeoutException {
      report['fused'] = 'timeout';
    } catch (error) {
      report['fused'] = error.toString();
    }
    debugPrint('QA_GPS_BASELINE:${jsonEncode(report)}');
    final watch = Stopwatch()..start();
    final direct = await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(
        forceLocationManager: true,
        accuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 20),
      ),
    );
    expect(direct.latitude, closeTo(-13.52, 0.01));
    expect(direct.longitude, closeTo(-71.97, 0.01));
    debugPrint(
      'QA_GPS_NATIVE:${jsonEncode({'latitude': direct.latitude, 'longitude': direct.longitude, 'milliseconds': watch.elapsedMilliseconds, 'accuracy': direct.accuracy})}',
    );
  });
}
