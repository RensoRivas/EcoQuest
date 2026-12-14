import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Navegación institucional compartida por Inicio y las rutas de recompensas.
class EcoQuestNavigationBar extends StatelessWidget {
  const EcoQuestNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) => NavigationBarTheme(
    data: const NavigationBarThemeData(
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
      ),
    ),
    child: NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      backgroundColor: AppColors.card,
      indicatorColor: AppColors.softGreen,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Inicio',
        ),
        NavigationDestination(
          icon: Icon(Icons.location_on_outlined),
          label: 'Ecopuntos',
        ),
        NavigationDestination(
          icon: Icon(Icons.local_shipping_outlined),
          label: 'Recolección',
        ),
        NavigationDestination(
          icon: Icon(Icons.redeem_outlined),
          label: 'Recompensas',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          label: 'Perfil',
        ),
      ],
    ),
  );
}
