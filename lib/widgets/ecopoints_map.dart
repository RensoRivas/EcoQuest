import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/ecopoint.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';

const cuscoCenter = LatLng(-13.5168, -71.9787);

class EcopointsMap extends StatefulWidget {
  const EcopointsMap({
    super.key,
    this.points = const [],
    this.selectedId,
    this.onSelect,
    this.onTap,
    this.focus,
    this.userLocation,
    this.draftLocation,
    this.onLocate,
    this.locating = false,
  });

  final List<Ecopoint> points;
  final String? selectedId;
  final ValueChanged<Ecopoint>? onSelect;
  final ValueChanged<LatLng>? onTap;
  final LatLng? focus;
  final LatLng? userLocation;
  final LatLng? draftLocation;
  final VoidCallback? onLocate;
  final bool locating;

  @override
  State<EcopointsMap> createState() => _EcopointsMapState();
}

class _EcopointsMapState extends State<EcopointsMap> {
  final _controller = MapController();
  TileProvider? _provider;
  bool _ready = false;
  bool _failed = false;
  int _retry = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _provider ??= _createProvider();
  }

  TileProvider _createProvider() =>
      AppScope.of(context).tileProviderFactory?.call() ??
      NetworkTileProvider(
        headers: {
          'User-Agent':
              'EcoQuest/1.0 (com.example.ecoquest; prototipo Android)',
        },
      );

  @override
  void didUpdateWidget(EcopointsMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ready && widget.focus != null && widget.focus != oldWidget.focus) {
      _controller.move(widget.focus!, 15);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _tileFailed() {
    if (_failed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_failed) setState(() => _failed = true);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _attribution() async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('https://www.openstreetmap.org/copyright'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Licencia del mapa: https://www.openstreetmap.org/copyright',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: Stack(
      children: [
        FlutterMap(
          key: const ValueKey('ecopoints-map'),
          mapController: _controller,
          options: MapOptions(
            initialCenter: widget.focus ?? cuscoCenter,
            initialZoom: 14,
            minZoom: 3,
            maxZoom: 18,
            onMapReady: () => _ready = true,
            onTap: (_, point) => widget.onTap?.call(point),
          ),
          children: [
            TileLayer(
              key: ValueKey(_retry),
              urlTemplate: const String.fromEnvironment(
                'OSM_TILE_URL',
                defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              ),
              userAgentPackageName: 'com.example.ecoquest',
              tileProvider: _provider,
              maxNativeZoom: 19,
              panBuffer: 0,
              errorTileCallback: (_, error, stackTrace) => _tileFailed(),
            ),
            MarkerLayer(
              markers: [
                for (final point in widget.points)
                  Marker(
                    point: LatLng(point.latitude, point.longitude),
                    width: 48,
                    height: 48,
                    child: Tooltip(
                      message: point.name,
                      child: Material(
                        color: point.id == widget.selectedId
                            ? AppColors.primary
                            : AppColors.card,
                        shape: const CircleBorder(
                          side: BorderSide(color: AppColors.primary, width: 2),
                        ),
                        child: InkWell(
                          key: ValueKey('marker-${point.id}'),
                          customBorder: const CircleBorder(),
                          onTap: () => widget.onSelect?.call(point),
                          child: Icon(
                            Icons.recycling_rounded,
                            color: point.id == widget.selectedId
                                ? AppColors.card
                                : AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (widget.userLocation != null)
                  Marker(
                    point: widget.userLocation!,
                    width: 24,
                    height: 24,
                    child: const Icon(
                      Icons.my_location_rounded,
                      color: Colors.blue,
                      semanticLabel: 'Tu ubicación aproximada',
                    ),
                  ),
                if (widget.draftLocation != null)
                  Marker(
                    point: widget.draftLocation!,
                    width: 40,
                    height: 40,
                    child: const Icon(
                      Icons.add_location_alt_rounded,
                      color: AppColors.primary,
                      size: 38,
                      semanticLabel: 'Ubicación seleccionada para registrar',
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          right: 8,
          top: 8,
          child: Column(
            children: [
              _control('Acercar mapa', Icons.add, () {
                if (_ready) {
                  _controller.move(
                    _controller.camera.center,
                    (_controller.camera.zoom + 1).clamp(3, 18),
                  );
                }
              }),
              const SizedBox(height: 6),
              _control('Alejar mapa', Icons.remove, () {
                if (_ready) {
                  _controller.move(
                    _controller.camera.center,
                    (_controller.camera.zoom - 1).clamp(3, 18),
                  );
                }
              }),
              if (widget.onLocate != null) ...[
                const SizedBox(height: 6),
                _control(
                  widget.locating ? 'Obteniendo ubicación' : 'Mi ubicación',
                  widget.locating
                      ? Icons.hourglass_top_rounded
                      : Icons.my_location_rounded,
                  widget.locating ? null : widget.onLocate,
                ),
              ],
            ],
          ),
        ),
        if (_failed)
          Positioned(
            left: 8,
            bottom: 48,
            right: 62,
            child: Material(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'No se pudo cargar el mapa. Revisa tu conexión.',
                      style: TextStyle(fontSize: 12),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _failed = false;
                        _retry++;
                        _provider = _createProvider();
                      }),
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          left: 0,
          bottom: 0,
          right: 0,
          child: Material(
            color: AppColors.card.withValues(alpha: 0.95),
            child: InkWell(
              onTap: _attribution,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  '© OpenStreetMap contributors · ODbL',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.primary,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _control(String label, IconData icon, VoidCallback? onTap) => Material(
    color: AppColors.card,
    borderRadius: BorderRadius.circular(14),
    child: IconButton(
      tooltip: label,
      onPressed: onTap,
      icon: Icon(icon, color: AppColors.primary),
    ),
  );
}
