import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/cafe_floor_models.dart';

class Cafe3DHallViewer extends StatefulWidget {
  final List<CafeTableZone> tables;
  final List<CafeSeat> seats;
  final String? selectedSeatId;
  final ValueChanged<CafeSeat> onSelectSeat;
  final String windowLabel;
  final String entranceLabel;
  final String Function(CafeSeat) seatStatusLabel;
  final String Function(CafeTableZone) tableLabel;
  final String Function(CafeTableZone) zoneLabel;
  final bool walkMode;

  const Cafe3DHallViewer({
    super.key,
    required this.tables,
    required this.seats,
    required this.selectedSeatId,
    required this.onSelectSeat,
    required this.windowLabel,
    required this.entranceLabel,
    required this.seatStatusLabel,
    required this.tableLabel,
    required this.zoneLabel,
    this.walkMode = false,
  });

  @override
  State<Cafe3DHallViewer> createState() => _Cafe3DHallViewerState();
}

class _Cafe3DHallViewerState extends State<Cafe3DHallViewer> {
  final _camera = TransformationController();

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  double _tilt = 0.68;
  double _rotation = -0.07;

  @override
  Widget build(BuildContext context) {
    final compact = widget.walkMode || MediaQuery.sizeOf(context).height < 700;
    void resetView() => setState(() {
      _camera.value = Matrix4.identity();
      _tilt = 0.68;
      _rotation = -0.07;
    });

    return Column(
      children: [
        if (!compact)
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Перемещайте и масштабируйте план · настройте угол обзора',
                  maxLines: 2,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Сбросить вид',
                visualDensity: VisualDensity.compact,
                onPressed: resetView,
                icon: const Icon(Icons.view_in_ar_outlined),
              ),
            ],
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final transform = Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateX(_tilt)
                ..rotateZ(_rotation);
              final scene = SizedBox(
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                child: _HallScene(
                  tables: widget.tables,
                  seats: widget.seats,
                  selectedSeatId: widget.selectedSeatId,
                  onSelectSeat: widget.onSelectSeat,
                  windowLabel: widget.windowLabel,
                  entranceLabel: widget.entranceLabel,
                  seatStatusLabel: widget.seatStatusLabel,
                  tableLabel: widget.tableLabel,
                  zoneLabel: widget.zoneLabel,
                  floorTransform: transform,
                ),
              );
              return ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: widget.walkMode
                    ? scene
                    : InteractiveViewer(
                        transformationController: _camera,
                        minScale: 0.8,
                        maxScale: 2.5,
                        boundaryMargin: const EdgeInsets.all(60),
                        child: scene,
                      ),
              );
            },
          ),
        ),
        if (!widget.walkMode) ...[
          SizedBox(height: compact ? 0 : 6),
          Row(
            children: [
              const Icon(Icons.view_in_ar_outlined, size: 17),
              if (!compact) ...[
                const SizedBox(width: 4),
                const Text('Угол', style: TextStyle(fontSize: 11)),
              ],
              Expanded(
                child: Slider(
                  value: _tilt,
                  min: 0.45,
                  max: 0.95,
                  onChanged: (value) => setState(() => _tilt = value),
                ),
              ),
              const Icon(Icons.rotate_right, size: 17),
              Expanded(
                child: Slider(
                  value: _rotation,
                  min: -0.35,
                  max: 0.35,
                  onChanged: (value) => setState(() => _rotation = value),
                ),
              ),
              if (compact)
                IconButton(
                  tooltip: 'Сбросить вид',
                  visualDensity: VisualDensity.compact,
                  onPressed: resetView,
                  icon: const Icon(Icons.refresh, size: 18),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _HallScene extends StatelessWidget {
  final List<CafeTableZone> tables;
  final List<CafeSeat> seats;
  final String? selectedSeatId;
  final ValueChanged<CafeSeat> onSelectSeat;
  final String windowLabel;
  final String entranceLabel;
  final String Function(CafeSeat) seatStatusLabel;
  final String Function(CafeTableZone) tableLabel;
  final String Function(CafeTableZone) zoneLabel;
  final Matrix4 floorTransform;

  const _HallScene({
    required this.tables,
    required this.seats,
    required this.selectedSeatId,
    required this.onSelectSeat,
    required this.windowLabel,
    required this.entranceLabel,
    required this.seatStatusLabel,
    required this.tableLabel,
    required this.zoneLabel,
    required this.floorTransform,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final tableWidth = math.min(126.0, width * 0.39);
        final tableHeight = math.min(110.0, math.max(56.0, height * 0.23));
        final verticalInset = math.min(22.0, height * 0.06);
        final maxTableTop = math.max(
          verticalInset,
          height - tableHeight - verticalInset,
        );

        return Stack(
          children: [
            Positioned.fill(
              child: Transform(
                alignment: Alignment.center,
                transform: floorTransform,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            colors.surfaceContainerHighest,
                            Color.lerp(colors.surface, colors.primary, 0.09)!,
                          ],
                        ),
                        border: Border.all(
                          color: colors.onSurface.withValues(alpha: 0.2),
                          width: 4,
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    CustomPaint(
                      painter: _FloorGridPainter(
                        colors.onSurface.withValues(alpha: 0.07),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 18,
              right: 18,
              child: _HallLabel(
                text: windowLabel,
                color: colors.primary.withValues(alpha: 0.16),
                border: colors.primary.withValues(alpha: 0.65),
              ),
            ),
            Positioned(
              bottom: 8,
              left: width * 0.29,
              right: width * 0.29,
              child: _HallLabel(
                text: entranceLabel,
                color: colors.onSurface.withValues(alpha: 0.1),
                border: colors.onSurface.withValues(alpha: 0.3),
              ),
            ),
            for (final table in tables)
              Positioned(
                left: (width * table.xRatio - tableWidth / 2)
                    .clamp(4.0, math.max(4.0, width - tableWidth - 4))
                    .toDouble(),
                top: (height * table.yRatio - tableHeight / 2)
                    .clamp(verticalInset, maxTableTop)
                    .toDouble(),
                width: tableWidth,
                height: tableHeight,
                child: _TableIsland(
                  table: table,
                  seats: seats
                      .where((seat) => seat.tableId == table.id)
                      .toList(),
                  selectedSeatId: selectedSeatId,
                  onSelectSeat: onSelectSeat,
                  tableLabel: tableLabel(table),
                  zoneLabel: zoneLabel(table),
                  seatStatusLabel: seatStatusLabel,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TableIsland extends StatelessWidget {
  final CafeTableZone table;
  final List<CafeSeat> seats;
  final String? selectedSeatId;
  final ValueChanged<CafeSeat> onSelectSeat;
  final String tableLabel;
  final String zoneLabel;
  final String Function(CafeSeat) seatStatusLabel;

  const _TableIsland({
    required this.table,
    required this.seats,
    required this.selectedSeatId,
    required this.onSelectSeat,
    required this.tableLabel,
    required this.zoneLabel,
    required this.seatStatusLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final split = (seats.length / 2).ceil();

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: seats
              .take(split)
              .map(
                (seat) => _HallSeat(
                  seat: seat,
                  selected: selectedSeatId == seat.id,
                  statusLabel: seatStatusLabel(seat),
                  onTap: () => onSelectSeat(seat),
                ),
              )
              .toList(),
        ),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 9,
                left: 4,
                right: 4,
                bottom: 2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.34),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: colors.shadow.withValues(alpha: 0.3),
                        blurRadius: 5,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 2,
                left: 4,
                right: 4,
                bottom: 8,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(colors.primary, colors.surface, 0.72)!,
                        colors.surface.withValues(alpha: 0.92),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: table.nearWindow
                          ? colors.primary.withValues(alpha: 0.75)
                          : colors.onSurface.withValues(alpha: 0.2),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tableLabel,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          zoneLabel,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.onSurface.withValues(alpha: 0.72),
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: _Chair(color: colors.primary.withValues(alpha: 0.28)),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: _Chair(color: colors.primary.withValues(alpha: 0.28)),
              ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: seats
              .skip(split)
              .map(
                (seat) => _HallSeat(
                  seat: seat,
                  selected: selectedSeatId == seat.id,
                  statusLabel: seatStatusLabel(seat),
                  onTap: () => onSelectSeat(seat),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _HallSeat extends StatelessWidget {
  final CafeSeat seat;
  final bool selected;
  final String statusLabel;
  final VoidCallback onTap;

  const _HallSeat({
    required this.seat,
    required this.selected,
    required this.statusLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final booked = seat.status == SeatStatus.booked;
    final background = booked
        ? const Color(0xFFDC2626)
        : selected
        ? const Color(0xFF2563EB)
        : const Color(0xFF16A34A);

    return Tooltip(
      message: 'Стол ${seat.tableId} · место ${seat.seatNumber} · $statusLabel',
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(7),
        elevation: booked ? 0 : 3,
        child: InkWell(
          onTap: booked ? null : onTap,
          borderRadius: BorderRadius.circular(7),
          child: SizedBox(
            width: 30,
            height: 24,
            child: Center(
              child: Text(
                'S${seat.seatNumber}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chair extends StatelessWidget {
  final Color color;

  const _Chair({required this.color});

  @override
  Widget build(BuildContext context) => Container(
    width: 9,
    margin: const EdgeInsets.symmetric(vertical: 9),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: color.withValues(alpha: 0.9)),
      boxShadow: const [
        BoxShadow(color: Colors.black12, blurRadius: 3, offset: Offset(0, 2)),
      ],
    ),
  );
}

class _HallLabel extends StatelessWidget {
  final String text;
  final Color color;
  final Color border;

  const _HallLabel({
    required this.text,
    required this.color,
    required this.border,
  });

  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    height: 22,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: border),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w900),
    ),
  );
}

class _FloorGridPainter extends CustomPainter {
  final Color color;

  const _FloorGridPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const spacing = 28.0;
    for (var x = 0.0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FloorGridPainter oldDelegate) =>
      oldDelegate.color != color;
}
