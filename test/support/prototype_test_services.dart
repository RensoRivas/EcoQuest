import 'fake_session.dart';

import 'package:ecoquest/services/app_services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

class TestTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      const AssetImage('assets/images/login_banner.png');
}

AppServices testServices({bool admin = false}) {
  final services = AppServices(
    session: PrototypeSession(),
    tileProviderFactory: TestTileProvider.new,
  );
  services.session.signIn(
    admin ? 'admin@ecoquest.com' : 'alex@ecoquest.com',
    admin ? 'Admin123' : 'Ecoquest123',
  );
  return services;
}
