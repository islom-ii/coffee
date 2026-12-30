import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show Factory;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../../features/profile/domain/delivery_address.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

enum MapLayerMode { streets, satellite }

class FoodPointOsmMap extends StatefulWidget {
  final LatLng center;
  final double initialZoom;
  final double height;
  final LatLng branchPoint;
  final LatLng? customerPoint;
  final List<LatLng>? routePoints;
  final bool showBranchMarker;
  final bool showRoute;
  final MapLayerMode initialLayerMode;
  final ValueChanged<LatLng>? onTapMap;

  const FoodPointOsmMap({
    super.key,
    required this.center,
    this.initialZoom = 16,
    this.height = 380,
    required this.branchPoint,
    this.customerPoint,
    this.routePoints,
    this.showBranchMarker = true,
    this.showRoute = true,
    this.initialLayerMode = MapLayerMode.streets,
    this.onTapMap,
  });

  @override
  State<FoodPointOsmMap> createState() => _FoodPointOsmMapState();
}

class _FoodPointOsmMapState extends State<FoodPointOsmMap> {
  final MapController _controller = MapController();
  Timer? _loadTimeout;

  MethodChannel? _native;
  bool get apple => Platform.isIOS;
  Map<String, dynamic> get params => {
    'center': widget.center.pair,
    if (widget.showBranchMarker) 'origin': widget.branchPoint.pair,
    if (widget.customerPoint != null) 'destination': widget.customerPoint!.pair,
    'path': [
      if (widget.showRoute)
        for (final p in widget.routePoints ?? <LatLng>[]) p.pair,
    ],
    'editable': widget.onTapMap != null,
    'satellite': _layerMode == MapLayerMode.satellite,
  };

  void _created(int id) {
    if (!mounted) return;
    _native = MethodChannel('foodpoint/map/$id')
      ..setMethodCallHandler((call) async {
        if (!mounted || call.method != 'tap') return;
        final point = call.arguments as List;
        widget.onTapMap?.call(LatLng(point[0], point[1]));
      });
    _native?.invokeMethod<void>('update', params);
  }

  void _frame() {
    if (apple) {
      _native?.invokeMethod<void>('fit');
      return;
    }
    if (widget.customerPoint == null || !widget.showBranchMarker) {
      _controller.move(widget.customerPoint ?? widget.center, 16);
      return;
    }
    _controller.fitCamera(
      CameraFit.coordinates(
        coordinates: [
          widget.branchPoint,
          widget.customerPoint!,
          ...?widget.routePoints,
        ],
        maxZoom: 17,
        padding: const EdgeInsets.fromLTRB(42, 91, 60, 48),
      ),
    );
  }

  void _focus(LatLng p) {
    if (apple) {
      _native?.invokeMethod<void>('center', p.pair);
    } else {
      _controller.move(p, 17);
    }
  }

  @override
  void didUpdateWidget(covariant FoodPointOsmMap old) {
    super.didUpdateWidget(old);
    if (old.customerPoint != widget.customerPoint ||
        old.branchPoint != widget.branchPoint ||
        old.routePoints != widget.routePoints ||
        old.center != widget.center) {
      if (apple) _native?.invokeMethod<void>('update', params);
      if (old.routePoints != widget.routePoints && widget.showRoute) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _frame();
        });
      }
    }
  }

  bool _hasLoadedTile = false;
  bool _loadFailed = false;
  int _sourceGeneration = 0;
  late MapLayerMode _layerMode = widget.initialLayerMode;

  String get _tileUrl {
    if (_layerMode == MapLayerMode.satellite) {
      return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
    }
    return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  }

  String get _attribution => _layerMode == MapLayerMode.satellite
      ? 'Imagery © Esri, Maxar, Earthstar Geographics, and the GIS User Community'
      : '© OpenStreetMap contributors';

  @override
  void initState() {
    super.initState();
    if (!apple) _startLoadTimeout();
  }

  @override
  void dispose() {
    _loadTimeout?.cancel();
    _native?.setMethodCallHandler(null);
    _controller.dispose();
    super.dispose();
  }

  void _startLoadTimeout() {
    _loadTimeout?.cancel();
    _loadTimeout = Timer(const Duration(seconds: 12), () {
      if (!mounted || _hasLoadedTile) return;
      setState(() => _loadFailed = true);
    });
  }

  void _onTileReady(int generation) {
    if (generation != _sourceGeneration || _hasLoadedTile) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _sourceGeneration || _hasLoadedTile) {
        return;
      }
      _loadTimeout?.cancel();
      setState(() {
        _hasLoadedTile = true;
        _loadFailed = false;
      });
    });
  }

  void _onTileError(int generation) {
    if (generation != _sourceGeneration || !mounted) return;
    if (!_hasLoadedTile) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            generation == _sourceGeneration &&
            !_hasLoadedTile &&
            !_loadFailed) {
          setState(() => _loadFailed = true);
        }
      });
    }
  }

  void _retryTiles() {
    setState(() {
      _sourceGeneration++;
      _hasLoadedTile = false;
      _loadFailed = false;
    });
    _startLoadTimeout();
  }

  void _setLayerMode(MapLayerMode mode) {
    if (_layerMode == mode) return;
    setState(() {
      _layerMode = mode;

      _sourceGeneration++;
      _hasLoadedTile = false;
      _loadFailed = false;
    });
    if (apple) {
      _native?.invokeMethod<void>('update', params);
    } else {
      _startLoadTimeout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final route = widget.routePoints;
    final linePoints = widget.showRoute && route != null
        ? route
        : const <LatLng>[];
    final sourceGeneration = _sourceGeneration;
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            if (apple)
              UiKitView(
                viewType: 'foodpoint/map',
                creationParams: params,
                creationParamsCodec: const StandardMessageCodec(),
                onPlatformViewCreated: _created,
                gestureRecognizers: {
                  Factory<OneSequenceGestureRecognizer>(
                    () => EagerGestureRecognizer(),
                  ),
                },
              )
            else
              FlutterMap(
                mapController: _controller,
                options: MapOptions(
                  initialCenter: widget.center,
                  initialZoom: widget.initialZoom,
                  minZoom: 5,
                  onMapReady: () {
                    if (widget.showBranchMarker &&
                        widget.customerPoint != null) {
                      _frame();
                    }
                  },
                  maxZoom: 19,
                  onTap: widget.onTapMap == null
                      ? null
                      : (_, point) => widget.onTapMap!(point),
                ),
                children: [
                  TileLayer(
                    key: ValueKey(sourceGeneration),
                    urlTemplate: _tileUrl,
                    userAgentPackageName: 'com.baamangg.foodpoint',
                    maxNativeZoom: _layerMode == MapLayerMode.satellite
                        ? 18
                        : 19,
                    maxZoom: 19,
                    keepBuffer: 3,
                    panBuffer: 1,
                    tileProvider: NetworkTileProvider(
                      cachingProvider:
                          BuiltInMapCachingProvider.getOrCreateInstance(
                            maxCacheSize: 128 * 1024 * 1024,
                          ),
                    ),
                    tileBuilder: (context, tileWidget, tile) =>
                        ListenableBuilder(
                          listenable: tile,
                          builder: (context, _) {
                            if (tile.readyToDisplay && !tile.loadError) {
                              _onTileReady(sourceGeneration);
                            }
                            return tileWidget;
                          },
                        ),
                    errorTileCallback: (_, _, _) =>
                        _onTileError(sourceGeneration),
                  ),
                  if (linePoints.length >= 2)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: linePoints,
                          strokeWidth: 5,
                          color: colors.primary,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      if (widget.showBranchMarker)
                        Marker(
                          point: widget.branchPoint,
                          width: 92,
                          height: 56,
                          child: _MapMarker(
                            icon: Icons.storefront,
                            label: 'FoodPoint',
                            color: colors.primary,
                          ),
                        ),
                      if (widget.customerPoint case final destination?)
                        Marker(
                          point: destination,
                          width: 92,
                          height: 56,
                          child: _MapMarker(
                            icon: Icons.person_pin_circle,
                            label: 'Вход',
                            color: colors.error,
                          ),
                        ),
                    ],
                  ),
                  SimpleAttributionLayer.singleLink(text: _attribution),
                ],
              ),
            Positioned(
              left: 10,
              top: 10,
              child: _MapLayerToggle(
                mode: _layerMode,
                onChanged: _setLayerMode,
              ),
            ),
            Positioned(
              right: 10,
              top: 10,
              child: Column(
                children: [
                  if (widget.customerPoint != null) ...[
                    _MapButton(
                      icon: Icons.pin_drop_outlined,
                      tooltip: 'К точке входа',
                      onTap: () => _focus(widget.customerPoint!),
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (widget.showBranchMarker)
                    _MapButton(
                      icon: Icons.center_focus_strong,
                      tooltip: 'Показать весь маршрут',
                      onTap: _frame,
                    ),
                ],
              ),
            ),
            if (!apple && (!_hasLoadedTile || _loadFailed))
              Positioned(
                left: 10,
                bottom: 35,
                right: 16,
                child: _TileStatus(
                  failed: _loadFailed,

                  satellite: _layerMode == MapLayerMode.satellite,
                  onRetry: _retryTiles,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TileStatus extends StatelessWidget {
  final bool failed;

  final bool satellite;
  final VoidCallback onRetry;

  const _TileStatus({
    required this.failed,

    required this.satellite,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(10),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!failed)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(Icons.wifi_off, size: 17, color: colors.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                failed
                    ? (satellite
                          ? 'Спутник недоступен. Попробуйте улицы.'
                          : 'Карта недоступна · проверьте сеть')
                    : 'Загружаем карту…',
                maxLines: 2,
                style: const TextStyle(fontSize: 11),
              ),
            ),
            if (failed)
              IconButton(
                tooltip: 'Повторить загрузку',
                visualDensity: VisualDensity.compact,
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
              ),
          ],
        ),
      ),
    );
  }
}

class _MapLayerToggle extends StatelessWidget {
  final MapLayerMode mode;
  final ValueChanged<MapLayerMode> onChanged;

  const _MapLayerToggle({required this.mode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final nextMode = mode == MapLayerMode.streets
        ? MapLayerMode.satellite
        : MapLayerMode.streets;
    final label = mode == MapLayerMode.streets ? 'Спутник' : 'Улицы';
    return Material(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(10),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onChanged(nextMode),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                mode == MapLayerMode.streets
                    ? Icons.satellite_alt_outlined
                    : Icons.map_outlined,
                size: 19,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapMarker extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MapMarker({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 30, color: color),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}

class _MapButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(10),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 20)),
        ),
      ),
    );
  }
}
