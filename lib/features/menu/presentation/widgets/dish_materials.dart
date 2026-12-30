part of 'dish_studio.dart';

// UV coordinates below are in the original asset's pixel space.
String? surfaceAsset(DishMix mix) => switch (mix.dish.categoryKey) {
  'burgers' => 'assets/dishes/burger.jpg',
  'pizza' => 'assets/dishes/pizza.jpg',
  'bakery' => 'assets/dishes/menu_17.png',
  'sushi' => 'assets/dishes/sushi.jpg',
  'desserts' when mix.dish.id == '5' => 'assets/dishes/cheesecake.jpg',
  _ => null,
};

extension _DishMaterials on _Model {
  void _patch(
    List<Offset> screen,
    List<Offset> uv,
    List<Color> lighting, {
    List<int>? indices,
    ui.ImageShader? material,
  }) {
    final mesh = ui.Vertices(
      ui.VertexMode.triangles,
      screen,
      textureCoordinates: uv,
      colors: lighting,
      indices: indices,
    );
    c.drawVertices(
      mesh,
      BlendMode.modulate,
      Paint()..shader = material ?? crust,
    );
    mesh.dispose();
  }

  Color _light(double factor) {
    final l = (factor * 255).round().clamp(0, 255);
    return Color.fromARGB(255, l, l, l);
  }

  // The nine 418 px swatches share one GPU texture. Leave a gutter for
  // filtered sampling so neighbouring materials never bleed into the mesh.
  Offset tile(int slot) =>
      Offset(209.0 + 418 * (slot % 3), 209.0 + 418 * (slot ~/ 3));
  void cap(double x, double y, double z, double r, int slot, double angle) {
    final origin = tile(slot);
    final positions = [project(x, y, z + .35)],
        tex = [origin],
        colors = [Colors.white];
    final indices = <int>[];
    for (int j = 0; j <= 48; j++) {
      final a = j * math.pi / 24;
      positions.add(project(x + r * math.cos(a), y + r * math.sin(a), z));
      tex.add(origin + Offset.fromDirection(a + angle, 195));
      colors.add(_light(.89 - .09 * math.cos(a + yaw)));
      if (j > 0) indices.addAll([0, j, j + 1]);
    }
    _patch(positions, tex, colors, indices: indices, material: atlas);
  }

  void berry(Offset center, double r, double angle) {
    final positions = <Offset>[],
        uv = <Offset>[],
        colors = <Color>[],
        triangles = <int>[];
    final texture = tile(6);
    for (int ring = 0; ring <= 6; ring++) {
      final theta = ring * math.pi / 12;
      for (int i = 0; i <= 24; i++) {
        final a = i * math.pi / 12;
        final u = math.cos(a) * math.sin(theta),
            v = math.sin(a) * math.sin(theta);
        final lobe = 1 + .038 * math.cos(8 * a + angle) + .02 * math.sin(5 * a);
        positions.add(center + Offset(u, v) * r * lobe);
        uv.add(texture + Offset.fromDirection(a + angle + yaw, 189 * ring / 6));
        final light = math.max(0.0, .78 * math.cos(theta) - .46 * u - .41 * v);
        colors.add(_light(.35 + .77 * light));
        final n = positions.length - 1;
        if (i > 0 && ring > 0) {
          triangles.addAll([n - 26, n - 1, n, n, n - 25, n - 26]);
        }
      }
    }
    _patch(positions, uv, colors, indices: triangles, material: atlas);
    if (focus == 'Ягоды') {
      c.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white,
      );
    }
  }

  void pastry() {
    // Barycentric coordinates inflate the pastry away from the three seams.
    const n = 32;
    final screen = <Offset>[],
        uv = <Offset>[],
        colors = <Color>[],
        indices = <int>[];
    solid(0, 0, 0, 83, 8, 0xffab5916, n: 3, angle: -.3);
    for (int row = 0; row <= n; row++) {
      for (int j = 0; j <= row; j++) {
        final u = (row - j) / n, v = j / n, w = 1 - u - v;
        final x =
            83 *
            (w * math.cos(-.3) +
                u * math.cos(2.0944 - .3) +
                v * math.cos(4.18879 - .3));
        final y =
            83 *
            (w * math.sin(-.3) +
                u * math.sin(2.0944 - .3) +
                v * math.sin(4.18879 - .3));
        final z =
            8 +
            31 * math.pow(math.max(0.0, 27 * u * v * w), .56) +
            .48 * math.cos(27 * u + 17 * v);
        final i = screen.length;
        screen.add(project(x, y, z));
        uv.add(Offset(144 * w + 23 * u + 106 * v, 77 * w + 114 * u + 15 * v));
        colors.add(
          _light(.91 - .15 * (x * co - y * si) / 83 + .06 * math.sin(32 * u)),
        );
        if (j > 0) indices.addAll([i - 1, i, i - row - 1]);
        if (j > 0 && j < row) indices.addAll([i - row - 1, i, i - row]);
      }
    }
    _patch(screen, uv, colors, indices: indices);
    final rng = math.Random(493);
    for (int i = 0; i < 175; i++) {
      final pt = screen[rng.nextInt(screen.length)];
      c.save();
      c.translate(pt.dx, pt.dy);
      c.rotate(rng.nextDouble() * math.pi + yaw);
      c.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: scale * 2.7,
          height: scale * 1.15,
        ),
        Paint()
          ..color = i % 3 == 0
              ? const Color(0xd22a140a)
              : const Color(0xcaffdc88),
      );
      c.restore();
    }
    scatter(
      24,
      39,
      names
          .where(
            (s) =>
                !['Говядина', 'Лук', 'Зира', 'Тыква', 'Баранина'].contains(s),
          )
          .toList(),
    );
  }

  void salmon(Offset center) {
    final screen = <Offset>[],
        uv = <Offset>[],
        colors = <Color>[],
        indices = <int>[];
    for (int j = 0; j <= 48; j++) {
      final a = j * math.pi / 24;
      final light = .78 - .21 * math.cos(a + yaw);
      for (int k = 0; k < 4; k++) {
        final r = k == 0
            ? 23.0
            : k == 3
            ? 22.0
            : 24.4;
        screen.add(
          project(
            center.dx + math.cos(a) * r,
            center.dy + math.sin(a) * r,
            [1.0, 5.0, 24.0, 28.0][k],
          ),
        );
        uv.add(
          Offset(
            atlas == null
                ? 158 + 32 * math.cos(a * 3)
                : 1045 + 178 * math.sin(a * 3 + center.dy * .02),
            atlas == null
                ? 222 + 11 * k + 2 * math.sin(8 * a)
                : 500 + 84 * k + 20 * math.cos(5 * a),
          ),
        );
        colors.add(_light(light * (k == 0 ? .55 : 1)));
        final i = screen.length - 1;
        if (j > 0 && k > 0 && math.sin(a + yaw - math.pi / 48) > 0) {
          indices.addAll([i - 5, i - 1, i, i, i - 4, i - 5]);
        }
      }
    }
    _patch(screen, uv, colors, indices: indices, material: atlas);
    hits.add((
      Path()..addPolygon([
        for (int i = 0; i <= 24; i++)
          project(
            center.dx + 24 * math.cos(i * math.pi / 24 - yaw),
            center.dy + 24 * math.sin(i * math.pi / 24 - yaw),
            0,
          ),
        for (int i = 24; i >= 0; i--)
          project(
            center.dx + 24 * math.cos(i * math.pi / 24 - yaw),
            center.dy + 24 * math.sin(i * math.pi / 24 - yaw),
            28,
          ),
      ], true),
      'Лосось',
    ));
  }

  void cheesecake() {
    const corners = [Offset(-59, -45), Offset(79, -2), Offset(-48, 49)];
    List<Offset> level(double z) => [
      for (final point in corners) project(point.dx, point.dy, z),
    ];
    final bottom = level(0), top = level(42);
    final berries = names.contains('Ягоды');
    for (int i = 0; i < 3; i++) {
      final j = (i + 1) % 3;
      if (bottom[j].dx >= bottom[i].dx) continue;
      final side = [bottom[i], bottom[j], top[j], top[i]];
      final light = _light(
        .98 - .27 * (bottom[i].dy - bottom[j].dy).abs() / (100 * scale),
      );
      _patch(
        side,
        const [
          Offset(451, 241),
          Offset(152, 291),
          Offset(152, 230),
          Offset(451, 190),
        ],
        [light, light, Colors.white, Colors.white],
        indices: [0, 1, 2, 0, 2, 3],
      );
      if (berries) {
        final layer = level(48 + drop('Ягоды'));
        c.drawPath(
          Path()..addPolygon([top[i], top[j], layer[j], layer[i]], true),
          Paint()..color = const Color(0xff62102e),
        );
      }
    }
    if (berries) {
      final layer = level(48 + drop('Ягоды'));
      _patch(
        layer,
        const [Offset(184, 111), Offset(460, 173), Offset(144, 215)],
        const [Colors.white, Colors.white, Colors.white],
      );
      final face = Path()..addPolygon(layer, true);
      hits.add((face, 'Ягоды'));
      final rng = math.Random(54);
      for (int i = 0; i < 15; i++) {
        final u = .08 + rng.nextDouble() * .65,
            v = .08 + rng.nextDouble() * (.82 - u);
        final spot = corners[0] * u + corners[1] * v + corners[2] * (1 - u - v);
        topping(
          'Ягоды',
          spot.dx,
          spot.dy,
          48 + drop('Ягоды'),
          5 + rng.nextDouble() * 3,
          i.toDouble(),
        );
      }
      if (focus == 'Ягоды') {
        c.drawPath(
          face,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xfff7d190),
        );
      }
    } else {
      c.drawPath(
        Path()..addPolygon(top, true),
        Paint()..color = const Color(0xffffe6bc),
      );
    }
    final other = names.where((s) => s != 'Ягоды').toList();
    scatter(24, berries ? 49 : 43, other);
  }
}
