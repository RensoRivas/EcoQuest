import 'package:material_ui/material_ui.dart';

import '../models/home_data.dart';
import '../theme/app_colors.dart';
import 'home_card.dart';

class EnvironmentalImpactCard extends StatelessWidget {
  const EnvironmentalImpactCard({super.key, required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context) => HomeCard(
    color: AppColors.softGreen,
    child: Row(
      children: [
        const Icon(Icons.forest_outlined, size: 32, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${data.avoidedKilograms} kg evitados',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'CO₂ reducido este mes en Cusco',
                style: TextStyle(color: AppColors.primary, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Icon(
          Icons.north_east_rounded,
          color: AppColors.primary,
          size: 22,
        ),
      ],
    ),
  );
}
