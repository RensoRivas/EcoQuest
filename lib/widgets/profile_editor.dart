import 'package:material_ui/material_ui.dart';

import '../core/validators.dart';
import '../models/app_user.dart';
import '../services/app_services.dart';
import 'profile_avatar.dart';

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({super.key, required this.services, required this.user});
  final AppServices services;
  final AppUser user;
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.name);
  late String? _previewPath = widget.user.photoPath;
  String? _pendingSource;
  String? _durablePath;
  String? _error;
  bool _picking = false;
  bool _saving = false;
  bool get _allowed => widget.services.session.user?.id == widget.user.id;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (!_allowed || _picking || _saving) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final path = await widget.services.photos.choose();
      if (path != null && mounted && _allowed) {
        setState(() {
          _previewPath = path;
          _pendingSource = path;
          _durablePath = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo abrir la galería. Puedes volver a intentarlo.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (!_allowed || _saving || _picking || !_form.currentState!.validate()) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      var photo = _previewPath;
      if (_pendingSource != null) {
        _durablePath ??= await widget.services.photos.persist(_pendingSource!);
        photo = _durablePath;
      }
      if (!_allowed) {
        throw StateError(
          'La sesión cambió. Vuelve a abrir la edición de tu perfil.',
        );
      }
      await widget.services.profiles.save(
        expectedUserId: widget.user.id,
        name: _name.text,
        photoPath: photo,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is StateError
              ? error.message.toString()
              : error is FormatException
              ? error.message
              : 'No se pudo guardar. Tu borrador se conserva para reintentar.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.services.session,
    builder: (context, _) => PopScope(
      canPop: !_saving && !_picking,
      child: AlertDialog(
        title: const Text('Editar perfil'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _name,
                      builder: (_, value, _) => ProfileAvatar(
                        name: value.text,
                        photoPath: _previewPath,
                        size: 80,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _saving || _picking || !_allowed ? null : _pick,
                    icon: const Icon(Icons.photo_library_outlined, size: 19),
                    label: Text(
                      _picking ? 'Abriendo galería…' : 'Cambiar fotografía',
                    ),
                  ),
                  if (_previewPath != null)
                    TextButton(
                      onPressed: _saving || _picking || !_allowed
                          ? null
                          : () => setState(() {
                              _previewPath = null;
                              _pendingSource = null;
                              _durablePath = null;
                            }),
                      child: const Text('Usar mis iniciales'),
                    ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const ValueKey('profile-name'),
                    controller: _name,
                    enabled: !_saving && !_picking && _allowed,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nombre y apellidos',
                    ),
                    validator: Validators.fullName,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'El correo y el rol pertenecen a la cuenta y no se modifican desde este formulario.',
                    style: TextStyle(fontSize: 11),
                  ),
                  if (!_allowed)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'La cuenta activa cambió. Cierra este formulario.',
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
                  if (_saving || _picking) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving || _picking
                ? null
                : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: _saving || _picking || !_allowed ? null : _save,
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}
