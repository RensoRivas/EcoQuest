import 'package:material_ui/material_ui.dart';

import '../models/home_data.dart';
import '../theme/app_colors.dart';
import 'home_card.dart';

class DailyTipCard extends StatelessWidget {
  const DailyTipCard({
    super.key,
    required this.data,
    required this.isUseful,
    required this.onToggleUseful,
  });

  final HomeData data;
  final bool isUseful;
  final VoidCallback onToggleUseful;

  @override
  Widget build(BuildContext context) => HomeCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.softGreen,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.eco_outlined, color: AppColors.primary, size: 22),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'CONSEJO DEL DÍA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          data.tipTitle,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          data.tipDescription,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.5),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                data.tipSource,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontSize: 11),
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              toggled: isUseful,
              child: TextButton.icon(
                onPressed: onToggleUseful,
                icon: Icon(
                  isUseful
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 18,
                ),
                label: const Text('Útil'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
