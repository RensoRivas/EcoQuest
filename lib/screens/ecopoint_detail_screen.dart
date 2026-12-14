import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../models/ecopoint.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import '../widgets/ecopoint_detail_sections.dart';
import '../widgets/ecopoint_photo.dart';
import '../widgets/ecopoints_map.dart';
import '../widgets/home_card.dart';
import '../widgets/home_header.dart';
import '../widgets/ecopoint_section_editor.dart';

/// Consulta por identificador el repositorio compartido, sin copiar ecopuntos.
/// El contenedor de Home conserva la navegación inferior existente.
class EcopointDetailScreen extends StatefulWidget {
  const EcopointDetailScreen({
    super.key,
    required this.ecopointId,
    required this.onBack,
    required this.onViewMap,
    required this.onProfile,
    this.userLocation,
  });
  final String ecopointId;
  final VoidCallback onBack;
  final VoidCallback onViewMap;
  final VoidCallback onProfile;
  final LatLng? userLocation;

  @override
  State<EcopointDetailScreen> createState() => _EcopointDetailScreenState();
}

class _EcopointDetailScreenState extends State<EcopointDetailScreen> {
  AppServices? _services;
  bool _loading = true;
  bool _favorite = false;
  bool _favoriteBusy = false;
  bool _sharing = false;
  bool _citizenPreview = false;
  bool get _canEdit =>
      (_services?.session.isAdmin ?? false) && !_citizenPreview;
  String? _error;
  final _shareKey = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    if (_services == services) return;
    _services = services;
    _load();
  }

  @override
  void didUpdateWidget(EcopointDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ecopointId != widget.ecopointId) {
      _loading = true;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      await _services!.ecopoints.load();
      final favorites = await _services!.ecopoints.favorites();
      if (mounted) {
        setState(() {
          _favorite = favorites.contains(widget.ecopointId);
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No se pudo cargar el ecopunto. Inténtalo otra vez.';
        });
      }
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _toggleFavorite() async {
    if (_favoriteBusy) return;
    setState(() => _favoriteBusy = true);
    try {
      final favorites = await _services!.ecopoints.toggleFavorite(
        widget.ecopointId,
      );
      if (mounted) {
        setState(() => _favorite = favorites.contains(widget.ecopointId));
      }
    } catch (_) {
      if (mounted) _message('No se pudo actualizar el favorito.');
    } finally {
      if (mounted) setState(() => _favoriteBusy = false);
    }
  }

  Future<void> _share(Ecopoint point) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
      await _services!.sharing.share(
        point,
        origin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (_) {
      if (mounted) {
        _message(
          'No se pudo abrir la opción de compartir. Inténtalo nuevamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _edit(EcopointEditSection section) async {
    if (!_canEdit) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => EcopointSectionEditor(
        ecopointId: widget.ecopointId,
        section: section,
        editingAllowed: () => mounted && _canEdit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) widget.onBack();
    },
    child: Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([
          _services!.ecopoints,
          _services!.session,
        ]),
        builder: (context, child) {
          final point = _services!.ecopoints.findById(widget.ecopointId);
          return SingleChildScrollView(
            key: const PageStorageKey('ecopoint-detail-scroll'),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    HomeHeader(
                      location: 'Cusco, Perú',
                      onProfile: widget.onProfile,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Volver a Ecopuntos',
                          onPressed: widget.onBack,
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        Expanded(
                          child: Text(
                            'Detalle del ecopunto',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: _favorite
                              ? 'Quitar de favoritos'
                              : 'Agregar a favoritos',
                          onPressed: point == null || _favoriteBusy
                              ? null
                              : _toggleFavorite,
                          icon: Icon(
                            _favorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: AppColors.primary,
                          ),
                        ),
                        IconButton(
                          key: _shareKey,
                          tooltip: 'Compartir ecopunto',
                          onPressed: point == null || _sharing
                              ? null
                              : () => _share(point),
                          icon: const Icon(
                            Icons.share_outlined,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_loading)
                      const Center(child: CircularProgressIndicator())
                    else if (_error != null) ...[
                      Text(_error!),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Reintentar'),
                      ),
                    ] else if (point == null) ...[
                      const HomeCard(
                        child: Text('Este ecopunto ya no está disponible.'),
                      ),
                      TextButton(
                        onPressed: widget.onBack,
                        child: const Text('Volver al mapa'),
                      ),
                    ] else
                      ..._content(context, point),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  List<Widget> _content(BuildContext context, Ecopoint point) => [
    if (_services!.session.isAdmin) ...[
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.softGreen,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _citizenPreview ? 'Vista de ciudadano' : 'Modo administrador',
              style: const TextStyle(fontSize: 11, color: AppColors.primary),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _citizenPreview = !_citizenPreview),
            child: Text(
              _citizenPreview
                  ? 'Volver a modo administrador'
                  : 'Ver como ciudadano',
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
    ],
    if (_canEdit)
      Tooltip(
        message: 'Editar fotografía',
        child: GestureDetector(
          key: const ValueKey('edit-photo'),
          onTap: () => _edit(EcopointEditSection.photo),
          child: Semantics(
            button: true,
            label: 'Editar fotografía',
            child: Stack(
              children: [
                EcopointPhoto(path: point.photoPath),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: AppColors.card,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.edit_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      )
    else
      EcopointPhoto(path: point.photoPath),
    const SizedBox(height: 6),
    if (point.photoPath != null)
      const Text(
        'Fotografía aportada · Sin verificación oficial',
        style: TextStyle(fontSize: 10),
      ),
    const SizedBox(height: 12),
    HomeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_canEdit)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    point.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Editar Información general',
                  onPressed: () => _edit(EcopointEditSection.general),
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
              ],
            )
          else
            Text(
              point.name,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.softGreen,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  point.isActive ? 'Activo' : 'Inactivo',
                  style: const TextStyle(color: AppColors.primary),
                ),
              ),
              if (widget.userLocation != null)
                Text(
                  'Aprox. ${(_services!.location.distanceMeters(widget.userLocation!, LatLng(point.latitude, point.longitude)) / 1000).toStringAsFixed(1)} km en línea recta',
                  style: const TextStyle(fontSize: 12),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 6),
              Expanded(child: Text(point.address)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            point.isDemonstrative
                ? 'Ecopunto simulado, no verificado para uso real.'
                : 'Datos del prototipo. Sin verificación oficial.',
            style: const TextStyle(fontSize: 11, color: AppColors.primary),
          ),
        ],
      ),
    ),
    const SizedBox(height: 14),
    EcopointDetailSection(
      title: 'Acerca del ecopunto',
      onEdit: _canEdit ? () => _edit(EcopointEditSection.about) : null,
      icon: Icons.info_outline_rounded,
      child: Text(point.description),
    ),
    const SizedBox(height: 14),
    EcopointDetailSection(
      title: 'Horario de atención',
      onEdit: _canEdit ? () => _edit(EcopointEditSection.hours) : null,
      icon: Icons.schedule_rounded,
      child: EcopointSchedule(point: point),
    ),
    const SizedBox(height: 14),
    EcopointDetailSection(
      title: 'Materiales aceptados',
      onEdit: _canEdit ? () => _edit(EcopointEditSection.materials) : null,
      icon: Icons.recycling_rounded,
      child: EcopointMaterialList(point: point),
    ),
    const SizedBox(height: 14),
    EcopointDetailSection(
      title: 'Recomendaciones antes de tu visita',
      onEdit: _canEdit
          ? () => _edit(EcopointEditSection.recommendations)
          : null,
      icon: Icons.checklist_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (point.recommendations.isEmpty)
            const Text('No se han registrado recomendaciones.')
          else
            for (final recommendation in point.recommendations)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(recommendation)),
                  ],
                ),
              ),
        ],
      ),
    ),
    const SizedBox(height: 14),
    EcopointDetailSection(
      title: 'Ubicación exacta',
      onEdit: _canEdit ? () => _edit(EcopointEditSection.location) : null,
      icon: Icons.map_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 220,
            child: EcopointsMap(
              points: [point],
              selectedId: point.id,
              focus: LatLng(point.latitude, point.longitude),
              userLocation: widget.userLocation,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Coordenadas registradas: ${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}',
            style: const TextStyle(fontSize: 11),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: widget.onViewMap,
            icon: const Icon(Icons.near_me_outlined),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Ver ubicación en el mapa',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    ),
  ];
}
