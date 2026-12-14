import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Ilustración vectorial local para el banner de solicitud.
class CollectionTruckIllustration extends StatelessWidget {
  const CollectionTruckIllustration({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Camión de recolección eléctrica',
    child: ExcludeSemantics(
      child: SizedBox(
        width: 112,
        height: 76,
        child: CustomPaint(painter: const _TruckPainter()),
      ),
    ),
  );
}

class _TruckPainter extends CustomPainter {
  const _TruckPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 112, size.height / 76);
    final paint = Paint()..isAntiAlias = true;
    canvas.drawOval(
      const Rect.fromLTWH(3, 63, 106, 8),
      paint..color = AppColors.primary.withValues(alpha: 0.10),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 15, 63, 43),
        const Radius.circular(7),
      ),
      paint..color = const Color(0xFF36885B),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(11, 20, 55, 33),
        const Radius.circular(4),
      ),
      paint..color = const Color(0xFFEDF5D8),
    );
    final cab = Path()
      ..moveTo(72, 28)
      ..lineTo(91, 28)
      ..lineTo(105, 43)
      ..lineTo(105, 59)
      ..lineTo(72, 59)
      ..close();
    canvas.drawPath(cab, paint..color = const Color(0xFF52A66E));
    final window = Path()
      ..moveTo(77, 32)
      ..lineTo(89, 32)
      ..lineTo(99, 43)
      ..lineTo(77, 43)
      ..close();
    canvas.drawPath(window, paint..color = const Color(0xFFD5EEEB));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(5, 56, 102, 6),
        const Radius.circular(2),
      ),
      paint..color = AppColors.primary,
    );
    canvas.drawRect(
      const Rect.fromLTWH(99, 48, 6, 4),
      paint..color = const Color(0xFFF4D266),
    );
    canvas.drawRect(
      const Rect.fromLTWH(77, 47, 6, 2),
      paint..color = AppColors.primary,
    );
    for (final x in [24.0, 88.0]) {
      canvas.drawCircle(
        Offset(x, 62),
        8,
        paint..color = const Color(0xFF35493E),
      );
      canvas.drawCircle(
        Offset(x, 62),
        3.5,
        paint..color = const Color(0xFFCDD8D1),
      );
    }
    final recycling = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.recycling_rounded.codePoint),
        style: TextStyle(
          fontFamily: Icons.recycling_rounded.fontFamily,
          package: Icons.recycling_rounded.fontPackage,
          color: AppColors.primary,
          fontSize: 27,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    recycling.paint(canvas, const Offset(25, 23));
    recycling.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TruckPainter oldDelegate) => false;
}
