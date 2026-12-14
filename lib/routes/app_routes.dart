import 'package:material_ui/material_ui.dart';

import '../screens/login_screen.dart';
import '../screens/register_screen.dart';
import '../screens/home_screen.dart';
import '../services/app_services.dart';
import '../models/eco_points.dart';
import '../models/home_data.dart';
import '../models/reward.dart';
import '../screens/eco_points_history_screen.dart';
import '../screens/rewards_catalog_screen.dart';
import '../widgets/auth_navigation.dart';

abstract final class AppRoutes {
  static const login = '/';
  static const register = '/registro';
  static const home = '/inicio';
  static const pointsHistory = '/ecopuntos/actividades';
  static const rewardsCatalog = '/recompensas/catalogo';
  static const rewardsManagement = '/recompensas/gestion';
  static final Map<String, WidgetBuilder> routes = {
    login: (_) => const LoginScreen(),
    register: (_) => const RegisterScreen(),
    '/auth/nueva-contrasena': (context) =>
        PasswordSetupScreen(session: AppScope.of(context).session),
    home: (context) {
      if (AppScope.of(context).session.user == null) return const LoginScreen();
      final args = ModalRoute.of(context)?.settings.arguments;
      return HomeScreen(
        initialIndex: args is HomeTabArguments ? args.index : 0,
      );
    },
    pointsHistory: (context) {
      if (AppScope.of(context).session.user == null) return const LoginScreen();
      final args = ModalRoute.of(context)?.settings.arguments;
      return EcoPointsHistoryScreen(
        allCitizens: args is PointsHistoryArguments && args.allCitizens,
        citizenPreview: args is PointsHistoryArguments && args.citizenPreview,
      );
    },
    rewardsCatalog: (context) {
      if (AppScope.of(context).session.user == null) return const LoginScreen();
      final args = ModalRoute.of(context)?.settings.arguments;
      return RewardsCatalogScreen(
        citizenPreview: args is RewardsRouteArguments && args.citizenPreview,
      );
    },
    rewardsManagement: (context) => AppScope.of(context).session.user == null
        ? const LoginScreen()
        : const RewardsCatalogScreen(management: true),
  };
}
