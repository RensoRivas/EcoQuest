import 'package:material_ui/material_ui.dart';

class LoginBanner extends StatelessWidget {
  const LoginBanner({super.key});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Image.asset(
      'assets/images/login_banner.png',
      width: double.infinity,
      height: 140,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Ilustración ambiental de EcoQuest',
    ),
  );
}
