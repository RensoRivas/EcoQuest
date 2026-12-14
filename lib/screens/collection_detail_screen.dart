import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../services/collection_repository.dart';
import '../theme/app_colors.dart';
import '../widgets/collection_components.dart';
import '../widgets/home_card.dart';

class CollectionDetailScreen extends StatelessWidget {
  const CollectionDetailScreen({
    super.key,
    required this.request,
    required this.canEdit,
    required this.repository,
  });
  final CollectionRequest request;
  final bool Function() canEdit;
  final CollectionRepository repository;

  Future<void> _action(BuildContext context, CollectionStatus status) =>
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _CollectionActionDialog(
          request: request,
          target: status,
          repository: repository,
          canEdit: canEdit,
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      HomeCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              request.id,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 10),
            CollectionStatusBadge(status: request.status),
            const SizedBox(height: 10),
            Text(collectionStatusMessage(request)),
            const Divider(height: 24),
            CollectionInfoLine(
              icon: collectionMaterialIcon(request.material),
              text: request.material.label,
            ),
            CollectionInfoLine(
              icon: Icons.person_outline,
              text: request.ownerName,
            ),
            CollectionInfoLine(
              icon: Icons.location_on_outlined,
              text: '${request.address}\nSector: ${request.slot.sector}',
            ),
            if (request.latitude != null)
              CollectionInfoLine(
                icon: Icons.my_location,
                text:
                    'Ubicación: ${request.latitude!.toStringAsFixed(5)}, ${request.longitude!.toStringAsFixed(5)}',
              ),
            CollectionInfoLine(
              icon: Icons.calendar_today_outlined,
              text: collectionDateLabel(request.slot.date),
            ),
            CollectionInfoLine(
              icon: Icons.schedule,
              text: '${request.slot.timeLabel} · Hora de Cusco',
            ),
            CollectionInfoLine(
              icon: Icons.receipt_long_outlined,
              text: 'Registrada el ${collectionDateLabel(request.createdAt)}',
            ),
            if (request.validated) ...[
              const Divider(height: 24),
              Text(
                '${request.weightKg} kg · +${request.awardedPoints} EcoPuntos',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Validado el ${collectionDateLabel(request.validatedAt!)}. Asignación única, guardada en el historial local del prototipo.',
              ),
            ],
          ],
        ),
      ),
      if (canEdit() &&
          request.status != CollectionStatus.completed &&
          request.status != CollectionStatus.cancelled) ...[
        const SizedBox(height: 14),
        CollectionSection(
          title: 'Gestión de la solicitud',
          icon: Icons.admin_panel_settings_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (request.status == CollectionStatus.pending)
                FilledButton(
                  onPressed: () => _action(context, CollectionStatus.confirmed),
                  child: const Text('Confirmar solicitud'),
                ),
              if (request.status == CollectionStatus.confirmed)
                FilledButton(
                  onPressed: () => _action(context, CollectionStatus.onTheWay),
                  child: const Text('Marcar En camino'),
                ),
              if (request.status == CollectionStatus.onTheWay)
                FilledButton(
                  onPressed: () => _action(context, CollectionStatus.completed),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Completar y validar peso',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => _action(context, CollectionStatus.cancelled),
                child: const Text('Cancelar solicitud'),
              ),
              const SizedBox(height: 10),
              Text(
                'Tarifa simulada para ${request.material.label.toLowerCase()}: ${repository.pointsPerKg(request.material)} EcoPuntos/kg. Los puntos solo se asignan al completar y validar el peso real.',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

class _CollectionActionDialog extends StatefulWidget {
  const _CollectionActionDialog({
    required this.request,
    required this.target,
    required this.repository,
    required this.canEdit,
  });
  final CollectionRequest request;
  final CollectionStatus target;
  final CollectionRepository repository;
  final bool Function() canEdit;
  @override
  State<_CollectionActionDialog> createState() =>
      _CollectionActionDialogState();
}

class _CollectionActionDialogState extends State<_CollectionActionDialog> {
  final _form = GlobalKey<FormState>();
  final _input = TextEditingController();
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !widget.canEdit() || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.target == CollectionStatus.completed) {
        await widget.repository.complete(
          widget.request.id,
          double.parse(_input.text.trim().replaceAll(',', '.')),
          editingAllowed: widget.canEdit,
        );
      } else {
        await widget.repository.changeStatus(
          widget.request.id,
          widget.target,
          cancellationReason: widget.target == CollectionStatus.cancelled
              ? _input.text
              : null,
          editingAllowed: widget.canEdit,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is StateError
              ? error.message.toString()
              : 'No se pudo guardar. Puedes reintentarlo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository.session,
    builder: (context, _) => PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          widget.target == CollectionStatus.completed
              ? 'Validar recolección'
              : widget.target == CollectionStatus.cancelled
              ? 'Cancelar solicitud'
              : 'Actualizar estado',
        ),
        content: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${widget.request.id} · ${widget.target.label}'),
                const SizedBox(height: 12),
                if (widget.target == CollectionStatus.completed) ...[
                  Text(
                    'Registra el peso real. Se asignarán ${widget.repository.pointsPerKg(widget.request.material)} EcoPuntos demostrativos por kg, redondeados al entero más cercano. Solo se permite validar desde el horario de recolección.',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('collection-weight'),
                    controller: _input,
                    enabled: !_saving && widget.canEdit(),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Peso real (kg)',
                    ),
                    validator: (text) {
                      final weight = double.tryParse(
                        (text ?? '').trim().replaceAll(',', '.'),
                      );
                      return weight == null ||
                              !weight.isFinite ||
                              weight <= 0 ||
                              weight > 10000
                          ? 'Ingresa un peso mayor que 0 y hasta 10 000 kg'
                          : null;
                    },
                  ),
                ],
                if (widget.target == CollectionStatus.cancelled)
                  TextFormField(
                    key: const ValueKey('collection-cancel-reason'),
                    controller: _input,
                    enabled: !_saving && widget.canEdit(),
                    maxLines: 3,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      labelText: 'Motivo de cancelación',
                    ),
                    validator: (text) => (text ?? '').trim().isEmpty
                        ? 'Indica el motivo de cancelación'
                        : null,
                  ),
                if (!widget.canEdit())
                  const Text(
                    'Ya no tienes permiso para administrar solicitudes.',
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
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
            child: const Text('Volver'),
          ),
          TextButton(
            onPressed: _saving || !widget.canEdit() ? null : _save,
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}
