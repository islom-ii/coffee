part of 'dish_studio.dart';

// Seamless grain and sear maps shared by all burger meshes. They are generated
// once, then sampled in object space when the camera moves.
class _FoodMaps {
  static final bread = _texture(false);
  static final grill = _texture(true);
  static ui.ImageShader _texture(bool beef) {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final rng = math.Random(beef ? 314 : 82);
    final brush = Paint();
    canvas.drawColor(Color(beef ? 0xffac9581 : 0xffeddcca), BlendMode.src);
    for (var pass = 0; pass < 4; pass++) {
      final radius = [10.0, 4.0, 1.8, .72][pass];
      final count = [1200, 4900, 12400, 30000][pass];
      for (var group = 0; group < 6; group++) {
        final points = Float32List(2 * (count ~/ 6));
        for (int i = 0; i < points.length; i += 2) {
          points[i] = rng.nextDouble() * 768;
          points[i + 1] = rng.nextDouble() * 192;
        }
        final tint = group < 3 ? const Color(0xff351602) : Colors.white;
        brush
          ..color = tint.withValues(
            alpha: (beef ? .14 : .044) * (group % 3 + 1),
          )
          ..strokeWidth = radius * (1 + .28 * (group % 3))
          ..strokeCap = StrokeCap.round;
        canvas.drawRawPoints(ui.PointMode.points, points, brush);
      }
    }
    final picture = rec.endRecording();
    final image = picture.toImageSync(768, 192);
    picture.dispose();
    final shader = ui.ImageShader(
      image,
      TileMode.repeated,
      TileMode.repeated,
      Matrix4.identity().storage,
      filterQuality: FilterQuality.medium,
    );
    image.dispose();
    return shader;
  }
}

// The radial profile describes the actual rim, bevels, folds and dome.
typedef _Ring = ({double radius, double height, int color, double tilt});
_Ring _ring(double radius, double height, int color, [double tilt = 0]) =>
    (radius: radius, height: height, color: color, tilt: tilt);

extension _BurgerRenderer on _Model {
  static const _steps = 160;
  static final _angles = List.generate(
    _steps + 1,
    (i) => i * 2 * math.pi / _steps,
  );
  static final _cos = _angles.map(math.cos).toList();
  static final _sin = _angles.map(math.sin).toList();

  void _skin(
    List<_Ring> profile, {
    String? name,
    bool bread = false,
    bool meat = false,
    bool cheese = false,
    bool leaf = false,
    bool sauce = false,
    double phase = 0,
  }) {
    final rows = profile.length;
    final photo =
        category == 'burgers' &&
        crust != null &&
        (bread ||
            meat ||
            leaf ||
            sauce ||
            name == 'Помидор' ||
            name == 'Огурец' ||
            name == 'Лук');
    final crown = bread && rows > 10;
    final mapped =
        photo && atlas != null && (bread || meat || leaf || name == 'Помидор');
    final pour = incoming == 'Соус' ? time : 1.0;
    const stride = _steps + 1;
    final points = Float32List(rows * stride * 2);
    final uv = Float32List(points.length);
    final colors = Int32List(rows * stride);
    final indices = Uint16List((rows - 1) * _steps * 6);
    final contour = Path();
    int index = 0;
    final selected = name != null && name == focus;
    for (int j = 0; j < rows; j++) {
      final ring = profile[j];
      final fraction = sauce ? math.min(1.0, j / 15) : j / (rows - 1);
      final normalZ = math.sin(ring.tilt), normalR = math.cos(ring.tilt);
      final base = ring.color;
      for (int k = 0; k < stride; k++) {
        final i = j * stride + k;
        final a = _angles[k] + phase;
        final dx = _cos[k] * co - _sin[k] * si,
            dy = _cos[k] * si + _sin[k] * co;
        final wave =
            math.sin(3 * a) + .6 * math.cos(5 * a) + .32 * math.sin(11 * a);
        final fine = math.sin(27 * a + 3 * j) + .65 * math.cos(43 * a - j);
        final edge = (ring.radius / 54).clamp(0.0, 1.0);
        var bump = wave * (bread ? .58 : 1.18);
        var lift = .7 * wave;
        var texture = 1.0;
        if (meat) {
          bump += 1.1 * fine + 1.7 * math.sin(16 * a + fraction);
          lift += fine * .74;
          texture += fine * .17 + .09 * math.sin(32 * a);
        } else if (cheese) {
          final corner = math.pow(.5 + .5 * math.cos(4 * a), 4).toDouble();
          bump += corner * 7;
          lift -= corner * (7 + 3 * math.sin(3 * a)) + 1.5 * math.sin(7 * a);
        } else if (leaf) {
          final curl = math.sin(23 * a + 1.9 * math.sin(9 * a));
          bump += 2 * math.sin(12 * a) + curl * 1.4 + math.sin(36 * a);

          lift +=
              2.65 * math.sin(10 * a) +
              1.3 * math.cos(17 * a) +
              1.5 * curl +
              .72 * math.sin(39 * a);
          texture += .25 * math.cos(10 * a) + .15 * curl + .12 * fine;
        } else if (sauce) {
          // Variable melt fronts in object space, including a rounded lower lip.
          final flow = Curves.easeInOut.transform(
            ((pour - .18 - .12 * math.sin(4 * a)) / .7).clamp(0.0, 1.0),
          );
          final bead = math
              .pow(.5 + .5 * math.sin(a * 6 + 1.6 * math.cos(a * 3)), 8)
              .toDouble();
          final drip =
              flow *
              (bead * (10 + 6 * math.cos(a * 3 + .44)) +
                  2.5 * math.sin(a * 4) +
                  2);
          lift -= drip * (1 - math.pow(fraction, 1.35));
          bump +=
              flow *
                  (4 + 4 * bead) *
                  math.sin(math.pow(fraction, .72) * math.pi) +
              2 * flow * bead;
          texture += .04 * edge * math.sin(14 * a);
          if (j > 15) texture = 1.1 + .06 * edge * math.cos(j * .8 + wave);
        } else if (!bread) {
          lift += 1.3 * math.sin(5 * a);
        }
        if (!bread && !meat && !sauce) {
          texture *= .74 + .24 * math.sin(fraction * math.pi);
          if (!leaf) {
            texture += .025 * fine + .035 * math.sin(a * 14);
          }
        }
        final r = ring.radius + bump * edge;
        final z = ring.height + lift * edge;
        points[2 * i] = origin.dx + scale * r * dx;
        points[2 * i + 1] = origin.dy + scale * (r * dy * sp - z * cp);
        uv[i * 2] = k / _steps * 768;
        uv[i * 2 + 1] = fraction * (meat ? 85 : 191);
        // Local UV patches from the 640 x 532 reference. Coordinates depend
        // on the mesh, never on the screen position or viewing angle.
        if (photo) {
          final q = math.cos(a);
          double wrap(double theta) => 2 * math.asin(math.sin(theta)) / math.pi;
          final cut = wrap(a * 6 + .25 * math.sin(a * 2));
          final (u, v) = switch (name) {
            'Котлета' || 'Говядина' || 'Курица' => (
              296 + 53 * cut + fine * 2.2,
              305 - 25 * fraction - 5 * cut + fine * 2.7,
            ),
            'Помидор' => (413 + 48 * cut, 345 - 11 * fraction - 2 * cut),
            'Огурец' => (
              303 + 48 * math.sin(5 * a),
              332 - 13 * fraction - 2 * math.sin(5 * a),
            ),
            'Лук' => (
              420 + 46 * math.sin(4 * a),
              308 - 10 * fraction - 4 * math.sin(4 * a),
            ),
            'Салат' => (
              216 + 21 * wrap(a * 9),
              361 - 17 * fraction + 4 * math.cos(12 * a),
            ),
            'Соус' => (
              213 + 38 * q * edge,
              249 + 6 * edge * math.sin(a) - 8 * edge * q + 3 * (1 - fraction),
            ),
            _ =>
              crown
                  ? (
                      325 + 149 * q * edge,
                      140 + 54 * math.sin(a) * edge + 16 * q * q * edge,
                    )
                  : (325 + 128 * wrap(3 * a), 194 - 28 * fraction),
          };
          if (mapped) {
            final slot = bread
                ? 0
                : leaf
                ? 2
                : name == 'Помидор'
                ? 3
                : name == 'Курица'
                ? 8
                : 1;
            final center = tile(slot);
            // The curved crown is parameterized by its arc, not by screen
            // space, to keep the sesame detail stable near the silhouette.
            final arc = math.asin((r / 56).clamp(0.0, 1.0)) * 389;
            final span = wrap(
              a *
                      (leaf
                          ? 8
                          : meat
                          ? 7
                          : 4) +
                  .15 * math.cos(3 * a),
            );
            double mirror(double value) => 188 * wrap(value * math.pi / 376);
            uv[i * 2] = center.dx + (crown ? mirror(arc * q) : 178 * span);
            uv[i * 2 + 1] =
                center.dy +
                (crown
                    ? mirror(arc * math.sin(a))
                    : (0.5 - fraction) * (meat ? 198 : 144) +
                          32 * math.sin(a * 4) +
                          fine * 3);
          } else {
            uv[i * 2] = u;
            uv[i * 2 + 1] = v;
          }
        }
        final diffuse = math.max(
          0.0,
          (-.62 * dx + .43 * dy) * normalR + .69 * normalZ,
        );
        final rim = math.pow(
          1 - (normalR * dy * cp + normalZ * sp).abs().clamp(0.0, 1.0),
          3,
        );
        final shine = math.pow(
          math.max(0.0, normalR * (-.39 * dx + .71 * dy) + normalZ * .58),
          bread ? 12 : 16,
        );
        final light = (.64 + .57 * diffuse + .17 * rim) * texture;
        final spec =
            (bread
                    ? 90
                    : meat
                    ? 32
                    : 68) *
                shine +
            (selected ? 62 : 0) +
            (meat ? 39 * math.pow(math.max(0.0, fine / 1.65), 6) : 0);
        int channel(int shift, double gain) =>
            ((((base >> shift) & 255) * light + spec * gain).round()).clamp(
              0,
              255,
            );
        colors[i] =
            0xff000000 |
            (channel(16, 1) << 16) |
            (channel(8, .89) << 8) |
            channel(0, .69);
        if (photo) {
          final contact = sauce
              ? .61 + .34 * math.sin(fraction * math.pi) + .15 * fraction
              : crown
              ? (.64 + .36 * (fraction * 6).clamp(0.0, 1.0))
              : .64 + .36 * math.sin(math.pi * fraction);
          final luma =
              (.72 + .43 * diffuse + .13 * rim) *
              contact *
              (.52 + .5 * texture);
          final glint = (selected ? 60 : 0) + shine * (sauce ? 52 : 23);
          // Fresnel sheen along the changing lip of the dressing.
          final wet = sauce && j < 15
              ? math.exp(
                      -math.pow(
                        (fraction - .58 - .10 * math.cos(8 * a)) * 12,
                        2,
                      ),
                    ) *
                    (.46 + .45 * math.sin(17 * a))
              : 0.0;
          final tone = (luma * 255 + glint).round().clamp(0, 255);
          colors[i] = 0xff000000 | tone * 0x010101;
          if (sauce) {
            colors[i] =
                0xff000000 |
                (tone << 16) |
                ((tone * (.83 + wet * .17)).round() << 8) |
                (tone * (.58 + .37 * wet)).round();
          }
          if (leaf && !mapped) {
            colors[i] =
                0xff000000 |
                ((tone * .69).round() << 16) |
                (tone << 8) |
                (tone * .44).round();
          }
          if (meat && !mapped) {
            colors[i] =
                0xff000000 |
                (tone << 16) |
                ((tone * .83).round() << 8) |
                (tone * .66).round();
          }
          if (name == 'Курица') {
            colors[i] =
                0xff000000 |
                (tone << 16) |
                ((tone * .88).round() << 8) |
                (tone * .54).round();
          }
        }
        if (k == 0 || j == 0) continue;
        final b = 2 * (i - stride - 1), t = 2 * i;
        final cross =
            (points[b + 2] - points[b]) * (points[t + 1] - points[b + 1]) -
            (points[b + 3] - points[b + 1]) * (points[t] - points[b]);
        if (cross <= 0) continue;
        indices[index++] = i - stride - 1;
        indices[index++] = i - stride;
        indices[index++] = i;
        indices[index++] = i - stride - 1;
        indices[index++] = i;
        indices[index++] = i - 1;
        contour
          ..moveTo(points[b], points[b + 1])
          ..lineTo(points[b + 2], points[b + 3])
          ..lineTo(points[t], points[t + 1])
          ..lineTo(points[t - 2], points[t - 1])
          ..close();
      }
    }
    if (index == 0) return;
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      points,
      textureCoordinates: uv,
      colors: colors,
      indices: Uint16List.sublistView(indices, 0, index),
    );
    final paint = Paint()
      ..shader = mapped
          ? atlas
          : photo
          ? crust
          : meat
          ? _FoodMaps.grill
          : bread
          ? _FoodMaps.bread
          : null;
    c.drawVertices(mesh, BlendMode.modulate, paint);
    if (photo && (meat || crown || leaf)) {
      final grainUV = Float32List(points.length);
      for (int l = 0; l < rows * stride; l++) {
        grainUV[l * 2] = (l % stride) * 768 / _steps;
        grainUV[l * 2 + 1] = (l ~/ stride) * (meat ? 9.0 : 11.0);
      }
      final grain = ui.Vertices.raw(
        ui.VertexMode.triangles,
        points,
        textureCoordinates: grainUV,
        indices: Uint16List.sublistView(indices, 0, index),
      );
      c.drawVertices(
        grain,
        BlendMode.srcOver,
        Paint()
          ..shader = meat ? _FoodMaps.grill : _FoodMaps.bread
          ..blendMode = BlendMode.multiply
          ..color = Colors.white.withValues(
            alpha: mapped
                ? .16
                : meat
                ? .53
                : .22,
          ),
      );
      grain.dispose();
    }
    mesh.dispose();
    hits.add((contour, name));
  }

  void _crown(double base) {
    const h = 30.0;
    _skin([
      _ring(49, base, 0xff923911, -.55),
      _ring(54, base + 2, 0xffd67c36, -.34),
      _ring(55, base + 5, 0xffef9336),
      for (int i = 1; i <= 19; i++)
        _ring(
          55 * math.cos(i * math.pi / 38),
          base + 5 + h * math.sin(i * math.pi / 38),
          Color.lerp(
            const Color(0xffee8c2d),
            const Color(0xffaa4413),
            math.sin(i * math.pi / 38) * .91,
          )!.toARGB32(),
          math.atan2(
            55 * math.sin(i * math.pi / 38),
            h * math.cos(i * math.pi / 38),
          ),
        ),
    ], bread: true);
    final rng = math.Random(598);
    final brush = Paint();
    for (int i = 0; i < 48; i++) {
      final a = rng.nextDouble() * math.pi * 2;
      final r = 53 * math.sqrt(rng.nextDouble());
      final rotation = rng.nextDouble() * math.pi;
      final length = 1.08 + rng.nextDouble() * .65;
      final x = r * math.cos(a), y = r * math.sin(a);
      final t = math.sqrt(1 - r * r / 3025);
      final slope = h * r / (3025 * t);
      final face =
          (sp + slope * math.sin(a + yaw) * cp) / math.sqrt(1 + slope * slope);
      if (face < .12) continue;
      final center = project(
        x,
        y,
        base +
            5 +
            h * t +
            (.58 * math.sin(3 * a) +
                    .35 * math.cos(5 * a) +
                    .18 * math.sin(11 * a)) *
                r /
                55,
      );
      final axis = Offset(
        math.cos(rotation + yaw),
        math.sin(rotation + yaw) * sp + cp * slope * math.cos(rotation - a),
      );
      c.save();
      c.translate(center.dx, center.dy);
      c.rotate(axis.direction);
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: length * scale * 1.8,
        height: scale * (.44 + face * .98),
      );
      c.drawOval(
        rect.shift(Offset(.33 * scale, .64 * scale)),
        brush..color = const Color(0xa66c300d),
      );
      c.drawOval(
        rect,
        brush
          ..color = Color.lerp(
            const Color(0xffdc963e),
            const Color(0xffffedb0),
            .55 + .42 * math.cos(a + yaw + 2.5),
          )!,
      );
      c.restore();
    }
  }

  void renderBurger(Size size) {
    final stack = names.where((n) => !_syrups.contains(n)).toList();
    // Keep dressing above the vegetables so that the cheese drapes over the patty.
    if (stack.remove('Соус')) stack.add('Соус');
    final heights = <double>[
      for (final name in stack)
        switch (name) {
          'Котлета' || 'Курица' || 'Говядина' => 18,
          'Сыр' => 4,
          'Соус' => 4,
          'Салат' => 8,
          _ => 9,
        },
    ];
    final total = heights.fold<double>(0, (a, b) => a + b);
    final squeeze = math.min(1.0, 79 / math.max(1, total));
    final height = 53 + total * squeeze;
    scale =
        math.min(
          size.width / 159,
          size.height / (height * cp + sp * 125 + 17),
        ) *
        zoom;
    origin = size.center(Offset(0, (height * .5 - 5) * scale * cp));
    final bounds = Offset.zero & size;
    final bg = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.43, -.4),
        radius: 1.07,
        colors: [Color(0xff4d433d), Color(0xff26252a), Color(0xff111015)],
      ).createShader(bounds);
    c.drawRect(bounds, bg);
    final horizon = (origin.dy - 145 * scale * sp).clamp(0.0, size.height);
    if (crust != null) {
      final table = Rect.fromLTRB(0, horizon, size.width, size.height);
      _patch(
        [table.topLeft, table.topRight, table.bottomRight, table.bottomLeft],
        const [
          Offset(0, 449),
          Offset(639, 449),
          Offset(639, 531),
          Offset(0, 531),
        ],
        const [
          Color(0xff514d49),
          Color(0xff393636),
          Color(0xffc9c0bb),
          Color(0xfffff9f2),
        ],
        indices: [0, 1, 2, 0, 2, 3],
      );
    }
    c.drawOval(
      Rect.fromCenter(
        center: origin + Offset(10 * scale, 0),
        width: 159 * scale,
        height: 130 * sp * scale,
      ),
      Paint()
        ..color = const Color(0x99200f03)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 17),
    );
    c.drawOval(
      Rect.fromCenter(
        center: origin,
        width: 134 * scale,
        height: 131 * sp * scale,
      ),
      Paint()
        ..color = const Color(0xef0e0804)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    final contact = Rect.fromCenter(
      center: origin + Offset(0, 3 * scale),
      width: 103 * scale,
      height: 112 * sp * scale,
    );
    c.drawOval(
      contact,
      Paint()
        ..color = const Color(0xe90e0502)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    _skin([
      _ring(43, 0, 0xff81320e),
      _ring(51, 3, 0xffb45a1d),
      _ring(54, 9, 0xffe98c34),
      _ring(54, 14, 0xffffbd62),
      _ring(52, 17, 0xffb25a1d),
      _ring(0, 17, 0xffefb86a, 1.57),
    ], bread: true);
    var z = 17.0;
    for (int i = 0; i < stack.length; i++) {
      final name = stack[i];
      final h = heights[i] * squeeze;
      final tint = _palette[name] ?? 0xffc07630;
      if (incoming == null) {
        z += 12 * (1 - progress) / stack.length;
      } else if (name == incoming && name != 'Соус' && name != 'Ананас') {
        z += drop(name) * .58;
      }
      if (name == 'Ананас') {
        z += drop(name) * .24;
        final arcs = List.generate(7, (j) => j * 2 * math.pi / 7)
          ..sort((a, b) => math.sin(a + yaw).compareTo(math.sin(b + yaw)));
        for (final a in arcs) {
          pineapple(36 * math.cos(a), 36 * math.sin(a), z, 17 * squeeze, a);
        }
        z += h;
        continue;
      }
      if (['Котлета', 'Говядина', 'Курица'].contains(name)) {
        final chicken = name == 'Курица';
        _skin(
          [
            for (int j = 0; j <= 9; j++)
              _ring(
                53 + 3 * math.sin(j * math.pi / 9),
                z + h * j / 9,
                j == 0 || j == 9
                    ? 0xff512309
                    : chicken
                    ? 0xffffaa4a
                    : 0xff98481f,
                (j / 9 - .5) * 1.5,
              ),
            _ring(0, z + h, 0xff732f13, 1.57),
          ],
          meat: true,
          name: name,
          phase: i.toDouble(),
        );
      } else if (name == 'Сыр') {
        _skin(
          [
            _ring(56, z, 0xffb94a08),
            _ring(57, z + h * .47, 0xffffad0d),
            _ring(56, z + h, 0xffffdb45, .8),
            _ring(44, z + h, 0xffffac04, 1.5),
            _ring(0, z + h, 0xffffbe13, 1.57),
          ],
          cheese: true,
          name: name,
          phase: -.55,
        );
      } else if (name == 'Салат') {
        for (int j = 0; j < 2; j++) {
          final level = z + j * h * .48;
          _skin(
            [
              _ring(52, level, 0xff245009),
              _ring(60, level + 1, 0xff447718),
              _ring(62, level + 3, 0xff99c432, .75),
              _ring(54, level + 4, 0xff538219, 1.3),
              _ring(0, level + 4, 0xff436f0d, 1.57),
            ],
            leaf: true,
            name: name,
            phase: j * .71,
          );
        }
      } else if (name == 'Помидор') {
        _skin(
          [
            _ring(51, z, 0xff86100a),
            _ring(54, z + h * .08, 0xffcf2410),
            _ring(55, z + h * .32, 0xfff43812, -.23),
            _ring(55, z + h * .67, 0xffff3010, .22),
            _ring(54, z + h * .91, 0xffe8220a, .65),
            _ring(51, z + h, 0xffff6332, 1.4),
            _ring(0, z + h, 0xffa91405, 1.57),
          ],
          name: name,
          phase: i * 1.35,
        );
      } else {
        final sauce = name == 'Соус';
        final spread = incoming == 'Соус'
            ? Curves.easeOutCubic.transform((time / .49).clamp(0.0, 1.0))
            : 1.0;
        final r = sauce ? 54.0 * spread : 53.0;
        final color = sauce ? 0xffffc07c : tint;
        if (sauce) {
          if (spread > 0) {
            _skin(
              [
                for (int j = 0; j < 16; j++)
                  _ring(
                    r * (.98 + .025 * math.sin(j * math.pi / 15)),
                    z + h * j / 15,
                    color,
                    (j / 15 - .5) * 1.35,
                  ),
                for (int layer = 1; layer <= 12; layer++)
                  _ring(
                    r * .98 * (1 - layer / 12),
                    z + h + 1.6 * math.sin(layer * math.pi / 24),
                    color,
                    1.57 - .55 * math.exp(-layer * .6),
                  ),
              ],
              name: name,
              sauce: true,
              phase: i * 1.3,
            );
          }
          z += h;
          continue;
        }
        _skin(
          [
            _ring(
              r - 4,
              z,
              Color.lerp(Color(color), Colors.black, .45)!.toARGB32(),
            ),
            _ring(r, z + h * .24, color),
            _ring(
              r + .7,
              z + h * .52,
              Color.lerp(Color(color), Colors.white, .14)!.toARGB32(),
            ),
            _ring(r, z + h * .83, color, .35),
            _ring(r - 3, z + h, color, 1.1),
            _ring(0, z + h, color, 1.57),
          ],
          name: name,
          sauce: sauce,
          phase: i * 1.3,
        );
      }
      z += h;
    }
    final lid =
        z +
        (incoming == null
            ? (1 - progress) * 13
            : incoming == 'Соус'
            ? 17 * math.sin(math.pi * math.min(1.0, time * 1.52))
            : 12 * math.sin(time * math.pi));
    _crown(lid);
    drizzle(23, lid + 35);
  }
}
