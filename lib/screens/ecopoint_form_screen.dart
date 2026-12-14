import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../models/ecopoint.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import '../widgets/ecopoints_map.dart';
import '../widgets/login_field.dart';
import '../widgets/ecopoint_photo.dart';
import '../widgets/ecopoint_detail_sections.dart';

class EcopointFormScreen extends StatefulWidget {
  const EcopointFormScreen({
    super.key,
    this.point,
    this.initialLocation = cuscoCenter,
  });
  final Ecopoint? point;
  final LatLng initialLocation;

  @override
  State<EcopointFormScreen> createState() => _EcopointFormScreenState();
}

class _EcopointFormScreenState extends State<EcopointFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  final _hours = TextEditingController();
  final _description = TextEditingController();
  final _recommendations = TextEditingController();
  final _dailyHours = List.generate(7, (_) => TextEditingController());
  final _rates = {
    for (final material in RecyclingMaterial.values)
      material: TextEditingController(),
  };
  String? _photoPath;
  bool _choosingPhoto = false;
  Set<RecyclingMaterial> _materials = {};
  bool _active = true;
  bool _saving = false;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    final point = widget.point;
    _name.text = point?.name ?? '';
    _address.text = point?.address ?? '';
    _latitude.text = (point?.latitude ?? widget.initialLocation.latitude)
        .toStringAsFixed(6);
    _longitude.text = (point?.longitude ?? widget.initialLocation.longitude)
        .toStringAsFixed(6);
    _hours.text = point?.openingHours ?? '';
    _description.text = point?.description ?? '';
    _materials = {...?point?.acceptedMaterials};
    _active = point?.isActive ?? true;
    _photoPath = point?.photoPath;
    _recommendations.text = point?.recommendations.join('\n') ?? '';
    for (var day = 1; day <= 7; day++) {
      _dailyHours[day - 1].text = point?.dailyOpeningHours[day] ?? '';
    }
    for (final material in RecyclingMaterial.values) {
      _rates[material]!.text =
          point?.ecoPointsPerKg[material]?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _address,
      _latitude,
      _longitude,
      _hours,
      _description,
      _recommendations,
      ..._dailyHours,
      ..._rates.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? 'Este campo es obligatorio.'
      : null;
  String? _coordinate(String? value, double limit) {
    final number = double.tryParse((value ?? '').replaceAll(',', '.'));
    return number == null ||
            !number.isFinite ||
            number < -limit ||
            number > limit
        ? 'Usa un valor entre -$limit y $limit.'
        : null;
  }

  Future<void> _pickLocation() async {
    final initial = LatLng(
      double.tryParse(_latitude.text) ?? cuscoCenter.latitude,
      double.tryParse(_longitude.text) ?? cuscoCenter.longitude,
    );
    final safe =
        initial.latitude.abs() <= 90 &&
            initial.longitude.abs() <= 180 &&
            initial.latitude.isFinite &&
            initial.longitude.isFinite
        ? initial
        : cuscoCenter;
    final selected = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => _LocationPicker(initial: safe)),
    );
    if (!mounted || selected == null) return;
    _latitude.text = selected.latitude.toStringAsFixed(6);
    _longitude.text = selected.longitude.toStringAsFixed(6);
  }

  Future<void> _save() async {
    if (_saving || _choosingPhoto) return;
    final repository = AppScope.of(context).ecopoints;
    if (!repository.session.isAdmin) return;
    setState(() => _submitted = true);
    if (!_form.currentState!.validate() || _materials.isEmpty) return;
    setState(() => _saving = true);
    final original = widget.point;
    try {
      final photoPath = _photoPath != null && _photoPath != original?.photoPath
          ? await AppScope.of(context).photos.persist(_photoPath!)
          : _photoPath;
      final point = Ecopoint(
        id: original?.id ?? 'local-${DateTime.now().microsecondsSinceEpoch}',
        name: _name.text.trim(),
        address: _address.text.trim(),
        latitude: double.parse(_latitude.text.replaceAll(',', '.')),
        longitude: double.parse(_longitude.text.replaceAll(',', '.')),
        acceptedMaterials: _materials,
        openingHours: _hours.text.trim(),
        description: _description.text.trim(),
        isActive: _active,
        createdAt: original?.createdAt ?? DateTime.now().toUtc(),
        isDemonstrative: original?.isDemonstrative ?? false,
        photoPath: photoPath,
        dailyOpeningHours: {
          for (var day = 1; day <= 7; day++)
            if (_dailyHours[day - 1].text.trim().isNotEmpty)
              day: _dailyHours[day - 1].text.trim(),
        },
        ecoPointsPerKg: {
          for (final material in _materials)
            if (_rates[material]!.text.trim().isNotEmpty)
              material: double.parse(
                _rates[material]!.text.replaceAll(',', '.'),
              ),
        },
        recommendations: _recommendations.text
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .toList(),
      );
      if (original == null) {
        await repository.create(point);
      } else {
        await repository.update(point);
      }
      if (mounted) Navigator.of(context).pop(point.id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo guardar el ecopunto. Revisa el almacenamiento e inténtalo otra vez.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _choosePhoto() async {
    if (_choosingPhoto || !AppScope.of(context).session.isAdmin) return;
    setState(() => _choosingPhoto = true);
    try {
      final path = await AppScope.of(context).photos.choose();
      if (mounted && path != null) setState(() => _photoPath = path);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo seleccionar la fotografía. Inténtalo otra vez.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _choosingPhoto = false);
    }
  }

  String? _rateValidator(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final number = double.tryParse(value.replaceAll(',', '.'));
    return number == null || !number.isFinite || number < 0
        ? 'Usa un número mayor o igual a cero.'
        : null;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppScope.of(context).session,
    builder: (context, child) {
      if (!AppScope.of(context).session.isAdmin) {
        return Scaffold(
          appBar: AppBar(title: const Text('Acceso restringido')),
          body: const Center(
            child: Text('Solo el administrador puede gestionar ecopuntos.'),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: Text(
            widget.point == null ? 'Registrar ecopunto' : 'Editar ecopunto',
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: AbsorbPointer(
                  absorbing: _saving,
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Administración local del prototipo',
                          style: TextStyle(color: AppColors.primary),
                        ),
                        const SizedBox(height: 16),
                        LoginField(
                          label: 'Nombre del ecopunto',
                          controller: _name,
                          icon: Icons.recycling_rounded,
                          validator: _required,
                        ),
                        const SizedBox(height: 14),
                        LoginField(
                          label: 'Dirección',
                          controller: _address,
                          icon: Icons.location_on_outlined,
                          validator: _required,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _pickLocation,
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('Seleccionar ubicación en el mapa'),
                        ),
                        const SizedBox(height: 12),
                        LoginField(
                          label: 'Latitud',
                          controller: _latitude,
                          icon: Icons.south_rounded,
                          validator: (value) => _coordinate(value, 90),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                        ),
                        const SizedBox(height: 14),
                        LoginField(
                          label: 'Longitud',
                          controller: _longitude,
                          icon: Icons.west_rounded,
                          validator: (value) => _coordinate(value, 180),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Materiales aceptados',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: RecyclingMaterial.values
                              .map(
                                (material) => FilterChip(
                                  label: Text(material.label),
                                  selected: _materials.contains(material),
                                  onSelected: (selected) => setState(() {
                                    if (selected) {
                                      _materials.add(material);
                                    } else {
                                      _materials.remove(material);
                                    }
                                  }),
                                ),
                              )
                              .toList(),
                        ),
                        if (_submitted && _materials.isEmpty)
                          Text(
                            'Selecciona al menos un material.',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        const SizedBox(height: 14),
                        LoginField(
                          label: 'Horario de atención',
                          controller: _hours,
                          hintText: 'Ej. Lunes a viernes, 8:00 a 17:00',
                          icon: Icons.schedule_rounded,
                          validator: _required,
                        ),
                        const SizedBox(height: 14),
                        LoginField(
                          label: 'Descripción',
                          controller: _description,
                          icon: Icons.notes_rounded,
                          validator: _required,
                          textInputAction: TextInputAction.done,
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Fotografía del ecopunto',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        EcopointPhoto(path: _photoPath, height: 140),
                        OutlinedButton.icon(
                          onPressed: _choosingPhoto ? null : _choosePhoto,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: Text(
                            _choosingPhoto
                                ? 'Seleccionando…'
                                : 'Seleccionar fotografía',
                          ),
                        ),
                        if (_photoPath != null)
                          TextButton(
                            onPressed: () => setState(() => _photoPath = null),
                            child: const Text('Quitar fotografía'),
                          ),
                        const SizedBox(height: 16),
                        const Text(
                          'Horarios por día',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Text(
                          'Vacío significa no registrado. Escribe «Cerrado» cuando corresponda.',
                          style: TextStyle(fontSize: 12),
                        ),
                        for (var day = 1; day <= 7; day++) ...[
                          const SizedBox(height: 10),
                          LoginField(
                            key: ValueKey('day-hours-$day'),
                            label: EcopointSchedule.days[day - 1],
                            controller: _dailyHours[day - 1],
                            icon: Icons.schedule_rounded,
                            hintText: 'Ej. 8:00 a 17:00 o Cerrado',
                            validator: (_) => null,
                            compact: true,
                          ),
                        ],
                        const SizedBox(height: 18),
                        const Text(
                          'EcoPuntos por kilogramo',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Text(
                          'Valores demostrativos. Vacío significa sin configurar. No otorgan saldo automáticamente.',
                          style: TextStyle(fontSize: 12),
                        ),
                        for (final material in _materials) ...[
                          const SizedBox(height: 10),
                          LoginField(
                            key: ValueKey('rate-${material.name}'),
                            label: '${material.label} · EcoPuntos/kg',
                            controller: _rates[material]!,
                            icon: Icons.stars_outlined,
                            compact: true,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: _rateValidator,
                          ),
                        ],
                        const SizedBox(height: 18),
                        TextFormField(
                          key: const ValueKey('recommendations-field'),
                          controller: _recommendations,
                          minLines: 3,
                          maxLines: 6,
                          keyboardType: TextInputType.multiline,
                          decoration: const InputDecoration(
                            labelText: 'Recomendaciones antes de la visita',
                            hintText: 'Una recomendación por línea',
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Ecopunto activo'),
                          value: _active,
                          onChanged: (value) => setState(() => _active = value),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _saving ? null : _save,
                          child: Text(
                            _saving ? 'Guardando…' : 'Guardar ecopunto',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _LocationPicker extends StatefulWidget {
  const _LocationPicker({required this.initial});
  final LatLng initial;
  @override
  State<_LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<_LocationPicker> {
  late LatLng _selected = widget.initial;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Elegir ubicación')),
    body: SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Pulsa el mapa para ubicar el ecopunto.'),
          ),
          Expanded(
            child: EcopointsMap(
              focus: widget.initial,
              draftLocation: _selected,
              onTap: (point) => setState(() => _selected = point),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(_selected),
              child: const Text('Usar esta ubicación'),
            ),
          ),
        ],
      ),
    ),
  );
}
