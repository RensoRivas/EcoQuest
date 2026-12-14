import 'package:material_ui/material_ui.dart';

import '../services/prototype_session.dart';

class GuideEditField {
  const GuideEditField(
    this.label,
    this.value, {
    this.optional = false,
    this.multiline = false,
  });
  final String label;
  final String value;
  final bool optional;
  final bool multiline;
}

/// El formulario guarda antes de cerrarse y conserva el borrador si falla.
class RecyclingGuideEditor extends StatefulWidget {
  const RecyclingGuideEditor({
    super.key,
    required this.title,
    required this.fields,
    required this.session,
    required this.editingAllowed,
    required this.onSave,
    this.onDelete,
  });
  final String title;
  final List<GuideEditField> fields;
  final PrototypeSession session;
  final bool Function() editingAllowed;
  final Future<void> Function(List<String>) onSave;
  final Future<void> Function()? onDelete;
  @override
  State<RecyclingGuideEditor> createState() => _RecyclingGuideEditorState();
}

class _RecyclingGuideEditorState extends State<RecyclingGuideEditor> {
  final _form = GlobalKey<FormState>();
  late final _controllers = widget.fields
      .map((f) => TextEditingController(text: f.value))
      .toList();
  bool _saving = false;
  String? _error;
  bool get _allowed => widget.session.isAdmin && widget.editingAllowed();

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _commit({bool delete = false}) async {
    if (_saving || !_allowed) return;
    if (!delete && !_form.currentState!.validate()) return;
    if (delete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Eliminar este elemento?'),
          content: const Text(
            'Se eliminará del contenido de la guía en este dispositivo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Eliminar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted || !_allowed) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (delete) {
        await widget.onDelete!();
      } else {
        await widget.onSave(_controllers.map((c) => c.text.trim()).toList());
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error =
              'No se pudo guardar. Revisa tu permiso y vuelve a intentarlo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) => PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < widget.fields.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: TextFormField(
                        controller: _controllers[i],
                        enabled: _allowed && !_saving,
                        minLines: widget.fields[i].multiline ? 3 : 1,
                        maxLines: widget.fields[i].multiline ? 6 : 1,
                        maxLength: widget.fields[i].multiline ? 2000 : 160,
                        decoration: InputDecoration(
                          labelText: widget.fields[i].label,
                        ),
                        validator: (value) =>
                            !widget.fields[i].optional &&
                                (value == null || value.trim().isEmpty)
                            ? 'Este campo es obligatorio'
                            : null,
                      ),
                    ),
                  if (!_allowed)
                    const Text('Ya no tienes permiso para editar la guía.'),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (_saving) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
        ),
        actions: [
          if (widget.onDelete != null)
            TextButton(
              onPressed: !_saving && _allowed
                  ? () => _commit(delete: true)
                  : null,
              child: const Text('Eliminar'),
            ),
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: !_saving && _allowed ? () => _commit() : null,
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}
