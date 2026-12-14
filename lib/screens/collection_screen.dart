import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../models/collection.dart';
import '../services/app_services.dart';
import '../services/collection_demo_data.dart';
import '../services/location_service.dart';
import '../theme/app_colors.dart';
import '../widgets/collection_components.dart';
import '../widgets/home_card.dart';
import '../widgets/home_header.dart';
import '../widgets/collection_truck_illustration.dart';
import 'collection_availability_screen.dart';
import 'collection_detail_screen.dart';
import 'collection_requests_screen.dart';
import 'collection_schedule_screen.dart';

enum _CollectionView { request, schedule, history, detail, availability }

/// Conserva el formulario durante la programación y la barra del Home anfitrión.
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({
    super.key,
    required this.onHome,
    required this.onProfile,
  });
  final VoidCallback onHome;
  final VoidCallback onProfile;
  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  AppServices? _services;
  final _form = GlobalKey<FormState>();
  final _address = TextEditingController();
  _CollectionView _view = _CollectionView.request;
  CollectionMaterial _material = CollectionMaterial.plastic;
  String _sector = collectionSectors.first;
  CollectionSlot? _slot;
  LatLng? _position;
  String? _detailId;
  String? _error;
  String? _success;
  String? _loadError;
  bool _loading = true;
  bool _preview = false;
  bool _locating = false;
  bool _saving = false;
  bool get _canEdit =>
      mounted &&
      (_services?.session.isAdmin ?? false) &&
      !_preview &&
      !_loading &&
      _loadError == null;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    if (_services == services) return;
    _services = services;
    _load();
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      await _services!.collection.load();
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = 'No se pudieron leer las solicitudes o la agenda local. Los datos guardados se conservan.';
        });
      }
    }
  }

  void _back() {
    if (_saving || _locating) return;
    if (_view == _CollectionView.request) {
      widget.onHome();
      return;
    }
    setState(
      () => _view =
          _view == _CollectionView.detail ||
              _view == _CollectionView.availability
          ? _CollectionView.history
          : _CollectionView.request,
    );
  }

  void _newRequest() {
    _address.clear();
    setState(() {
      _material = CollectionMaterial.plastic;
      _sector = collectionSectors.first;
      _slot = null;
      _position = null;
      _error = null;
      _success = null;
      _view = _CollectionView.request;
    });
  }

  Future<void> _locate() async {
    if (_locating || _saving) return;
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final position = await _services!.location.currentPosition();
      if (mounted) {
        setState(() {
          _position = position;
          _address.clear();
        });
      }
    } on LocationFailure catch (error) {
      if (mounted) {
        setState(
          () => _error =
              '${error.message} Puedes ingresar la dirección manualmente.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo obtener la ubicación. Ingresa la dirección manualmente o vuelve a intentarlo.',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _register() async {
    if (_saving || _locating) return;
    FocusScope.of(context).unfocus();
    final valid = _form.currentState!.validate();
    if (!valid || _slot == null) {
      setState(
        () => _error = 'Completa la dirección o ubicación y selecciona una fecha y horario.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final address = _position == null
          ? _address.text
          : 'Ubicación GPS: ${_position!.latitude.toStringAsFixed(5)}, ${_position!.longitude.toStringAsFixed(5)}';
      final request = await _services!.collection.create(
        material: _material,
        address: address,
        slotId: _slot!.id,
        latitude: _position?.latitude,
        longitude: _position?.longitude,
      );
      if (mounted) {
        _address.clear();
        setState(() {
          _saving = false;
          _slot = null;
          _position = null;
          _view = _CollectionView.history;
          _success =
              '${request.id}: solicitud registrada. Pendiente de confirmación.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is StateError ? error.message.toString() : 'No se pudo guardar la solicitud. Tus datos siguen en el formulario; vuelve a intentarlo.';
        });
      }
    }
  }

  void _openRequestSchedule() {
    FocusScope.of(context).unfocus();
    setState(() => _view = _CollectionView.schedule);
  }

  TextStyle? get _requestLabelStyle =>
      Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700);

  InputDecoration _compactInput(String label, {String? hint}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        counterText: '',
      );

  Widget _requestHeader() => Column(
    children: [
      Row(
        children: [
          const Icon(
            Icons.recycling_rounded,
            size: 22,
            color: AppColors.primary,
          ),
          const SizedBox(width: 6),
          const Expanded(
            child: Text(
              'EcoQuest',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
                fontSize: 14,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Abrir perfil',
            onPressed: widget.onProfile,
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.person_outline_rounded,
              size: 22,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
      Row(
        children: [
          IconButton(
            tooltip: 'Volver al inicio',
            onPressed: _saving || _locating ? null : _back,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_back_rounded, size: 21),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Solicitar recolección',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Ruta Verde · Cusco Limpio',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: AppColors.primary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 40),
        ],
      ),
    ],
  );

  Widget _requestBanner() => HomeCard(
    color: AppColors.softGreen,
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Reciclamos contigo',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Separa tus residuos y programa su recojo.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.3,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Wrap(
                  spacing: 3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(
                      Icons.bolt_rounded,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    Text(
                      'Flota 100% eléctrica',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        const Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: CollectionTruckIllustration(),
          ),
        ),
      ],
    ),
  );

  Widget _scheduleField({
    Key? key,
    required String label,
    required String value,
    required IconData icon,
    String? caption,
  }) => Material(
    color: AppColors.background,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: Color(0xFFDFE5E1)),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: key,
      onTap: _saving ? null : _openRequestSchedule,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: AppColors.primary),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const Icon(
                  Icons.expand_more,
                  size: 16,
                  color: AppColors.primary,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            if (caption != null) ...[
              const SizedBox(height: 3),
              Text(
                caption,
                style: const TextStyle(fontSize: 10, color: Color(0xFF67736C)),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _requestForm() {
    final currentSlot = _services!.collection.slots
        .where((slot) => slot.id == _slot?.id)
        .firstOrNull;
    final remaining = currentSlot == null
        ? null
        : _services!.collection.remaining(currentSlot);
    final availability = currentSlot == null
        ? 'Cupos según horario'
        : !_services!.collection.available(currentSlot)
        ? 'No disponible'
        : '$remaining ${remaining == 1 ? "cupo disponible" : "cupos disponibles"}';
    final date = _slot == null
        ? 'Seleccionar fecha'
        : '${_slot!.date.day.toString().padLeft(2, '0')}/${_slot!.date.month.toString().padLeft(2, '0')}/${_slot!.date.year}';
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _requestBanner(),
          const SizedBox(height: 12),
          HomeCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Datos de la solicitud', style: _requestLabelStyle),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final material in CollectionMaterial.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            key: ValueKey(
                              'collection-material-${material.name}',
                            ),
                            avatar: Icon(
                              collectionMaterialIcon(material),
                              size: 18,
                              color: AppColors.primary,
                            ),
                            label: Text(
                              material.label,
                              style: const TextStyle(fontSize: 12),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            visualDensity: VisualDensity.compact,
                            selected: _material == material,
                            selectedColor: AppColors.softGreen,
                            onSelected: _saving
                                ? null
                                : (_) => setState(() => _material = material),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _material.description,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    color: Color(0xFF67736C),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: Text(
                        'Dirección de recolección',
                        style: _requestLabelStyle?.copyWith(fontSize: 13),
                      ),
                    ),
                    Flexible(
                      flex: 5,
                      child: TextButton(
                        onPressed: _saving || _locating ? null : _locate,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_locating)
                              const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              const Icon(Icons.my_location, size: 14),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _locating ? 'Obteniendo…' : 'Usar mi ubicación',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                TextFormField(
                  key: const ValueKey('collection-address'),
                  controller: _address,
                  enabled: !_saving && !_locating,
                  maxLength: 300,
                  minLines: 1,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 13),
                  decoration: _compactInput(
                    'Dirección y referencia',
                    hint: 'Av. de la Cultura 123, puerta verde',
                  ),
                  onChanged: (_) {
                    if (_position != null) setState(() => _position = null);
                  },
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (value) =>
                      _position == null && (value ?? '').trim().length < 5
                      ? 'Ingresa una dirección o utiliza tu ubicación'
                      : null,
                ),
                if (_position != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Ubicación seleccionada: ${_position!.latitude.toStringAsFixed(5)}, ${_position!.longitude.toStringAsFixed(5)}. Confirma el sector de atención.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.primary,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 28),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: _saving
                          ? null
                          : () => setState(() => _position = null),
                      child: const Text(
                        'Quitar ubicación',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  key: ValueKey('collection-sector-$_sector'),
                  initialValue: _sector,
                  isExpanded: true,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                  decoration: _compactInput('Sector de atención'),
                  items: [
                    for (final sector in collectionSectors)
                      DropdownMenuItem(value: sector, child: Text(sector)),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() {
                              _sector = value;
                              _slot = null;
                            });
                          }
                        },
                ),
                const SizedBox(height: 12),
                Text('Programa tu recolección', style: _requestLabelStyle),
                const SizedBox(height: 8),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _scheduleField(
                          key: const ValueKey('open-collection-schedule'),
                          label: 'Fecha',
                          value: date,
                          icon: Icons.calendar_today_outlined,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _scheduleField(
                          label: 'Horario',
                          value: _slot?.timeLabel ?? 'Seleccionar horario',
                          icon: Icons.schedule,
                          caption: availability,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          HomeCard(
            color: AppColors.softGreen,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Antes de solicitar la recolección',
                        style: _requestLabelStyle?.copyWith(fontSize: 13),
                      ),
                    ),
                  ],
                ),
                for (final tip in CollectionDemoData.recommendations(_material))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '• $tip',
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.3,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(),
            ),
          FilledButton(
            key: const ValueKey('register-collection'),
            onPressed: _saving || _locating ? null : _register,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              minimumSize: const Size.fromHeight(46),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(
              _saving ? 'Guardando solicitud…' : 'Registrar solicitud',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 7),
          FilledButton.tonalIcon(
            onPressed: _saving
                ? null
                : () => setState(() => _view = _CollectionView.history),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE9ECEF),
              foregroundColor: AppColors.primary,
              minimumSize: const Size.fromHeight(44),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: const Text('Mis solicitudes'),
          ),
          const SizedBox(height: 7),
          const Text(
            'Estado inicial tras registro: Pendiente de confirmación.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              color: Color(0xFF67736C),
            ),
          ),
          if (_canEdit) ...[
            const SizedBox(height: 7),
            OutlinedButton.icon(
              onPressed: () =>
                  setState(() => _view = _CollectionView.availability),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(40),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                textStyle: const TextStyle(fontSize: 12),
              ),
              icon: const Icon(Icons.edit_calendar_outlined, size: 18),
              label: const Text('Configurar disponibilidad'),
            ),
          ],
          const SizedBox(height: 6),
          const Text(
            'Prototipo local · Agenda, flota y EcoPuntos demostrativos. Usa datos de prueba.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, color: Color(0xFF67736C)),
          ),
        ],
      ),
    );
  }

  Widget _content() {
    final repository = _services!.collection;
    return switch (_view) {
      _CollectionView.request => _requestForm(),
      _CollectionView.schedule => CollectionScheduleScreen(
        repository: repository,
        sector: _sector,
        initialSlot: _slot,
        onConfirm: (slot) => setState(() {
          _slot = slot;
          _error = null;
          _view = _CollectionView.request;
        }),
      ),
      _CollectionView.history => CollectionRequestsScreen(
        repository: repository,
        asCitizen: _preview,
        onNew: _newRequest,
        onDetail: (id) => setState(() {
          _detailId = id;
          _view = _CollectionView.detail;
        }),
      ),
      _CollectionView.detail => _detail(),
      _CollectionView.availability => CollectionAvailabilityScreen(
        repository: repository,
        canEdit: () => _canEdit,
      ),
    };
  }

  Widget _detail() {
    final request = _services!.collection.find(
      _detailId ?? '',
      asCitizen: _preview,
    );
    if (request == null) {
      return const HomeCard(
        child: Text('La solicitud no está disponible para esta cuenta.'),
      );
    }
    return CollectionDetailScreen(
      request: request,
      canEdit: () => _canEdit,
      repository: _services!.collection,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_services!.session, _services!.collection]),
    builder: (context, _) => PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        key: ValueKey('collection-view-${_view.name}'),
        padding: _view == _CollectionView.request
            ? const EdgeInsets.fromLTRB(16, 6, 16, 16)
            : const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_view == _CollectionView.request)
                  _requestHeader()
                else ...[
                  HomeHeader(
                    location: 'Cusco, Perú',
                    onProfile: widget.onProfile,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      IconButton(
                        tooltip: _view == _CollectionView.request
                            ? 'Volver al inicio'
                            : 'Volver',
                        onPressed: _saving || _locating ? null : _back,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              switch (_view) {
                                _CollectionView.request =>
                                  'Solicitar recolección',
                                _CollectionView.schedule =>
                                  'Programa tu recolección',
                                _CollectionView.history => 'Mis solicitudes',
                                _CollectionView.detail =>
                                  'Detalle de solicitud',
                                _CollectionView.availability =>
                                  'Disponibilidad',
                              },
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'Cusco Sostenible',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Prototipo local · Agenda, solicitudes y EcoPuntos demostrativos. Usa datos de prueba.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Color(0xFF67736C)),
                  ),
                ],
                if (_services!.session.isAdmin) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softGreen,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _preview
                              ? 'Vista de ciudadano'
                              : 'Modo administrador',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _saving || _locating
                            ? null
                            : () => setState(() {
                                _preview = !_preview;
                                if (_view == _CollectionView.availability ||
                                    _view == _CollectionView.detail) {
                                  _view = _CollectionView.history;
                                }
                              }),
                        child: Text(
                          _preview
                              ? 'Volver a administrador'
                              : 'Ver como ciudadano',
                        ),
                      ),
                    ],
                  ),
                  if (_canEdit &&
                      _view != _CollectionView.request &&
                      _view != _CollectionView.availability)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setState(
                          () => _view = _CollectionView.availability,
                        ),
                        icon: const Icon(
                          Icons.edit_calendar_outlined,
                          size: 18,
                        ),
                        label: const Text('Configurar disponibilidad'),
                      ),
                    ),
                ],
                SizedBox(height: _view == _CollectionView.request ? 8 : 14),
                if (_success != null && _view == _CollectionView.history) ...[
                  HomeCard(
                    color: AppColors.softGreen,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_outline,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_success!)),
                        IconButton(
                          tooltip: 'Cerrar confirmación',
                          onPressed: () => setState(() => _success = null),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_loadError != null)
                  HomeCard(
                    child: Column(
                      children: [
                        Text(_loadError!),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  )
                else
                  _content(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
