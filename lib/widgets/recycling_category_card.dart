import 'package:material_ui/material_ui.dart';

import '../models/recycling_guide.dart';
import '../theme/app_colors.dart';

class RecyclingCategoryCard extends StatelessWidget {
  const RecyclingCategoryCard({
    super.key,
    required this.guide,
    required this.selected,
    required this.onTap,
  });
  final RecyclingGuide guide;
  final bool selected;
  final VoidCallback onTap;

  static IconData iconFor(GuideMaterial material) => switch (material) {
    GuideMaterial.plastic => Icons.local_drink_outlined,
    GuideMaterial.paper => Icons.description_outlined,
    GuideMaterial.cardboard => Icons.inventory_2_outlined,
    GuideMaterial.glass => Icons.wine_bar_outlined,
    GuideMaterial.metal => Icons.recycling_rounded,
  };

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '${guide.name}. ${guide.summary}. Explorar',
    onTap: onTap,
    excludeSemantics: true,
    child: Material(
      color: selected ? AppColors.softGreen : AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? AppColors.primary : const Color(0xFFDFE5E1),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(
                    iconFor(guide.material),
                    size: 28,
                    color: AppColors.primary,
                  ),
                  if (selected)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Activo',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                guide.name,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(guide.summary, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 10),
              const Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Explorar',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.primary,
                    size: 14,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
