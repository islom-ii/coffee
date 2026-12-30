import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

class FestiveLightsBar extends StatefulWidget {
  final double height;
  final int count;

  const FestiveLightsBar({super.key, this.height = 88, this.count = 11});

  @override
  State<FestiveLightsBar> createState() => _FestiveLightsBarState();
}

class _FestiveLightsBarState extends State<FestiveLightsBar>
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
    return IgnorePointer(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: CustomPaint(
          painter: _FestiveLightsPainter(
            time: _time,
            count: widget.count.clamp(2, 40),
          ),
        ),
      ),
    );
  }
}

class _FestiveLightsPainter extends CustomPainter {
  final ValueListenable<double> time;
  final int count;

  static const _colors = [
    Color(0xFFFF4D6D),
    Color(0xFFFFBE0B),
    Color(0xFF00F5D4),
    Color(0xFF3A86FF),
    Color(0xFFFF006E),
    Color(0xFF8AC926),
  ];

  _FestiveLightsPainter({required this.time, required this.count})
    : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || count < 2) return;
    final phase = time.value;
    final step = size.width / (count + 1);
    final points = List.generate(count, (index) {
      final x = step * (index + 1);
      final y = 20 + math.sin(phase * 1.4 + index * 0.6) * 2.5;
      return Offset(x, y);
    });

    final wire = Path()..moveTo(points.first.dx, points.first.dy - 8);
    for (var index = 1; index < count; index++) {
      final previous = points[index - 1];
      final current = points[index];
      wire.quadraticBezierTo(
        (previous.dx + current.dx) * 0.5,
        math.max(previous.dy, current.dy) + 5,
        current.dx,
        current.dy - 8,
      );
    }
    canvas.drawPath(
      wire,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    for (var index = 0; index < count; index++) {
      final point = points[index];
      final swing = math.sin(phase * 2 + index * 0.85) * 3;
      final center = Offset(point.dx + swing, point.dy + 7);
      final color = _colors[index % _colors.length];
      final pulse =
          0.55 + 0.45 * (0.5 + 0.5 * math.sin(phase * 3.2 + index * 1.2));

      final cone = Path()
        ..moveTo(center.dx - 6, center.dy + 8)
        ..lineTo(center.dx + 6, center.dy + 8)
        ..lineTo(center.dx + 36, size.height)
        ..lineTo(center.dx - 36, size.height)
        ..close();
      canvas.drawPath(
        cone,
        Paint()
          ..shader =
              LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  color.withValues(alpha: 0.28 * pulse),
                  color.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromLTRB(
                  center.dx - 36,
                  center.dy + 8,
                  center.dx + 36,
                  size.height,
                ),
              ),
      );

      final cap = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy - 9),
          width: 14,
          height: 7,
        ),
        const Radius.circular(3),
      );
      canvas.drawRRect(cap, Paint()..color = const Color(0xFF1F2937));
      canvas.drawCircle(
        center,
        9,
        Paint()
          ..color = color.withValues(alpha: 0.45 * pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 12, height: 15),
        Paint()
          ..shader =
              RadialGradient(
                center: const Alignment(-0.35, -0.45),
                colors: [
                  Color.lerp(color, Colors.white, 0.68)!,
                  color,
                  Color.lerp(color, Colors.black, 0.25)!,
                ],
              ).createShader(
                Rect.fromCenter(center: center, width: 12, height: 15),
              ),
      );
      canvas.drawCircle(
        center.translate(-2.2, -3),
        2.3,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FestiveLightsPainter oldDelegate) =>
      oldDelegate.time != time || oldDelegate.count != count;
}
