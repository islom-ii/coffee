import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class FoodPointIntro extends StatelessWidget {
  const FoodPointIntro({
    super.key,
    required this.reduced,
    required this.onDone,
  });
  final bool reduced;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: Duration(milliseconds: reduced ? 650 : 3000),
    tween: Tween(begin: 0.0, end: 1.0),
    onEnd: onDone,
    builder: (_, t, _) => AbsorbPointer(
      child: Semantics(
        label: 'FoodPoint',
        textDirection: TextDirection.ltr,
        child: Opacity(
          opacity: reduced
              ? 1
              : 1 -
                    const Interval(
                      .86,
                      1,
                      curve: Curves.easeInOut,
                    ).transform(t),
          child: RepaintBoundary(
            child: CustomPaint(painter: _IntroArt(reduced ? .68 : t)),
          ),
        ),
      ),
    ),
  );
}

class _IntroArt extends CustomPainter {
  _IntroArt(this.t);
  final double t;
  static const gold = [
    Color(0xff854015),
    Color(0xffedac4b),
    Color(0xffffedac),
    Color(0xffc67b24),
    Color(0xff864416),
    Color(0xfff5b548),
    Color(0xffffe59b),
  ];
  double ease(double a, double b) =>
      Interval(a, b, curve: Curves.easeInOut).transform(t);
  @override
  void paint(Canvas c, Size s) {
    c.drawColor(const Color(0xff0a0a0a), BlendMode.srcOver);
    final light = ease(0, .32);
    final unit = math.min(1.55, math.min(s.width / 375, s.height / 365));
    c.translate(s.width / 2, s.height / 2);
    c.scale(unit);
    final glow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xff773509).withValues(alpha: light * .6),
              const Color(0xff431b06).withValues(alpha: light * .36),
              const Color(0x00150d09),
            ],
            stops: const [0, .46, 1],
          ).createShader(
            Rect.fromCircle(center: const Offset(0, -46), radius: 240),
          );
    c.drawCircle(const Offset(0, -46), 240, glow);
    final dust = math.Random(29);
    for (int i = 0; i < 58; i++) {
      final x = dust.nextDouble() * 354 - 177;
      final y = dust.nextDouble() * 342 - 126 - t * 65;
      final f = (1 - (y.abs() / 190)).clamp(0.0, 1.0);
      if (x.abs() < 87 && y.abs() < 110) continue;
      c.drawCircle(
        Offset(x + 6 * math.sin(t * 5 + i), y),
        .35 + dust.nextDouble() * .95,
        Paint()
          ..color = const Color(0xffffc975)
              .withValues(alpha: light * f * (.32 + .28 * math.sin(9 * t + i))),
      );
    }
    final reveal = ease(.04, .32);
    final lift = ease(.27, .47) - ease(.61, .81);
    final shine = ease(.3, .81);
    final metal = Paint()
      ..shader = LinearGradient(colors: gold)
          .createShader(Rect.fromLTRB(-76 + shine * 17, 0, 73 + shine * 12, 1));
    c.save();
    c.translate(0, -11);
    // Reflected light above the platter.
    c.drawOval(
      Rect.fromCenter(center: const Offset(0, 19), width: 121, height: 6),
      Paint()
        ..color = const Color(0xffffac39).withValues(alpha: .52 * light)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    final plate = Path()
      ..moveTo(-81, 4)
      ..lineTo(81, 4)
      ..quadraticBezierTo(75, 13, 48, 14)
      ..lineTo(-48, 14)
      ..quadraticBezierTo(-75, 13, -81, 4);
    c.drawPath(plate, metal);
    c.drawLine(
      const Offset(-80, 4),
      const Offset(80, 4),
      Paint()
        ..color = const Color(0xffffdf91)
        ..strokeWidth = 1,
    );
    if (lift > 0) {
      for (int i = -1; i <= 1; i++) {
        final steam = Path();
        for (int j = 0; j <= 35; j++) {
          final u = j / 35;
          final x = i * 18 + math.sin(u * 6 - t * 11 + i) * 5;
          final y = 3 - 35 * u;
          if (j == 0) {
            steam.moveTo(x, y);
          } else {
            steam.lineTo(x, y);
          }
        }
        c.drawPath(
          steam,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.7
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6)
            ..color = const Color(0xffffebc4).withValues(alpha: .75 * lift),
        );
      }
    }
    c.translate(0, -21 * lift);
    c.rotate(-.085 * lift);
    final dome = Path()
      ..moveTo(-68, -3)
      ..cubicTo(-65, -84, 65, -84, 68, -3)
      ..close();
    c.drawPath(dome, metal);
    c.save();
    c.clipPath(dome);
    c.drawRect(
      const Rect.fromLTRB(-69, -70, 69, 0),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x99fffacf), Color(0x00ffffff), Color(0x73853e04)],
        ).createShader(const Rect.fromLTRB(-68, -64, 68, -2)),
    );
    final sweep = -112 + 224 * shine;
    c.drawRect(
      const Rect.fromLTRB(-70, -68, 70, 0),
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0x00ffffff), Color(0x96fff8d6), Color(0x00ffffff)],
            ).createShader(
              Rect.fromCenter(
                center: Offset(sweep, -30),
                width: 40,
                height: 18,
              ),
            ),
    );
    c.restore();
    final rim = RRect.fromRectAndRadius(
      const Rect.fromLTRB(-73, -7, 73, -1),
      const Radius.circular(3),
    );
    c.drawRRect(rim, metal);
    c.drawLine(
      const Offset(-69, -7),
      const Offset(69, -7),
      Paint()
        ..color = const Color(0xffffeeb7)
        ..strokeWidth = 1,
    );
    // Map pin and fork cut into the bell.
    final pin = Path()
      ..moveTo(0, -11)
      ..cubicTo(-5, -18, -18, -27, -18, -36)
      ..arcTo(const Rect.fromLTWH(-18, -54, 36, 36), math.pi, math.pi, false)
      ..cubicTo(18, -27, 5, -18, 0, -11);
    c.drawPath(pin, Paint()..color = const Color(0xff391a09));
    final fork = Paint()
      ..color = const Color(0xffffdb86)
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round;
    for (final x in [-5.0, 0.0, 5.0]) {
      c.drawLine(Offset(x, -45), Offset(x, -36), fork);
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-6, -37, 6, -32),
        const Radius.circular(3),
      ),
      fork,
    );
    c.drawLine(
      const Offset(0, -33),
      const Offset(0, -22),
      fork..strokeWidth = 3,
    );
    c.drawOval(
      const Rect.fromLTWH(-10, -76, 20, 10),
      Paint()
        ..shader = const LinearGradient(colors: gold)
            .createShader(const Rect.fromLTWH(-10, -76, 20, 10)),
    );
    final glint = math.sin(math.pi * ease(.53, .77)) * 11;
    c.translate(49, -44);
    c.rotate(.45 * t);
    final star = Path()..moveTo(0, -glint * 1.5);
    for (int i = 1; i <= 8; i++) {
      final a = i * math.pi / 4;
      final r = glint * (i.isOdd ? .21 : 1);
      star.lineTo(r * math.sin(a), -1.5 * r * math.cos(a));
    }
    c.drawPath(star, Paint()..color = const Color(0xfffff8dc));
    c.restore();
    if (reveal > 0) {
      final text = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 49,
            fontWeight: FontWeight.w800,
            letterSpacing: -2.1,
            color: const Color(0xfffff6e7).withValues(alpha: reveal),
          ),
          children: [
            const TextSpan(text: 'Food'),
            TextSpan(
              text: 'Point',
              style: TextStyle(
                color: const Color(0xffffbd59).withValues(alpha: reveal),
              ),
            ),
          ],
        ),
      )..layout();
      text.paint(c, Offset(-text.width / 2, 22 + (1 - reveal) * 13));
      text.dispose();
      for (final side in [-1, 1]) {
        c.drawLine(
          Offset(side * 10, 96),
          Offset(side * 54 * reveal, 96),
          Paint()
            ..color = const Color(0xffd19547).withValues(alpha: reveal * .6)
            ..strokeWidth = .9,
        );
      }
      c.drawPath(
        Path()
          ..moveTo(0, 92)
          ..lineTo(4, 96)
          ..lineTo(0, 100)
          ..lineTo(-4, 96)
          ..close(),
        Paint()..color = const Color(0xffffca75).withValues(alpha: reveal),
      );
    }
  }

  @override
  bool shouldRepaint(_IntroArt old) => old.t != t;
}
