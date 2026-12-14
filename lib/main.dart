import 'package:material_ui/material_ui.dart';

import 'routes/app_routes.dart';
import 'theme/app_theme.dart';
import 'services/app_services.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'services/auth_config.dart';
import 'services/auth_callback.dart';
import 'services/auth_backend.dart';
import 'services/secure_auth_storage.dart';
import 'services/supabase_session.dart';
import 'widgets/auth_navigation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (!AuthConfig.publicKey.startsWith('sb_publishable_')) {
      throw StateError('Clave pública no válida.');
    }
    final callback = AuthCallback();
    const storage = SecureAuthStorage();
    await Supabase.initialize(
      url: AuthConfig.url,
      publishableKey: AuthConfig.publicKey,
      debug: false,
      authOptions: FlutterAuthClientOptions(
        localStorage: storage,
        pkceAsyncStorage: const SecurePkceStorage(),
        detectSessionInUriPredicate: callback.accepts,
      ),
    );
    final session = SupabaseSession(
      backend: SupabaseAuthBackend(Supabase.instance.client),
      callback: callback,
      setupStore: storage,
    );
    AppServices.instance = AppServices(session: session);
    runApp(const EcoQuestApp());
    // Session restoration failures remain visible and fail closed.
    await session.restore().catchError((Object _) {});
  } catch (_) {
    runApp(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'No se pudo iniciar la conexión segura con EcoQuest.',
                  ),
                  TextButton(onPressed: main, child: const Text('Reintentar')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EcoQuestApp extends StatelessWidget {
  const EcoQuestApp({super.key, this.services});
  final AppServices? services;
  static final _navigatorKey = GlobalKey<NavigatorState>();
  static final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context) => AppScope(
    services: services ?? AppServices.instance,
    child: MaterialApp(
      title: 'EcoQuest',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: AppRoutes.login,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      builder: (context, child) => AuthNavigation(
        session: (services ?? AppServices.instance).session,
        navigatorKey: _navigatorKey,
        messengerKey: _messengerKey,
        child: child!,
      ),
      routes: AppRoutes.routes,
    ),
  );
}
