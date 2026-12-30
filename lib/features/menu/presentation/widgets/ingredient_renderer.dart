part of 'dish_studio.dart';

const _syrups = {'Молоко', 'Мёд', 'Карамель'};

extension _IngredientRenderer on _Model {
  // A section of a cored pineapple ring. Project both cut faces and the rind
  // edge in dish coordinates so the wedge keeps its thickness during orbit.
  void pineapple(double x, double y, double z, double radius, double angle) {
    final r = radius * (1.12 + .16 * math.sin(3 * angle + 1));
    final height = r * (.44 + .075 * math.cos(angle * 4));
    final span = .51 + .13 * math.cos(2 * angle);
    Offset point(double u, double v, double h) {
      final a = angle + u * span;
      final d = r * (.46 + v * 1.27);
      return project(
        x + d * math.cos(a) - r * math.cos(angle),
        y + d * math.sin(a) - r * math.sin(angle),
        z + h * height,
      );
    }

    final rim = <Offset>[
      for (int i = 0; i <= 12; i++)
        point(i / 6 - 1, 1 + .026 * math.sin(i * 4 + angle), 1),
      for (int i = 12; i >= 0; i--) point(i / 6 - 1, 0, 1),
    ];
    final top = Path()..addPolygon(rim, true);
    final hit = Path()..fillType = PathFillType.nonZero;
    final down = Offset(0, height * scale * cp);
    if (drop('Ананас') < 4) {
      c.drawPath(
        top.shift(down + Offset(0, scale)),
        Paint()
          ..color = const Color(0x883a1400)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }
    final sides = <Path>[];
    for (int i = 0; i < rim.length; i++) {
      final a = rim[i], b = rim[(i + 1) % rim.length];
      if (b.dx >= a.dx) continue;
      final side = Path()..addPolygon([a, b, b + down, a + down], true);
      sides.add(side);
      c.drawPath(
        side,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              i == 12 || i == 25
                  ? const Color(0xffffca47)
                  : const Color(0xffe6a122),
              const Color(0xffa5580c),
            ],
          ).createShader(side.getBounds()),
      );
    }
    c.drawPath(
      top,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xffffec9c), Color(0xffffcc34), Color(0xffec9410)],
        ).createShader(top.getBounds()),
    );
    c.save();
    c.clipPath(top);
    for (int i = 0; i < 32; i++) {
      final u = i / 16 - 1;
      c.drawLine(
        point(u, .1 + .16 * math.sin(i * 7), 1),
        point(u, .86 + .14 * math.cos(i * 3), 1),
        Paint()
          ..color = i.isEven ? const Color(0x72fffacc) : const Color(0x44b96500)
          ..strokeWidth = scale * .37,
      );
    }
    c.restore();
    c.drawPath(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = focus == 'Ананас' ? 2 : .65
        ..color = focus == 'Ананас' ? Colors.white : const Color(0xbbfff4b3),
    );
    hit.addPath(top, Offset.zero);
    hits.add((hit, 'Ананас'));
    for (final side in sides) {
      hits.add((side, 'Ананас'));
    }
  }

  double amount(String name) => incoming == name
      ? Curves.easeInOut.transform(((time - .1) / .78).clamp(0.0, 1.0))
      : 1;
  void stream(String name, Offset target) {
    if (incoming != name || time >= .8 || time <= 0) return;
    final start = ((time - .66) / .14).clamp(0.0, 1.0);
    final end = (time / .14).clamp(0.0, 1.0);
    final color = Color(_palette[name] ?? 0xffffba51);
    final path = Path();
    for (int i = 0; i <= 24; i++) {
      final t = start + (end - start) * i / 24;
      final x = target.dx - scale * 12 * (1 - t), y = target.dy * t * t;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final width = scale * (name == 'Молоко' ? 4.3 : 2.9) * (1 - .55 * start);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    c.drawPath(
      path,
      pen
        ..strokeWidth = width
        ..color = color,
    );
    c.drawPath(
      path.shift(Offset(-.24 * width, 0)),
      pen
        ..strokeWidth = width * .26
        ..color = const Color(0xbbffffff),
    );
  }

  void drizzle(double radius, double z) {
    for (final name in names.where(_syrups.contains)) {
      final t = amount(name);
      final path = Path(), area = Path();
      late Offset end;
      final width = scale * (name == 'Молоко' ? 3.7 : 2.3) * (1 + t * .48);
      for (int i = 0; i <= 100; i++) {
        final u = i / 100 * t;
        final a = u * 12 + name.length;
        final d = radius * (.12 + .68 * u);
        end = project(
          d * math.cos(a),
          d * math.sin(a) * .84,
          z + .5 * math.sin(a * 4),
        );
        if (i == 0) {
          path.moveTo(end.dx, end.dy);
        } else {
          path.lineTo(end.dx, end.dy);
        }
        area.addOval(Rect.fromCircle(center: end, radius: width * .86));
      }
      if (t > 0) {
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        c.drawPath(
          path.shift(Offset(0, scale)),
          p
            ..strokeWidth = width + 1
            ..color = const Color(0x66311a06),
        );
        c.drawPath(
          path,
          p
            ..strokeWidth = width
            ..color = Color(_palette[name] ?? 0xffffb72a),
        );
        c.drawPath(
          path.shift(Offset(0, -width * .23)),
          p
            ..strokeWidth = width * .23
            ..color = const Color(0x99ffffff),
        );
        hits.add((area, name));
      }
      stream(name, end);
    }
  }
}
