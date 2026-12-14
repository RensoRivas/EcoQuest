import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../models/eco_points.dart';
import '../theme/app_colors.dart';
import 'collection_components.dart';
import 'home_card.dart';
import 'reward_photo.dart';

class HistoryActivityCard extends StatelessWidget {
  const HistoryActivityCard({
    super.key,
    required this.movement,
    this.showOwner = false,
  });
  final EcoPointsMovement movement;
  final bool showOwner;
  @override
  Widget build(BuildContext context) {
    final request = movement.request;
    final redemption = movement.redemption;
    final rejected = request?.status == CollectionStatus.cancelled;
    final verified = request?.validated ?? false;
    final (background, foreground, status) = request == null
        ? (
            const Color(0xFFE5EEF9),
            const Color(0xFF285C8C),
            redemption?.delivered == true
                ? 'Canje entregado'
                : 'Canje · pendiente de entrega',
          )
        : rejected
        ? (const Color(0xFFFCE7E7), const Color(0xFF933F3F), 'Cancelada')
        : verified
        ? (AppColors.softGreen, AppColors.primary, 'Verificada')
        : (
            const Color(0xFFFFF4D6),
            const Color(0xFF75500B),
            request.status.label,
          );
    return HomeCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (redemption?.photoPath != null)
                SizedBox(
                  width: 48,
                  child: RewardPhoto(
                    path: redemption!.photoPath!,
                    name: redemption.title,
                    height: 48,
                    radius: 10,
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    request == null
                        ? Icons.redeem_outlined
                        : collectionMaterialIcon(request.material),
                    color: foreground,
                    size: 23,
                  ),
                ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request == null
                          ? 'Canje: ${movement.title}'
                          : 'Reciclaje de ${request.material.label.toLowerCase()}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      request?.id ?? redemption?.id ?? movement.id,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF67736C),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _line(
            Icons.calendar_today_outlined,
            collectionDateLabel(movement.date),
          ),
          if (request != null) ...[
            _line(
              Icons.location_on_outlined,
              '${request.address} · ${request.slot.sector}',
            ),
            _line(
              Icons.local_shipping_outlined,
              'Recolección · ${collectionDateLabel(request.slot.date)} · ${request.slot.timeLabel}',
            ),
            _line(
              Icons.scale_outlined,
              request.weightKg == null
                  ? 'Peso por validar'
                  : '${request.weightKg} kg verificados',
            ),
            if (rejected && request.cancellationReason != null)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  'Motivo: ${request.cancellationReason}',
                  style: TextStyle(fontSize: 11, color: foreground),
                ),
              ),
          ],
          if (showOwner)
            _line(
              Icons.person_outline,
              request?.ownerName ??
                  (redemption?.ownerName.isNotEmpty == true
                      ? redemption!.ownerName
                      : movement.ownerId),
            ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
              ),
              if (request == null || verified)
                Text(
                  '${movement.points >= 0 ? "+" : ""}${movement.points} EcoPuntos',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: foreground,
                  ),
                )
              else
                Text(
                  'Sin acreditar',
                  style: TextStyle(fontSize: 10, color: foreground),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF67736C)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              height: 1.35,
              color: Color(0xFF67736C),
            ),
          ),
        ),
      ],
    ),
  );
}
