import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ecoquest/services/location_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

class FakeGeolocator extends GeolocatorPlatform {
  bool enabled = true;
  LocationPermission permission = LocationPermission.denied;
  LocationPermission granted = LocationPermission.denied;
  bool requested = false;
  bool located = false;
  Object? failure;
  bool neverCompletes = false;
  LocationSettings? settings;

  @override
  Future<bool> isLocationServiceEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async {
    requested = true;
    return granted;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    located = true;
    settings = locationSettings;
    if (neverCompletes) return Completer<Position>().future;
    if (failure != null) throw failure!;
    return Position(
      latitude: -13.5168,
      longitude: -71.9787,
      timestamp: DateTime.now(),
      accuracy: 10,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GeolocatorPlatform original;
  late FakeGeolocator platform;
  setUp(() {
    original = GeolocatorPlatform.instance;
    platform = FakeGeolocator();
    GeolocatorPlatform.instance = platform;
  });
  tearDown(() => GeolocatorPlatform.instance = original);

  test('No obtiene ubicación sin permiso', () async {
    await expectLater(
      LocationService().currentPosition(),
      throwsA(isA<LocationFailure>()),
    );
    expect(platform.requested, isTrue);
    expect(platform.located, isFalse);
  });
  test('Permiso permanente denegado permite sugerir Ajustes', () async {
    platform.permission = LocationPermission.deniedForever;
    await expectLater(
      LocationService().currentPosition(),
      throwsA(
        isA<LocationFailure>().having(
          (error) => error.canOpenSettings,
          'Ajustes',
          isTrue,
        ),
      ),
    );
    expect(platform.requested, isFalse);
  });
  test('Servicios desactivados se explican sin pedir permiso', () async {
    platform.enabled = false;
    await expectLater(
      LocationService().currentPosition(),
      throwsA(
        isA<LocationFailure>().having(
          (error) => error.servicesDisabled,
          'servicios',
          isTrue,
        ),
      ),
    );
    expect(platform.requested, isFalse);
  });
  test('Permiso concedido devuelve coordenadas sin persistirlas', () async {
    platform.granted = LocationPermission.whileInUse;
    final result = await LocationService().currentPosition();
    expect(result.latitude, -13.5168);
    expect(result.longitude, -71.9787);
    expect(platform.located, isTrue);
  });
  test('Android usa GPS nativo con precisión alta y plazo acotado', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    platform.permission = LocationPermission.whileInUse;
    await LocationService().currentPosition();
    final settings = platform.settings! as AndroidSettings;
    expect(settings.forceLocationManager, isTrue);
    expect(settings.accuracy, LocationAccuracy.high);
    expect(settings.timeLimit, const Duration(seconds: 20));
  });
  test(
    'Timeout devuelve un fallo recuperable sin coordenadas antiguas',
    () async {
      platform.permission = LocationPermission.whileInUse;
      platform.failure = TimeoutException('GPS sin señal');
      await expectLater(
        LocationService().currentPosition(),
        throwsA(
          isA<LocationFailure>().having(
            (e) => e.message,
            'mensaje',
            contains('a tiempo'),
          ),
        ),
      );
    },
  );
  test('Permiso revocado mientras se obtiene posición se explica', () async {
    platform.permission = LocationPermission.whileInUse;
    platform.failure = PermissionDeniedException('Revocado');
    await expectLater(
      LocationService().currentPosition(),
      throwsA(
        isA<LocationFailure>().having(
          (e) => e.canOpenSettings,
          'ajustes',
          isTrue,
        ),
      ),
    );
  });
  test('GPS desactivado durante la petición se explica', () async {
    platform.permission = LocationPermission.whileInUse;
    platform.failure = const LocationServiceDisabledException();
    await expectLater(
      LocationService().currentPosition(),
      throwsA(
        isA<LocationFailure>().having((e) => e.servicesDisabled, 'GPS', isTrue),
      ),
    );
  });
  test('Error nativo se convierte en mensaje recuperable', () async {
    platform.permission = LocationPermission.whileInUse;
    platform.failure = PlatformException(code: 'unavailable');
    await expectLater(
      LocationService().currentPosition(),
      throwsA(isA<LocationFailure>()),
    );
  });
  testWidgets(
    'Una petición nativa sin respuesta termina tras el plazo máximo',
    (tester) async {
      platform.permission = LocationPermission.whileInUse;
      platform.neverCompletes = true;
      final result = expectLater(
        LocationService().currentPosition(),
        throwsA(isA<LocationFailure>()),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 21));
      await result;
    },
  );
}
