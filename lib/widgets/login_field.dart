import 'package:material_ui/material_ui.dart';

class LoginField extends StatelessWidget {
  const LoginField({
    super.key,
    required this.label,
    required this.controller,
    required this.icon,
    required this.validator,
    this.hintText,
    this.labelHint,
    this.compact = false,
    this.obscureText = false,
    this.suffixIcon,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  final String label;
  final String? hintText;
  final String? labelHint;
  final bool compact;
  final TextEditingController controller;
  final IconData icon;
  final FormFieldValidator<String> validator;
  final bool obscureText;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        runSpacing: 4,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (labelHint != null)
            Text(labelHint!, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
      SizedBox(height: compact ? 4 : 8),
      Semantics(
        label: label,
        child: TextFormField(
          controller: controller,
          validator: validator,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          obscureText: obscureText,
          keyboardType: keyboardType,
          autofillHints: autofillHints,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          autocorrect: false,
          enableSuggestions: !obscureText,
          decoration: InputDecoration(
            isDense: compact,
            contentPadding: compact
                ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                : null,
            hintText: hintText,
            prefixIcon: Icon(icon),
            suffixIcon: suffixIcon,
            errorMaxLines: 3,
          ),
        ),
      ),
    ],
  );
}
