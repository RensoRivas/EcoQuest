import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class RewardPhoto extends StatelessWidget {
  const RewardPhoto({
    super.key,
    required this.path,
    required this.name,
    this.height,
    this.radius = 14,
  });
  final String path;
  final String name;
  final double? height;
  final double radius;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: path.startsWith('assets/')
          ? Image.asset(
              path,
              fit: BoxFit.cover,
              semanticLabel: 'Fotografía de $name',
              filterQuality: FilterQuality.high,
              errorBuilder: (_, _, _) => _missing(),
            )
          : Image.file(
              File(path),
              fit: BoxFit.cover,
              semanticLabel: 'Fotografía de $name',
              filterQuality: FilterQuality.high,
              errorBuilder: (_, _, _) => _missing(),
            ),
    ),
  );
  Widget _missing() => const ColoredBox(
    color: AppColors.background,
    child: Center(
      child: Padding(
        padding: EdgeInsets.all(8),
        child: Text(
          'No se pudo cargar la fotografía',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11),
        ),
      ),
    ),
  );
}
