import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../models/ecopoint.dart';
import '../services/app_services.dart';
import '../services/location_service.dart';
import '../theme/app_colors.dart';
import '../widgets/ecopoint_card.dart';
import '../widgets/ecopoints_map.dart';
import '../widgets/home_header.dart';
import 'ecopoint_form_screen.dart';
import 'ecopoint_detail_screen.dart';

class EcopointsScreen extends StatefulWidget {
  const EcopointsScreen({super.key, required this.onProfile});
  final VoidCallback onProfile;

  @override
  State<EcopointsScreen> createState() => _EcopointsScreenState();
}

class _EcopointsScreenState extends State<EcopointsScreen> {
  AppServices? _services;
  final _search = TextEditingController();
  final Set<RecyclingMaterial> _materials = {};
  Set<String> _favorites = {};
  String? _selectedId;
  String? _detailId;
  final _mapAnchorKey = GlobalKey();
  String? _loadError;
  bool _loading = true;
  bool _onlyActive = false;
  bool _onlyFavorites = false;
  bool _locating = false;
  bool _favoriteBusy = false;
  bool _deleting = false;
  LatLng? _userLocation;
  LatLng? _draftLocation;
  LatLng? _focus;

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
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await _services!.ecopoints.load();
      final favorites = await _services!.ecopoints.favorites();
      if (mounted) {
        setState(() {
          _favorites = favorites;
          _loading = false;
          _loadError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = 'No se pudieron leer los ecopuntos locales. Los datos guardados no se han reemplazado.';
        });
      }
    }
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final position = await _services!.location.currentPosition();
      if (mounted) {
        setState(() {
          _userLocation = position;
          _focus = position;
        });
      }
    } on LocationFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          action: error.canOpenSettings || error.servicesDisabled
              ? SnackBarAction(
                  label: 'Ajustes',
                  onPressed: () async {
                    if (error.servicesDisabled) {
                      await _services!.location.openLocationSettings();
                    } else {
                      await _services!.location.openAppSettings();
                    }
                  },
                )
              : null,
        ),
      );
    } catch (_) {
      if (mounted) {
        _message(
          'No se pudo obtener tu ubicación. Puedes seguir explorando el mapa de Cusco.',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _edit([Ecopoint? point]) async {
    if (!_services!.session.isAdmin) return;
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EcopointFormScreen(
          point: point,
          initialLocation: _draftLocation ?? cuscoCenter,
        ),
      ),
    );
    if (mounted && id != null) {
      setState(() {
        _selectedId = id;
        _draftLocation = null;
      });
    }
  }

  Future<void> _delete(Ecopoint point) async {
    if (!_services!.session.isAdmin || _deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar ecopunto?'),
        content: Text(
          'Se eliminará «${point.name}» del prototipo en este dispositivo.',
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
    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await _services!.ecopoints.delete(point.id);
      if (mounted) setState(() => _selectedId = null);
    } catch (_) {
      if (mounted) {
        _message('No se pudo eliminar el ecopunto. Inténtalo otra vez.');
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _favorite(Ecopoint point) async {
    if (_favoriteBusy) return;
    _favoriteBusy = true;
    try {
      final favorites = await _services!.ecopoints.toggleFavorite(point.id);
      if (mounted) setState(() => _favorites = favorites);
    } catch (_) {
      if (mounted) _message('No se pudo actualizar el favorito.');
    } finally {
      _favoriteBusy = false;
    }
  }

  void _details(Ecopoint point) {
    FocusScope.of(context).unfocus();
    setState(() => _detailId = point.id);
  }

  Future<void> _closeDetail({bool showOnMap = false}) async {
    final point = _services!.ecopoints.findById(_detailId ?? '');
    setState(() {
      _detailId = null;
      if (showOnMap && point != null) {
        _selectedId = point.id;
        _focus = LatLng(point.latitude, point.longitude);
        _search.clear();
        _materials.clear();
        _onlyActive = false;
        _onlyFavorites = false;
      }
    });
    if (showOnMap) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final anchor = _mapAnchorKey.currentContext;
        if (mounted && anchor != null) {
          Scrollable.ensureVisible(anchor, alignment: 0.1);
        }
      });
    }
    try {
      final favorites = await _services!.ecopoints.favorites();
      if (mounted) setState(() => _favorites = favorites);
    } catch (_) {
      if (mounted) _message('No se pudieron actualizar los favoritos.');
    }
  }

  Future<void> _filters() async {
    var active = _onlyActive;
    var favorites = _onlyFavorites;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Filtros de ecopuntos',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Los materiales seleccionados se combinan: se muestra cualquier coincidencia.',
                ),
                SwitchListTile(
                  title: const Text('Solo activos'),
                  value: active,
                  onChanged: (value) => update(() => active = value),
                ),
                SwitchListTile(
                  title: const Text('Solo favoritos'),
                  value: favorites,
                  onChanged: (value) => update(() => favorites = value),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Aplicar filtros'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (apply == true && mounted) {
      setState(() {
        _onlyActive = active;
        _onlyFavorites = favorites;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = _services!;
    if (_detailId != null) {
      return EcopointDetailScreen(
        ecopointId: _detailId!,
        userLocation: _userLocation,
        onProfile: widget.onProfile,
        onBack: () => _closeDetail(),
        onViewMap: () => _closeDetail(showOnMap: true),
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([services.session, services.ecopoints]),
      builder: (context, child) {
        final points = services.ecopoints
            .search(
              query: _search.text,
              materials: _materials,
              onlyActive: _onlyActive,
            )
            .where((point) => !_onlyFavorites || _favorites.contains(point.id))
            .toList();
        final selected =
            points.where((point) => point.id == _selectedId).firstOrNull ??
            points.firstOrNull;
        final admin = services.session.isAdmin;
        return Scaffold(
          floatingActionButton: admin && !_loading && _loadError == null
              ? FloatingActionButton(
                  tooltip: 'Registrar ecopunto',
                  onPressed: () => _edit(),
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.card,
                  child: const Icon(Icons.add_location_alt_outlined),
                )
              : null,
          body: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(20, 14, 20, admin ? 90 : 20),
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
                    const SizedBox(height: 18),
                    Text(
                      'Ecopuntos',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    const Text('Encuentra lugares para reciclar en Cusco'),
                    const SizedBox(height: 6),
                    const Text(
                      'Prototipo local · Los puntos de ejemplo están identificados como simulados.',
                      style: TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _search,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'Buscar por nombre o dirección',
                              prefixIcon: Icon(Icons.search_rounded),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Filtros',
                          onPressed: _filters,
                          icon: const Icon(Icons.tune_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: const Text('Todos'),
                              selected: _materials.isEmpty,
                              onSelected: (_) =>
                                  setState(() => _materials.clear()),
                            ),
                          ),
                          for (final material in RecyclingMaterial.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                label: Text(material.label),
                                selected: _materials.contains(material),
                                onSelected: (checked) => setState(() {
                                  if (checked) {
                                    _materials.add(material);
                                  } else {
                                    _materials.remove(material);
                                  }
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_loading)
                      const Center(child: CircularProgressIndicator())
                    else if (_loadError != null) ...[
                      Text(_loadError!),
                      TextButton(
                        onPressed: () {
                          setState(() => _loading = true);
                          _load();
                        },
                        child: const Text('Reintentar lectura'),
                      ),
                    ] else ...[
                      Text(
                        '${points.length} ecopuntos encontrados',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (selected != null)
                        DropdownButton<String>(
                          value: selected.id,
                          isExpanded: true,
                          items: points
                              .map(
                                (point) => DropdownMenuItem(
                                  value: point.id,
                                  child: Text(
                                    point.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (id) => setState(() {
                            _selectedId = id;
                            final point = points.firstWhere(
                              (point) => point.id == id,
                            );
                            _focus = LatLng(point.latitude, point.longitude);
                          }),
                        ),
                      if (admin) ...[
                        const SizedBox(height: 6),
                        const Text(
                          'Pulsa el mapa para elegir la ubicación de un nuevo ecopunto.',
                          style: TextStyle(fontSize: 12),
                        ),
                        if (_draftLocation != null)
                          const Text(
                            'Ubicación seleccionada. Pulsa + para registrarla.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                            ),
                          ),
                      ],
                      const SizedBox(height: 10),
                      SizedBox(
                        key: _mapAnchorKey,
                        height: 300,
                        child: EcopointsMap(
                          points: points,
                          selectedId: selected?.id,
                          userLocation: _userLocation,
                          draftLocation: _draftLocation,
                          focus: _focus,
                          onSelect: (point) =>
                              setState(() => _selectedId = point.id),
                          onTap: admin
                              ? (point) =>
                                    setState(() => _draftLocation = point)
                              : null,
                          onLocate: _locate,
                          locating: _locating,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (selected == null)
                        const Text(
                          'No hay ecopuntos que coincidan con tu búsqueda o filtros.',
                        )
                      else
                        EcopointCard(
                          point: selected,
                          favorite: _favorites.contains(selected.id),
                          onFavorite: () => _favorite(selected),
                          onDetails: () => _details(selected),
                          distanceMeters: _userLocation == null
                              ? null
                              : services.location.distanceMeters(
                                  _userLocation!,
                                  LatLng(selected.latitude, selected.longitude),
                                ),
                          onEdit: admin ? () => _edit(selected) : null,
                          onDelete: admin && !_deleting
                              ? () => _delete(selected)
                              : null,
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
