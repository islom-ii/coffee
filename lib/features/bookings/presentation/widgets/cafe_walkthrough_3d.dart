import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

class CafeWalkthrough3D extends StatefulWidget {
  final LatLng satelliteCenter;
  final Widget hallContent;

  const CafeWalkthrough3D({
    super.key,
    required this.satelliteCenter,
    required this.hallContent,
  });

  @override
  State<CafeWalkthrough3D> createState() => _CafeWalkthrough3DState();
}

class _CafeWalkthrough3DState extends State<CafeWalkthrough3D> {
  static const _satelliteUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

  final MapController _satelliteController = MapController();
  Offset _walkOffset = Offset.zero;
  Offset _cursorLook = Offset.zero;
  Offset? _lastDragPosition;
  Size _viewportSize = Size.zero;
  double _tiltX = 0.42;
  double _yawZ = 0;
  bool _mapReady = false;
  bool _satelliteLoaded = false;
  bool _satelliteFailed = false;
  bool _statusUpdateQueued = false;
  Timer? _loadTimeout;

  @override
  void initState() {
    super.initState();
    _startLoadTimeout();
  }

  @override
  void dispose() {
    _loadTimeout?.cancel();
    super.dispose();
  }

  void _startLoadTimeout() {
    _loadTimeout?.cancel();
    _loadTimeout = Timer(const Duration(seconds: 12), () {
      if (!mounted || _satelliteLoaded) return;
      setState(() => _satelliteFailed = true);
    });
  }

  void _onSatelliteTileReady() {
    if (_satelliteLoaded || _statusUpdateQueued || !mounted) return;
    _statusUpdateQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadTimeout?.cancel();
      setState(() {
        _statusUpdateQueued = false;
        _satelliteLoaded = true;
        _satelliteFailed = false;
      });
    });
  }

  void _onSatelliteTileError() {
    if (_satelliteLoaded ||
        _satelliteFailed ||
        _statusUpdateQueued ||
        !mounted) {
      return;
    }
    _statusUpdateQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _satelliteLoaded) return;
      _loadTimeout?.cancel();
      setState(() {
        _statusUpdateQueued = false;
        _satelliteFailed = true;
      });
    });
  }

  void _stepBy(Offset delta) {
    final limitX = _viewportSize.width * 0.2;
    final limitY = _viewportSize.height * 0.2;
    setState(() {
      _walkOffset = Offset(
        (_walkOffset.dx + delta.dx).clamp(-limitX, limitX),
        (_walkOffset.dy + delta.dy).clamp(-limitY, limitY),
      );
    });
    if (_mapReady) {
      final camera = _satelliteController.camera;
      final degreesPerPixel = 360 / (256 * math.pow(2, camera.zoom));
      final longitudeFactor = math
          .cos(camera.center.latitude * math.pi / 180)
          .abs()
          .clamp(0.01, 1.0);
      _satelliteController.move(
        LatLng(
          (camera.center.latitude - delta.dy * degreesPerPixel).clamp(
            -85.0,
            85.0,
          ),
          camera.center.longitude -
              delta.dx * degreesPerPixel / longitudeFactor,
        ),
        camera.zoom,
      );
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final previous = _lastDragPosition;
    _lastDragPosition = event.position;
    if (previous != null && event.buttons != 0) {
      _stepBy((event.position - previous) * 1.15);
    }
  }

  void _resetCamera() {
    if (_mapReady) {
      _satelliteController.move(widget.satelliteCenter, 16.8);
    }
    setState(() {
      _walkOffset = Offset.zero;
      _cursorLook = Offset.zero;
      _tiltX = 0.42;
      _yawZ = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final roomWidth = math.max(180.0, constraints.maxWidth - 32);
        final windowHeight = constraints.maxHeight < 360 ? 56.0 : 96.0;
        final roomHeight = math.max(
          72.0,
          constraints.maxHeight - windowHeight - 28,
        );
        _viewportSize = constraints.biggest;
        final showCameraControls =
            constraints.maxHeight >= 360 && constraints.maxWidth >= 380;
        final lookYaw = _yawZ + _cursorLook.dx * 0.14;
        final lookTilt = (_tiltX - _cursorLook.dy * 0.08).clamp(0.28, 0.92);
        final mapTransform = Matrix4.identity()
          ..setEntry(3, 2, 0.0005)
          ..rotateX(lookTilt * 0.12)
          ..rotateZ(lookYaw);
        final roomTransform = Matrix4.identity()
          ..translateByDouble(_walkOffset.dx, _walkOffset.dy, 0, 1)
          ..rotateZ(_yawZ)
          ..scaleByDouble(1, 0.8 + _tiltX * 0.48, 1, 1);
        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: MouseRegion(
            onHover: (event) {
              final renderObject = context.findRenderObject();
              if (renderObject is! RenderBox || renderObject.size.isEmpty) {
                return;
              }
              final nx =
                  ((event.localPosition.dx / renderObject.size.width) * 2 - 1)
                      .clamp(-1.0, 1.0);
              final ny =
                  ((event.localPosition.dy / renderObject.size.height) * 2 - 1)
                      .clamp(-1.0, 1.0);
              setState(() => _cursorLook = Offset(nx, ny));
            },
            onExit: (_) => setState(() => _cursorLook = Offset.zero),
            child: Listener(
              onPointerDown: (event) => _lastDragPosition = event.position,
              onPointerMove: _handlePointerMove,
              onPointerUp: (_) => _lastDragPosition = null,
              onPointerCancel: (_) => _lastDragPosition = null,
              onPointerSignal: (event) {
                if (event is! PointerScrollEvent) return;
                if (!_mapReady) return;
                final camera = _satelliteController.camera;
                final zoom = (camera.zoom - event.scrollDelta.dy * 0.002)
                    .clamp(2.0, 19.0)
                    .toDouble();
                _satelliteController.move(camera.center, zoom);
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Positioned.fill(
                    child: CustomPaint(painter: _SatelliteFallbackPainter()),
                  ),
                  Positioned.fill(
                    child: Transform(
                      alignment: Alignment.center,
                      transform: mapTransform,
                      child: FlutterMap(
                        mapController: _satelliteController,
                        options: MapOptions(
                          initialCenter: widget.satelliteCenter,
                          initialZoom: 16.8,
                          minZoom: 2,
                          maxZoom: 19,
                          backgroundColor: Colors.transparent,
                          onMapReady: () => _mapReady = true,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none,
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: _satelliteUrl,
                            userAgentPackageName:
                                'com.example.flutter_application_1',
                            maxZoom: 19,
                            keepBuffer: 2,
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
                                    if (tile.readyToDisplay &&
                                        !tile.loadError) {
                                      _onSatelliteTileReady();
                                    }
                                    return tile.loadError
                                        ? const SizedBox.shrink()
                                        : tileWidget;
                                  },
                                ),
                            errorTileCallback: (_, _, _) =>
                                _onSatelliteTileError(),
                          ),
                          SimpleAttributionLayer.singleLink(
                            text:
                                'Imagery © Esri, Maxar, Earthstar Geographics',
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.1),
                              Colors.black.withValues(alpha: 0.46),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Transform(
                      alignment: Alignment.center,
                      transform: roomTransform,
                      child: Container(
                        width: roomWidth + 32,
                        height: roomHeight + windowHeight + 28,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.68),
                            width: 3,
                          ),
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black54,
                              blurRadius: 32,
                              offset: Offset(0, 20),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            SizedBox(
                              height: windowHeight,
                              width: double.infinity,
                              child: _PanoramicWindow(
                                failed: _satelliteFailed,
                                loaded: _satelliteLoaded,
                              ),
                            ),
                            Expanded(
                              child: ColoredBox(
                                color: const Color(0xE61A202C)
                                    .withValues(alpha: 0.86),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: roomWidth,
                                    height: roomHeight,
                                    child: widget.hallContent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: _WalkHint(
                      color: colors.surface.withValues(alpha: 0.86),
                      loaded: _satelliteLoaded,
                      failed: _satelliteFailed,
                    ),
                  ),
                  if (showCameraControls) ...[
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: _CameraSliders(
                        tilt: _tiltX,
                        yaw: _yawZ,
                        onTiltChanged: (value) =>
                            setState(() => _tiltX = value),
                        onYawChanged: (value) => setState(() => _yawZ = value),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: _WalkPad(
                        accent: colors.primary,
                        onMove: _stepBy,
                        onReset: _resetCamera,
                      ),
                    ),
                  ] else
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton.filledTonal(
                        tooltip: 'Сбросить камеру',
                        visualDensity: VisualDensity.compact,
                        onPressed: _resetCamera,
                        icon: const Icon(Icons.center_focus_strong, size: 18),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PanoramicWindow extends StatelessWidget {
  final bool loaded;
  final bool failed;

  const _PanoramicWindow({required this.loaded, required this.failed});

  @override
  Widget build(BuildContext context) {
    final status = failed
        ? 'Спутник недоступен · офлайн-вид'
        : loaded
        ? 'Спутниковый вид · Ош'
        : 'Загрузка спутника…';

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(27)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: 0.62),
                width: 2,
              ),
            ),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.18),
                const Color(0xFF9CC9E6).withValues(alpha: 0.14),
              ],
            ),
          ),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
              child: Text(
                'ПАНОРАМНЫЕ ОКНА · $status',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  shadows: [Shadow(blurRadius: 4, color: Colors.black87)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WalkHint extends StatelessWidget {
  final Color color;
  final bool loaded;
  final bool failed;

  const _WalkHint({
    required this.color,
    required this.loaded,
    required this.failed,
  });

  @override
  Widget build(BuildContext context) {
    final status = failed
        ? 'Офлайн-спутник'
        : loaded
        ? 'Спутниковый вид'
        : 'Загрузка тайлов';
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Свайп — прогулка · курсор — обзор · колесо — зум',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
            ),
            Text(
              status,
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraSliders extends StatelessWidget {
  final double tilt;
  final double yaw;
  final ValueChanged<double> onTiltChanged;
  final ValueChanged<double> onYawChanged;

  const _CameraSliders({
    required this.tilt,
    required this.yaw,
    required this.onTiltChanged,
    required this.onYawChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.64),
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 142,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.view_in_ar_outlined,
                  color: Colors.white,
                  size: 16,
                ),
                Expanded(
                  child: Slider(
                    value: tilt,
                    min: 0.28,
                    max: 0.82,
                    onChanged: onTiltChanged,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.rotate_right, color: Colors.white, size: 16),
                Expanded(
                  child: Slider(
                    value: yaw,
                    min: -0.35,
                    max: 0.35,
                    onChanged: onYawChanged,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WalkPad extends StatelessWidget {
  final Color accent;
  final ValueChanged<Offset> onMove;
  final VoidCallback onReset;

  const _WalkPad({
    required this.accent,
    required this.onMove,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(Icons.keyboard_arrow_up, 'Шаг вперёд', const Offset(0, 48)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _button(
                Icons.keyboard_arrow_left,
                'Шаг влево',
                const Offset(48, 0),
              ),
              _button(Icons.center_focus_strong, 'Сбросить камеру', null),
              _button(
                Icons.keyboard_arrow_right,
                'Шаг вправо',
                const Offset(-48, 0),
              ),
            ],
          ),
          _button(Icons.keyboard_arrow_down, 'Шаг назад', const Offset(0, -48)),
        ],
      ),
    );
  }

  Widget _button(IconData icon, String tooltip, Offset? delta) {
    return SizedBox(
      width: 34,
      height: 34,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        onPressed: delta == null ? onReset : () => onMove(delta),
        icon: Icon(
          icon,
          size: 20,
          color: delta == null ? accent : Colors.white,
        ),
      ),
    );
  }
}

class _SatelliteFallbackPainter extends CustomPainter {
  const _SatelliteFallbackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF344B42),
    );
    final park = Paint()..color = const Color(0xFF49634B);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.18, size.height * 0.72),
        width: size.width * 0.34,
        height: size.height * 0.4,
      ),
      park,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.82, size.height * 0.24),
        width: size.width * 0.32,
        height: size.height * 0.3,
      ),
      park,
    );
    final road = Paint()
      ..color = const Color(0xFF7B8179)
      ..strokeWidth = math.max(5, size.shortestSide * 0.025).toDouble()
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(size.width * 0.08, size.height * 0.18),
      Offset(size.width * 0.94, size.height * 0.82),
      road,
    );
    canvas.drawLine(
      Offset(size.width * 0.1, size.height * 0.78),
      Offset(size.width * 0.87, size.height * 0.22),
      road,
    );
    final buildings = Paint()..color = const Color(0xFF756D5F);
    for (var row = 0; row < 5; row++) {
      for (var column = 0; column < 7; column++) {
        final left = size.width * (0.08 + column * 0.13);
        final top = size.height * (0.08 + row * 0.18);
        canvas.drawRect(
          Rect.fromLTWH(left, top, size.width * 0.065, size.height * 0.075),
          buildings,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SatelliteFallbackPainter oldDelegate) => false;
}
