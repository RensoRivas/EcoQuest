import 'dart:convert';

import 'package:ecoquest/services/location_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'native_media_network_test.dart' show hostSignal;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android: permiso denegado, recuperación, GPS desactivado y GPS sin Internet',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: Text('Auditoría de permisos Android')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        await Geolocator.checkPermission(),
        isIn([LocationPermission.denied, LocationPermission.deniedForever]),
      );
      debugPrint('QA_DENY_PERMISSION_WAIT');
      await expectLater(
        LocationService().currentPosition(),
        throwsA(isA<LocationFailure>()),
      );
      debugPrint('QA_PERMISSION_DENIED_HANDLED');
      await hostSignal(tester, 'grantcoarse');
      expect(await Geolocator.checkPermission(), LocationPermission.whileInUse);
      final approximate = await LocationService().currentPosition();
      expect(approximate.latitude.isFinite, isTrue);
      expect(approximate.longitude.isFinite, isTrue);
      debugPrint(
        'QA_COARSE_LOCATION:${jsonEncode({'latitude': approximate.latitude, 'longitude': approximate.longitude})}',
      );
      await hostSignal(tester, 'grantlocation');
      expect(await Geolocator.checkPermission(), LocationPermission.whileInUse);
      final granted = await LocationService().currentPosition();
      expect(granted.latitude, closeTo(-13.52, 0.01));
      debugPrint('QA_PERMISSION_GRANTED_GPS');
      await hostSignal(tester, 'disablelocation');
      await expectLater(
        LocationService().currentPosition(),
        throwsA(
          isA<LocationFailure>().having(
            (e) => e.servicesDisabled,
            'GPS desactivado',
            isTrue,
          ),
        ),
      );
      debugPrint('QA_LOCATION_DISABLED_HANDLED');
      await hostSignal(tester, 'restorelocation');
      final offline = await LocationService().currentPosition();
      expect(offline.latitude, closeTo(-13.52, 0.01));
      expect(offline.longitude, closeTo(-71.97, 0.01));
      debugPrint(
        'QA_GPS_OFFLINE:${jsonEncode({'latitude': offline.latitude, 'longitude': offline.longitude})}',
      );
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
