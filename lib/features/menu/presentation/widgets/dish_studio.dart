import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:flutter/gestures.dart'
    show PointerScrollEvent, GestureBinding, DeviceGestureSettings;
import 'package:material_ui/material_ui.dart';

import '../../domain/dish_mix.dart';
import '../../domain/drinks.dart';
part 'burger_renderer.dart';
part 'ingredient_renderer.dart';
part 'drink_renderer.dart';
part 'pizza_renderer.dart';
part 'dish_materials.dart';
part 'studio_effects.dart';

class DishStudio extends StatefulWidget {
  final DishMix mix;
  final VoidCallback onChanged;
  final Widget photo;
  final bool large;
  final bool previewOnly;
  const DishStudio({
    super.key,
    required this.mix,
    required this.onChanged,
    required this.photo,
    this.large = false,
    this.previewOnly = false,
  });
  @override
  State<DishStudio> createState() => _DishStudioState();
}

class _DishStudioState extends State<DishStudio> with TickerProviderStateMixin {
  late final yaw = AnimationController.unbounded(vsync: this, value: .21);
  late final pitch = AnimationController.unbounded(vsync: this, value: .84);
  final zoom = ValueNotifier(1.0);
  late final camera = Listenable.merge([yaw, pitch, zoom]);
  double initialZoom = 1;
  late final tour =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 6200),
        )
        ..addListener(moveCamera)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) setState(() {});
        });
  double startYaw = 0, startPitch = 0, startZoom = 1;
  void moveCamera() {
    final t = tour.value;
    final ease = t * t * (3 - 2 * t);
    final arc = math.sin(math.pi * t);
    yaw.value = startYaw + 2 * math.pi * ease;
    final top = widget.mix.dish.categoryKey == 'burgers' ? 1.14 : 1.04;
    pitch.value =
        startPitch +
        (top - startPitch) * arc * arc -
        .22 * math.sin(2 * math.pi * t) * arc;
    zoom.value = startZoom + (1.24 - startZoom) * arc * arc;
  }

  void interruptTour() {
    if (!tour.isAnimating) return;
    tour.stop();
    setState(() {});
  }

  void toggleTour() {
    if (tour.isAnimating) {
      interruptTour();
      return;
    }
    yaw.stop();
    pitch.stop();
    startYaw = yaw.value;
    startPitch = pitch.value;
    startZoom = zoom.value;
    setState(() {
      hover = null;
      focus = null;
    });
    tour.forward(from: 0);
  }

  Offset? touched;
  int touchCount = 0;
  String? notice;
  int noticeCount = 0;

  String? incoming;
  int pourNumber = 0;
  ui.ImageShader? crust;
  ImageStream? source;
  late final textureListener = ImageStreamListener((image, sync) {
    final shader = ui.ImageShader(
      image.image,
      TileMode.clamp,
      TileMode.clamp,
      Matrix4.identity().storage,
      filterQuality: FilterQuality.high,
    );
    image.dispose();
    crust?.dispose();
    if (sync) {
      crust = shader;
    } else {
      setState(() => crust = shader);
    }
  });
  ImageStream? materialStream;
  ui.ImageShader? atlas;
  late final materialListener = ImageStreamListener((info, sync) {
    final shader = ui.ImageShader(
      info.image,
      TileMode.clamp,
      TileMode.clamp,
      Matrix4.identity().storage,
      filterQuality: FilterQuality.medium,
    );
    info.dispose();
    atlas?.dispose();
    if (sync) {
      atlas = shader;
    } else {
      setState(() => atlas = shader);
    }
  });
  String? currentMap;
  void syncTexture() {
    if (materialStream == null && widget.mix.dish.categoryKey != 'drinks') {
      materialStream = const AssetImage(foodAtlas)
          .resolve(createLocalImageConfiguration(context));
      materialStream!.addListener(materialListener);
    }
    final map = surfaceAsset(widget.mix);
    if (map == currentMap) return;
    source?.removeListener(textureListener);
    source = null;
    crust?.dispose();
    crust = null;
    currentMap = map;
    if (map != null) {
      source = AssetImage(map).resolve(createLocalImageConfiguration(context));
      source!.addListener(textureListener);
    }
  }

  final viewport = GlobalKey();
  late final liquid = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  void syncMotion() {
    final run =
        widget.mix.dish.categoryKey == 'drinks' &&
        !photo &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (run && !liquid.isAnimating) {
      liquid.repeat();
    }
    if (!run && liquid.isAnimating) {
      liquid.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncTexture();
    syncMotion();
    if (MediaQuery.disableAnimationsOf(context)) tour.stop();
  }

  @override
  void didUpdateWidget(DishStudio oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncTexture();
    syncMotion();
  }

  @override
  void dispose() {
    source?.removeListener(textureListener);
    crust?.dispose();
    materialStream?.removeListener(materialListener);
    atlas?.dispose();
    tour.dispose();
    liquid.dispose();
    yaw.dispose();
    pitch.dispose();
    zoom.dispose();
    super.dispose();
  }

  void macro() {
    interruptTour();
    if (zoom.value > 1.55) {
      resetCamera();
      return;
    }
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 650);
    final target = switch (widget.mix.dish.categoryKey) {
      'burgers' => .68,
      'drinks' => 1.08,
      'pizza' => 1.18,
      _ => .94,
    };
    yaw.animateTo(
      yaw.value + .46,
      duration: duration,
      curve: Curves.easeInOutCubic,
    );
    pitch.animateTo(target, duration: duration, curve: Curves.easeInOutCubic);
    zoom.value = 1.8;
  }

  void resetCamera() {
    interruptTour();
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 360);
    final delta = math.atan2(
      math.sin(.21 - yaw.value),
      math.cos(.21 - yaw.value),
    );
    yaw.animateTo(
      yaw.value + delta,
      duration: duration,
      curve: Curves.easeOutCubic,
    );
    pitch.animateTo(.84, duration: duration, curve: Curves.easeOutCubic);
    zoom.value = 1;
    setState(() {
      focus = null;
      hover = null;
    });
  }

  bool photo = false;
  String? focus, hover;
  bool more = false;
  String? ingredientAt(Offset point) =>
      hits.reversed.where((h) => h.$1.contains(point)).firstOrNull?.$2;
  void highlight(String? next) {
    if (hover != next && mounted) setState(() => hover = next);
  }

  final hits = <(Path, String?)>[];
  void zoomBy(double factor) {
    interruptTour();
    zoom.value = (zoom.value * factor).clamp(.68, 2.6);
  }

  void toggle(String name) {
    interruptTour();
    setState(() {
      widget.mix.toggle(name);
      incoming = widget.mix.visible.contains(name) ? name : null;
      notice = incoming == null ? 'Убрано · $name' : 'Добавлено · $name';
      noticeCount++;
      focus = null;
      hover = null;
      photo = false;
    });
    syncMotion();
    widget.onChanged();
    final target = viewport.currentContext;
    if (target != null && incoming != null) {
      final box = target.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize && box.localToGlobal(Offset.zero).dy < 0) {
        Scrollable.ensureVisible(
          target,
          alignment: .08,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mix;
    final viewHeight = (MediaQuery.sizeOf(context).height * .34).clamp(
      188.0,
      318.0,
    );
    final slow = !MediaQuery.disableAnimationsOf(context);
    final names = m.visible;
    final choices = more ? m.options : {...m.suggested, ...m.added}.toList();
    final duration = Duration(milliseconds: slow ? 420 : 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.previewOnly ? 'Блюдо в 3D' : 'Соберите по вкусу',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
            if (!photo && slow)
              IconButton(
                tooltip: tour.isAnimating ? 'Остановить обзор' : 'Обзор 360°',
                onPressed: toggleTour,
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    tour.isAnimating
                        ? Icons.pause_circle_outline
                        : Icons.threesixty,
                    key: ValueKey(tour.isAnimating),
                  ),
                ),
              ),
            TextButton(
              onPressed: () {
                interruptTour();
                setState(() {
                  photo = !photo;
                  hover = null;
                  focus = null;
                  notice = null;
                  touched = null;
                });
                syncMotion();
              },
              child: Text(photo ? '3D' : 'Фото'),
            ),
          ],
        ),
        ClipRRect(
          key: viewport,
          borderRadius: BorderRadius.circular(22),
          child: ColoredBox(
            color: const Color(0xff112826),
            child: AnimatedSwitcher(
              transitionBuilder: studioTransition,
              duration: duration,
              child: photo
                  ? SizedBox(
                      key: const ValueKey('photo'),
                      height: viewHeight + 48,
                      child: widget.photo,
                    )
                  : Column(
                      key: const ValueKey('model'),
                      children: [
                        SizedBox(
                          height: viewHeight,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Listener(
                                onPointerDown: (_) {
                                  interruptTour();
                                  yaw.stop();
                                  pitch.stop();
                                },
                                onPointerSignal: (event) {
                                  if (event is PointerScrollEvent) {
                                    GestureBinding
                                        .instance
                                        .pointerSignalResolver
                                        .register(event, (e) {
                                          if (mounted) {
                                            zoomBy(
                                              math.exp(
                                                -event.scrollDelta.dy * .002,
                                              ),
                                            );
                                          }
                                        });
                                  }
                                },
                                child: MouseRegion(
                                  onHover: (e) => highlight(
                                    tour.isAnimating
                                        ? null
                                        : ingredientAt(e.localPosition),
                                  ),
                                  onExit: (_) => highlight(null),
                                  cursor: hover == null
                                      ? SystemMouseCursors.grab
                                      : SystemMouseCursors.click,
                                  // Claim short drags inside the viewport before the sheet scrolls.
                                  child: MediaQuery(
                                    data: MediaQuery.of(context).copyWith(
                                      gestureSettings:
                                          const DeviceGestureSettings(
                                            touchSlop: 4,
                                          ),
                                    ),
                                    child: GestureDetector(
                                      key: const ValueKey('dish-orbit'),
                                      behavior: HitTestBehavior.opaque,
                                      onScaleStart: (_) {
                                        initialZoom = zoom.value;
                                        highlight(null);
                                      },
                                      onScaleUpdate: (d) {
                                        yaw.value +=
                                            d.focalPointDelta.dx * .014;
                                        pitch.value =
                                            (pitch.value -
                                                    d.focalPointDelta.dy * .009)
                                                .clamp(.24, 1.5);
                                        zoom.value = (initialZoom * d.scale)
                                            .clamp(.68, 2.6);
                                      },
                                      onScaleEnd: (details) {
                                        final speed =
                                            details.velocity.pixelsPerSecond.dx;
                                        if (!slow || speed.abs() < 140) return;
                                        yaw.animateTo(
                                          yaw.value +
                                              (speed * .0014).clamp(-2.1, 2.1),
                                          duration: const Duration(
                                            milliseconds: 360,
                                          ),
                                          curve: Curves.easeOutCubic,
                                        );
                                      },
                                      onTapUp: widget.previewOnly
                                          ? null
                                          : (d) {
                                              final name = ingredientAt(
                                                d.localPosition,
                                              );
                                              setState(() {
                                                focus = name;
                                                touched = name == null
                                                    ? null
                                                    : d.localPosition;
                                                touchCount++;
                                              });
                                            },
                                      child: RepaintBoundary(
                                        child: TweenAnimationBuilder<double>(
                                          key: ValueKey((
                                            names.join('|'),
                                            pourNumber,
                                          )),
                                          duration: slow
                                              ? Duration(
                                                  milliseconds:
                                                      _syrups.contains(incoming)
                                                      ? 2050
                                                      : incoming == 'Соус' &&
                                                            const {
                                                              'pizza',
                                                              'burgers',
                                                            }.contains(
                                                              m
                                                                  .dish
                                                                  .categoryKey,
                                                            )
                                                      ? 2550
                                                      : incoming == null
                                                      ? (const {
                                                              'burgers',
                                                              'pizza',
                                                              'bakery',
                                                            }.contains(
                                                              m
                                                                  .dish
                                                                  .categoryKey,
                                                            )
                                                            ? 1550
                                                            : 520)
                                                      : 980,
                                                )
                                              : Duration.zero,
                                          curve: Curves.linear,
                                          tween: Tween(begin: 0, end: 1),
                                          builder: (_, v, _) => AnimatedBuilder(
                                            animation: camera,
                                            builder: (_, _) =>
                                                TweenAnimationBuilder<double>(
                                                  duration: Duration(
                                                    milliseconds: slow
                                                        ? 120
                                                        : 0,
                                                  ),
                                                  curve: Curves.easeOut,
                                                  tween: Tween(end: zoom.value),
                                                  builder: (_, smoothZoom, _) =>
                                                      CustomPaint(
                                                        painter: _Model(
                                                          m.dish.categoryKey,
                                                          names,
                                                          yaw.value,
                                                          pitch.value,
                                                          smoothZoom,
                                                          v,
                                                          focus ?? hover,
                                                          hits,
                                                          m.dish.id,
                                                          incoming,
                                                          liquid,
                                                          crust,
                                                          atlas,
                                                        ),
                                                      ),
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (slow && touched != null && focus != null)
                                IgnorePointer(
                                  child: _PickPulse(
                                    key: ValueKey(touchCount),
                                    point: touched!,
                                  ),
                                ),
                              if (slow && notice != null)
                                Positioned(
                                  top: 12,
                                  left: 8,
                                  right: 8,
                                  child: IgnorePointer(
                                    child: _MixNotice(
                                      key: ValueKey(noticeCount),
                                      label: notice!,
                                    ),
                                  ),
                                ),
                              if (tour.isAnimating)
                                Positioned(
                                  left: 16,
                                  right: 16,
                                  bottom: 6,
                                  child: IgnorePointer(
                                    child: AnimatedBuilder(
                                      animation: tour,
                                      builder: (_, _) =>
                                          LinearProgressIndicator(
                                            value: tour.value,
                                            minHeight: 2,
                                            color: const Color(0xffffd494),
                                            backgroundColor: Colors.white24,
                                          ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconTheme(
                          data: const IconThemeData(
                            color: Colors.white,
                            size: 20,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Отдалить',
                                onPressed: () => zoomBy(.85),
                                icon: const Icon(Icons.zoom_out),
                              ),
                              ValueListenableBuilder<double>(
                                valueListenable: zoom,
                                builder: (_, factor, _) => Text(
                                  '${(factor * 100).round()}%',
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Приблизить',
                                onPressed: () => zoomBy(1.18),
                                icon: const Icon(Icons.zoom_in),
                              ),
                              IconButton(
                                tooltip: 'Макро · 180%',
                                onPressed: macro,
                                icon: const Icon(Icons.center_focus_weak),
                              ),
                              IconButton(
                                tooltip: 'Вернуть ракурс',
                                onPressed: resetCamera,
                                icon: const Icon(Icons.center_focus_strong),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (!photo &&
            const {'pizza', 'burgers'}.contains(m.dish.categoryKey) &&
            slow &&
            names.contains('Соус'))
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() {
                tour.stop();
                incoming = 'Соус';
                pourNumber++;
                focus = null;
                hover = null;
              }),
              icon: const Icon(Icons.water_drop_outlined, size: 18),
              label: const Text('Показать, как льётся соус'),
            ),
          ),
        if (widget.previewOnly && !photo)
          const Text(
            'Поверните блюдо или приблизьте двумя пальцами. Состав и цена указаны ниже.',
          ),
        if (!widget.previewOnly) ...[
          if (!photo && hover != null && focus == null)
            Text(
              'Выбрано · $hover',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          if (!photo)
            const Text(
              'Потяните, чтобы повернуть. Приближайте колёсиком или двумя пальцами. Нажмите на начинку для замены.',
              style: TextStyle(fontSize: 12),
            ),
          if (focus != null)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  focus!,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () => toggle(focus!),
                  child: const Text('Убрать'),
                ),
                TextButton(
                  onPressed: () => setState(() => focus = null),
                  child: const Text('Оставить'),
                ),
              ],
            ),
          if (focus != null && m.options.any((s) => !names.contains(s))) ...[
            const Text(
              'Заменить на',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in choices.where((s) => !names.contains(s)))
                  ActionChip(
                    label: Text(
                      m.included.contains(s) ? s : '$s +${m.price(s)}',
                    ),
                    onPressed: () {
                      m.toggle(focus!);
                      toggle(s);
                    },
                  ),
              ],
            ),
          ],
          if (m.included.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('В составе · снимите галочку, чтобы убрать'),
            Wrap(
              spacing: 6,
              children: [
                for (final s in m.included)
                  FilterChip(
                    label: Text(s),
                    selected: !m.removed.contains(s),
                    onSelected: (_) => toggle(s),
                  ),
              ],
            ),
          ],
          if (focus == null) ...[
            const SizedBox(height: 10),
            const Text('Добавить · цена за порцию в сомах'),
            Wrap(
              spacing: 6,
              children: [
                for (final s in choices.where((e) => !m.included.contains(e)))
                  FilterChip(
                    label: Text('$s +${m.price(s)}'),
                    selected: m.added.contains(s),
                    onSelected: (_) => toggle(s),
                  ),
              ],
            ),
          ],
          TextButton.icon(
            onPressed: () => setState(() => more = !more),
            icon: Icon(more ? Icons.expand_less : Icons.expand_more),
            label: Text(more ? 'Скрыть добавки' : 'Все добавки'),
          ),
          if (m.doublePortion != null &&
              m.included.contains(m.doublePortion) &&
              !m.removed.contains(m.doublePortion))
            FilterChip(
              label: Text('Ещё ${m.doublePortion} · 30 г +40'),
              selected: m.extra,
              onSelected: (v) {
                setState(() => m.extra = v);
                widget.onChanged();
              },
            ),
          TextFormField(
            initialValue: m.request,
            maxLength: 90,
            decoration: const InputDecoration(
              labelText: 'Своё пожелание кухне',
              hintText: 'Например, добавить рукколу',
              helperText: 'Наличие и цену уточнит кафе',
              helperMaxLines: 2,
            ),
            onChanged: (s) => m.request = s,
          ),
          AnimatedSwitcher(
            duration: duration,
            child: Text(
              'Порция · ${m.result(widget.large).price} сом',
              key: ValueKey(m.result(widget.large).price),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ],
    );
  }
}

const foodAtlas = 'assets/dishes/food_materials.png';
const _palette = <String, int>{
  'Колбаса': 0xffb02c21,
  'Помидор': 0xffff4830,
  'Ананас': 0xffffd239,
  'Сыр': 0xffffb732,
  'Соус': 0xffc54b26,
  'Котлета': 0xff68301b,
  'Говядина': 0xff7d4024,
  'Курица': 0xffd99553,
  'Грибы': 0xffddc193,
  'Оливки': 0xff312829,
  'Огурец': 0xff72bc44,
  'Базилик': 0xff258344,
  'Салат': 0xff71a435,
  'Мята': 0xff34ad74,
  'Лук': 0xffc581af,
  'Лосось': 0xffff8057,
  'Авокадо': 0xffbdcf50,
  'Креветка': 0xffff9875,
  'Сливочный сыр': 0xfffff5de,
  'Ягоды': 0xffb51237,
  'Шоколад': 0xff4d241b,
  'Лёд': 0xffbceaff,
  'Молоко': 0xfffff2cf,
  'Лимон': 0xffffdf42,
  'Лайм': 0xffbada42,
  'Мёд': 0xffdf9124,
  'Карамель': 0xffbe7028,
  'Орехи': 0xff9b5d2c,
  'Апельсин': 0xffff8822,
};

// Orthographic projection of layered solids. Hit testing follows the same
// back-to-front order as the rendered faces, including occluding surfaces.
class _Model extends CustomPainter {
  final String category, dishId;
  final String? incoming;
  final Animation<double> liquid;
  final ui.ImageShader? crust, atlas;
  double get phase => liquid.value * 2 * math.pi;
  double get progress => Curves.easeOutCubic.transform(
    incoming == null && const {'burgers', 'pizza', 'bakery'}.contains(category)
        ? (time * 2.55).clamp(0.0, 1.0)
        : time,
  );
  void _steam(Size size) {
    if (time >= 1 || time <= 0) return;
    final intensity = math.sin(time * math.pi);
    final vapor = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffffefe0).withValues(alpha: .24 * intensity)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    for (int i = 0; i < 5; i++) {
      final path = Path();
      final x = size.width / 2 + (i - 2) * scale * 19;
      final y =
          size.height * (category == 'burgers' ? .44 : .53) -
          time * size.height * .33;
      path.moveTo(x, y);
      vapor.strokeWidth = scale * (2 + i % 3);
      for (int j = 1; j <= 32; j++) {
        final f = j / 32;
        path.lineTo(
          x + scale * (4 + 8 * f) * math.sin(f * 5 + i * 2.4 - time * 4),
          y - f * size.height * (.22 + time * .21),
        );
      }
      c.drawPath(path, vapor);
    }
  }

  double drop(String item) {
    if (incoming == null) return (1 - progress) * 15;
    if (incoming != item) return 0;
    final f = (time / .63).clamp(0.0, 1.0);
    return 65 * (1 - f * f) +
        5 * math.sin(((time - .63) / .37).clamp(0.0, 1.0) * math.pi);
  }

  final List<String> names;
  final double yaw, pitch, zoom, time;
  final String? focus;
  final List<(Path, String?)> hits;
  _Model(
    this.category,
    this.names,
    this.yaw,
    this.pitch,
    this.zoom,
    this.time,
    this.focus,
    this.hits,
    this.dishId,
    this.incoming,
    this.liquid,
    this.crust,
    this.atlas,
  ) : super(repaint: category == "drinks" ? liquid : null);
  late Canvas c;
  late double scale, co, si, cp, sp;
  late Offset origin;
  final p = Paint()..isAntiAlias = true;
  Offset project(double x, double y, double z) =>
      origin + Offset(x * co - y * si, (x * si + y * co) * sp - z * cp) * scale;
  void solid(
    double x,
    double y,
    double z,
    double r,
    double h,
    int tint, {
    String? name,
    int n = 32,
    double taper = 1,
    double aspect = 1,
    double angle = 0,
  }) {
    final color = focus != null && name == focus
        ? Color.lerp(Color(tint), const Color(0xffffda76), .26)!
        : Color(tint);
    final ca = math.cos(angle), sa = math.sin(angle);
    final bottom = <Offset>[], top = <Offset>[];
    for (int k = 0; k < n; k++) {
      final a = k * math.pi * 2 / n;
      final u = r * math.cos(a), v = r * math.sin(a) * aspect;
      final dx = u * ca - v * sa, dy = u * sa + v * ca;
      bottom.add(project(x + dx, y + dy, z));
      top.add(project(x + dx * taper, y + dy * taper, z + h));
    }
    final hull = Path()..addPolygon(top, true);
    for (var k = 0; k < n; k++) {
      final j = (k + 1) % n;
      if (bottom[j].dx >= bottom[k].dx) continue;
      final side = Path()
        ..addPolygon([bottom[k], bottom[j], top[j], top[k]], true);
      final a = yaw + angle + (k + .5) * 2 * math.pi / n;
      final light =
          (.28 + .2 * math.cos(a) - .13 * math.sin(a) - .45 * (1 - taper))
              .clamp(.02, .65);
      p
        ..shader = null
        ..style = PaintingStyle.fill
        ..color = Color.lerp(color, Colors.black, light)!;
      c.drawPath(side, p);
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = .85;
      c.drawPath(side, p);
      if (name != null || r > 30) hits.add((side, name));
    }
    p
      ..style = PaintingStyle.fill
      ..color = Colors.white
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(color, Colors.white, .22)!,
          color,
          Color.lerp(color, Colors.black, .16)!,
        ],
      ).createShader(hull.getBounds());
    c.drawPath(hull, p);
    p.shader = null;
    if (name != null || r > 30) hits.add((hull, name));
    if (focus != null && name == focus) {
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xffffed9a);
      c.drawPath(hull, p);
    }
  }

  void specks(double radius, double z, int count, int color) {
    final rng = math.Random(87);
    p
      ..style = PaintingStyle.fill
      ..color = Color(color);
    for (var i = 0; i < count; i++) {
      final a = rng.nextDouble() * 6.28,
          r = radius * math.sqrt(rng.nextDouble());
      c.drawOval(
        Rect.fromCenter(
          center: project(r * math.cos(a), r * math.sin(a), z),
          width: scale * (1 + rng.nextDouble() * 3),
          height: scale * sp * 2,
        ),
        p,
      );
    }
  }

  void topping(
    String name,
    double x,
    double y,
    double z,
    double r,
    double angle,
  ) {
    if (name == 'Ананас') {
      pineapple(x, y, z, category == 'drinks' ? r * 1.65 : r * 1.22, angle);
      return;
    }
    final color = _palette[name] ?? 0xffda9145;
    if (name == 'Колбаса' && category == 'pizza') {
      pepperoni(x, y, z, r, angle);
      return;
    }
    if (name == 'Курица' || name == 'Помидор') {
      final food = math.Random((angle * 73).round());
      final h = name == 'Курица' ? r * .64 : r * .32;
      solid(
        x,
        y,
        z,
        r,
        h,
        color,
        name: name,
        n: name == 'Курица' ? 7 : 24,
        angle: angle,
        taper: .91,
      );
      if (atlas != null && name == 'Помидор') {
        cap(x, y, z + h, r * .9, 3, angle);
        return;
      }
      for (int j = 0; j < 29; j++) {
        final a = j * 2.4;
        final d = r * math.sqrt(food.nextDouble()) * .76;
        final pos = project(x + d * math.cos(a), y + d * math.sin(a), z + h);
        c.drawOval(
          Rect.fromCenter(
            center: pos,
            width: scale * 1.7,
            height: scale * sp * 1.3,
          ),
          Paint()
            ..color = name == 'Курица'
                ? (j.isEven ? const Color(0x87953508) : const Color(0xadffedc1))
                : const Color(0x88ffd684),
        );
      }
      return;
    }
    if (incoming == name && time > .63 && time < 1) {
      final t = (time - .63) / .37;
      final dust = Paint()
        ..color = const Color(0xffffda80).withValues(alpha: .87 * (1 - t));
      for (int i = 0; i < 4; i++) {
        final a = angle + i * 1.57;
        c.drawCircle(
          project(
            x + math.cos(a) * r * (1 + 2 * t),
            y + math.sin(a) * r * (1 + 2 * t),
            z + 9 * math.sin(t * math.pi),
          ),
          scale * (1.2 - t),
          dust,
        );
      }
    }
    p
      ..style = PaintingStyle.fill
      ..color = const Color(0x442d1200);
    c.drawOval(
      Rect.fromCenter(
        center: project(x + 1, y + 1, z),
        width: 2 * r * scale,
        height: 2 * r * scale * sp,
      ),
      p,
    );
    if (name == 'Ягоды') {
      final center = project(x, y, z + r * .46);
      final rect = Rect.fromCircle(center: center, radius: r * .76 * scale);
      if (atlas != null) {
        berry(center, rect.width / 2, angle);
        hits.add((Path()..addOval(rect), name));
        return;
      }
      p.color = Colors.white;
      p.shader = const RadialGradient(
        center: Alignment(-.4, -.48),
        radius: .8,
        colors: [
          Color(0xffffc8b6),
          Color(0xffef3046),
          Color(0xff760824),
          Color(0xff460819),
        ],
        stops: [0, .22, .8, 1],
      ).createShader(rect);
      c.drawOval(rect, p);
      p.shader = null;
      hits.add((Path()..addOval(rect), name));
      if (focus == name) {
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white;
        c.drawOval(rect, p);
      }
      return;
    }
    if (category == 'sushi' && name == 'Огурец') {
      for (int n = -1; n <= 1; n++) {
        final dx = x + math.cos(angle + 1.57) * n * 3.6;
        final dy = y + math.sin(angle + 1.57) * n * 3.6;
        solid(
          dx,
          dy,
          z,
          5.8,
          2.1,
          n == 1 ? 0xff478531 : 0xffb6cc64,
          name: name,
          n: 4,
          aspect: .44,
          angle: angle,
        );
        c.drawLine(
          project(dx, dy, z + 2.1),
          project(dx + 3 * math.cos(angle), dy + 3 * math.sin(angle), z + 2.1),
          Paint()
            ..color = const Color(0xbeedf3aa)
            ..strokeWidth = .86 * scale,
        );
      }
      return;
    }
    if (name == 'Лосось' && atlas != null) {
      solid(x, y, z, r, r * .42, 0xffdb673f, n: 6, angle: angle, name: name);
      cap(x, y, z + r * .42, r * .92, 5, angle);
      return;
    }
    final leaf = ['Базилик', 'Мята', 'Салат'].contains(name);
    final cube = [
      'Лёд',
      'Шоколад',
      'Курица',
      'Сыр',
      'Лосось',
      'Креветка',
    ].contains(name);
    final h = cube ? r * .56 : r * .26;
    solid(
      x,
      y,
      z,
      r,
      h,
      color,
      name: name,
      n: cube ? 4 : 18,
      aspect: leaf
          ? .42
          : cube
          ? .83
          : 1,
      angle: angle,
      taper: .94,
    );
    if (name == 'Оливки' || name == 'Лук') {
      solid(x, y, z + h, r * .48, .2, 0xff24150e, n: 12, name: name);
    }
    if ([
      'Колбаса',
      'Помидор',
      'Огурец',
      'Лимон',
      'Лайм',
      'Апельсин',
    ].contains(name)) {
      final slices = name != 'Колбаса';
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = .85 * scale
        ..color = const Color(0x80ffdeab);
      c.drawOval(
        Rect.fromCenter(
          center: project(x, y, z + h),
          width: 1.68 * r * scale,
          height: 1.68 * r * scale * sp,
        ),
        p,
      );
      p
        ..style = PaintingStyle.fill
        ..color = Color.lerp(Color(color), Colors.white, .48)!;
      for (var i = 0; i < 8; i++) {
        final a = angle + i * .7854;
        final f = r * (slices ? .58 : .25 + .45 * (i % 3) / 2);
        final center = project(
          x + math.cos(a) * f,
          y + math.sin(a) * f,
          z + h + .1,
        );
        c.drawOval(
          Rect.fromCenter(
            center: center,
            width: r * scale * (slices ? .31 : .19),
            height: r * scale * sp * .22,
          ),
          p,
        );
      }
    }
  }

  final pizzaHeights = <(double, double, double)>[];
  void scatter(double radius, double z, List<String> picks) {
    picks = picks.where((s) => !_syrups.contains(s)).toList();
    if (picks.isEmpty) return;
    final count = math.max(picks.length, category == 'pizza' ? 17 : 9);
    final pieces = <(double, double, int)>[];
    for (int i = 0; i < count; i++) {
      final a = i * 2.39996;
      final dist = radius * .83 * math.sqrt(i / count);
      pieces.add((dist * math.cos(a), dist * math.sin(a), i));
    }
    pieces.sort(
      (a, b) => (a.$1 * si + a.$2 * co).compareTo(b.$1 * si + b.$2 * co),
    );
    if (category == 'pizza') {
      pizzaHeights.clear();
      for (final (x, y, i) in pieces) {
        final name = picks[i % picks.length];
        pizzaHeights.add((
          x,
          y,
          name == 'Курица' || name == 'Ананас' ? 6.0 : 2.9,
        ));
      }
    }
    for (final (x, y, i) in pieces) {
      final item = picks[i % picks.length];
      final r =
          radius *
          (count > 12 ? .155 : .19) *
          switch (item) {
            'Оливки' || 'Орехи' => .58,
            'Лук' => .8,
            'Ананас' => radius < 30 ? 1.32 : 1.0,
            'Колбаса' => 1.0,
            _ => .94 + .14 * math.sin(i * 4.7),
          };
      final delay = (i % 5) * .043;
      final fall = incoming == item && item == 'Ананас'
          ? 65 * (1 - math.pow(((time - delay) / .59).clamp(0.0, 1.0), 2)) +
                3 *
                    math.sin(
                      math.pi * ((time - delay - .59) / .2).clamp(0.0, 1.0),
                    )
          : drop(item);
      topping(
        item,
        x,
        y,
        z + fall * (1 + i % 4 * .06),
        r,
        i * 1.8 + fall * .018,
      );
    }
  }

  void pizza() {
    _skin([
      _ring(79, 0, 0xff8c3f13),
      _ring(84, 3, 0xffbd5f17),
      _ring(86, 8, 0xffe18b31),
      _ring(84, 13, 0xfff2a040, .8),
      _ring(81, 15, 0xfffebc63, 1.4),
      _ring(76, 13, 0xffdf731a, 1.9),
      _ring(0, 12, 0xffe39747, 1.57),
    ], bread: true);
    specks(82, 12, 430, 0x6684421b);
    if (names.contains('Сыр')) {
      bakedCheese();
    }
    scatter(71, 15, names.where((n) => n != 'Соус' && n != 'Сыр').toList());
    if (names.contains('Соус')) sauceTrail();
    if (incoming == 'Соус' && names.contains('Соус') && time < 1) pourSauce();
  }

  void rolls() {
    final centers = [
      for (var i = 0; i < 6; i++)
        Offset(50 * math.cos(i * math.pi / 3), 50 * math.sin(i * math.pi / 3)),
      Offset.zero,
    ];
    centers.sort(
      (a, b) => (a.dx * si + a.dy * co).compareTo(b.dx * si + b.dy * co),
    );
    for (final o in centers) {
      final foot = project(o.dx + 1, o.dy + 2, 0);
      c.drawOval(
        Rect.fromCenter(
          center: foot,
          width: 50 * scale,
          height: 49 * sp * scale,
        ),
        Paint()
          ..color = const Color(0x99201208)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      solid(o.dx, o.dy, 0, 23, 28, 0xff183326, n: 24);
      if (crust != null && names.contains('Лосось')) salmon(o);
      solid(o.dx, o.dy, 28, 21, 1, 0xfff7efda, n: 20);
      p
        ..style = PaintingStyle.fill
        ..color = const Color(0x709a8057);
      if (atlas != null) cap(o.dx, o.dy, 29, 21, 4, o.dx * .13);
      for (int i = 0; i < (atlas == null ? 113 : 0); i++) {
        final a = i * 2.4;
        final r = 20 * math.sqrt((i + .5) / 113);
        p.color = const [
          Color(0x65a87648),
          Color(0xafffffff),
          Color(0x99e1cdaa),
        ][i % 3];
        c.drawOval(
          Rect.fromCenter(
            center: project(o.dx + math.sin(a) * r, o.dy + math.cos(a) * r, 29),
            width: 3.2 * scale,
            height: scale * sp * 1.7,
          ),
          p,
        );
      }
      for (int i = 0; i < names.length; i++) {
        if (_syrups.contains(names[i])) continue;
        final a = i * 6.283 / names.length + .32 * math.sin(o.dx * 2 + o.dy);
        final d = names.length == 1 ? 0.0 : 6.8;
        topping(
          names[i],
          o.dx + d * math.cos(a),
          o.dy + d * math.sin(a),
          29 + drop(names[i]),
          names.length > 5 ? 5 : 8,
          a,
        );
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    c = canvas;
    hits.clear();
    final drink = category == 'drinks', burgerModel = category == 'burgers';
    final basePitch = burgerModel
        ? pitch - .54
        : drink
        ? pitch - .23
        : pitch;
    final elevation = basePitch.clamp(.16, 1.5);
    cp = math.cos(elevation);
    sp = math.sin(elevation);
    final orbit = yaw - (incoming == null ? .32 * (1 - progress) : 0);
    co = math.cos(orbit);
    si = math.sin(orbit);
    if (drink) {
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      renderDrink(size);
      canvas.restore();
      return;
    }
    if (burgerModel) {
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      renderBurger(size);
      _steam(size);
      canvas.restore();
      return;
    }
    scale =
        math.min(
          size.width / 202,
          size.height / (drink ? 195 : math.max(171.0, 198 * sp + cp * 32)),
        ) *
        zoom;
    final rise = drink
        ? 52.0
        : category == 'pizza'
        ? 7.0
        : 22.0;
    origin = size.center(Offset(0, rise * cp * scale));
    canvas.save();
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    p.shader = const RadialGradient(
      radius: .78,
      colors: [Color(0xff785438), Color(0xff211916)],
    ).createShader(rect);
    canvas.drawRect(rect, p);
    p
      ..shader = null
      ..color = const Color(0x99000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
    canvas.drawOval(
      Rect.fromCenter(
        center: origin + const Offset(2, 10),
        width: 188 * scale,
        height: 181 * sp * scale,
      ),
      p,
    );
    p.maskFilter = null;
    const plate = 94.0;
    solid(0, 0, -9, plate * .93, 7, 0xffccc3ac, n: 64, taper: 1.075);
    solid(0, 0, -2, plate, 1, 0xffd5ab60, n: 64);
    solid(0, 0, -1, plate * .98, 1, 0xfffaf3dd, n: 64);
    p
      ..style = PaintingStyle.stroke
      ..strokeWidth = scale * .7
      ..color = const Color(0x98ba924e);
    for (final f in [.91, .93]) {
      c.drawOval(
        Rect.fromCenter(
          center: origin,
          width: plate * 2 * scale * f,
          height: plate * 2 * sp * scale * f,
        ),
        p,
      );
    }
    p
      ..style = PaintingStyle.fill
      ..color = const Color(0x66311508)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final radius = switch (category) {
      'burgers' => 56,
      'pizza' => 83,
      'drinks' => 34,
      'bakery' => 49,
      _ => 62,
    };
    canvas.drawOval(
      Rect.fromCenter(
        center: origin + const Offset(3, 3),
        width: 2 * radius * scale,
        height: 2 * radius * sp * scale,
      ),
      p,
    );
    p.maskFilter = null;
    switch (category) {
      case 'pizza':
        pizza();

      case 'sushi':
        rolls();
      case 'bakery':
        if (crust != null) {
          pastry();
          break;
        }
        solid(0, 0, 0, 85, 12, 0xffb56427, n: 3);
        solid(0, 0, 12, 85, 27, 0xffdf943a, taper: .58, n: 3);
        specks(22, 39, 42, 0xffffde88);
        scatter(27, 39, names);
      default:
        if (crust != null && dishId == '5') {
          cheesecake();
          break;
        }
        _skin([
          _ring(57, 0, 0xff6b3116),
          _ring(61, 3, 0xffb56220),
          _ring(61, 9, 0xffd49345),
          _ring(60, 10, 0xfff6cc84, .6),
        ], bread: true);
        solid(
          0,
          0,
          10,
          61,
          32,
          names.contains('Шоколад') ? 0xff71402b : 0xffffe2b2,
        );
        solid(
          0,
          0,
          42,
          62,
          5,
          names.contains('Ягоды') ? 0xffaf2443 : 0xfffff2d5,
        );
        if (atlas != null) {
          cap(
            0,
            0,
            47,
            61,
            names.contains('Шоколад')
                ? 7
                : names.contains('Ягоды')
                ? 6
                : 8,
            0,
          );
        }
        scatter(60, 47, names);
    }
    switch (category) {
      case 'pizza':
        drizzle(64, 21);
      case 'bakery':
        drizzle(24, 41);
      case 'sushi':
        drizzle(48, 31);
      default:
        drizzle(dishId == '5' ? 24 : 53, 48);
    }
    if (category == "pizza" || category == "bakery") {
      _steam(size);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Model oldDelegate) => true;
}
