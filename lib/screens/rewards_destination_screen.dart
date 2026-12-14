import 'package:material_ui/material_ui.dart';

import 'rewards_catalog_screen.dart';

/// Compatibilidad para las referencias anteriores al destino de recompensas.
class RewardsDestinationScreen extends StatelessWidget {
  const RewardsDestinationScreen({super.key, this.management = false});
  final bool management;
  @override
  Widget build(BuildContext context) =>
      RewardsCatalogScreen(management: management);
}
