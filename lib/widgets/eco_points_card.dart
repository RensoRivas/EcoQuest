import 'package:material_ui/material_ui.dart';

import '../models/eco_points.dart';
import '../theme/app_colors.dart';

class EcoPointsCard extends StatelessWidget {
  const EcoPointsCard({
    super.key,
    required this.summary,
    this.onRewards,
    this.motivation,
  });
  final EcoPointsSummary summary;
  final VoidCallback? onRewards;
  final String? motivation;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: ColoredBox(
      color: AppColors.primary,
      child: Stack(
        children: [
          Positioned(right: -35, top: -55, child: _circle(170)),
          Positioned(right: 35, bottom: -80, child: _circle(140)),
          const Positioned(
            right: 20,
            top: 55,
            child: Icon(Icons.eco_outlined, size: 72, color: Color(0x2274D89C)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        onRewards == null
                            ? 'Saldo disponible'
                            : 'Mis EcoPuntos',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          summary.level.name,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${summary.available}',
                        key: const ValueKey('eco-points-balance'),
                        style: const TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const Text('EcoPuntos', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    motivation ?? '+${summary.weeklyPoints} esta semana',
                    style: const TextStyle(
                      color: AppColors.softGreen,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    summary.nextLevel == null
                        ? '¡Alcanzaste el nivel más alto!'
                        : 'Próximo nivel: ${summary.nextLevel!.name}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  const SizedBox(height: 5),
                  LinearProgressIndicator(
                    value: summary.progress,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(8),
                    color: AppColors.softGreen,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    semanticsLabel:
                        'Progreso de nivel basado en puntos históricos',
                  ),
                  const SizedBox(height: 5),
                  Text(
                    summary.nextLevel == null
                        ? '${summary.historical} puntos históricos'
                        : '${summary.historical}/${summary.nextLevel!.minimumPoints} puntos históricos',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.softGreen,
                    ),
                  ),
                  if (motivation != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.forest_outlined,
                          color: AppColors.softGreen,
                          size: 19,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Impacto estimado · demostrativo\n${summary.weightKg.toStringAsFixed(1)} kg recuperados en actividades validadas del prototipo.',
                            style: const TextStyle(
                              fontSize: 10,
                              height: 1.35,
                              color: AppColors.softGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (onRewards != null) ...[
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: onRewards,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primary,
                        minimumSize: const Size.fromHeight(42),
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.redeem_outlined, size: 18),
                          SizedBox(width: 8),
                          Expanded(child: Text('Ver recompensas')),
                          Icon(Icons.arrow_forward_rounded, size: 17),
                        ],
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
  Widget _circle(double size) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        shape: BoxShape.circle,
      ),
    ),
  );
}
