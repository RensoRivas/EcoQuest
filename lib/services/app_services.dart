import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import 'ecopoint_repository.dart';
import 'local_store.dart';
import 'location_service.dart';
import 'prototype_session.dart';
import 'supabase_session.dart';
import 'auth_backend.dart';
import 'auth_callback.dart';
import 'secure_auth_storage.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'ecopoint_photo_service.dart';
import 'ecopoint_share_service.dart';
import 'recycling_guide_repository.dart';
import 'collection_repository.dart';
import 'eco_points_repository.dart';
import 'profile_repository.dart';

class AppServices {
  AppServices({
    PrototypeSession? session,
    LocalStore? store,
    LocationService? location,
    EcopointPhotoService? photos,
    EcopointShareService? sharing,
    DateTime Function()? collectionClock,
    this.tileProviderFactory,
  }) : session =
           session ??
           SupabaseSession(
             backend: SupabaseAuthBackend(Supabase.instance.client),
             callback: AuthCallback(),
             setupStore: const SecureAuthStorage(),
           ),
       location = location ?? LocationService(),
       photos = photos ?? EcopointPhotoService(),
       sharing = sharing ?? EcopointShareService() {
    ecopoints = EcopointRepository(
      session: this.session,
      store: store ?? PreferencesStore(),
    );
    recyclingGuide = RecyclingGuideRepository(
      session: this.session,
      store: store ?? PreferencesStore(),
    );
    collection = CollectionRepository(
      session: this.session,
      store: store ?? PreferencesStore(),
      now: collectionClock,
    );
    ecoPoints = EcoPointsRepository(
      session: this.session,
      store: store ?? PreferencesStore(),
      collection: collection,
    );
    profiles = ProfileRepository(
      session: this.session,
      store: store ?? PreferencesStore(),
    );
  }
  static AppServices? _instance;
  static AppServices get instance => _instance ??= AppServices();
  static set instance(AppServices value) => _instance = value;
  final PrototypeSession session;
  final LocationService location;
  final EcopointPhotoService photos;
  final EcopointShareService sharing;
  final TileProvider Function()? tileProviderFactory;
  late final EcopointRepository ecopoints;
  late final RecyclingGuideRepository recyclingGuide;
  late final CollectionRepository collection;
  late final EcoPointsRepository ecoPoints;
  late final ProfileRepository profiles;
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});
  final AppServices services;
  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()?.services ??
      AppServices.instance;

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}
