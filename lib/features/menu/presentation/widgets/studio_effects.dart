part of 'dish_studio.dart';

Widget studioTransition(Widget child, Animation<double> animation) {
  final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
  return FadeTransition(
    opacity: animation,
    child: ScaleTransition(
      scale: eased.drive(Tween(begin: .95, end: 1.0)),
      child: child,
    ),
  );
}

class _MixNotice extends StatelessWidget {
  final String label;
  const _MixNotice({super.key, required this.label});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: const Duration(milliseconds: 1450),
    tween: Tween(begin: 0, end: 1),
    child: Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xe81b211d),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x4bffdb9d)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xffffe5b9),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ),
    builder: (_, v, child) {
      final show = Curves.easeOutCubic.transform((v / .2).clamp(0.0, 1.0));
      final hide = Curves.easeIn.transform(((v - .76) / .24).clamp(0.0, 1.0));
      if (v >= 1) return const SizedBox.shrink();
      return Opacity(
        opacity: show * (1 - hide),
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - show) - 9 * hide),
          child: child,
        ),
      );
    },
  );
}

class _PickPulse extends StatelessWidget {
  final Offset point;
  const _PickPulse({super.key, required this.point});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: const Duration(milliseconds: 510),
    tween: Tween(begin: 0, end: 1),
    builder: (_, v, _) => CustomPaint(painter: _Ripple(point, v)),
  );
}

class _Ripple extends CustomPainter {
  final Offset center;
  final double t;
  const _Ripple(this.center, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final r = Curves.easeOutCubic.transform(t);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 - 1.5 * t
      ..color = const Color(0xffffdfa1).withValues(alpha: 1 - t);
    canvas.drawCircle(center, 6 + 28 * r, paint);
    paint
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8 * (1 - t);
    for (var i = 0; i < 8; i++) {
      final dir = Offset.fromDirection(i * math.pi / 4 + .38);
      final start = center + dir * (8 + r * (i.isEven ? 35 : 29));
      canvas.drawLine(start, start + dir * (1 - t) * 7, paint);
    }
  }

  @override
  bool shouldRepaint(_Ripple oldDelegate) =>
      oldDelegate.t != t || oldDelegate.center != center;
}
