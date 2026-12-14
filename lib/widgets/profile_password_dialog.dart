import 'package:material_ui/material_ui.dart';

import '../core/validators.dart';
import '../services/prototype_session.dart';
import 'login_field.dart';
import 'password_requirements.dart';
import '../services/auth_errors.dart';

class ProfilePasswordDialog extends StatefulWidget {
  const ProfilePasswordDialog({
    super.key,
    required this.session,
    required this.userId,
    this.setup = false,
  });
  final PrototypeSession session;
  final String userId;
  final bool setup;
  @override
  State<ProfilePasswordDialog> createState() => _ProfilePasswordDialogState();
}

class _ProfilePasswordDialogState extends State<ProfilePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirmation = TextEditingController();
  final _nonce = TextEditingController();
  bool _needsNonce = false;
  final _hidden = [true, true, true];
  bool _saving = false;
  String? _error;
  bool get _allowed => widget.session.user?.id == widget.userId;
  @override
  void dispose() {
    for (final c in [_current, _next, _confirmation, _nonce]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_allowed || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.setup) {
        await widget.session.setInitialPassword(
          _next.text,
          nonce: _needsNonce ? _nonce.text.trim() : null,
        );
      } else {
        await widget.session.changePassword(
          expectedUserId: widget.userId,
          currentPassword: _current.text,
          newPassword: _next.text,
          nonce: _needsNonce ? _nonce.text.trim() : null,
        );
      }
      if (mounted && !widget.setup) Navigator.pop(context, true);
    } on ReauthenticationRequired {
      try {
        await widget.session.requestReauthentication();
        if (mounted) {
          setState(() {
            _needsNonce = true;
            _error =
                'Ingresa el código de reautenticación enviado a tu correo.';
          });
        }
      } catch (error) {
        if (mounted) setState(() => _error = authErrorMessage(error));
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = authErrorMessage(error);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _visibility(int index, String field) => IconButton(
    tooltip: '${_hidden[index] ? "Mostrar" : "Ocultar"} $field',
    onPressed: _saving
        ? null
        : () => setState(() => _hidden[index] = !_hidden[index]),
    icon: Icon(
      _hidden[index]
          ? Icons.visibility_outlined
          : Icons.visibility_off_outlined,
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) => PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          widget.setup ? 'Establecer contraseña' : 'Cambiar contraseña',
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Usa una contraseña segura. Si se requiere reautenticación, recibirás un código por correo.',
                    style: TextStyle(fontSize: 11, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  AbsorbPointer(
                    absorbing: !_allowed || _saving,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!widget.setup)
                          LoginField(
                            label: 'Contraseña actual',
                            controller: _current,
                            icon: Icons.lock_outline_rounded,
                            validator: Validators.password,
                            compact: true,
                            obscureText: _hidden[0],
                            suffixIcon: _visibility(0, 'contraseña actual'),
                            autofillHints: const [AutofillHints.password],
                          ),
                        const SizedBox(height: 12),
                        if (_needsNonce)
                          LoginField(
                            label: 'Código de reautenticación',
                            controller: _nonce,
                            icon: Icons.verified_user_outlined,
                            compact: true,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Ingresa el código recibido.'
                                : null,
                          ),
                        LoginField(
                          label: 'Nueva contraseña',
                          controller: _next,
                          icon: Icons.lock_reset_rounded,
                          validator: Validators.registerPassword,
                          compact: true,
                          obscureText: _hidden[1],
                          suffixIcon: _visibility(1, 'nueva contraseña'),
                          autofillHints: const [AutofillHints.newPassword],
                        ),
                        const SizedBox(height: 8),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _next,
                          builder: (_, value, _) =>
                              PasswordRequirements(password: value.text),
                        ),
                        const SizedBox(height: 12),
                        LoginField(
                          label: 'Confirmar nueva contraseña',
                          controller: _confirmation,
                          icon: Icons.lock_outline_rounded,
                          validator: (value) =>
                              Validators.confirmPassword(value, _next.text),
                          compact: true,
                          obscureText: _hidden[2],
                          suffixIcon: _visibility(
                            2,
                            'confirmación de contraseña',
                          ),
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _save(),
                        ),
                      ],
                    ),
                  ),
                  if (!_allowed)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'La sesión cambió. Vuelve a abrir el formulario con tu cuenta.',
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving
                ? null
                : () async {
                    if (widget.setup) {
                      try {
                        await widget.session.signOut();
                      } catch (error) {
                        if (mounted) {
                          setState(() => _error = authErrorMessage(error));
                        }
                      }
                    } else if (context.mounted) {
                      Navigator.pop(context);
                    }
                  },
            child: Text(widget.setup ? 'Cerrar sesión' : 'Cancelar'),
          ),
          TextButton(
            onPressed: _saving || !_allowed ? null : _save,
            child: const Text('Guardar contraseña'),
          ),
        ],
      ),
    ),
  );
}
