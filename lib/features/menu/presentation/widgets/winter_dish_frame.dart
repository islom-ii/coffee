import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:foodpoint/core/widgets/winter_snow_background.dart';

/// Seasonal table decorations stay separate from the restaurant's photographs.
class WinterDishFrame extends StatelessWidget {
  final Widget child;
  final String variant;
  const WinterDishFrame({
    super.key,
    required this.child,
    required this.variant,
  });

  @override
  Widget build(BuildContext context) {
    if (!SnowTrim.enabled(context)) return child;
    return CustomPaint(
      foregroundPainter: _WinterTable(variant.hashCode),
      child: child,
    );
  }
}

class _WinterTable extends CustomPainter {
  final int seed;
  const _WinterTable(this.seed);

  @override
  bool? hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide < 64) return;
    final bounds = Offset.zero & size;
    final scale = (size.shortestSide / 155).clamp(.54, 1.32);
    final random = math.Random(seed);
    canvas.save();
    canvas.clipRect(bounds);
    final paint = Paint();
    paint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0x70437790),
        Colors.transparent,
        Colors.transparent,
        Color(0x99071f24),
      ],
      stops: [0, .24, .68, 1],
    ).createShader(bounds);
    canvas.drawRect(bounds, paint);
    paint.shader = null;
    canvas.translate(0, size.height);
    canvas.scale(scale);
    final w = size.width / scale, h = size.height / scale;
    final right = seed.isEven;
    if (right) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    // Fir sprigs extend along the table edge, away from the plate.
    for (final angle in [-.11, -.47, -1.19]) {
      canvas.save();
      canvas.translate(-3, 3);
      canvas.rotate(angle);
      final length = angle < -1 ? 46.0 : 62 + random.nextDouble() * 14;
      paint
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2
        ..color = const Color(0xff624332);
      canvas.drawLine(Offset.zero, Offset(length, 0), paint);
      for (var i = 0; i < 28; i++) {
        final x = length * i / 30;
        for (final side in [-1, 1]) {
          final tip = Offset(
            x + 6 + random.nextDouble() * 6,
            side * (5 + random.nextDouble() * 9) * (1 - i / 42),
          );
          paint
            ..strokeWidth = 1.7
            ..color = const [
              Color(0xff123c32),
              Color(0xff27614b),
              Color(0xff57856b),
            ][i % 3];
          canvas.drawLine(Offset(x, 0), tip, paint);
          if (side < 0 && i % 3 == 0) {
            paint
              ..strokeWidth = 1
              ..color = const Color(0xcde8faff);
            canvas.drawLine(Offset.lerp(Offset(x, 0), tip, .63)!, tip, paint);
          }
        }
      }
      canvas.restore();
    }
    for (final center in const [
      Offset(15, -22),
      Offset(24, -15),
      Offset(12, -11),
    ]) {
      final rect = Rect.fromCircle(center: center, radius: 6);
      paint.shader = const RadialGradient(
        center: Alignment(-.37, -.42),
        radius: .73,
        colors: [Color(0xffffac91), Color(0xffcb2534), Color(0xff6b081a)],
      ).createShader(rect);
      canvas.drawOval(rect, paint);
    }
    const glow = RadialGradient(
      colors: [Color(0xfffff8d7), Color(0x99ffd57e), Color(0x00ffa83c)],
      stops: [0, .2, 1],
    );
    for (var i = 0; i < 9; i++) {
      final x = w * (i + .35) / 9;
      final y = i.isEven
          ? -h + random.nextDouble() * 13
          : -random.nextDouble() * 14;
      final point = Offset(x, y);
      final radius = 6 + random.nextDouble() * 9;
      paint.shader = glow.createShader(
        Rect.fromCircle(center: point, radius: radius),
      );
      canvas.drawCircle(point, radius, paint);
      paint.shader = null;
      paint.color = const Color(0xfffff5cd);
      canvas.drawCircle(point, 1.65, paint);
    }
    for (var i = 0; i < 42; i++) {
      final dx = random.nextDouble() * w;
      final dy = random.nextDouble() * random.nextDouble() * 19;
      paint.color = Colors.white.withValues(
        alpha: .22 + random.nextDouble() * .57,
      );
      canvas.drawCircle(
        Offset(dx, i.isEven ? -dy : dy - h),
        .5 + random.nextDouble() * 1.3,
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WinterTable oldDelegate) => seed != oldDelegate.seed;
}
