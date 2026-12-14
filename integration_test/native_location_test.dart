import 'dart:convert';

import 'package:ecoquest/services/location_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android: ubicación real del complemento con coordenadas simuladas del emulador',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: Text('Auditoría GPS de EcoQuest')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(await Geolocator.isLocationServiceEnabled(), isTrue);
      expect(
        await Geolocator.checkPermission(),
        isIn([LocationPermission.whileInUse, LocationPermission.always]),
      );
      final point = await LocationService().currentPosition();
      expect(point.latitude, closeTo(-13.52, 0.01));
      expect(point.longitude, closeTo(-71.97, 0.01));
      debugPrint(
        'QA_NATIVE_GPS:${jsonEncode({'latitude': point.latitude, 'longitude': point.longitude, 'source': 'Android emulator location provider'})}',
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
