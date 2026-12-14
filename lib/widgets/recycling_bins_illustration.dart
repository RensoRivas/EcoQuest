import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Ilustración local de contenedores; no necesita imágenes ni acceso a la red.
class RecyclingBinsIllustration extends StatelessWidget {
  const RecyclingBinsIllustration({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Contenedores de reciclaje de colores',
    image: true,
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final color in [
            const Color(0xFF4687C7),
            const Color(0xFFE5B63D),
            const Color(0xFF5C9561),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 7,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    width: 34,
                    height: 48,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(6),
                      ),
                    ),
                    child: const Icon(
                      Icons.recycling_rounded,
                      color: AppColors.card,
                      size: 23,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
