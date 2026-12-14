import 'package:material_ui/material_ui.dart';

import '../models/ecopoint.dart';
import '../theme/app_colors.dart';
import 'home_card.dart';

class EcopointCard extends StatelessWidget {
  const EcopointCard({
    super.key,
    required this.point,
    required this.favorite,
    required this.onFavorite,
    required this.onDetails,
    this.distanceMeters,
    this.onEdit,
    this.onDelete,
  });
  final Ecopoint point;
  final bool favorite;
  final VoidCallback onFavorite;
  final VoidCallback onDetails;
  final double? distanceMeters;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => HomeCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                point.name,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: favorite ? 'Quitar de favoritos' : 'Agregar a favoritos',
              onPressed: onFavorite,
              icon: Icon(
                favorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        Text(point.address, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            Text(
              point.isActive ? 'Activo' : 'Inactivo',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (point.isDemonstrative)
              const Text('Datos simulados', style: TextStyle(fontSize: 12)),
            if (distanceMeters != null)
              Text(
                'Aprox. ${(distanceMeters! / 1000).toStringAsFixed(1)} km en línea recta',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: point.acceptedMaterials
              .map(
                (material) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.softGreen,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    material.label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onDetails,
          icon: const Icon(Icons.info_outline_rounded),
          label: const Text('Ver información'),
        ),
        if (onEdit != null || onDelete != null)
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              if (onEdit != null)
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar'),
                ),
              if (onDelete != null)
                TextButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Eliminar'),
                ),
            ],
          ),
      ],
    ),
  );
}
