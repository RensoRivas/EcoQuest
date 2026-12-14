import 'package:material_ui/material_ui.dart';

import '../models/eco_points.dart';
import '../models/reward.dart';
import '../routes/app_routes.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import '../widgets/eco_points_activity_card.dart';
import '../widgets/eco_points_card.dart';
import '../widgets/eco_points_settings_editor.dart';
import '../widgets/home_card.dart';
import '../widgets/home_header.dart';

class EcoPointsScreen extends StatefulWidget {
  const EcoPointsScreen({
    super.key,
    required this.onBack,
    required this.onProfile,
    required this.onEcopoints,
  });
  final VoidCallback onBack;
  final VoidCallback onProfile;
  final VoidCallback onEcopoints;
  @override
  State<EcoPointsScreen> createState() => _EcoPointsScreenState();
}

class _EcoPointsScreenState extends State<EcoPointsScreen> {
  AppServices? _services;
  bool _loading = true;
  bool _preview = false;
  String? _error;
  bool get _canEdit =>
      mounted &&
      (_services?.session.isAdmin ?? false) &&
      !_preview &&
      !_loading &&
      _error == null;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    if (_services == services) return;
    _services = services;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _services!.ecoPoints.load();
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No se pudo consultar el saldo local. Los datos guardados se conservan.';
        });
      }
    }
  }

  void _edit(EcoPointsEditSection section) {
    if (!_canEdit) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EcoPointsSettingsEditor(
        services: _services!,
        section: section,
        editingAllowed: () => _canEdit,
      ),
    );
  }

  Widget _heading(String title, {bool editable = false}) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800),
        ),
      ),
      if (editable && _canEdit)
        IconButton(
          tooltip: 'Editar contenido informativo',
          visualDensity: VisualDensity.compact,
          iconSize: 17,
          onPressed: () => _edit(EcoPointsEditSection.information),
          icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
        ),
    ],
  );
  Widget _activityStats(EcoPointsSummary summary) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: HomeCard(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Column(
                children: [
                  Icon(
                    [
                      Icons.stars_outlined,
                      Icons.verified_outlined,
                      Icons.hourglass_empty_rounded,
                    ][i],
                    size: 20,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 5),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${[summary.historical, summary.validatedActivities, summary.inProcess][i]}',
                      style: const TextStyle(
                        fontSize: 22,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      'Puntos obtenidos',
                      'Actividades validadas',
                      'Actividades en proceso',
                    ][i],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, height: 1.3),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
  Widget _body() {
    final repository = _services!.ecoPoints;
    final summary = repository.summary;
    final settings = repository.settings;
    final recent = repository
        .movements()
        .where((m) => m.request != null)
        .take(3)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EcoPointsCard(summary: summary, motivation: settings.motivation),
        const SizedBox(height: 7),
        Text(
          'Histórico: ${summary.historical} pts · Canjeados: ${summary.redeemed} pts',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, color: Color(0xFF67736C)),
        ),
        const SizedBox(height: 12),
        _heading('Mi actividad de reciclaje'),
        const SizedBox(height: 8),
        _activityStats(summary),
        const SizedBox(height: 10),
        _heading('¿Cómo obtienes puntos?', editable: true),
        const SizedBox(height: 6),
        for (var i = 0; i < settings.steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: HomeCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 27,
                    height: 27,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.softGreen,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          settings.steps[i].title,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          settings.steps[i].description,
                          style: const TextStyle(
                            fontSize: 11,
                            height: 1.3,
                            color: Color(0xFF67736C),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        _heading('Últimos puntos obtenidos'),
        const SizedBox(height: 8),
        if (recent.isEmpty)
          const HomeCard(
            padding: EdgeInsets.all(14),
            child: Column(
              children: [
                Icon(Icons.spa_outlined, size: 34, color: AppColors.primary),
                SizedBox(height: 6),
                Text(
                  'Tu próxima acción puede ser el comienzo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Cuando una recolección sea completada y validada, verás aquí tus primeros EcoPuntos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, height: 1.4),
                ),
              ],
            ),
          ),
        for (final movement in recent)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: EcoPointsActivityCard(request: movement.request!),
          ),
        const SizedBox(height: 10),
        HomeCard(
          color: AppColors.softGreen,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline,
                color: AppColors.primary,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  settings.validationMessage,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ),
              if (_canEdit)
                IconButton(
                  tooltip: 'Editar información de validación',
                  visualDensity: VisualDensity.compact,
                  iconSize: 17,
                  onPressed: () => _edit(EcoPointsEditSection.information),
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => Navigator.pushNamed(
            context,
            AppRoutes.rewardsCatalog,
            arguments: RewardsRouteArguments(citizenPreview: _preview),
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          icon: const Icon(Icons.redeem_outlined, size: 19),
          label: const Text('Canjear recompensas'),
        ),
        const SizedBox(height: 7),
        OutlinedButton(
          onPressed: () => Navigator.pushNamed(
            context,
            AppRoutes.pointsHistory,
            arguments: PointsHistoryArguments(citizenPreview: _preview),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'Ver historial completo de actividades',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ),
        ),
        if (_canEdit) ...[
          const SizedBox(height: 10),
          HomeCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Administración', style: _adminLabel),
                Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    TextButton.icon(
                      onPressed: () => _edit(EcoPointsEditSection.levels),
                      icon: const Icon(
                        Icons.workspace_premium_outlined,
                        size: 17,
                      ),
                      label: const Text(
                        'Configurar niveles',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _edit(EcoPointsEditSection.rates),
                      icon: const Icon(Icons.tune, size: 17),
                      label: const Text(
                        'Puntos por material',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: widget.onEcopoints,
                      icon: const Icon(Icons.location_on_outlined, size: 17),
                      label: const Text(
                        'Tarifas por ecopunto',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppRoutes.pointsHistory,
                        arguments: const PointsHistoryArguments(
                          allCitizens: true,
                        ),
                      ),
                      icon: const Icon(Icons.people_outline, size: 17),
                      label: const Text(
                        'Actividades de ciudadanos',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppRoutes.rewardsManagement,
                      ),
                      icon: const Icon(Icons.redeem_outlined, size: 17),
                      label: const Text(
                        'Gestión de recompensas',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        const Text(
          'Prototipo local · EcoPuntos sin valor monetario. El impacto ambiental mostrado es demostrativo.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, color: Color(0xFF67736C)),
        ),
      ],
    );
  }

  TextStyle get _adminLabel => const TextStyle(
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    fontSize: 13,
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_services!.ecoPoints, _services!.session]),
    builder: (context, _) => SingleChildScrollView(
      key: const PageStorageKey('my-eco-points'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HomeHeader(location: 'Cusco, Perú', onProfile: widget.onProfile),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Volver al inicio',
                    onPressed: widget.onBack,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          'Mis EcoPuntos',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Gamificación Sostenible · Cusco',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
              if (_services!.session.isAdmin)
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.softGreen,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _preview ? 'Vista de ciudadano' : 'Modo administrador',
                        style: _adminLabel.copyWith(fontSize: 10),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _preview = !_preview),
                      child: Text(
                        _preview
                            ? 'Volver a administrador'
                            : 'Ver como ciudadano',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 10),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_error != null)
                HomeCard(
                  child: Column(
                    children: [
                      Text(_error!),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                )
              else
                _body(),
            ],
          ),
        ),
      ),
    ),
  );
}
