import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class EcopointPhoto extends StatelessWidget {
  const EcopointPhoto({super.key, this.path, this.height = 190});
  final String? path;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: path == null || path!.isEmpty
          ? _placeholder()
          : Image.file(
              File(path!),
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              semanticLabel: 'Fotografía aportada del ecopunto',
              errorBuilder: (_, error, stackTrace) => _placeholder(),
            ),
    ),
  );

  Widget _placeholder() => ColoredBox(
    color: AppColors.softGreen,
    child: const Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.recycling_rounded, size: 48, color: AppColors.primary),
          SizedBox(height: 10),
          Flexible(
            child: Text(
              'Imagen provisional · Sin fotografía registrada',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.primary, fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}
