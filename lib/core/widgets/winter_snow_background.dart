import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class WinterSnowBackground extends StatefulWidget {
  final Widget child;
  final bool enabled;
  final bool? isDark;

  const WinterSnowBackground({
    super.key,
    required this.child,
    this.enabled = true,
    this.isDark,
  });

  @override
  State<WinterSnowBackground> createState() => _WinterSnowBackgroundState();
}

class _WinterSnowBackgroundState extends State<WinterSnowBackground>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 28),
  );

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark =
        widget.isDark ?? Theme.of(context).brightness == Brightness.dark;
    final animate = widget.enabled && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_motion.isAnimating) _motion.repeat();
    if (!animate && _motion.isAnimating) _motion.stop();

    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.enabled)
          IgnorePointer(
            child: RepaintBoundary(
              child: ClipRect(
                child: AnimatedBuilder(
                  animation: _motion,
                  child: RepaintBoundary(
                    child: Image.asset(
                      'assets/backgrounds/tree.jpg',
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  builder: (context, photo) {
                    final angle = _motion.value * 2 * math.pi;
                    return Transform.scale(
                      scale: 1.025 - .025 * math.cos(angle),
                      alignment: const Alignment(0, -.35),
                      child: CustomPaint(
                        foregroundPainter: _TreeLights(angle),
                        child: photo,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: !widget.enabled
                  ? (dark
                        ? const [Color(0xff0b1320), Color(0xff1b2e46)]
                        : const [Color(0xffeaf3fa), Color(0xfff6f9fc)])
                  : dark
                  ? const [
                      Color(0xb3110803),
                      Color(0x66110803),
                      Color(0x99110803),
                    ]
                  : const [
                      Color(0xbbfff7eb),
                      Color(0x99fff7eb),
                      Color(0xaefff7eb),
                    ],
            ),
          ),
        ),
        if (widget.enabled)
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                key: const ValueKey("winter-snow"),
                painter: _Snowfall(_motion, dark),
              ),
            ),
          ),
        _WinterScope(
          motion: widget.enabled ? _motion : null,
          child: widget.child,
        ),
      ],
    );
  }
}

class _TreeLights extends CustomPainter {
  final double angle;
  const _TreeLights(this.angle);

  // Bulb positions in the original 768 × 1024 photograph.
  static const bulbs = [
    Offset(400, 89),
    Offset(399, 198),
    Offset(321, 242),
    Offset(423, 258),
    Offset(283, 301),
    Offset(372, 319),
    Offset(461, 343),
    Offset(367, 383),
    Offset(524, 406),
    Offset(321, 437),
    Offset(247, 422),
    Offset(379, 488),
    Offset(497, 504),
    Offset(228, 538),
    Offset(412, 568),
    Offset(258, 596),
    Offset(494, 605),
    Offset(345, 641),
    Offset(559, 661),
    Offset(254, 691),
    Offset(381, 742),
    Offset(204, 754),
    Offset(546, 775),
    Offset(363, 807),
    Offset(177, 846),
    Offset(439, 853),
    Offset(324, 918),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.max(size.width / 768, size.height / 1024);
    final center = size.center(Offset.zero);
    final glow = Paint()..blendMode = BlendMode.plus;
    const gold = RadialGradient(
      colors: [Color(0xfffff8cf), Color(0x88ffbd45), Color(0x00ff9900)],
      stops: [0, .28, 1],
    );
    for (var i = 0; i < bulbs.length; i++) {
      final point = center + (bulbs[i] - const Offset(384, 512)) * scale;
      final pulse = .5 + .5 * math.sin(angle * (5 + i % 5) + i * 2.4);
      final radius = (10 + 21 * pulse) * scale;
      glow.shader = gold.createShader(
        Rect.fromCircle(center: point, radius: radius),
      );
      glow.color = Colors.white.withValues(alpha: .18 + .68 * pulse);
      canvas.drawCircle(point, radius, glow);
    }

    final spark = Paint();
    for (var i = 0; i < 32; i++) {
      final t = (i * .618 + angle / (2 * math.pi) * (1 + i % 2)) % 1;
      final x = (i * .373 % 1) + .03 * math.sin(angle * 2 + i);
      spark.color = const Color(0xffffdc89)
          .withValues(alpha: .8 * math.sin(t * math.pi));
      canvas.drawCircle(
        Offset(x * size.width, (1 - t) * size.height),
        1.0 + .55 * (i % 3),
        spark,
      );
    }
  }

  @override
  bool shouldRepaint(_TreeLights oldDelegate) => angle != oldDelegate.angle;
}

class _Snowfall extends CustomPainter {
  final Animation<double> motion;
  final bool dark;
  _Snowfall(this.motion, this.dark) : super(repaint: motion);

  static final flakes = (() {
    final random = math.Random(2412);
    return List.generate(
      180,
      (i) => (
        x: random.nextDouble(),
        y: random.nextDouble(),
        phase: random.nextDouble() * math.pi * 2,
        layer: i % 5 == 0 ? 3 : (i.isEven ? 2 : 1),
        scale: .75 + random.nextDouble() * .5,
      ),
    );
  })();

  static final crystal = (() {
    final path = Path();
    for (var arm = 0; arm < 6; arm++) {
      final a = arm * math.pi / 3;
      final x = math.cos(a), y = math.sin(a);
      path.moveTo(0, 0);
      path.lineTo(x, y);
      for (final side in [-.21, .21]) {
        path.moveTo(.54 * x, .54 * y);
        path.lineTo(.76 * x - side * y, .76 * y + side * x);
      }
    }
    return path;
  })();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = motion.value;
    final angle = t * math.pi * 2;
    final count = (size.width * size.height / 4700).round().clamp(
      40,
      flakes.length,
    );
    final paint = Paint()..strokeCap = StrokeCap.round;
    final wind = 12 * math.sin(angle);
    for (var i = 0; i < count; i++) {
      final f = flakes[i];
      final phase = angle * f.layer + f.phase;
      final y = (f.y + t * f.layer) % 1;
      final x =
          f.x * (size.width + 48) - 24 + wind + 10 * f.scale * math.sin(phase);
      final point = Offset(x, y * (size.height + 24) - 12);
      final radius = f.scale * (.55 + .56 * f.layer);
      final opacity =
          (.19 + .16 * f.layer + .08 * math.sin(phase * 2)) * (dark ? 1 : .92);
      paint.color = const Color(0xfff4fbff).withValues(alpha: opacity);
      if (i % 10 == 0) {
        canvas.save();
        canvas.translate(point.dx, point.dy);
        canvas.rotate(f.phase + angle * (i % 20 == 0 ? 1 : -1));
        canvas.scale(radius * 2.65);
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = .18;
        canvas.drawPath(crystal, paint);
        canvas.restore();
      } else {
        paint.style = PaintingStyle.fill;
        canvas.drawCircle(point, radius, paint);
        if (f.layer == 3) {
          paint.color = Colors.white.withValues(alpha: .10);
          canvas.drawCircle(point, radius * 1.8, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Snowfall oldDelegate) =>
      dark != oldDelegate.dark || motion != oldDelegate.motion;
}

class _WinterScope extends InheritedWidget {
  final Animation<double>? motion;
  const _WinterScope({required this.motion, required super.child});
  @override
  bool updateShouldNotify(_WinterScope oldWidget) => oldWidget.motion != motion;
}

/// Paint only the edges, leaving the label and the touch target unchanged.
class SnowTrim extends StatelessWidget {
  const SnowTrim({
    super.key,
    required this.child,
    this.dish = false,
    this.seed = 0,
  });
  final bool dish;
  final int seed;
  final Widget child;
  static Animation<double>? _motionOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_WinterScope>()?.motion;
  static bool enabled(BuildContext context) => _motionOf(context) != null;

  @override
  Widget build(BuildContext context) {
    final motion = _motionOf(context);
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        child,
        if (motion != null)
          Positioned(
            left: 0,
            right: 0,
            top: dish ? -76 : -42,
            height: dish ? 158 : 62,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _EdgeSnow(motion, dish, seed)),
              ),
            ),
          ),
      ],
    );
  }
}

class _EdgeSnow extends CustomPainter {
  _EdgeSnow(this.motion, this.dish, this.seed) : super(repaint: motion);
  final Animation<double> motion;
  final bool dish;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 24) return;
    final compact = size.width < 72;
    final inset = compact
        ? size.width * .23
        : dish
        ? 10.0
        : math.min(24.0, size.width * .18);
    final span = size.width - 2 * inset;
    final floor = dish
        ? 79.0
        : compact
        ? 47.0
        : 44.0;
    final shift = (seed % 997) / 997 + size.width * .013;
    final t = (motion.value * 2 + shift) % 1;
    final melt = Curves.easeInOut.transform(((t - .72) / .28).clamp(0.0, 1.0));
    final count = (span / (dish ? 2.7 : 5)).round().clamp(9, 96);
    final paint = Paint();
    final bins = (span / 4).ceil();
    final heights = List<double>.filled(bins + 1, 0);
    final cap = dish
        ? 13.0
        : compact
        ? 5.5
        : 7.0;

    // Each impact adds a rounded deposit shared by nearby samples.
    for (var i = 0; i < count; i++) {
      final age = t - .70 * (i + .5) / count;
      if (age <= 0) break;
      final center = ((i * .618034 + shift) % 1) * bins;
      final radius = compact ? 1.6 : 3.5;
      final depth = (dish ? 4.6 : 3.4) * (age / .018).clamp(0.0, 1.0);
      for (
        var j = math.max(0, (center - radius).ceil());
        j <= math.min(bins, (center + radius).floor());
        j++
      ) {
        final d = (j - center) / radius;
        heights[j] += depth * (1 - d * d);
      }
    }
    for (var j = 0; j <= bins; j++) {
      final edge = math.min(1.0, math.min(j, bins - j) * .55);
      heights[j] = cap * (1 - math.exp(-heights[j] / cap)) * edge * (1 - melt);
    }
    final drift = Path()..moveTo(inset, floor);
    for (var j = 1; j <= bins; j++) {
      drift.quadraticBezierTo(
        inset + span * (j - 1) / bins,
        floor - heights[j - 1],
        inset + span * (j - .5) / bins,
        floor - (heights[j - 1] + heights[j]) * .5,
      );
    }
    drift.lineTo(inset + span, floor);
    drift.close();
    paint.color = const Color(0xffa5c9e4).withValues(alpha: .65 * (1 - melt));
    canvas.drawPath(drift.shift(const Offset(0, 1)), paint);
    paint.color = Colors.white.withValues(alpha: .95 * (1 - melt));
    canvas.drawPath(drift, paint);

    for (var i = 0; i < count; i++) {
      final until = (.70 * (i + .5) / count - t + 1) % 1;
      final duration = .115 + .06 * ((i * .373) % 1);
      if (until > duration) continue;
      final fall = 1 - until / duration;
      final u = (i * .618034 + shift) % 1;
      final x =
          inset +
          u * span +
          (1 - fall) * math.sin(i + fall * 5) * (compact ? 4 : 13);
      final landing = floor - heights[(u * bins).round()] - 1;
      final point = Offset(x, 5 + (landing - 5) * fall);
      final radius = (compact ? 1.2 : 1.6) + .85 * ((i * .731) % 1);
      paint.color = const Color(0xfff5fbff)
          .withValues(alpha: .92 * (fall * 5).clamp(0.0, 1.0));
      if (i % 4 == 1) {
        canvas.save();
        canvas.translate(point.dx, point.dy);
        canvas.rotate(i + fall * 2);
        canvas.scale(radius * 1.9);
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = .28;
        canvas.drawPath(_Snowfall.crystal, paint);
        canvas.restore();
        paint.style = PaintingStyle.fill;
      } else {
        canvas.drawCircle(point, radius, paint);
      }
    }

    // Small clumps slide over the corners and accelerate down the sides.
    if (!dish) return;
    for (var i = 0; i < 8; i++) {
      final v = (t - .56 - i * .037) / .145;
      if (v < 0 || v > 1) continue;
      final slide = Curves.easeOut.transform((v * 3).clamp(0.0, 1.0));
      final distance = inset + 7 - 15 * slide + math.sin(7 * v + i) * 2;
      final point = Offset(
        i.isEven ? distance : size.width - distance,
        floor - 2 + 77 * v * v,
      );
      paint.color = Colors.white.withValues(alpha: .88 * (1 - v * v));
      canvas.drawCircle(point, 3.2 - v * 2, paint);
      canvas.drawCircle(
        point + Offset(2 * math.cos(i.toDouble()), -5 * v),
        1.5 * (1 - v),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_EdgeSnow oldDelegate) =>
      motion != oldDelegate.motion ||
      dish != oldDelegate.dish ||
      seed != oldDelegate.seed;
}
