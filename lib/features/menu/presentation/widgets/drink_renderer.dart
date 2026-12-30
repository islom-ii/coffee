part of 'dish_studio.dart';

extension _DrinkRenderer on _Model {
  bool get coffee => const {
    'coffee_latte',
    'winter_21',
    'winter_22',
    'espresso',
    'americano',
    'cappuccino',
    'flat_white',
    'mocha',
    'ice_latte',
    'cold_brew',
  }.contains(dishId);
  bool get soda => ['cola', 'pepsi', 'fanta', 'sprite'].any(dishId.startsWith);
  bool get hot =>
      !names.contains('Лёд') &&
      (coffee || dishId == 'tea_pot' || dishId == 'winter_23') &&
      dishId != 'cold_brew' &&
      dishId != 'ice_latte';

  void renderDrink(Size size) {
    final milk = names.contains('Молоко');
    final mix = milk ? amount('Молоко') : 0.0;
    final iced = names.contains('Лёд');
    final base = Color(drinks[dishId]?.tint ?? 0xffc99027);
    final color = Color.lerp(
      coffee ? const Color(0xff4f1c09) : base,
      Color.lerp(base, const Color(0xffefcfaa), .54),
      mix,
    )!;
    final espresso = dishId == 'espresso';
    final h = hot ? (espresso ? 51.0 : 76.0) : 112.0;
    final r = hot ? 53.0 : 42.0;
    final foot = r * (hot ? .69 : .78);
    final fill = h - 6 - (milk ? 5 * (1 - mix) : 0);
    scale =
        math.min(
          size.width / 165,
          size.height / (h * cp + sp * (r + 64) + (hot ? 43 : 26)),
        ) *
        zoom;
    origin = size.center(Offset(0, (h * cp * .5 + (hot ? 7 : -3)) * scale));
    final bounds = Offset.zero & size;
    final rng = math.Random(
      dishId.codeUnits.fold<int>(0, (a, b) => a * 31 + b),
    );
    final brush = Paint();
    final glow = coffee
        ? const Color(0xff995d38)
        : Color.lerp(color, const Color(0xff643a18), .33)!;
    brush.shader = RadialGradient(
      center: const Alignment(-.56, -.64),
      radius: 1.28,
      colors: [glow, const Color(0xff362620), const Color(0xff101c1c)],
    ).createShader(bounds);
    c.drawRect(bounds, brush);
    brush.shader = null;
    for (int i = 0; i < 26; i++) {
      final center = Offset(
        size.width * rng.nextDouble(),
        size.height * .68 * rng.nextDouble(),
      );
      final ring = Rect.fromCircle(
        center: center,
        radius: (1 + rng.nextDouble() * 5) * scale,
      );
      brush.shader = const RadialGradient(
        colors: [Color(0x45fff1b3), Color(0x21ffdc88), Color(0x00ffcc79)],
        stops: [0, .67, 1],
      ).createShader(ring);
      c.drawOval(ring, brush);
    }
    brush.shader = null;
    Rect ellipse(double z, double radius) => Rect.fromCenter(
      center: project(0, 0, z),
      width: 2 * scale * radius,
      height: 2 * scale * radius * sp,
    );
    c.drawOval(
      ellipse(-3, 65),
      brush
        ..color = const Color(0xb9000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    brush.maskFilter = null;
    if (hot) {
      solid(0, 0, -6, 67, 5, 0xffe5d8bd, taper: 1.06, n: 68);
      solid(0, 0, -1, 71, 1, 0xfffff4dd, n: 68);
      c.drawOval(
        ellipse(0, 65),
        brush
          ..color = const Color(0xffb58345)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8 * scale,
      );
      brush.style = PaintingStyle.fill;
    }
    c.drawOval(
      ellipse(0, foot + 6),
      brush
        ..color = const Color(0x99090000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    brush.maskFilter = null;
    brush.color = Colors.white;
    final rim = ellipse(h, r);
    final bottom = ellipse(0, foot);
    final body = Path()
      ..moveTo(rim.left, rim.center.dy)
      ..arcTo(rim, math.pi, math.pi, false);
    if (hot) {
      body.cubicTo(
        rim.right,
        rim.center.dy + scale * h * .55,
        bottom.right + scale * 6,
        bottom.center.dy - scale * 2,
        bottom.right,
        bottom.center.dy,
      );
    } else {
      body.lineTo(bottom.right, bottom.center.dy);
    }
    body.arcTo(bottom, 0, math.pi, false);
    if (hot) {
      body.cubicTo(
        bottom.left - scale * 6,
        bottom.center.dy - scale * 2,
        rim.left,
        rim.center.dy + scale * h * .55,
        rim.left,
        rim.center.dy,
      );
    }
    body.close();
    final rect = body.getBounds();
    final surface = ellipse(fill, r - 3);
    if (hot) {
      final handle = Path()
        ..moveTo(project(r - 6, 0, h * .78).dx, project(r - 6, 0, h * .78).dy);
      final b = project(r + 33, 0, h * .91),
          d = project(r + 20, 0, h * .08),
          e = project(foot, 0, h * .17);
      handle.cubicTo(b.dx, b.dy, d.dx, d.dy, e.dx, e.dy);
      c.drawPath(
        handle,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = scale * 9
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xffb4a692), Color(0xfffff6e3), Color(0xff827363)],
          ).createShader(rect),
      );
    }
    c.drawPath(
      body,
      brush
        ..shader = LinearGradient(
          colors: hot
              ? const [
                  Color(0xffc3afa0),
                  Color(0xfffffbeb),
                  Color(0xffebddc9),
                  Color(0xff827364),
                  Color(0xffc2b19d),
                ]
              : const [
                  Color(0xffa8998c),
                  Color(0xfffdf1db),
                  Color(0xff5b5148),
                  Color(0xffa89473),
                  Color(0xffe4d5b7),
                ],
          stops: const [0, .2, .51, .87, 1],
        ).createShader(rect),
    );
    brush.shader = null;
    if (hot) {
      c.save();
      c.clipPath(body);
      final y0 = rim.bottom;
      final luster = Rect.fromLTWH(
        rim.left + 10 * scale,
        y0 - 8 * scale,
        14 * scale,
        31 * scale,
      );
      c.drawOval(
        luster,
        Paint()
          ..color = const Color(0xcaffffff)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      c.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00fff9f4), Color(0x00fff9f4), Color(0x66523118)],
            stops: [0, .72, 1],
          ).createShader(rect),
      );
      c.restore();
    }
    if (!hot) {
      c.save();
      c.clipPath(body);
      final low = ellipse(6, foot - 2);
      final fluid = Path()
        ..moveTo(surface.left, surface.center.dy)
        ..arcTo(surface, math.pi, math.pi, false)
        ..lineTo(low.right, low.center.dy)
        ..arcTo(low, 0, math.pi, false)
        ..close();
      c.clipPath(fluid);
      final dark = Color.lerp(color, Colors.black, .63)!;
      brush.shader = LinearGradient(
        colors: [
          dark,
          Color.lerp(color, Colors.white, .14)!,
          color,
          dark,
          color,
        ],
        stops: const [0, .13, .37, .83, 1],
      ).createShader(rect);
      c.drawRect(rect, brush);
      brush.shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: milk && coffee
            ? [
                Color.lerp(color, const Color(0xfff8deb3), mix)!,
                Color.lerp(color, const Color(0xffd4965d), mix)!,
                Color(0xff78370e),
                Color(0xff341508),
              ]
            : [
                color.withValues(alpha: .84),
                const Color(0x00ffffff),
                const Color(0x490d0000),
              ],
      ).createShader(rect);
      c.drawRect(rect, brush);
      brush.shader = null;
      if (milk) {
        for (int i = 0; i < 14; i++) {
          final x = rect.left + rect.width * rng.nextDouble();
          final y = rect.bottom - rect.height * (.38 + .22 * rng.nextDouble());
          final swirl = Path()
            ..moveTo(x, rect.bottom)
            ..cubicTo(x + 12, y + 8, x - 22, y + 18, x, y);
          c.drawPath(
            swirl,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = const Color(0xffffefcb).withValues(alpha: mix * .4)
              ..strokeWidth = scale * 5
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
          );
        }
      }
      if (soda) {
        for (int i = 0; i < 148; i++) {
          final x = rect.left + rng.nextDouble() * rect.width;
          final t = (rng.nextDouble() + liquid.value * (2 + i % 4)) % 1;
          final y = rect.bottom - t * rect.height;
          c.drawCircle(
            Offset(x + math.sin(t * 9 + i) * scale, y),
            scale * (.22 + .65 * rng.nextDouble()),
            brush..color = const Color(0x83fff1cb),
          );
        }
      }
      c.restore();
    }
    // The visible inside wall and the meniscus are distinct ellipses.
    c.drawOval(
      rim,
      brush..color = hot ? const Color(0xfffdf7e5) : const Color(0xaff3eedd),
    );
    c.drawOval(
      ellipse(h, r - 2),
      brush..color = hot ? const Color(0xffaf9578) : const Color(0xff785a3f),
    );
    c.drawOval(
      surface,
      brush
        ..shader = RadialGradient(
          center: const Alignment(-.33, -.2),
          radius: .75,
          colors: coffee
              ? [
                  Color.lerp(
                    const Color(0xff241007),
                    const Color(0xffbc7235),
                    mix,
                  )!,
                  const Color(0xff572005),
                  const Color(0xffd49146),
                ]
              : [
                  Color.lerp(color, Colors.white, .27)!,
                  color,
                  Color.lerp(color, Colors.black, .37)!,
                ],
        ).createShader(surface),
    );
    brush.shader = null;
    if (milk) hits.add((Path()..addOval(surface), 'Молоко'));
    c.save();
    c.clipPath(Path()..addOval(surface));
    if (coffee || soda) {
      final count = hot ? 520 : 215;
      for (int i = 0; i < count; i++) {
        final a = rng.nextDouble() * math.pi * 2;
        final dist = (r - 3) * (1 - math.pow(rng.nextDouble(), 3) * .14);
        final pt = project(dist * math.cos(a), dist * math.sin(a), fill);
        c.drawCircle(
          pt,
          scale * (.18 + .93 * rng.nextDouble()),
          brush
            ..color = Color.lerp(
              const Color(0x66370e00),
              const Color(0xd6ffe0a4),
              rng.nextDouble(),
            )!,
        );
      }
    }
    if (coffee && hot) {
      for (int i = 0; i < 780; i++) {
        final a = rng.nextDouble() * 6.283;
        final rad = math.sqrt(rng.nextDouble()) * (r - 3);
        c.drawCircle(
          project(math.cos(a) * rad, math.sin(a) * rad, fill),
          scale * (.1 + .35 * rng.nextDouble()),
          brush..color = const Color(0x55ffe8a8),
        );
      }
    }
    if (milk && mix > 0 && mix < 1) {
      c.save();
      c.translate(surface.center.dx, surface.center.dy);
      c.scale(scale, scale * sp);
      for (int k = 0; k < 5; k++) {
        final swirl = Path()..moveTo(0, 0);
        for (int i = 1; i <= 60; i++) {
          final u = i / 60;
          final a =
              k * 2.4 +
              u * (2.8 + .46 * k) +
              mix * 3 +
              .18 * math.sin(11 * u + k + mix * 6);
          final d =
              u *
              r *
              math.sqrt(mix) *
              (.81 + .23 * math.cos(2 * k + 3 * u + mix));
          swirl.lineTo(d * math.cos(a), d * math.sin(a));
        }
        c.drawPath(
          swirl,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2 + mix * (6 + k * 3)
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xfffff4de)
                .withValues(alpha: math.sin(math.pi * mix) * (.87 - .12 * k))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, .6 + k * .65),
        );
      }
      c.restore();
    }
    if (milk && hot && coffee && mix > .45) {
      c.save();
      c.translate(surface.center.dx, surface.center.dy);
      c.scale(scale, scale * sp);
      c.rotate(yaw - .48);
      c.scale(Curves.easeOut.transform(((mix - .45) / .55).clamp(0.0, 1.0)));
      brush.color = const Color(0xffffe8c0);
      for (int i = 0; i < 9; i++) {
        final width =
            36 * math.sqrt(1 - math.pow((i - 2) / 7.2, 2)) * (1 - i * .039);
        final y = 17 - i * 5.0;
        final leaf = Path()
          ..moveTo(0, y + 12)
          ..cubicTo(-width * 1.7, y + 6, -width * .92, y - 27, 0, y - 5)
          ..cubicTo(width * .92, y - 27, width * 1.7, y + 6, 0, y + 12);
        c.drawPath(leaf, brush);
        c.drawPath(
          leaf,
          Paint()
            ..color = const Color(0xffc77c3b)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }
      c.drawPath(
        Path()
          ..moveTo(0, 36)
          ..lineTo(-2, -26)
          ..lineTo(2, -26)
          ..close(),
        brush,
      );
      c.restore();
    }
    c.restore();
    final garnish = names
        .where((s) => !_syrups.contains(s) && s != 'Лёд')
        .toList();
    for (int i = 0; i < garnish.length; i++) {
      final a = 6.283 * i / garnish.length;
      topping(
        garnish[i],
        math.cos(a) * r * .57,
        math.sin(a) * r * .57,
        fill +
            drop(garnish[i]) +
            (garnish[i] == 'Ананас' ? -2 + 1.2 * math.sin(phase * 2 + a) : 0),
        8,
        a,
      );
    }
    if (iced) _ice(fill, r);
    if (milk) stream('Молоко', surface.center);
    for (final syrup in names.where(
      (n) => n != 'Молоко' && _syrups.contains(n),
    )) {
      final ribbon = Path();
      final area = Path();
      var tip = surface.center;
      for (int i = 0; i <= 90; i++) {
        final t = i / 90 * amount(syrup);
        final a = t * 10 + (syrup == 'Мёд' ? 0 : math.pi);
        tip = project(
          r * .68 * t * math.cos(a),
          r * .68 * t * math.sin(a),
          fill,
        );
        if (i == 0) {
          ribbon.moveTo(tip.dx, tip.dy);
        } else {
          ribbon.lineTo(tip.dx, tip.dy);
        }
        area.addOval(Rect.fromCircle(center: tip, radius: scale * 2.5));
      }
      final brush = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * scale
        ..strokeCap = StrokeCap.round
        ..color = Color(_palette[syrup]!);
      c.drawPath(ribbon, brush);
      c.drawPath(
        ribbon.shift(Offset(0, -scale * .6)),
        brush
          ..strokeWidth = scale * .52
          ..color = const Color(0xaaffedbf),
      );
      stream(syrup, tip);
      hits.add((area, syrup));
    }
    final glass = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = scale * 1.25
      ..color = const Color(0xaafff9ef);
    c.drawArc(rim, 0, math.pi, false, glass);
    if (!hot) {
      c.save();
      c.clipPath(body);
      final glint = Path()
        ..moveTo(rim.left + scale * 6, rim.center.dy + 3 * scale)
        ..lineTo(bottom.left + 4 * scale, bottom.center.dy)
        ..lineTo(bottom.left + 7 * scale, bottom.center.dy)
        ..lineTo(rim.left + 12 * scale, rim.center.dy + 7 * scale)
        ..close();
      c.drawPath(
        glint,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xafffffff), Color(0x22ffffff), Color(0x68ffffff)],
          ).createShader(rect),
      );
      c.drawLine(
        Offset(rim.right - 4 * scale, rim.center.dy),
        Offset(bottom.right - 3 * scale, bottom.center.dy),
        glass..strokeWidth = scale * 1.35,
      );
      for (int i = 0; i < 96; i++) {
        final t = rng.nextDouble() * .88;
        final a = rng.nextDouble() * 6.283 + yaw;
        if (math.sin(a) < 0) continue;
        final radius = foot + (r - foot) * t;
        final pt = Offset(
          origin.dx + radius * scale * math.cos(a),
          origin.dy + scale * (radius * sp * math.sin(a) - h * cp * t),
        );
        final d = scale * (.38 + rng.nextDouble() * 1.12);
        c.drawCircle(pt, d, brush..color = const Color(0x46000000));
        c.drawCircle(
          pt - Offset(.26 * d, .3 * d),
          .58 * d,
          brush..color = const Color(0xafffffff),
        );
      }
      c.restore();
    } else {
      for (int i = 0; i < 3; i++) {
        final t = (liquid.value * 4 + i / 3) % 1;
        final start = project((i - 1) * 12, 0, h);
        final path = Path()..moveTo(start.dx, start.dy);
        for (int j = 1; j < 22; j++) {
          final f = j / 21;
          path.lineTo(
            start.dx + scale * f * math.sin(f * 5 - phase * 2 + i) * 9,
            start.dy - scale * f * (27 + 21 * t),
          );
        }
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = scale * 3
            ..color = Colors.white.withValues(
              alpha: .22 * math.sin(t * math.pi),
            )
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
    }
  }

  void _ice(double fill, double radius) {
    final cubes = <(double, double, double, int)>[];
    for (int i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + phase + .16 * math.sin(phase * 2 + i);
      final distance = radius * (.53 + .06 * math.cos(phase * 3 + i));
      final x = math.cos(a) * distance, y = math.sin(a) * distance;
      final t = incoming == 'Лёд'
          ? ((time - .07 * i) / .79).clamp(0.0, 1.0)
          : 1.0;
      final lift = t < .58
          ? 56 * (1 - t * t / (.58 * .58))
          : -7 * math.sin((t - .58) * math.pi / .21) * (1 - t) / .42;
      if (t > .58 && t < 1) {
        final ripple = (t - .58) / .42;
        c.drawOval(
          Rect.fromCenter(
            center: project(x, y, fill),
            width: scale * (17 + 24 * ripple),
            height: scale * sp * (17 + 24 * ripple),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = Colors.white.withValues(alpha: .72 * (1 - ripple)),
        );
      }
      cubes.add((x, y, fill + lift + 1.6 * math.sin(phase * 4 + i), i));
    }
    cubes.sort(
      (a, b) => (a.$1 * si + a.$2 * co).compareTo(b.$1 * si + b.$2 * co),
    );
    for (final (x, y, z, i) in cubes) {
      final angle =
          phase * (i.isEven ? 1 : -1) +
          i * .91 +
          (incoming == "Лёд" ? (z - fill) * .026 : 0);
      final tilt = .22 * math.sin(phase * 3 + i);
      Offset point(double u, double v, double h) => project(
        x + u * math.cos(angle) - v * math.sin(angle),
        y + u * math.sin(angle) + v * math.cos(angle),
        z + h + u * tilt,
      );
      List<Offset> face(double h) => [
        point(-8, -8, h),
        point(8, -8, h),
        point(8, 8, h),
        point(-8, 8, h),
      ];
      final lower = face(-4), upper = face(8);
      c.drawOval(
        Rect.fromCenter(
          center: project(x, y, z - 4),
          width: 19 * scale,
          height: 17 * sp * scale,
        ),
        Paint()
          ..color = const Color(0x44341e0b)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      void facet(List<Offset> points, bool top) {
        final path = Path();
        for (var j = 0; j < 4; j++) {
          final here = points[j], next = points[(j + 1) % 4];
          final start = Offset.lerp(here, next, .15)!;
          final end = Offset.lerp(here, next, .85)!;
          if (j == 0) {
            path.moveTo(start.dx, start.dy);
          }
          path.lineTo(end.dx, end.dy);
          final corner = Offset.lerp(next, points[(j + 2) % 4], .15)!;
          path.quadraticBezierTo(next.dx, next.dy, corner.dx, corner.dy);
        }
        path.close();
        c.drawPath(
          path,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: top
                  ? const [
                      Color(0xeaffffff),
                      Color(0x8adcf6ff),
                      Color(0x53b6d3dd),
                      Color(0xd6ffffff),
                    ]
                  : const [
                      Color(0x9acfdeeb),
                      Color(0x6f657c87),
                      Color(0x77edfffc),
                    ],
            ).createShader(path.getBounds()),
        );
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = scale * (focus == 'Лёд' ? 1.6 : .72)
            ..color = focus == 'Лёд'
                ? const Color(0xffffc149)
                : const Color(0x85ffffff),
        );
        hits.add((path, 'Лёд'));
      }

      for (int j = 0; j < 4; j++) {
        final k = (j + 1) % 4;
        if (lower[j].dx > lower[k].dx) {
          facet([lower[j], lower[k], upper[k], upper[j]], false);
        }
      }
      facet(upper, true);
      c.drawLine(
        point(-6, -6, 8),
        point(3, -6, 8),
        Paint()
          ..color = const Color(0xeeffffff)
          ..strokeWidth = scale * 1.35
          ..strokeCap = StrokeCap.round,
      );
      for (int j = 0; j < 6; j++) {
        c.drawCircle(
          point(math.cos(j * 3.1) * j, math.sin(j * 1.7) * 5, 7),
          scale * .65,
          Paint()..color = const Color(0xafffffff),
        );
      }
    }
  }
}
