import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Keeps the interaction plane still, even while the visible surface tilts.
class DepthSurface extends StatefulWidget {
  final Widget child;
  final double radius;
  const DepthSurface({super.key, required this.child, this.radius = 18});
  @override
  State<DepthSurface> createState() => _DepthSurfaceState();
}

class _DepthSurfaceState extends State<DepthSurface> {
  Offset target = Offset.zero;
  void aim(Offset? position) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) return;
    final next = position == null
        ? Offset.zero
        : Offset(
            (2 * position.dx / box.size.width - 1).clamp(-1.0, 1.0),
            (2 * position.dy / box.size.height - 1).clamp(-1.0, 1.0),
          );
    if (next != target) setState(() => target = next);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) return widget.child;
    final radius = BorderRadius.circular(widget.radius);
    return MouseRegion(
      onHover: (e) => aim(e.localPosition),
      onExit: (_) => aim(null),
      child: Listener(
        onPointerDown: (e) => aim(e.localPosition),
        onPointerUp: (_) => aim(null),
        onPointerCancel: (_) => aim(null),
        child: TweenAnimationBuilder<Offset>(
          tween: Tween(begin: Offset.zero, end: target),
          duration: Duration(milliseconds: target == Offset.zero ? 320 : 155),
          curve: Curves.easeOutCubic,
          child: RepaintBoundary(child: widget.child),
          builder: (_, p, child) {
            final lift = p.distance.clamp(0.0, 1.0);
            return Transform(
              alignment: Alignment.center,
              transformHitTests: false,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0011)
                ..translateByDouble(0, -3 * lift, 0, 1)
                ..rotateX(-p.dy * .068)
                ..rotateY(p.dx * .076),
              child: DecoratedBox(
                decoration: lift == 0
                    ? const BoxDecoration()
                    : BoxDecoration(
                        borderRadius: radius,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .28 * lift),
                            blurRadius: 16 * lift,
                            offset: Offset(-5 * p.dx, 7 * lift - 3 * p.dy),
                          ),
                        ],
                      ),
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: lift == 0
                      ? const BoxDecoration()
                      : BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .18 * lift),
                          ),
                          gradient: RadialGradient(
                            center: Alignment(p.dx, p.dy),
                            radius: 1.18,
                            colors: [
                              Colors.white.withValues(alpha: .13 * lift),
                              Colors.transparent,
                            ],
                          ),
                        ),
                  child: child,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class DepthEntrance extends StatelessWidget {
  final Widget child;
  final int order;
  const DepthEntrance({super.key, required this.child, this.order = 0});
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1.0 : 0.0, end: 1.0),
      duration: reduced
          ? Duration.zero
          : Duration(milliseconds: 360 + order.clamp(0, 5) * 28),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, t, child) => Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..setEntry(3, 2, .0009)
          ..translateByDouble(0, 14 * (1 - t), 0, 1)
          ..rotateX(.067 * (1 - t))
          ..scaleByDouble(.98 + .02 * t, .98 + .02 * t, 1, 1),
        child: Opacity(opacity: .45 + .55 * t, child: child),
      ),
    );
  }
}

Widget popTransition(Widget child, Animation<double> animation) =>
    ScaleTransition(
      scale: animation.drive(
        Tween(
          begin: .72,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
      ),
      child: FadeTransition(opacity: animation, child: child),
    );

class CartFlight extends StatelessWidget {
  final Offset start, end;
  final Widget child;
  final VoidCallback done;
  const CartFlight({
    super.key,
    required this.start,
    required this.end,
    required this.child,
    required this.done,
  });
  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 490),
          tween: Tween(begin: 0, end: 1),
          onEnd: done,
          child: child,
          builder: (_, v, child) {
            final t = Curves.easeInOutCubic.transform(v);
            final point =
                Offset.lerp(start, end, t)! -
                Offset(0, math.sin(math.pi * v) * 55);
            final size = 44 - 29 * t + 8 * math.sin(math.pi * v);
            return Stack(
              children: [
                Positioned(
                  left: point.dx - size / 2,
                  top: point.dy - size / 2,
                  width: size,
                  height: size,
                  child: Opacity(
                    opacity: ((1 - v) * 7).clamp(0, 1),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xffeed6b0),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black38,
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(1.5),
                        child: ClipOval(child: child),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
