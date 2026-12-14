import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationFailure implements Exception {
  const LocationFailure(
    this.message, {
    this.canOpenSettings = false,
    this.servicesDisabled = false,
  });
  final String message;
  final bool canOpenSettings;
  final bool servicesDisabled;
}

class LocationService {
  Future<LatLng> currentPosition() async {
    try {
      return await _currentPosition();
    } on TimeoutException {
      throw const LocationFailure(
        'No se pudo obtener tu ubicación a tiempo. Inténtalo otra vez.',
      );
    } on PermissionDeniedException {
      throw const LocationFailure(
        'No otorgaste permiso de ubicación. Puedes habilitarlo en Ajustes.',
        canOpenSettings: true,
      );
    } on LocationServiceDisabledException {
      throw const LocationFailure(
        'Activa la ubicación del dispositivo para encontrarte en el mapa.',
        servicesDisabled: true,
      );
    } on PlatformException {
      throw const LocationFailure(
        'No se pudo acceder a la ubicación. Revisa los permisos e inténtalo otra vez.',
      );
    }
  }

  Future<LatLng> _currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationFailure(
        'Activa la ubicación del dispositivo para encontrarte en el mapa.',
        servicesDisabled: true,
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        'El permiso de ubicación está bloqueado. Puedes habilitarlo en Ajustes.',
        canOpenSettings: true,
      );
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw const LocationFailure(
        'No otorgaste permiso de ubicación. Puedes seguir explorando Cusco.',
      );
    }
    // El proveedor combinado de Google puede esperar por precisión de red o
    // mostrar un diálogo externo aun con permiso y GPS activos. LocationManager
    // obtiene GPS en primer plano también sin Google Play Services o Internet.
    const limit = Duration(seconds: 20);
    final settings = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            forceLocationManager: true,
            accuracy: LocationAccuracy.high,
            timeLimit: limit,
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: limit,
          );
    final position = await Geolocator.getCurrentPosition(
      locationSettings: settings,
    ).timeout(limit);
    return LatLng(position.latitude, position.longitude);
  }

  Future<bool> openAppSettings() => Geolocator.openAppSettings();
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  double distanceMeters(LatLng from, LatLng to) => const Distance()(from, to);
}
