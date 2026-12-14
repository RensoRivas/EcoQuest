import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.registration = false});

  final bool registration;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Flex(
        direction: registration ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.softGreen,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.recycling_rounded,
              size: 30,
              color: AppColors.primary,
              semanticLabel: 'Reciclaje',
            ),
          ),
          SizedBox(width: registration ? 0 : 10, height: registration ? 4 : 0),
          Flexible(
            fit: FlexFit.loose,
            child: Text(
              'EcoQuest',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      SizedBox(height: registration ? 4 : 14),
      Text(
        registration
            ? 'Economía Circular Urbana'
            : 'Recicla, participa y transforma tu ciudad',
        textAlign: TextAlign.center,
      ),
    ],
  );
}
