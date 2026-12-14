import 'package:material_ui/material_ui.dart';

import '../models/eco_points.dart';
import '../theme/app_colors.dart';

class RewardsBalanceCard extends StatelessWidget {
  const RewardsBalanceCard({
    super.key,
    required this.summary,
    this.history = false,
  });
  final EcoPointsSummary summary;
  final bool history;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: ColoredBox(
      color: AppColors.primary,
      child: Stack(
        children: [
          const Positioned(
            right: -8,
            top: 12,
            child: Icon(Icons.eco_rounded, size: 115, color: Color(0x1FFFFFFF)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    history
                        ? 'Tu participación transforma Cusco'
                        : 'Tus acciones tienen recompensa',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${summary.available}',
                        key: const ValueKey('eco-points-balance'),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        'EcoPuntos disponibles',
                        style: TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                  Text(
                    summary.level.name,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.softGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (history) ...[
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Color(0x33FFFFFF)),
                    const SizedBox(height: 9),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '${summary.validatedActivities}\nActividades verificadas',
                            style: const TextStyle(fontSize: 11, height: 1.4),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${summary.inProcess}\nActividades pendientes',
                            style: const TextStyle(fontSize: 11, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Elige una recompensa y sigue cuidando nuestro entorno.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: AppColors.softGreen,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
