import 'package:material_ui/material_ui.dart';

import '../core/validators.dart';
import '../theme/app_colors.dart';

class PasswordRequirements extends StatelessWidget {
  const PasswordRequirements({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 8,
    children: [
      _indicator('Mín. 8 caracteres', Validators.hasMinimumLength(password)),
      _indicator('1 Mayúscula', Validators.hasUppercase(password)),
      _indicator('1 Número', Validators.hasNumber(password)),
      _indicator('1 Minúscula', Validators.hasLowercase(password)),
      _indicator('1 Símbolo', Validators.hasSymbol(password)),
    ],
  );

  Widget _indicator(String label, bool met) => Semantics(
    label: '$label: ${met ? 'cumplido' : 'pendiente'}',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 16,
          color: met ? AppColors.primary : const Color(0xFF67736C),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: met ? AppColors.primary : const Color(0xFF67736C),
            ),
          ),
        ),
      ],
    ),
  );
}
