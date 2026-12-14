import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../models/eco_points.dart';
import '../models/reward.dart';
import '../routes/app_routes.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import '../widgets/history_activity_card.dart';
import '../widgets/home_card.dart';
import '../widgets/rewards_balance_card.dart';
import '../widgets/rewards_page_shell.dart';

enum _ActivityFilter { all, pending, verified, rejected, redemptions }

class EcoPointsHistoryScreen extends StatefulWidget {
  const EcoPointsHistoryScreen({
    super.key,
    this.allCitizens = false,
    this.citizenPreview = false,
  });
  final bool allCitizens;
  final bool citizenPreview;
  @override
  State<EcoPointsHistoryScreen> createState() => _EcoPointsHistoryScreenState();
}

class _EcoPointsHistoryScreenState extends State<EcoPointsHistoryScreen> {
  AppServices? _services;
  bool _loading = true;
  String? _error;
  late bool _preview = widget.citizenPreview;
  _ActivityFilter _filter = _ActivityFilter.all;
  DateTime? _period;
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
          _error = 'No se pudo leer el historial local.';
        });
      }
    }
  }

  Future<void> _selectPeriod(List<EcoPointsMovement> entries) async {
    final now = _services!.collection.now();
    final years = {
      for (var year = now.year - 5; year <= now.year + 1; year++) year,
      for (final movement in entries) movement.date.year,
      if (_period != null) _period!.year,
    }.toList()..sort((a, b) => b.compareTo(a));
    final choice = await showDialog<_HistoryPeriodChoice>(
      context: context,
      builder: (_) =>
          _HistoryPeriodDialog(initial: _period ?? now, years: years),
    );
    if (choice != null && mounted) setState(() => _period = choice.period);
  }

  Widget _history() {
    if (widget.allCitizens && !_services!.session.isAdmin) {
      return const HomeCard(
        child: Text(
          'Se requieren permisos de administrador para consultar las actividades de ciudadanos.',
        ),
      );
    }
    if (_services!.session.user == null) {
      return const HomeCard(
        child: Text('Inicia sesión para consultar tus actividades.'),
      );
    }
    final repository = _services!.ecoPoints;
    final all = widget.allCitizens && !_preview && _services!.session.isAdmin;
    final entries =
        [
          ...repository.movements(allCitizens: all),
          for (final request in repository.activities(allCitizens: all))
            if (!request.validated)
              EcoPointsMovement(
                id: 'activity:${request.id}',
                ownerId: request.ownerId,
                title: request.material.label,
                date: request.createdAt,
                points: 0,
                request: request,
              ),
        ]..sort((a, b) {
          final result = b.date.compareTo(a.date);
          return result == 0 ? b.id.compareTo(a.id) : result;
        });
    final filtered = entries.where((movement) {
      if (_period != null &&
          (movement.date.year != _period!.year ||
              movement.date.month != _period!.month)) {
        return false;
      }
      return switch (_filter) {
        _ActivityFilter.all => true,
        _ActivityFilter.pending =>
          movement.request != null &&
              [
                CollectionStatus.pending,
                CollectionStatus.confirmed,
                CollectionStatus.onTheWay,
              ].contains(movement.request!.status),
        _ActivityFilter.verified => movement.request?.validated ?? false,
        _ActivityFilter.rejected =>
          movement.request?.status == CollectionStatus.cancelled,
        _ActivityFilter.redemptions => movement.request == null,
      };
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RewardsBalanceCard(summary: repository.summary, history: true),
        const SizedBox(height: 12),
        if (all)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Actividades de todos los ciudadanos · El saldo superior corresponde a tu cuenta.',
              style: TextStyle(fontSize: 11, color: AppColors.primary),
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in _ActivityFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: ValueKey('history-filter-${filter.name}'),
                    label: Text(switch (filter) {
                      _ActivityFilter.all => 'Todas',
                      _ActivityFilter.pending => 'Pendientes',
                      _ActivityFilter.verified => 'Verificadas',
                      _ActivityFilter.rejected => 'Rechazadas / canceladas',
                      _ActivityFilter.redemptions => 'Canjes',
                    }, style: const TextStyle(fontSize: 11)),
                    selected: _filter == filter,
                    selectedColor: AppColors.softGreen,
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                '${filtered.length} ${filtered.length == 1 ? "registro encontrado" : "registros encontrados"}',
                style: const TextStyle(fontSize: 11, color: Color(0xFF67736C)),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: OutlinedButton.icon(
                key: const ValueKey('history-period-picker'),
                onPressed: () => _selectPeriod(entries),
                icon: const Icon(Icons.calendar_month_outlined, size: 16),
                label: Text(
                  _period == null
                      ? 'Mes y año'
                      : '${collectionMonths[_period!.month - 1]} ${_period!.year}',
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          const HomeCard(
            child: Column(
              children: [
                Icon(Icons.history_rounded, size: 34, color: AppColors.primary),
                SizedBox(height: 8),
                Text(
                  'No hay actividades para mostrar.',
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 4),
                Text(
                  'Prueba otro mes o filtro. Cada actividad registrada tendrá aquí su seguimiento.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, height: 1.4),
                ),
              ],
            ),
          ),
        for (final movement in filtered)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: HistoryActivityCard(movement: movement, showOwner: all),
          ),
        const SizedBox(height: 5),
        HomeCard(
          color: AppColors.softGreen,
          padding: const EdgeInsets.all(12),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.eco_outlined, color: AppColors.primary, size: 25),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cada acción cuenta',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        fontSize: 13,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Tu constancia transforma nuestro entorno. Sigue reciclando y sumando por un Cusco más limpio.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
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
            minimumSize: const Size.fromHeight(44),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          icon: const Icon(Icons.redeem_outlined, size: 18),
          label: const Text('Ver mis recompensas'),
        ),
        const SizedBox(height: 8),
        const Text(
          'Registros locales del prototipo. Solo las actividades completadas y validadas acreditan puntos; los canjes descuentan el saldo disponible.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, color: Color(0xFF67736C)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_services!.ecoPoints, _services!.session]),
    builder: (context, _) => RewardsPageShell(
      title: 'Historial de actividades',
      isAdmin: _services!.session.isAdmin,
      preview: _preview,
      onTogglePreview: () => setState(() => _preview = !_preview),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? HomeCard(
              child: Column(
                children: [
                  Text(_error!),
                  TextButton(onPressed: _load, child: const Text('Reintentar')),
                ],
              ),
            )
          : _history(),
    ),
  );
}

class _HistoryPeriodChoice {
  const _HistoryPeriodChoice(this.period);
  final DateTime? period;
}

class _HistoryPeriodDialog extends StatefulWidget {
  const _HistoryPeriodDialog({required this.initial, required this.years});
  final DateTime initial;
  final List<int> years;
  @override
  State<_HistoryPeriodDialog> createState() => _HistoryPeriodDialogState();
}

class _HistoryPeriodDialogState extends State<_HistoryPeriodDialog> {
  late int _month = widget.initial.month;
  late int _year = widget.initial.year;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Seleccionar mes y año'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<int>(
          initialValue: _month,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Mes'),
          items: [
            for (var month = 1; month <= 12; month++)
              DropdownMenuItem(
                value: month,
                child: Text(collectionMonths[month - 1]),
              ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _month = value);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: _year,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Año'),
          items: [
            for (final year in widget.years)
              DropdownMenuItem(value: year, child: Text('$year')),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _year = value);
          },
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () =>
            Navigator.pop(context, const _HistoryPeriodChoice(null)),
        child: const Text('Todos'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(
          context,
          _HistoryPeriodChoice(DateTime(_year, _month)),
        ),
        child: const Text('Aplicar'),
      ),
    ],
  );
}
