import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/prototype_session.dart';
import 'profile_password_dialog.dart';

class AuthNavigation extends StatefulWidget {
  const AuthNavigation({
    super.key,
    required this.session,
    required this.navigatorKey,
    required this.messengerKey,
    required this.child,
  });
  final PrototypeSession session;
  final GlobalKey<NavigatorState> navigatorKey;
  final GlobalKey<ScaffoldMessengerState> messengerKey;
  final Widget child;
  @override
  State<AuthNavigation> createState() => _AuthNavigationState();
}

class _AuthNavigationState extends State<AuthNavigation>
    with WidgetsBindingObserver {
  String? _destination, _lastError;
  int _revision = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.session.addListener(_changed);
    _changed();
  }

  @override
  void didUpdateWidget(covariant AuthNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_changed);
      widget.session.addListener(_changed);
      _destination = null;
      _lastError = null;
      _changed();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.session.restore().catchError((Object _) {}));
    }
  }

  void _changed() {
    final revision = ++_revision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || revision != _revision) return;
      final session = widget.session;
      if (session.loading) return;
      final target = session.user == null
          ? '/'
          : session.requiresPasswordSetup
          ? '/auth/nueva-contrasena'
          : '/inicio';
      // Preserve unrelated routes while the account/state is unchanged.
      final signature = '${session.user?.id}:$target';
      if (_destination != signature) {
        final first = _destination == null;
        _destination = signature;
        if (!(first && target == '/')) {
          widget.navigatorKey.currentState?.pushNamedAndRemoveUntil(
            target,
            (_) => false,
          );
        }
      }
      if (session.error != null && session.error != _lastError) {
        _lastError = session.error;
        widget.messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(session.error!)),
        );
      }
    });
    // The listener can run during route construction; rebuilding is deferred.
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (widget.session.loading)
        const Positioned.fill(
          child: ColoredBox(
            color: Color(0xFFF5F8F3),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
    ],
  );
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.session.removeListener(_changed);
    super.dispose();
  }
}

class PasswordSetupScreen extends StatelessWidget {
  const PasswordSetupScreen({super.key, required this.session});
  final PrototypeSession session;
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ProfilePasswordDialog(
            session: session,
            userId: session.user?.id ?? '',
            setup: true,
          ),
        ),
      ),
    ),
  );
}
