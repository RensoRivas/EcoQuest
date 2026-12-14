import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../services/collection_repository.dart';
import '../theme/app_colors.dart';
import '../widgets/collection_components.dart';
import '../widgets/home_card.dart';

class CollectionRequestsScreen extends StatefulWidget {
  const CollectionRequestsScreen({
    super.key,
    required this.repository,
    required this.asCitizen,
    required this.onNew,
    required this.onDetail,
  });
  final CollectionRepository repository;
  final bool asCitizen;
  final VoidCallback onNew;
  final ValueChanged<String> onDetail;
  @override
  State<CollectionRequestsScreen> createState() =>
      _CollectionRequestsScreenState();
}

class _CollectionRequestsScreenState extends State<CollectionRequestsScreen> {
  CollectionStatus? _status;
  CollectionMaterial? _material;
  DateTime? _date;
  bool get _admin => widget.repository.session.isAdmin && !widget.asCitizen;
  @override
  Widget build(BuildContext context) {
    final requests = widget.repository.visibleRequests(
      asCitizen: widget.asCitizen,
    );
    final filtered = requests
        .where(
          (r) =>
              (_status == null || r.status == _status) &&
              (!_admin || _material == null || r.material == _material) &&
              (!_admin ||
                  _date == null ||
                  collectionDateKey(r.slot.date) == collectionDateKey(_date!)),
        )
        .toList();
    final points = requests
        .where((r) => r.validated)
        .fold(0, (sum, r) => sum + r.awardedPoints!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final status in [
                CollectionStatus.pending,
                CollectionStatus.onTheWay,
                CollectionStatus.completed,
                CollectionStatus.cancelled,
              ])
                SizedBox(
                  width: (constraints.maxWidth - 10) / 2,
                  child: HomeCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${requests.where((r) => r.status == status).length}',
                          style: const TextStyle(
                            fontSize: 26,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(switch (status) {
                          CollectionStatus.pending => 'Pendientes',
                          CollectionStatus.onTheWay => 'En camino',
                          CollectionStatus.completed => 'Completadas',
                          _ => 'Canceladas',
                        }, style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HomeCard(
          color: AppColors.softGreen,
          child: Text(
            '$points EcoPuntos validados · Prototipo\nSolo se contabilizan recolecciones completadas y validadas.',
            style: const TextStyle(color: AppColors.primary, fontSize: 13),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          _admin ? 'Todas las solicitudes' : 'Historial de solicitudes',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Todas'),
              selected: _status == null,
              onSelected: (_) => setState(() => _status = null),
            ),
            for (final status in CollectionStatus.values)
              ChoiceChip(
                key: ValueKey('collection-filter-${status.name}'),
                label: Text(
                  status == CollectionStatus.pending
                      ? 'Pendientes'
                      : status.label,
                ),
                selected: _status == status,
                selectedColor: AppColors.softGreen,
                onSelected: (_) => setState(() => _status = status),
              ),
          ],
        ),
        if (_admin) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<CollectionMaterial>(
            initialValue: _material,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Material'),
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('Todos los materiales'),
              ),
              for (final material in CollectionMaterial.values)
                DropdownMenuItem(value: material, child: Text(material.label)),
            ],
            onChanged: (value) => setState(() => _material = value),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _date ?? widget.repository.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(widget.repository.now().year + 10),
                  );
                  if (date != null && mounted) setState(() => _date = date);
                },
                icon: const Icon(Icons.date_range_outlined),
                label: Text(
                  _date == null
                      ? 'Filtrar por fecha'
                      : collectionDateLabel(_date!),
                ),
              ),
              if (_date != null)
                TextButton(
                  onPressed: () => setState(() => _date = null),
                  child: const Text('Quitar fecha'),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          const HomeCard(
            child: Column(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 42,
                  color: AppColors.primary,
                ),
                SizedBox(height: 8),
                Text(
                  'No hay solicitudes para mostrar.',
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 6),
                Text(
                  'Crea una nueva solicitud o ajusta los filtros.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        for (final request in filtered) ...[
          CollectionRequestCard(
            request: request,
            showOwner: _admin,
            onDetail: () => widget.onDetail(request.id),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        FilledButton.icon(
          onPressed: widget.onNew,
          icon: const Icon(Icons.add),
          label: const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Nueva solicitud'),
          ),
        ),
      ],
    );
  }
}

class CollectionRequestCard extends StatelessWidget {
  const CollectionRequestCard({
    super.key,
    required this.request,
    required this.showOwner,
    required this.onDetail,
  });
  final CollectionRequest request;
  final bool showOwner;
  final VoidCallback onDetail;
  @override
  Widget build(BuildContext context) => HomeCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                request.id,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Icon(
              collectionMaterialIcon(request.material),
              color: AppColors.primary,
            ),
          ],
        ),
        const SizedBox(height: 8),
        CollectionStatusBadge(status: request.status),
        if (showOwner)
          CollectionInfoLine(
            icon: Icons.person_outline,
            text: request.ownerName,
          ),
        CollectionInfoLine(
          icon: collectionMaterialIcon(request.material),
          text: request.material.label,
        ),
        CollectionInfoLine(
          icon: Icons.location_on_outlined,
          text: '${request.address}\n${request.slot.sector}',
        ),
        CollectionInfoLine(
          icon: Icons.calendar_today_outlined,
          text: collectionDateLabel(request.slot.date),
        ),
        CollectionInfoLine(icon: Icons.schedule, text: request.slot.timeLabel),
        const SizedBox(height: 12),
        Text(
          collectionStatusMessage(request),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (request.validated)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '+${request.awardedPoints} EcoPuntos · ${request.weightKg} kg validados',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onDetail, child: const Text('Ver detalle')),
      ],
    ),
  );
}
