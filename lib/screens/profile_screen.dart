import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/app_user.dart';
import '../models/collection.dart';
import '../models/eco_points.dart';
import '../routes/app_routes.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import '../widgets/home_card.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/profile_editor.dart';
import '../widgets/profile_password_dialog.dart';
import '../services/auth_errors.dart';

/// Contenido del destino Perfil; Home conserva la navegación inferior existente.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onHome});
  final VoidCallback onHome;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  AppServices? _services;
  String? _owner;
  bool _profileLoading = true;
  bool _metricsLoading = true;
  String? _profileError;
  String? _metricsError;
  String? _notice;
  bool get _canEdit =>
      !_profileLoading &&
      _profileError == null &&
      _services!.session.user != null;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    if (_services == services) return;
    _services?.session.removeListener(_sessionChanged);
    _services = services;
    _owner = services.session.user?.id;
    services.session.addListener(_sessionChanged);
    unawaited(_loadProfile());
    unawaited(_loadMetrics());
  }

  void _sessionChanged() {
    if (!mounted || _owner == _services!.session.user?.id) return;
    setState(() {
      _owner = _services!.session.user?.id;
      _notice = null;
    });
    unawaited(_loadProfile());
    unawaited(_loadMetrics());
  }

  @override
  void dispose() {
    _services?.session.removeListener(_sessionChanged);
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final services = _services!;
    final userId = services.session.user?.id;
    if (userId == null) return;
    setState(() {
      _profileLoading = true;
      _profileError = null;
    });
    try {
      await services.profiles.restoreCurrent();
      if (mounted &&
          _services == services &&
          services.session.user?.id == userId) {
        setState(() => _profileLoading = false);
      }
    } catch (_) {
      if (mounted &&
          _services == services &&
          services.session.user?.id == userId) {
        setState(() {
          _profileLoading = false;
          _profileError = 'No se pudo recuperar el perfil guardado. Los datos locales se conservan.';
        });
      }
    }
  }

  Future<void> _loadMetrics() async {
    final services = _services!;
    final user = services.session.user;
    if (user == null) return;
    setState(() {
      _metricsLoading = true;
      _metricsError = null;
    });
    try {
      await Future.wait([
        services.ecoPoints.load(),
        if (user.isAdmin) services.ecopoints.load(),
        if (user.isAdmin) services.collection.load(),
      ]);
      if (mounted &&
          _services == services &&
          services.session.user?.id == user.id) {
        setState(() => _metricsLoading = false);
      }
    } catch (_) {
      if (mounted &&
          _services == services &&
          services.session.user?.id == user.id) {
        setState(() {
          _metricsLoading = false;
          _metricsError = 'No se pudieron consultar los indicadores locales.';
        });
      }
    }
  }

  EcoPointsSummary? get _summary {
    if (_metricsLoading || _metricsError != null) return null;
    try {
      return _services!.ecoPoints.summary;
    } catch (_) {
      return null;
    }
  }

  Future<void> _editProfile(AppUser user) async {
    if (!_canEdit || _services!.session.user?.id != user.id) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProfileEditor(services: _services!, user: user),
    );
    if (saved == true && mounted && _services!.session.user?.id == user.id) {
      setState(
        () => _notice = 'Nombre y fotografía actualizados en este dispositivo.',
      );
    }
  }

  Future<void> _changePassword(AppUser user) async {
    if (_services!.session.user?.id != user.id) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          ProfilePasswordDialog(session: _services!.session, userId: user.id),
    );
    if (saved == true && mounted && _services!.session.user?.id == user.id) {
      setState(() => _notice = 'Contraseña actualizada correctamente.');
    }
  }

  Future<void> _signOut() async {
    try {
      await _services!.session.signOut();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
      }
    }
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  String _dateTime(DateTime utc) {
    final lima = utc.toUtc().subtract(const Duration(hours: 5));
    return '${collectionDateLabel(lima)} · ${collectionTimeLabel(lima.hour * 60 + lima.minute)}';
  }

  Widget _badge(String text, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Wrap(
      spacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(icon, size: 13, color: AppColors.softGreen),
        Text(
          text,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ],
    ),
  );
  Widget _identity(AppUser user) => HomeCard(
    color: AppColors.primary,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProfileAvatar(name: user.name, photoPath: user.photoPath),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    user.email,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      color: AppColors.softGreen,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(Icons.circle, size: 7, color: AppColors.softGreen),
                      Text(
                        'Cuenta activa · Prototipo',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.softGreen,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Editar perfil',
              onPressed: _canEdit ? () => _editProfile(user) : null,
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: const Icon(Icons.edit_outlined, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 7,
          runSpacing: 6,
          children: [
            _badge(
              'Rol: ${user.isAdmin ? "Administrador" : "Ciudadano"}',
              user.isAdmin
                  ? Icons.admin_panel_settings_outlined
                  : Icons.person_outline_rounded,
            ),
            _badge(
              _metricsLoading
                  ? 'Consultando nivel…'
                  : _summary == null
                  ? 'Nivel no disponible'
                  : _summary!.level.name,
              Icons.workspace_premium_outlined,
            ),
          ],
        ),
      ],
    ),
  );
  Widget _stat(String value, String label, IconData icon) => HomeCard(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primary, size: 23),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            height: 1.3,
            color: Color(0xFF67736C),
          ),
        ),
      ],
    ),
  );
  Widget _statistics(AppUser user) {
    final unavailable =
        _metricsLoading || _metricsError != null || _summary == null;
    final points = unavailable ? '—' : '${_summary!.available}';
    final validated = unavailable ? '—' : '${_summary!.validatedActivities}';
    final ecopoints = unavailable
        ? '—'
        : '${_services!.ecopoints.points.length}';
    final pending = unavailable
        ? '—'
        : '${_services!.collection.visibleRequests().where((r) => r.status == CollectionStatus.pending).length}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: user.isAdmin
                    ? _stat(
                        ecopoints,
                        'Ecopuntos registrados',
                        Icons.location_on_outlined,
                      )
                    : _stat(
                        points,
                        'EcoPuntos disponibles',
                        Icons.stars_outlined,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: user.isAdmin
                    ? _stat(
                        pending,
                        'Solicitudes pendientes',
                        Icons.receipt_long_outlined,
                      )
                    : _stat(
                        validated,
                        'Actividades validadas',
                        Icons.verified_outlined,
                      ),
              ),
            ],
          ),
        ),
        if (_metricsLoading)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: LinearProgressIndicator(),
          ),
        if (!_metricsLoading && (_metricsError != null || _summary == null))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _metricsError ?? 'No se pudo consultar el saldo local.',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                TextButton(
                  onPressed: _loadMetrics,
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        if (user.isAdmin)
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Text(
              'Indicadores del registro local; los ecopuntos pueden incluir datos demostrativos.',
              style: TextStyle(fontSize: 10, color: Color(0xFF67736C)),
            ),
          ),
      ],
    );
  }

  Widget _sectionTitle(String text, IconData icon, {Widget? action}) => Row(
    children: [
      Icon(icon, color: AppColors.primary, size: 19),
      const SizedBox(width: 7),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      ?action,
    ],
  );
  Widget _detail(String label, String value, {IconData? trailing}) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 10, color: Color(0xFF67736C)),
              ),
              const SizedBox(height: 3),
              Text(value, style: const TextStyle(fontSize: 12, height: 1.3)),
            ],
          ),
        ),
        if (trailing != null)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Icon(trailing, size: 15, color: const Color(0xFF67736C)),
          ),
      ],
    ),
  );
  Widget _personal(AppUser user) => HomeCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          'Información personal',
          Icons.person_outline_rounded,
          action: IconButton(
            tooltip: 'Editar información personal',
            onPressed: _canEdit ? () => _editProfile(user) : null,
            visualDensity: VisualDensity.compact,
            iconSize: 17,
            icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
          ),
        ),
        _detail('Nombre y apellidos', user.name),
        _detail('Correo electrónico', user.email, trailing: Icons.lock_outline),
        _detail(
          'Tipo de cuenta',
          user.isAdmin ? 'Cuenta administrativa' : 'Cuenta ciudadana',
          trailing: Icons.lock_outline,
        ),
        const SizedBox(height: 8),
        const Text(
          'El tipo de cuenta y el rol no pueden modificarse desde el perfil.',
          style: TextStyle(fontSize: 10, color: Color(0xFF67736C)),
        ),
      ],
    ),
  );
  Widget _security(AppUser user) => HomeCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('Sesión y acceso', Icons.lock_outline_rounded),
        _detail(
          'Estado de sesión',
          'Sesión activa en este dispositivo',
          trailing: Icons.check_circle_outline,
        ),
        if (_services!.session.startedAt != null)
          _detail(
            'Inicio de sesión · hora de Cusco',
            _dateTime(_services!.session.startedAt!),
          ),
        if (_services!.session.passwordChangedAt != null)
          _detail(
            'Último cambio de contraseña',
            _dateTime(_services!.session.passwordChangedAt!),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _changePassword(user),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(40),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          icon: const Icon(Icons.lock_reset_rounded, size: 18),
          label: const Text('Cambiar contraseña'),
        ),
        const SizedBox(height: 6),
        const Text(
          'La contraseña se actualiza en tu cuenta de EcoQuest.',
          style: TextStyle(fontSize: 10, height: 1.3, color: Color(0xFF67736C)),
        ),
      ],
    ),
  );
  Widget _permissions(AppUser user) {
    final permissions = user.isAdmin
        ? [
            'Administrar ecopuntos, guía de reciclaje y recolecciones.',
            'Validar solicitudes, pesos y EcoPuntos.',
            'Configurar niveles, tarifas y recompensas.',
            'Consultar actividades de ciudadanos y confirmar entregas.',
          ]
        : [
            'Consultar ecopuntos y guía de reciclaje.',
            'Solicitar recolecciones y consultar tus propios registros.',
            'Consultar tus EcoPuntos y canjear recompensas.',
            'Editar tu nombre, fotografía y contraseña.',
          ];
    return HomeCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(
            user.isAdmin ? 'Permisos administrativos' : 'Permisos de acceso',
            Icons.admin_panel_settings_outlined,
          ),
          const SizedBox(height: 3),
          for (final permission in permissions)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 15,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      permission,
                      style: const TextStyle(fontSize: 11, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          if (!user.isAdmin)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Sin acceso a la administración de datos de otras cuentas.',
                style: TextStyle(fontSize: 10, color: Color(0xFF67736C)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    final user = _services!.session.user;
    if (user == null) {
      return HomeCard(
        child: Column(
          children: [
            const Text('Inicia sesión para consultar tu perfil.'),
            TextButton(
              onPressed: () =>
                  Navigator.of(context)
                      .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false),
              child: const Text('Ir al acceso'),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _identity(user),
        const SizedBox(height: 10),
        if (_profileLoading)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: LinearProgressIndicator(),
          ),
        if (_profileError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: HomeCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_profileError!, style: const TextStyle(fontSize: 11)),
                  TextButton(
                    onPressed: _loadProfile,
                    child: const Text('Reintentar perfil'),
                  ),
                ],
              ),
            ),
          ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: HomeCard(
              color: AppColors.softGreen,
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    color: AppColors.primary,
                    size: 18,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _notice!,
                      style: const TextStyle(fontSize: 11, height: 1.3),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar aviso',
                    visualDensity: VisualDensity.compact,
                    iconSize: 16,
                    onPressed: () => setState(() => _notice = null),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          ),
        _statistics(user),
        const SizedBox(height: 10),
        _personal(user),
        const SizedBox(height: 10),
        _security(user),
        const SizedBox(height: 10),
        _permissions(user),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const ValueKey('profile-sign-out'),
          onPressed: _signOut,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          icon: const Icon(Icons.logout_rounded, size: 18),
          label: const Text('Cerrar sesión'),
        ),
        const SizedBox(height: 8),
        const Text(
          'Nombre y foto se guardan en este dispositivo. La autenticación y la contraseña se gestionan con Supabase.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, height: 1.3, color: Color(0xFF67736C)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _services!.session,
      _services!.profiles,
      _services!.ecoPoints,
      _services!.ecopoints,
      _services!.collection,
    ]),
    builder: (context, _) => SingleChildScrollView(
      key: const PageStorageKey('user-profile'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.recycling_rounded,
                    size: 26,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 7),
                  const Expanded(
                    child: Text(
                      'EcoQuest',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Volver al inicio',
                    onPressed: widget.onHome,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.home_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Perfil',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 10),
              _body(),
            ],
          ),
        ),
      ),
    ),
  );
}
