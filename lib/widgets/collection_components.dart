import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../theme/app_colors.dart';
import 'home_card.dart';

IconData collectionMaterialIcon(CollectionMaterial material) =>
    switch (material) {
      CollectionMaterial.plastic => Icons.local_drink_outlined,
      CollectionMaterial.paper => Icons.description_outlined,
      CollectionMaterial.cardboard => Icons.inventory_2_outlined,
      CollectionMaterial.glass => Icons.wine_bar_outlined,
      CollectionMaterial.metal => Icons.recycling_rounded,
    };

class CollectionStatusBadge extends StatelessWidget {
  const CollectionStatusBadge({super.key, required this.status});
  final CollectionStatus status;
  @override
  Widget build(BuildContext context) {
    final (background, foreground, icon) = switch (status) {
      CollectionStatus.pending => (
        const Color(0xFFFFF4D6),
        const Color(0xFF75500B),
        Icons.schedule,
      ),
      CollectionStatus.confirmed => (
        const Color(0xFFE2EFFC),
        const Color(0xFF205F95),
        Icons.event_available_outlined,
      ),
      CollectionStatus.onTheWay => (
        const Color(0xFFECE7FA),
        const Color(0xFF604791),
        Icons.local_shipping_outlined,
      ),
      CollectionStatus.completed => (
        AppColors.softGreen,
        AppColors.primary,
        Icons.check_circle_outline,
      ),
      CollectionStatus.cancelled => (
        const Color(0xFFFCE7E7),
        const Color(0xFF993E3E),
        Icons.cancel_outlined,
      ),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Wrap(
          spacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(icon, size: 16, color: foreground),
            Text(
              status.label,
              style: TextStyle(
                color: foreground,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CollectionSection extends StatelessWidget {
  const CollectionSection({
    super.key,
    required this.title,
    required this.child,
    this.icon,
  });
  final String title;
  final Widget child;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => HomeCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class CollectionInfoLine extends StatelessWidget {
  const CollectionInfoLine({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

String collectionStatusMessage(
  CollectionRequest request,
) => switch (request.status) {
  CollectionStatus.pending => 'Tu solicitud está registrada y reserva un cupo. Espera la confirmación del equipo.',
  CollectionStatus.confirmed => 'Tu recolección está confirmada. Prepara el material para el horario acordado.',
  CollectionStatus.onTheWay => 'El equipo de recolección está en camino. Mantente disponible en la dirección indicada.',
  CollectionStatus.completed => 'Recolección completada y peso validado. Los EcoPuntos demostrativos ya fueron registrados.',
  CollectionStatus.cancelled =>
    'Solicitud cancelada. Motivo: ${request.cancellationReason ?? "Sin motivo registrado"}. Puedes programar una nueva recolección.',
};
