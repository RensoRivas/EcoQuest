import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../models/ecopoint.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import 'ecopoint_detail_sections.dart';
import 'ecopoint_photo.dart';
import 'ecopoints_map.dart';
import 'login_field.dart';

enum EcopointEditSection {
  general('Información general'),
  about('Acerca del ecopunto'),
  hours('Horario de atención'),
  materials('Materiales aceptados'),
  recommendations('Recomendaciones antes de tu visita'),
  location('Ubicación exacta'),
  photo('Fotografía del ecopunto');

  const EcopointEditSection(this.title);
  final String title;
}

/// Editor modal de una sola sección. Nunca modifica el rol ni crea otra sesión.
class EcopointSectionEditor extends StatefulWidget {
  const EcopointSectionEditor({
    super.key,
    required this.ecopointId,
    required this.section,
    required this.editingAllowed,
  });
  final String ecopointId;
  final EcopointEditSection section;
  final bool Function() editingAllowed;

  @override
  State<EcopointSectionEditor> createState() => _EcopointSectionEditorState();
}

class _EcopointSectionEditorState extends State<EcopointSectionEditor> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _hours = TextEditingController();
  final _dailyHours = List.generate(7, (_) => TextEditingController());
  final _rates = {
    for (final material in RecyclingMaterial.values)
      material: TextEditingController(),
  };
  final List<TextEditingController> _recommendations = [];
  final List<TextEditingController> _allRecommendations = [];
  Set<RecyclingMaterial> _materials = {};
  bool _active = true;
  bool _saving = false;
  bool _picking = false;
  bool _submitted = false;
  bool _initialized = false;
  String? _photoPath;
  String? _originalPhotoPath;
  String? _error;
  LatLng _location = cuscoCenter;
  LatLng _initialLocation = cuscoCenter;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final point = AppScope.of(context).ecopoints.findById(widget.ecopointId);
    if (point == null) return;
    _name.text = point.name;
    _address.text = point.address;
    _description.text = point.description;
    _hours.text = point.openingHours;
    _active = point.isActive;
    _photoPath = _originalPhotoPath = point.photoPath;
    _materials = {...point.acceptedMaterials};
    _location = _initialLocation = LatLng(point.latitude, point.longitude);
    for (var day = 1; day <= 7; day++) {
      _dailyHours[day - 1].text = point.dailyOpeningHours[day] ?? '';
    }
    for (final material in RecyclingMaterial.values) {
      _rates[material]!.text = point.ecoPointsPerKg[material]?.toString() ?? '';
    }
    for (final recommendation in point.recommendations) {
      _addRecommendation(recommendation);
    }
  }

  void _addRecommendation([String text = '']) {
    final controller = TextEditingController(text: text);
    _recommendations.add(controller);
    _allRecommendations.add(controller);
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _address,
      _description,
      _hours,
      ..._dailyHours,
      ..._rates.values,
      ..._allRecommendations,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? 'Este campo es obligatorio.'
      : null;
  String? _rate(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = double.tryParse(value.replaceAll(',', '.'));
    return parsed == null || !parsed.isFinite || parsed < 0
        ? 'Usa un número mayor o igual a cero.'
        : null;
  }

  Future<void> _pickPhoto({required bool camera}) async {
    final services = AppScope.of(context);
    if (_picking || !services.session.isAdmin || !widget.editingAllowed()) {
      return;
    }
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final selected = camera
          ? await services.photos.capture()
          : await services.photos.choose();
      if (mounted &&
          services.session.isAdmin &&
          widget.editingAllowed() &&
          selected != null) {
        setState(() => _photoPath = selected);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = camera
              ? 'No se pudo abrir la cámara. Revisa su disponibilidad o selecciona una imagen de la galería.'
              : 'No se pudo seleccionar la imagen. Inténtalo nuevamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    final services = AppScope.of(context);
    if (_saving ||
        _picking ||
        !services.session.isAdmin ||
        !widget.editingAllowed()) {
      return;
    }
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!_form.currentState!.validate() ||
        (widget.section == EcopointEditSection.materials &&
            _materials.isEmpty)) {
      return;
    }
    setState(() => _saving = true);
    try {
      var savedPhoto = _photoPath;
      if (widget.section == EcopointEditSection.photo &&
          savedPhoto != null &&
          savedPhoto != _originalPhotoPath) {
        savedPhoto = await services.photos.persist(savedPhoto);
      }
      if (!mounted || !services.session.isAdmin || !widget.editingAllowed()) {
        throw StateError('La edición ya no está permitida.');
      }
      await services.ecopoints.updateSection(
        widget.ecopointId,
        (latest) => switch (widget.section) {
          EcopointEditSection.general => latest.copyWith(
            name: _name.text.trim(),
            address: _address.text.trim(),
            isActive: _active,
          ),
          EcopointEditSection.about => latest.copyWith(
            description: _description.text.trim(),
          ),
          EcopointEditSection.hours => latest.copyWith(
            openingHours: _hours.text.trim(),
            dailyOpeningHours: {
              for (var day = 1; day <= 7; day++)
                if (_dailyHours[day - 1].text.trim().isNotEmpty)
                  day: _dailyHours[day - 1].text.trim(),
            },
          ),
          EcopointEditSection.materials => latest.copyWith(
            acceptedMaterials: _materials,
            ecoPointsPerKg: {
              for (final material in _materials)
                if (_rates[material]!.text.trim().isNotEmpty)
                  material: double.parse(
                    _rates[material]!.text.replaceAll(',', '.'),
                  ),
            },
          ),
          EcopointEditSection.recommendations => latest.copyWith(
            recommendations: _recommendations
                .map((controller) => controller.text.trim())
                .where((text) => text.isNotEmpty)
                .toList(),
          ),
          EcopointEditSection.location => latest.copyWith(
            latitude: _location.latitude,
            longitude: _location.longitude,
          ),
          EcopointEditSection.photo => latest.copyWith(
            photoPath: savedPhoto,
            clearPhoto: savedPhoto == null,
          ),
        },
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudieron guardar los cambios. Conservamos los datos anteriores. Inténtalo otra vez.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([services.session, services.ecopoints]),
      builder: (context, child) {
        final allowed = services.session.isAdmin && widget.editingAllowed();
        final exists = services.ecopoints.findById(widget.ecopointId) != null;
        return PopScope(
          canPop: !_saving && !_picking,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.9,
            ),
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.section.title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (!allowed)
                        const Text(
                          'Solo el administrador puede editar este ecopunto.',
                        )
                      else if (!exists)
                        const Text('Este ecopunto ya no está disponible.')
                      else
                        AbsorbPointer(
                          absorbing: _saving || _picking,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _fields(context),
                          ),
                        ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          TextButton(
                            onPressed: _saving || _picking
                                ? null
                                : () => Navigator.of(context).pop(),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed:
                                !allowed || !exists || _saving || _picking
                                ? null
                                : _save,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(160, 48),
                            ),
                            child: Text(
                              _saving ? 'Guardando…' : 'Guardar cambios',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _fields(BuildContext context) => switch (widget.section) {
    EcopointEditSection.general => [
      LoginField(
        label: 'Nombre del ecopunto',
        controller: _name,
        icon: Icons.recycling_rounded,
        validator: _required,
      ),
      const SizedBox(height: 12),
      LoginField(
        label: 'Dirección',
        controller: _address,
        icon: Icons.location_on_outlined,
        validator: _required,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Ecopunto activo'),
        value: _active,
        onChanged: (value) => setState(() => _active = value),
      ),
    ],
    EcopointEditSection.about => [
      TextFormField(
        controller: _description,
        minLines: 3,
        maxLines: 8,
        validator: _required,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        decoration: const InputDecoration(
          labelText: 'Descripción',
          alignLabelWithHint: true,
        ),
      ),
    ],
    EcopointEditSection.hours => [
      LoginField(
        label: 'Horario general',
        controller: _hours,
        icon: Icons.schedule_rounded,
        validator: _required,
      ),
      const SizedBox(height: 12),
      const Text(
        'Vacío significa no registrado. Escribe «Cerrado» cuando corresponda.',
        style: TextStyle(fontSize: 12),
      ),
      for (var day = 1; day <= 7; day++) ...[
        const SizedBox(height: 10),
        LoginField(
          key: ValueKey('section-day-$day'),
          label: EcopointSchedule.days[day - 1],
          controller: _dailyHours[day - 1],
          icon: Icons.schedule_rounded,
          validator: (_) => null,
          compact: true,
        ),
      ],
    ],
    EcopointEditSection.materials => [
      Wrap(
        spacing: 6,
        runSpacing: 6,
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
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      const SizedBox(height: 12),
      const Text(
        'EcoPuntos/kg demostrativos. Vacío significa sin configurar.',
        style: TextStyle(fontSize: 12),
      ),
      for (final material in _materials) ...[
        const SizedBox(height: 10),
        LoginField(
          key: ValueKey('section-rate-${material.name}'),
          label: '${material.label} · EcoPuntos/kg',
          controller: _rates[material]!,
          icon: Icons.stars_outlined,
          validator: _rate,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          compact: true,
        ),
      ],
    ],
    EcopointEditSection.recommendations => [
      for (var index = 0; index < _recommendations.length; index++)
        Padding(
          key: ObjectKey(_recommendations[index]),
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _recommendations[index],
                  minLines: 1,
                  maxLines: 4,
                  validator: _required,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  decoration: InputDecoration(
                    labelText: 'Recomendación ${index + 1}',
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Eliminar recomendación ${index + 1}',
                onPressed: () =>
                    setState(() => _recommendations.removeAt(index)),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ),
      OutlinedButton.icon(
        onPressed: () => setState(() => _addRecommendation()),
        icon: const Icon(Icons.add),
        label: const Text('Agregar recomendación'),
      ),
    ],
    EcopointEditSection.location => [
      const Text(
        'Pulsa sobre el mapa para seleccionar las nuevas coordenadas.',
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 280,
        child: EcopointsMap(
          focus: _initialLocation,
          draftLocation: _location,
          onTap: (location) => setState(() => _location = location),
        ),
      ),
      const SizedBox(height: 12),
      Text('Latitud: ${_location.latitude.toStringAsFixed(6)}'),
      Text('Longitud: ${_location.longitude.toStringAsFixed(6)}'),
    ],
    EcopointEditSection.photo => [
      EcopointPhoto(path: _photoPath),
      const SizedBox(height: 12),
      const Text(
        'Previsualización. Los cambios se aplican al pulsar «Guardar cambios».',
        style: TextStyle(fontSize: 12),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: () => _pickPhoto(camera: true),
        icon: const Icon(Icons.photo_camera_outlined),
        label: const Text('Tomar fotografía'),
      ),
      OutlinedButton.icon(
        onPressed: () => _pickPhoto(camera: false),
        icon: const Icon(Icons.photo_library_outlined),
        label: const Text('Seleccionar desde galería'),
      ),
      if (_photoPath != null)
        TextButton.icon(
          onPressed: () => setState(() => _photoPath = null),
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Eliminar fotografía'),
        ),
      if (_picking)
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('Abriendo selector de fotografía…'),
        ),
    ],
  };
}
