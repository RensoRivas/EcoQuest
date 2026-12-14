import 'package:material_ui/material_ui.dart';

import '../models/reward.dart';
import '../services/app_services.dart';
import 'reward_photo.dart';

class RewardEditor extends StatefulWidget {
  const RewardEditor({
    super.key,
    required this.services,
    required this.editingAllowed,
    this.reward,
  });
  final AppServices services;
  final bool Function() editingAllowed;
  final Reward? reward;
  @override
  State<RewardEditor> createState() => _RewardEditorState();
}

class _RewardEditorState extends State<RewardEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.reward?.name ?? '');
  late final _description = TextEditingController(
    text: widget.reward?.description ?? '',
  );
  late final _category = TextEditingController(
    text: widget.reward?.category ?? 'Accesorios sostenibles',
  );
  late final _cost = TextEditingController(
    text: '${widget.reward?.cost ?? 100}',
  );
  late final _stock = TextEditingController(
    text: '${widget.reward?.stock ?? 0}',
  );
  late bool _active = widget.reward?.active ?? true;
  String? _chosen;
  String? _durable;
  String? _error;
  bool _saving = false;
  bool _picking = false;
  bool get _allowed =>
      widget.services.session.isAdmin && widget.editingAllowed();
  @override
  void dispose() {
    for (final c in [_name, _description, _category, _cost, _stock]) {
      c.dispose();
    }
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
      if (mounted && _allowed && path != null) {
        setState(() {
          _chosen = path;
          _durable = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo abrir la galería. Puedes reintentarlo.',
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
    if (_chosen == null && widget.reward == null) {
      setState(() => _error = 'Selecciona una fotografía para la recompensa.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_chosen != null && _durable == null) {
        _durable = await widget.services.photos.persist(_chosen!);
      }
      if (!_allowed) {
        throw StateError('Ya no tienes permiso para editar recompensas.');
      }
      final reward = Reward(
        id: widget.reward?.id ?? '',
        name: _name.text.trim(),
        description: _description.text.trim(),
        category: _category.text.trim(),
        cost: int.parse(_cost.text.trim()),
        stock: int.parse(_stock.text.trim()),
        photoPath: _durable ?? widget.reward!.photoPath,
        active: _active,
      );
      await widget.services.ecoPoints.saveReward(
        reward,
        expectedRevision: widget.reward?.revision,
        editingAllowed: () => _allowed,
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is StateError
              ? error.message.toString()
              : error is FormatException
              ? error.message
              : 'No se pudo guardar. El borrador se conserva para reintentar.';
        });
      }
    }
  }

  Widget _text(
    String label,
    TextEditingController controller, {
    int maxLength = 120,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      key: ValueKey('reward-field-$label'),
      controller: controller,
      enabled: !_saving && !_picking && _allowed,
      maxLength: maxLength,
      minLines: lines,
      maxLines: lines,
      decoration: InputDecoration(labelText: label),
      validator: (text) =>
          (text ?? '').trim().isEmpty ? 'Completa este campo' : null,
    ),
  );
  Widget _number(
    String label,
    TextEditingController controller,
    int minimum,
    int maximum,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      key: ValueKey('reward-field-$label'),
      controller: controller,
      enabled: !_saving && !_picking && _allowed,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
      validator: (text) {
        final number = int.tryParse((text ?? '').trim());
        return number == null || number < minimum || number > maximum
            ? 'Ingresa un número entre $minimum y $maximum'
            : null;
      },
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.services.session,
    builder: (context, _) => PopScope(
      canPop: !_saving && !_picking,
      child: AlertDialog(
        title: Text(
          widget.reward == null ? 'Agregar recompensa' : 'Editar recompensa',
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_chosen != null || widget.reward != null)
                    RewardPhoto(
                      path: _chosen ?? widget.reward!.photoPath,
                      name: _name.text,
                      height: 150,
                    ),
                  TextButton.icon(
                    onPressed: _saving || _picking || !_allowed ? null : _pick,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      _picking
                          ? 'Abriendo galería…'
                          : 'Seleccionar fotografía desde galería',
                    ),
                  ),
                  _text('Nombre', _name),
                  _text('Descripción', _description, maxLength: 1000, lines: 3),
                  _text('Categoría', _category, maxLength: 80),
                  _number('Costo en EcoPuntos', _cost, 1, 100000000),
                  _number('Stock disponible', _stock, 0, 1000000),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Recompensa activa'),
                    value: _active,
                    onChanged: _saving || _picking || !_allowed
                        ? null
                        : (value) => setState(() => _active = value),
                  ),
                  if (!_allowed)
                    const Text('Ya no tienes permiso para editar.'),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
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
