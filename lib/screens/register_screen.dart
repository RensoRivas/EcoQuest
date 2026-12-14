import 'package:material_ui/material_ui.dart';

import '../core/validators.dart';
import '../services/auth_errors.dart';
import '../routes/app_routes.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import '../widgets/brand_header.dart';
import '../widgets/login_field.dart';
import '../widgets/password_requirements.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _hidePassword = true;
  bool _submitting = false;
  bool _hideConfirmation = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _returnToLogin() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    }
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await AppScope.of(context).session.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
      return;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Si el registro procede, recibirás un correo para confirmar tu cuenta. Abre el enlace en este dispositivo.',
          ),
        ),
      );
  }

  Widget _visibilityButton({required bool confirmation}) {
    final hidden = confirmation ? _hideConfirmation : _hidePassword;
    final field = confirmation ? 'confirmación de contraseña' : 'contraseña';
    return IconButton(
      tooltip: '${hidden ? 'Mostrar' : 'Ocultar'} $field',
      onPressed: () => setState(() {
        if (confirmation) {
          _hideConfirmation = !_hideConfirmation;
        } else {
          _hidePassword = !_hidePassword;
        }
      }),
      icon: Icon(
        hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Volver al inicio de sesión',
                      onPressed: _returnToLogin,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.card,
                        foregroundColor: AppColors.primary,
                        shape: const CircleBorder(),
                      ),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.softGreen,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Flexible(
                                child: Text(
                                  'Cusco Circular',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 60),
                  ],
                ),
                const SizedBox(height: 8),
                const BrandHeader(registration: true),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Crea tu cuenta',
                          textAlign: TextAlign.left,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Únete a EcoQuest y contribuye a un Cusco más sostenible',
                          textAlign: TextAlign.left,
                        ),
                        const SizedBox(height: 14),
                        LoginField(
                          compact: true,
                          label: 'Nombres y apellidos',
                          labelHint: 'Requerido',
                          hintText: 'Ej. Ana María Quispe',
                          controller: _name,
                          icon: Icons.person_outline_rounded,
                          validator: Validators.fullName,
                          keyboardType: TextInputType.name,
                        ),
                        const SizedBox(height: 10),
                        LoginField(
                          compact: true,
                          label: 'Correo electrónico',
                          hintText: 'correo@ejemplo.com',
                          controller: _email,
                          icon: Icons.mail_outline_rounded,
                          validator: Validators.email,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 10),
                        LoginField(
                          compact: true,
                          label: 'Contraseña',
                          controller: _password,
                          icon: Icons.lock_outline_rounded,
                          validator: Validators.registerPassword,
                          obscureText: _hidePassword,
                          suffixIcon: _visibilityButton(confirmation: false),
                        ),
                        const SizedBox(height: 8),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _password,
                          builder: (context, value, child) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              PasswordRequirements(password: value.text),
                              const SizedBox(height: 10),
                              LoginField(
                                compact: true,
                                label: 'Confirmar contraseña',
                                controller: _confirmation,
                                icon: Icons.lock_outline_rounded,
                                validator: (confirmation) =>
                                    Validators.confirmPassword(
                                      confirmation,
                                      value.text,
                                    ),
                                obscureText: _hideConfirmation,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submit(),
                                suffixIcon: _visibilityButton(
                                  confirmation: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _submitting ? null : _submit,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Crear cuenta',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Icon(Icons.arrow_forward_rounded, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('¿Ya tienes una cuenta?'),
                    TextButton(
                      onPressed: _returnToLogin,
                      child: const Text(
                        'Inicia sesión',
                        style: TextStyle(decoration: TextDecoration.underline),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.softGreen,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.eco_outlined,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Por un Cusco limpio y sustentable',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
