import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.photoPath,
    this.size = 64,
  });
  final String name;
  final String? photoPath;
  final double size;
  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2);
    final value = parts
        .map((p) => String.fromCharCode(p.runes.first).toUpperCase())
        .join();
    return value.isEmpty ? '?' : value;
  }

  Widget _fallback() => ColoredBox(
    color: AppColors.softGreen,
    child: Center(
      child: Text(
        _initials,
        style: TextStyle(
          color: AppColors.primary,
          fontSize: size * 0.34,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Avatar de $name',
    image: photoPath != null,
    excludeSemantics: true,
    child: SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: photoPath == null
            ? _fallback()
            : Image.file(
                File(photoPath!),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _fallback(),
              ),
      ),
    ),
  );
}
