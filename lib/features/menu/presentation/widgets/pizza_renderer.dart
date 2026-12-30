part of 'dish_studio.dart';

extension _PizzaRenderer on _Model {
  // UV wedges sampled from the baked areas of the bundled 640 × 427 photo.
  // Each sector has its own relief and orientation; toppings stay selectable.
  void bakedCheese() {
    final lift = drop('Сыр');
    if (crust == null) {
      solid(0, 0, 13 + lift, 75, 1.8, 0xffffbf55, name: 'Сыр', n: 70);
      specks(72, 15 + lift, 450, 0x86a8430a);
      return;
    }
    const wedges = 8, radial = 17, angular = 16;
    const sources = [
      (520.0, 257.0, 3.98, 4.76, 207.0),
      (520.0, 253.0, 4.48, 5.12, 206.0),
      (468.0, 250.0, 2.92, 3.49, 202.0),
      (521.0, 257.0, 3.84, 4.49, 192.0),
      (467.0, 250.0, 3.13, 3.6, 195.0),
      (520.0, 255.0, 4.24, 5.08, 211.0),
      (469.0, 251.0, 2.97, 3.55, 199.0),
      (518.0, 256.0, 3.93, 4.78, 198.0),
    ];
    const count = wedges * (angular + 1) * (radial + 1);
    final pos = Float32List(count * 2), uv = Float32List(count * 2);
    final colors = Int32List(count);
    final indices = Uint16List(6 * angular * radial * wedges);
    int i = 0, k = 0;
    final outline = Path();
    for (int slice = 0; slice < wedges; slice++) {
      final (cx, cy, start, end, reach) = sources[slice];
      for (int j = 0; j <= radial; j++) {
        final t = j / radial;
        for (int w = 0; w <= angular; w++) {
          final u = w / angular;
          final a = (slice + u) * math.pi / 4;
          final r = t * (76 + .9 * math.sin(a * 11) + .57 * math.sin(27 * a));
          final x = r * math.cos(a), y = r * math.sin(a);
          final bump =
              math.sin(x * .41) * math.cos(y * .32) +
              .5 * math.sin(x * .93 + y * .34);
          final seam = w == 0 || w == angular;
          final v = project(x, y, 15 + lift + .93 * bump - (seam ? 1.1 : 0));
          if (j == radial) {
            if (slice == 0 && w == 0) {
              outline.moveTo(v.dx, v.dy);
            } else {
              outline.lineTo(v.dx, v.dy);
            }
          }
          pos[i * 2] = v.dx;
          pos[i * 2 + 1] = v.dy;
          final theta = start + (end - start) * (slice.isEven ? u : 1 - u);
          final d = 12 + (reach - 12) * t;
          uv[i * 2] = cx + math.cos(theta) * d;
          uv[i * 2 + 1] = cy + math.sin(theta) * d;
          final light =
              (seam ? 166 : 238 + 13 * bump - 9 * (x * co - y * si) / 75)
                  .round()
                  .clamp(0, 255);
          colors[i] = 0xff000000 | light * 0x010101;
          if (j > 0 && w > 0) {
            final prev = i - angular - 1;
            indices[k++] = prev - 1;
            indices[k++] = prev;
            indices[k++] = i;
            indices[k++] = i;
            indices[k++] = i - 1;
            indices[k++] = prev - 1;
          }
          i++;
        }
      }
    }
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      pos,
      textureCoordinates: uv,
      colors: colors,
      indices: indices,
    );
    c.drawVertices(mesh, BlendMode.modulate, Paint()..shader = crust);
    mesh.dispose();
    outline.close();
    hits.add((outline, 'Сыр'));
    if (focus == 'Сыр') {
      c.drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xffffecba)
          ..strokeWidth = 2,
      );
    }
  }

  void pepperoni(double x, double y, double z, double radius, double angle) {
    final rng = math.Random((angle * 101).round());
    final r = radius * (.87 + .19 * rng.nextDouble());
    final center = project(x, y, z + 2);
    final edge = Path();
    for (int i = 0; i < 36; i++) {
      final a = i * math.pi / 18;
      final d =
          r * (1 + .045 * math.sin(5 * a + angle) + .022 * rng.nextDouble());
      final pt = project(
        x + d * math.cos(a),
        y + d * math.sin(a),
        z + 2 + .62 * math.sin(a * 3 + angle),
      );
      if (i == 0) {
        edge.moveTo(pt.dx, pt.dy);
      } else {
        edge.lineTo(pt.dx, pt.dy);
      }
    }
    edge.close();
    final paint = Paint();
    c.drawPath(
      edge.shift(Offset(scale * .6, scale * 2)),
      paint
        ..color = const Color(0x990e0000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
    );
    paint
      ..maskFilter = null
      ..color = Colors.white
      ..shader = const RadialGradient(
        center: Alignment(-.22, -.17),
        radius: .59,
        colors: [
          Color(0xffe64617),
          Color(0xffa72c0f),
          Color(0xff5a1107),
          Color(0xff8e2108),
        ],
        stops: [0, .54, .92, 1],
      ).createShader(edge.getBounds());
    c.drawPath(edge, paint);
    paint.shader = null;
    c.save();
    c.clipPath(edge);
    final a = math.atan2(si, co);
    for (int i = 0; i < 104; i++) {
      final t = a + rng.nextDouble() * 6.283,
          d = r * scale * math.sqrt(rng.nextDouble());
      final pt = center + Offset(d * math.cos(t), d * math.sin(t) * sp);
      paint.color = const [
        Color(0x85ffb663),
        Color(0x79630903),
        Color(0x99ff5f19),
        Color(0x48fff7bc),
      ][i % 4];
      c.drawCircle(pt, scale * (.1 + .94 * rng.nextDouble()), paint);
    }
    c.restore();
    if (focus == 'Колбаса') {
      c.drawPath(
        edge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xffffecb5),
      );
    }
    hits.add((edge, 'Колбаса'));
  }

  // The nozzle moves first. A parcel released at t reaches the pizza after
  // a short flight, following a constant downward acceleration.
  static const _flight = .118, _stop = .71;
  double get _wet =>
      incoming == 'Соус' ? ((time - _flight) / _stop).clamp(0.0, 1.0) : 1;
  Offset _target(double t) {
    final y = 108 * t - 54 + 1.4 * math.sin(36 * t);
    final x =
        math.sin(t * math.pi * 7 + .18) * math.sqrt(62 * 62 - y * y) * .94;
    return Offset(x, y);
  }

  Offset _onPizza(double t) {
    final pos = _target(t);
    var y = 0.0;
    for (final (dx, dy, h) in pizzaHeights) {
      final x = pos.dx - dx, b = pos.dy - dy;
      y = math.max(y, h * ((145 - x * x - b * b) / 73).clamp(0.0, 1.0));
    }
    final z = 16.2 + y + math.sin(.21 * pos.dx) * math.cos(.23 * pos.dy);
    return project(pos.dx, pos.dy, z);
  }

  void sauceTrail() {
    if (_wet <= 0) return;
    final path = Path(), area = Path();
    const steps = 224;
    final points = <Offset>[];
    final widths = <double>[];
    // Each section starts spreading only after the stream reaches it.
    for (int i = 0; i <= (steps * _wet).ceil(); i++) {
      final t = math.min(i / steps, _wet);
      final age = incoming == 'Соус'
          ? math.max(0.0, time - _flight - _stop * t)
          : 1.0;
      final melt = 1 - math.exp(-age * 15);
      final pool = math.pow(math.sin(t * math.pi * 7 + .18), 12).toDouble();
      final at = _onPizza(t) + Offset(0, scale * melt * (.3 + 1.45 * pool));
      points.add(at);
      widths.add(
        scale *
            (2.35 +
                .62 * sp +
                melt *
                    (1.54 +
                        2.4 * pool +
                        .52 * math.sin(57 * t) +
                        .23 * math.cos(139 * t))),
      );
      if (i == 0) {
        path.moveTo(at.dx, at.dy);
      } else {
        path.lineTo(at.dx, at.dy);
      }
    }
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(
      path.shift(Offset(0, scale)),
      brush
        ..strokeWidth = scale * 5
        ..color = const Color(0x88431400)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.1),
    );
    brush.maskFilter = null;
    // Round joins keep the ribbon continuous across steep topping edges.
    for (final (factor, light, color) in [
      (
        1.0,
        0.0,
        focus == 'Соус' ? const Color(0xffffd577) : const Color(0xff811606),
      ),
      (.84, .1, const Color(0xffbc2307)),
      (.55, .22, const Color(0xffdc380c)),
      (.13, .31, const Color(0xffffcf94)),
    ]) {
      for (int i = 1; i < points.length; i++) {
        final width = widths[i];
        final shift = Offset(-.42, -1) * light * width;
        final shine = .44 + .25 * math.sin(i * .35) + .2 * math.cos(i * .94);
        c.drawLine(
          points[i - 1] + shift,
          points[i] + shift,
          brush
            ..strokeWidth = width * factor
            ..color = factor < .2 ? color.withValues(alpha: shine) : color,
        );
        if (factor == 1) {
          area.addOval(Rect.fromCircle(center: points[i], radius: width * .72));
        }
      }
    }
    hits.add((area, 'Соус'));
  }

  void pourSauce() {
    if (time >= _stop + _flight + .068) return;
    final bottom = _onPizza(_wet);
    final sourceHeight = 9 * scale;
    final tail = ((time - _stop) / _flight).clamp(0.0, 1.0);
    final front = (time / _flight).clamp(0.0, 1.0);
    final edgeA = <Offset>[], edgeB = <Offset>[], gloss = Path();
    for (int j = 0; j <= 40; j++) {
      final f = tail + (front - tail) * j / 40;
      final released = ((time - f * _flight) / _stop).clamp(0.0, 1.0);
      final contact = _onPizza(released);
      final nozzle = Offset(contact.dx + 14 * scale, -sourceHeight);
      final pt = Offset.lerp(nozzle, contact, f * f)!;
      final r = (5.6 - 2.8 * f + .22 * math.sin(53 * time - 12 * f)) * scale;
      edgeA.add(pt - Offset(r, 0));
      edgeB.add(pt + Offset(r, 0));
      if (j == 0) {
        gloss.moveTo(pt.dx - r * .43, pt.dy);
      } else {
        gloss.lineTo(pt.dx - r * .43, pt.dy);
      }
    }
    if (tail < 1 && front > tail) {
      final stream = Path()..addPolygon([...edgeA, ...edgeB.reversed], true);
      c.drawPath(
        stream,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff9e1803), Color(0xffef4610), Color(0xffbc2305)],
          ).createShader(stream.getBounds()),
      );
      c.drawPath(
        gloss,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xafffa26e)
          ..strokeWidth = 1.15 * scale
          ..strokeCap = StrokeCap.round,
      );
    }
    if (time < _flight) return;
    final fade = (1 - (time - _flight - _stop).clamp(0.0, .068) / .068);
    final splash = Paint()..color = const Color(0xffd33309);
    c.drawOval(
      Rect.fromCenter(
        center: bottom,
        width: 9 * scale * fade,
        height: 6 * scale * fade,
      ),
      splash,
    );
    for (int i = 0; i < 8; i++) {
      final age = (time * 16 + i * .618) % 1;
      final past = time - age / 16;
      if (past < _flight || past > _flight + _stop) continue;
      final xy = _target((past - _flight) / _stop);
      final a = i * 2.4 + past;
      final spot = project(
        xy.dx + math.cos(a) * 13 * age,
        xy.dy + math.sin(a) * 13 * age,
        16 + age * (1 - age) * 34,
      );
      c.drawCircle(spot, (1.22 - age) * scale, splash);
      c.drawCircle(
        spot - Offset(.31, .29) * scale,
        .31 * (1 - age) * scale,
        Paint()..color = const Color(0xffffc485),
      );
    }
  }
}
