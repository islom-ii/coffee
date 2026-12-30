import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

class RealisticPineTree3D extends StatefulWidget {
  final double width;
  final double height;
  final bool flipX;

  const RealisticPineTree3D({
    super.key,
    this.width = 160,
    this.height = 230,
    this.flipX = false,
  });

  @override
  State<RealisticPineTree3D> createState() => _RealisticPineTree3DState();
}

class _RealisticPineTree3DState extends State<RealisticPineTree3D>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _time = ValueNotifier(0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _time.value = elapsed.inMicroseconds / 1e6;
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget tree = SizedBox(
      width: widget.width,
      height: widget.height,
      child: CustomPaint(painter: _PineTree3DPainter(time: _time)),
    );
    if (widget.flipX) tree = Transform.flip(flipX: true, child: tree);
    return IgnorePointer(child: tree);
  }
}

class _PineTree3DPainter extends CustomPainter {
  final ValueListenable<double> time;

  static const _bulbColors = [
    Color(0xFFFF3B5C),
    Color(0xFFFFD166),
    Color(0xFF38BDF8),
    Color(0xFF22C55E),
    Color(0xFFC084FC),
    Color(0xFFFF8A00),
  ];

  _PineTree3DPainter({required this.time}) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    if (width <= 0 || height <= 0) return;

    final phase = time.value;
    final sway = math.sin(phase * 1.15) * 0.022;
    canvas
      ..save()
      ..translate(width * 0.5, height * 0.96)
      ..rotate(sway)
      ..translate(-width * 0.5, -height * 0.96);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(width * 0.5, height * 0.96),
        width: width * 0.72,
        height: height * 0.05,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    final trunkRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(width * 0.43, height * 0.84, width * 0.14, height * 0.13),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      trunkRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF2E1A0F), Color(0xFF6B3E26), Color(0xFF3A2114)],
        ).createShader(trunkRect.outerRect),
    );

    const tiers = 6;
    for (var index = 0; index < tiers; index++) {
      final progress = index / (tiers - 1);
      final top = height * (0.12 + progress * 0.58);
      final bottom = height * (0.31 + progress * 0.58);
      final halfWidth = width * (0.19 + progress * 0.34);
      final centerX = width * 0.5;

      final branch = Path()
        ..moveTo(centerX, top)
        ..cubicTo(
          centerX + halfWidth * 0.55,
          top + (bottom - top) * 0.35,
          centerX + halfWidth * 1.08,
          bottom - 8,
          centerX + halfWidth,
          bottom,
        )
        ..quadraticBezierTo(
          centerX,
          bottom + height * 0.045,
          centerX - halfWidth,
          bottom,
        )
        ..cubicTo(
          centerX - halfWidth * 1.08,
          bottom - 8,
          centerX - halfWidth * 0.55,
          top + (bottom - top) * 0.35,
          centerX,
          top,
        )
        ..close();

      final branchBounds = Rect.fromLTWH(
        centerX - halfWidth,
        top,
        halfWidth * 2,
        bottom - top,
      );
      canvas.drawPath(
        branch,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0, 0.48, 1],
            colors: [
              Color.lerp(
                const Color(0xFF2E8B57),
                const Color(0xFF14532D),
                progress,
              )!,
              Color.lerp(
                const Color(0xFF14532D),
                const Color(0xFF062E1B),
                progress,
              )!,
              const Color(0xFF041C11),
            ],
          ).createShader(branchBounds),
      );

      final frostPaint = Paint()
        ..color = const Color(0xFFDFF7EC).withValues(alpha: 0.24)
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round;
      const spikes = 13;
      for (var spike = 1; spike < spikes; spike++) {
        final t = spike / spikes;
        final x = centerX - halfWidth * t;
        final y = top + (bottom - top) * t + math.sin(t * math.pi) * 6;
        canvas.drawLine(Offset(x, y), Offset(x - 5, y + 4), frostPaint);
        canvas.drawLine(
          Offset(width - x, y),
          Offset(width - x + 5, y + 4),
          frostPaint,
        );
      }
    }

    _drawGarland(canvas, width, height, phase);
    _drawOrnaments(canvas, width, height, phase);

    final starCenter = Offset(width * 0.5, height * 0.085);
    canvas.drawCircle(
      starCenter,
      20,
      Paint()
        ..color = const Color(0xFFFFD166).withValues(alpha: 0.42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    _drawStar(canvas, starCenter, 13, 5.5);
    canvas.restore();
  }

  void _drawGarland(Canvas canvas, double width, double height, double phase) {
    final rng = math.Random(99);
    final bulbs = <Offset>[];
    for (var index = 0; index < 28; index++) {
      final fraction = index / 27;
      final y = height * (0.18 + fraction * 0.68);
      final spread = width * (0.11 + fraction * 0.36);
      final side = (index.isEven ? -1 : 1) * (0.35 + 0.65 * rng.nextDouble());
      bulbs.add(Offset(width * 0.5 + side * spread, y));
    }

    final wirePath = Path()..moveTo(bulbs.first.dx, bulbs.first.dy);
    for (var index = 1; index < bulbs.length; index++) {
      final previous = bulbs[index - 1];
      final current = bulbs[index];
      wirePath.quadraticBezierTo(
        (previous.dx + current.dx) * 0.5,
        math.max(previous.dy, current.dy) + 6,
        current.dx,
        current.dy,
      );
    }
    canvas.drawPath(
      wirePath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    for (var index = 0; index < bulbs.length; index++) {
      final point = bulbs[index];
      final color = _bulbColors[index % _bulbColors.length];
      final glow =
          0.45 + 0.55 * (0.5 + 0.5 * math.sin(phase * 3.8 + index * 0.9));
      canvas.drawCircle(
        point,
        10 * glow,
        Paint()
          ..color = color.withValues(alpha: 0.34 * glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.drawCircle(point, 3.4, Paint()..color = color);
      canvas.drawCircle(
        point.translate(-1.2, -1.2),
        1.1,
        Paint()..color = Colors.white.withValues(alpha: 0.88),
      );
    }
  }

  void _drawOrnaments(
    Canvas canvas,
    double width,
    double height,
    double phase,
  ) {
    const positions = [
      (x: 0.37, y: 0.31, color: Color(0xFFFFD166)),
      (x: 0.62, y: 0.38, color: Color(0xFFFF3B5C)),
      (x: 0.29, y: 0.48, color: Color(0xFF38BDF8)),
      (x: 0.72, y: 0.54, color: Color(0xFFC084FC)),
      (x: 0.40, y: 0.63, color: Color(0xFFFF3B5C)),
      (x: 0.65, y: 0.70, color: Color(0xFFFFD166)),
      (x: 0.23, y: 0.76, color: Color(0xFF38BDF8)),
      (x: 0.77, y: 0.82, color: Color(0xFF22C55E)),
    ];

    for (var index = 0; index < positions.length; index++) {
      final ornament = positions[index];
      final center = Offset(width * ornament.x, height * ornament.y);
      final radius = width * (index.isEven ? 0.042 : 0.036);
      final color = ornament.color;
      final highlight = 0.76 + 0.24 * math.sin(phase * 1.8 + index * 0.9).abs();
      final bounds = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius + 2,
        Paint()
          ..color = color.withValues(alpha: 0.24 * highlight)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.38, -0.42),
            colors: [
              Color.lerp(color, Colors.white, 0.72)!,
              color,
              Color.lerp(color, Colors.black, 0.58)!,
            ],
            stops: const [0, 0.42, 1],
          ).createShader(bounds),
      );
      canvas.drawCircle(
        center.translate(-radius * 0.33, -radius * 0.38),
        radius * 0.16,
        Paint()..color = Colors.white.withValues(alpha: 0.86),
      );
    }
  }

  void _drawStar(
    Canvas canvas,
    Offset center,
    double outerRadius,
    double innerRadius,
  ) {
    final path = Path();
    for (var index = 0; index < 10; index++) {
      final radius = index.isEven ? outerRadius : innerRadius;
      final angle = -math.pi / 2 + index * math.pi / 5;
      final point = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFE082));
  }

  @override
  bool shouldRepaint(covariant _PineTree3DPainter oldDelegate) =>
      oldDelegate.time != time;
}
