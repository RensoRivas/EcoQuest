import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../models/eco_points.dart';
import '../models/reward.dart';
import '../routes/app_routes.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import '../widgets/home_card.dart';
import '../widgets/reward_editor.dart';
import '../widgets/reward_photo.dart';
import '../widgets/reward_redemption_dialog.dart';
import '../widgets/rewards_balance_card.dart';
import '../widgets/rewards_page_shell.dart';

enum _RewardFilter { all, available, enoughPoints }

class RewardsCatalogScreen extends StatefulWidget {
  const RewardsCatalogScreen({
    super.key,
    this.management = false,
    this.citizenPreview = false,
  });
  final bool management;
  final bool citizenPreview;
  @override
  State<RewardsCatalogScreen> createState() => _RewardsCatalogScreenState();
}

class _RewardsCatalogScreenState extends State<RewardsCatalogScreen> {
  AppServices? _services;
  bool _loading = true;
  late bool _preview = widget.citizenPreview;
  late bool _showRedemptions = widget.management;
  _RewardFilter _filter = _RewardFilter.all;
  String? _error;
  String? _notice;
  final Set<String> _delivering = {};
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
          _error = 'No se pudo consultar el catálogo local. Los datos guardados se conservan.';
        });
      }
    }
  }

  void _edit([Reward? reward]) {
    if (!_canEdit) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RewardEditor(
        services: _services!,
        reward: reward,
        editingAllowed: () => _canEdit,
      ),
    );
  }

  Future<void> _redeem(Reward reward) async {
    final receipt = await showDialog<PointsRedemption>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          RewardRedemptionDialog(services: _services!, reward: reward),
    );
    if (receipt != null && mounted) {
      setState(
        () => _notice =
            '¡Canje exitoso!\n${receipt.id} · ${receipt.title}\nConserva este código para la entrega de tu recompensa.',
      );
    }
  }

  Future<void> _deliver(PointsRedemption receipt) async {
    if (!_canEdit || _delivering.contains(receipt.id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar entrega'),
        content: Text(
          '${receipt.id}\n${receipt.title}\n${receipt.ownerName}\nConfirma únicamente después de entregar la recompensa.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar entrega'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_canEdit) return;
    setState(() => _delivering.add(receipt.id));
    try {
      await _services!.ecoPoints.confirmDelivery(
        receipt.id,
        editingAllowed: () => _canEdit,
      );
      if (mounted) {
        setState(() => _notice = 'Entrega confirmada · ${receipt.id}');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _notice = 'No se pudo confirmar la entrega. Puedes reintentarlo.',
        );
      }
    } finally {
      if (mounted) setState(() => _delivering.remove(receipt.id));
    }
  }

  Widget _rewardCard(Reward reward, int balance) {
    final canRedeem =
        reward.active && reward.stock > 0 && balance >= reward.cost;
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: RewardPhoto(
              path: reward.photoPath,
              name: reward.name,
              radius: 0,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        reward.name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    if (_canEdit)
                      IconButton(
                        tooltip: 'Editar ${reward.name}',
                        onPressed: () => _edit(reward),
                        visualDensity: VisualDensity.compact,
                        iconSize: 16,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: AppColors.primary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  reward.description,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.35,
                    color: Color(0xFF67736C),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${reward.cost} EcoPuntos',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  !reward.active
                      ? 'Inactiva'
                      : reward.stock == 0
                      ? 'Agotada · 0 unidades'
                      : '${reward.stock} unidades disponibles',
                  style: TextStyle(
                    fontSize: 10,
                    color: reward.stock == 0 || !reward.active
                        ? const Color(0xFF9A533D)
                        : AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: ValueKey('redeem-${reward.id}'),
                  onPressed: canRedeem ? () => _redeem(reward) : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Canjear'),
                ),
                if (reward.stock > 0 && reward.active && balance < reward.cost)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Te faltan ${reward.cost - balance} puntos',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF67736C),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _redemptions() {
    final receipts = _services!.ecoPoints.redemptions(allCitizens: _canEdit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _canEdit ? 'Canjes de los ciudadanos' : 'Mis canjes',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 8),
        if (receipts.isEmpty)
          const HomeCard(child: Text('No hay canjes registrados.')),
        for (final receipt in receipts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: HomeCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (receipt.photoPath != null) ...[
                        SizedBox(
                          width: 62,
                          child: RewardPhoto(
                            path: receipt.photoPath!,
                            name: receipt.title,
                            height: 62,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              receipt.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${receipt.id}\n${collectionDateLabel(receipt.date)}\n${receipt.points} EcoPuntos',
                              style: const TextStyle(fontSize: 11, height: 1.4),
                            ),
                            if (_canEdit)
                              Text(
                                receipt.ownerName.isEmpty
                                    ? receipt.ownerId
                                    : receipt.ownerName,
                                style: const TextStyle(fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    receipt.delivered
                        ? 'Entregada · ${collectionDateLabel(receipt.deliveredAt!)}'
                        : 'Pendiente de entrega',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                      color: AppColors.primary,
                    ),
                  ),
                  if (_canEdit && !receipt.delivered)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: OutlinedButton(
                        onPressed: _delivering.contains(receipt.id)
                            ? null
                            : () => _deliver(receipt),
                        child: const Text('Confirmar entrega'),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _body() {
    if (_services!.session.user == null) {
      return const HomeCard(
        child: Text('Inicia sesión para consultar las recompensas.'),
      );
    }
    if (widget.management && !_services!.session.isAdmin) {
      return const HomeCard(
        child: Text('Esta opción requiere permisos de administrador.'),
      );
    }
    final repository = _services!.ecoPoints;
    final summary = repository.summary;
    final rewards = repository
        .rewards(asCitizen: _preview)
        .where(
          (r) => switch (_filter) {
            _RewardFilter.all => true,
            _RewardFilter.available => r.active && r.stock > 0,
            _RewardFilter.enoughPoints =>
              r.active && r.cost <= summary.available,
          },
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RewardsBalanceCard(summary: summary),
        const SizedBox(height: 12),
        if (_notice != null) ...[
          HomeCard(
            color: AppColors.softGreen,
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.check_circle_outline,
                  size: 21,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _notice!,
                    style: const TextStyle(fontSize: 12, height: 1.4),
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar aviso',
                  visualDensity: VisualDensity.compact,
                  iconSize: 17,
                  onPressed: () => setState(() => _notice = null),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (_canEdit)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              FilledButton.icon(
                key: const ValueKey('add-reward'),
                onPressed: () => _edit(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  textStyle: const TextStyle(fontSize: 12),
                ),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Agregar recompensa'),
              ),
              OutlinedButton(
                onPressed: () =>
                    setState(() => _showRedemptions = !_showRedemptions),
                child: Text(
                  _showRedemptions ? 'Ver catálogo' : 'Canjes de ciudadanos',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        if (_showRedemptions) ...[
          const SizedBox(height: 10),
          _redemptions(),
        ] else ...[
          const SizedBox(height: 6),
          const Text(
            'Explora nuestras recompensas',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 7),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in _RewardFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: ChoiceChip(
                      key: ValueKey('reward-filter-${filter.name}'),
                      label: Text(switch (filter) {
                        _RewardFilter.all => 'Todas',
                        _RewardFilter.available => 'Disponibles',
                        _RewardFilter.enoughPoints => 'Puntos suficientes',
                      }, style: const TextStyle(fontSize: 12)),
                      selected: _filter == filter,
                      selectedColor: AppColors.softGreen,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (rewards.isEmpty)
            const HomeCard(
              child: Text(
                'No hay recompensas para este filtro. Sigue reciclando para sumar EcoPuntos.',
              ),
            ),
          for (var index = 0; index < rewards.length; index += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _rewardCard(rewards[index], summary.available),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: index + 1 < rewards.length
                          ? _rewardCard(rewards[index + 1], summary.available)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 6),
        HomeCard(
          color: AppColors.softGreen,
          padding: const EdgeInsets.all(12),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.recycling_rounded, size: 25, color: AppColors.primary),
              SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recicla, acumula y gana',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Cada actividad verificada te acerca a una recompensa. El saldo se descuenta solo al confirmar un canje.',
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
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => Navigator.pushNamed(
            context,
            AppRoutes.pointsHistory,
            arguments: PointsHistoryArguments(citizenPreview: _preview),
          ),
          child: const Text(
            'Ver historial de actividades',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12),
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Productos, stock y canjes demostrativos del prototipo local. Fotografías generadas con IA.',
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
      title: widget.management ? 'Gestión de recompensas' : 'Recompensas',
      isAdmin: _services!.session.isAdmin,
      preview: _preview,
      onTogglePreview: () => setState(() {
        _preview = !_preview;
        _showRedemptions = false;
      }),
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
          : _body(),
    ),
  );
}
