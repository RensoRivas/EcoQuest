import 'package:material_ui/material_ui.dart';

import '../models/eco_points.dart';
import '../models/reward.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import 'reward_photo.dart';

class RewardRedemptionDialog extends StatefulWidget {
  const RewardRedemptionDialog({
    super.key,
    required this.services,
    required this.reward,
  });
  final AppServices services;
  final Reward reward;
  @override
  State<RewardRedemptionDialog> createState() => _RewardRedemptionDialogState();
}

class _RewardRedemptionDialogState extends State<RewardRedemptionDialog> {
  static int _counter = 0;
  late final String? _owner;
  late final String _operation;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _owner = widget.services.session.user?.id;
    _operation =
        'redeem-${DateTime.now().microsecondsSinceEpoch}-${_counter++}';
  }

  Future<void> _confirm() async {
    if (_saving ||
        _owner == null ||
        _owner != widget.services.session.user?.id) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final PointsRedemption receipt = await widget.services.ecoPoints.redeem(
        rewardId: widget.reward.id,
        expectedCost: widget.reward.cost,
        operationId: _operation,
      );
      if (mounted) Navigator.pop(context, receipt);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is StateError
              ? error.message.toString()
              : 'No se pudo registrar el canje. Puedes reintentarlo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.services.ecoPoints,
    builder: (context, _) {
      final repository = widget.services.ecoPoints;
      final reward = repository
          .rewards(asCitizen: true)
          .where((r) => r.id == widget.reward.id)
          .firstOrNull;
      final balance = repository.summary.available;
      final allowed =
          _owner != null &&
          _owner == widget.services.session.user?.id &&
          reward != null &&
          reward.stock > 0 &&
          reward.cost == widget.reward.cost &&
          balance >= widget.reward.cost;
      return PopScope(
        canPop: !_saving,
        child: AlertDialog(
          title: const Text('Confirmar canje'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RewardPhoto(
                    path: widget.reward.photoPath,
                    name: widget.reward.name,
                    height: 160,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.reward.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.reward.description,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Costo: ${widget.reward.cost} EcoPuntos\nSaldo actual: $balance EcoPuntos\nSaldo restante: ${balance >= widget.reward.cost ? balance - widget.reward.cost : 0} EcoPuntos',
                    style: const TextStyle(fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'El canje es demostrativo y queda pendiente de entrega hasta la confirmación del administrador.',
                    style: TextStyle(fontSize: 11),
                  ),
                  if (!allowed)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Revisa tu sesión, saldo y la disponibilidad actual de esta recompensa.',
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (_saving) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: _saving ? null : () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const ValueKey('confirm-reward-redemption'),
              onPressed: _saving || !allowed ? null : _confirm,
              child: const Text('Confirmar canje'),
            ),
          ],
        ),
      );
    },
  );
}
