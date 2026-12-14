import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../models/eco_points.dart';
import '../services/app_services.dart';

enum EcoPointsEditSection { information, levels, rates }

class EcoPointsSettingsEditor extends StatefulWidget {
  const EcoPointsSettingsEditor({
    super.key,
    required this.services,
    required this.section,
    required this.editingAllowed,
  });
  final AppServices services;
  final EcoPointsEditSection section;
  final bool Function() editingAllowed;
  @override
  State<EcoPointsSettingsEditor> createState() =>
      _EcoPointsSettingsEditorState();
}

class _LevelDraft {
  _LevelDraft(GamificationLevel level)
    : name = TextEditingController(text: level.name),
      points = TextEditingController(text: '${level.minimumPoints}');
  final TextEditingController name;
  final TextEditingController points;
  void dispose() {
    name.dispose();
    points.dispose();
  }
}

class _EcoPointsSettingsEditorState extends State<EcoPointsSettingsEditor> {
  final _form = GlobalKey<FormState>();
  late final _settings = widget.services.ecoPoints.settings;
  late final _motivation = TextEditingController(text: _settings.motivation);
  late final _validation = TextEditingController(
    text: _settings.validationMessage,
  );
  late final _titles = [
    for (final step in _settings.steps) TextEditingController(text: step.title),
  ];
  late final _descriptions = [
    for (final step in _settings.steps)
      TextEditingController(text: step.description),
  ];
  late final _levels = [
    for (final level in _settings.levels) _LevelDraft(level),
  ];
  late final List<_LevelDraft> _allLevels;
  late final _rates = {
    for (final material in CollectionMaterial.values)
      material: TextEditingController(
        text: '${widget.services.collection.pointsPerKg(material)}',
      ),
  };
  bool _saving = false;
  String? _error;
  bool get _allowed =>
      widget.services.session.isAdmin && widget.editingAllowed();
  @override
  void initState() {
    super.initState();
    _allLevels = [..._levels];
  }

  @override
  void dispose() {
    for (final c in [
      _motivation,
      _validation,
      ..._titles,
      ..._descriptions,
      ..._rates.values,
    ]) {
      c.dispose();
    }
    for (final level in _allLevels) {
      level.dispose();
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
      switch (widget.section) {
        case EcoPointsEditSection.information:
          await widget.services.ecoPoints.updateSettings(
            (current) => current.copyWith(
              motivation: _motivation.text.trim(),
              validationMessage: _validation.text.trim(),
              steps: [
                for (var i = 0; i < 3; i++)
                  PointsStep(
                    _titles[i].text.trim(),
                    _descriptions[i].text.trim(),
                  ),
              ],
            ),
            editingAllowed: () => _allowed,
          );
        case EcoPointsEditSection.levels:
          final levels = [
            for (final level in _levels)
              GamificationLevel(
                name: level.name.text.trim(),
                minimumPoints: int.parse(level.points.text.trim()),
              ),
          ]..sort((a, b) => a.minimumPoints.compareTo(b.minimumPoints));
          await widget.services.ecoPoints.updateSettings(
            (current) => current.copyWith(levels: levels),
            editingAllowed: () => _allowed,
          );
        case EcoPointsEditSection.rates:
          await widget.services.collection.updateRates({
            for (final entry in _rates.entries)
              entry.key: double.parse(
                entry.value.text.trim().replaceAll(',', '.'),
              ),
          }, editingAllowed: () => _allowed);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is FormatException
              ? error.message
              : error is StateError
              ? error.message.toString()
              : 'No se pudo guardar. Puedes reintentarlo sin perder el borrador.';
        });
      }
    }
  }

  Widget _text(
    String label,
    TextEditingController controller, {
    bool multiline = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: !_saving && _allowed,
      minLines: multiline ? 2 : 1,
      maxLines: multiline ? 4 : 1,
      maxLength: multiline ? 1000 : 120,
      decoration: InputDecoration(labelText: label),
      validator: (text) =>
          (text ?? '').trim().isEmpty ? 'Completa este campo' : null,
    ),
  );
  Widget _fields() => switch (widget.section) {
    EcoPointsEditSection.information => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _text('Mensaje motivacional', _motivation, multiline: true),
        _text('Información sobre validación', _validation, multiline: true),
        for (var i = 0; i < 3; i++) ...[
          _text('Paso ${i + 1}: título', _titles[i]),
          _text(
            'Paso ${i + 1}: descripción',
            _descriptions[i],
            multiline: true,
          ),
        ],
      ],
    ),
    EcoPointsEditSection.levels => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'El nivel se calcula con puntos históricos. El primer umbral debe ser 0; los demás deben ser únicos.',
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _levels.length; i++)
          Column(
            key: ObjectKey(_levels[i]),
            children: [
              _text('Nombre del nivel ${i + 1}', _levels[i].name),
              TextFormField(
                controller: _levels[i].points,
                enabled: !_saving && _allowed,
                readOnly: i == 0,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Puntos históricos mínimos',
                ),
                validator: (text) {
                  final points = int.tryParse((text ?? '').trim());
                  return points == null || points < 0 || points > 100000000
                      ? 'Ingresa un número válido'
                      : null;
                },
              ),
              if (i > 0)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _saving || !_allowed
                        ? null
                        : () => setState(() => _levels.removeAt(i)),
                    child: const Text('Eliminar nivel'),
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ),
        OutlinedButton.icon(
          onPressed: _saving || !_allowed
              ? null
              : () => setState(() {
                  final level = _LevelDraft(
                    const GamificationLevel(name: '', minimumPoints: 1000),
                  );
                  _levels.add(level);
                  _allLevels.add(level);
                }),
          icon: const Icon(Icons.add),
          label: const Text('Agregar nivel'),
        ),
      ],
    ),
    EcoPointsEditSection.rates => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Se edita la configuración existente de Recolección. Los cambios aplican a validaciones futuras; los puntos ya asignados se conservan.',
        ),
        const SizedBox(height: 12),
        for (final material in CollectionMaterial.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextFormField(
              controller: _rates[material],
              enabled: !_saving && _allowed,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: '${material.label} · EcoPuntos/kg',
              ),
              validator: (text) {
                final rate = double.tryParse(
                  (text ?? '').trim().replaceAll(',', '.'),
                );
                return rate == null ||
                        !rate.isFinite ||
                        rate < 0 ||
                        rate > 10000
                    ? 'Ingresa entre 0 y 10 000'
                    : null;
              },
            ),
          ),
      ],
    ),
  };
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.services.session,
    builder: (context, _) => PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(switch (widget.section) {
          EcoPointsEditSection.information => 'Contenido informativo',
          EcoPointsEditSection.levels => 'Niveles de gamificación',
          EcoPointsEditSection.rates => 'Puntos por material',
        }),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _fields(),
                  if (!_allowed)
                    const Text('Ya no tienes permiso para editar.'),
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
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: _saving || !_allowed ? null : _save,
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}
