import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../models/eco_points.dart';
import '../theme/app_colors.dart';
import 'collection_components.dart';
import 'home_card.dart';

class EcoPointsActivityCard extends StatelessWidget {
  const EcoPointsActivityCard({
    super.key,
    required this.request,
    this.showOwner = false,
  });
  final CollectionRequest request;
  final bool showOwner;
  @override
  Widget build(BuildContext context) => HomeCard(
    padding: const EdgeInsets.all(12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.softGreen,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            collectionMaterialIcon(request.material),
            color: AppColors.primary,
            size: 22,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reciclaje de ${request.material.label.toLowerCase()}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${collectionDateLabel(request.validatedAt ?? request.createdAt)}\nRecolección · ${request.slot.sector} · ${request.id}',
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.4,
                  color: Color(0xFF67736C),
                ),
              ),
              if (showOwner)
                Text(request.ownerName, style: const TextStyle(fontSize: 11)),
              const SizedBox(height: 5),
              Wrap(
                spacing: 8,
                runSpacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    request.validated ? '✓ Validada' : request.status.label,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (request.validated)
                    Text(
                      '+${request.awardedPoints} EcoPuntos',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class EcoPointsDebitCard extends StatelessWidget {
  const EcoPointsDebitCard({super.key, required this.movement});
  final EcoPointsMovement movement;
  @override
  Widget build(BuildContext context) => HomeCard(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        const Icon(Icons.redeem_outlined, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            '${movement.title}\n${collectionDateLabel(movement.date)}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        Text(
          '${movement.points} pts',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
