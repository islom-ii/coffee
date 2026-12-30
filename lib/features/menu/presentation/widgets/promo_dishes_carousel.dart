import 'dart:async';

import 'package:foodpoint/core/widgets/depth_motion.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/foodpoint_locale.dart';
import '../../../../core/widgets/winter_snow_background.dart';
import '../../domain/dish_item.dart';
import 'dish_artwork.dart';

class PromoDishesCarousel extends StatefulWidget {
  final Widget? intro;
  final List<DishItem> dishes;
  final AppLanguage lang;
  final String currency;
  final Duration interval;
  final bool active;
  final bool showPromoBadge;
  final Future<void> Function(DishItem dish) onOpenDish;

  const PromoDishesCarousel({
    super.key,
    this.intro,
    required this.dishes,
    required this.lang,
    required this.currency,
    required this.onOpenDish,
    this.interval = const Duration(seconds: 4),
    this.active = true,
    this.showPromoBadge = true,
  }) : assert(interval > Duration.zero);

  @override
  State<PromoDishesCarousel> createState() => _PromoDishesCarouselState();
}

class _PromoDishesCarouselState extends State<PromoDishesCarousel> {
  late final PageController _controller = PageController(
    viewportFraction: 0.92,
  );
  int get _count => widget.dishes.length + (widget.intro == null ? 0 : 1);
  Timer? _timer;
  int _index = 0;
  bool _pausedByUser = false;

  @override
  void initState() {
    super.initState();
    _startAutoScroll();
  }

  @override
  void didUpdateWidget(covariant PromoDishesCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.intro == null) != (widget.intro == null) ||
        oldWidget.interval != widget.interval ||
        oldWidget.dishes.length != widget.dishes.length ||
        oldWidget.active != widget.active) {
      if (oldWidget.dishes.length != widget.dishes.length ||
          (oldWidget.intro == null) != (widget.intro == null)) {
        _index = 0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _controller.hasClients && _count > 0) {
            _controller.jumpToPage(0);
          }
        });
      }
      _restartAutoScroll();
    }
  }

  void _startAutoScroll() {
    _timer?.cancel();
    if (!widget.active || _count <= 1) return;

    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted || _pausedByUser || !_controller.hasClients) return;
      if (ModalRoute.of(context)?.isCurrent == false ||
          _controller.position.isScrollingNotifier.value ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      final next = _index + 1;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 760),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _restartAutoScroll() {
    _timer?.cancel();
    _startAutoScroll();
  }

  void _pauseAutoScroll() {
    _pausedByUser = true;
    _timer?.cancel();
  }

  void _resumeAutoScroll() {
    _pausedByUser = false;
    _restartAutoScroll();
  }

  Future<void> _openDish(DishItem dish) async {
    _pauseAutoScroll();
    try {
      await widget.onOpenDish(dish);
    } finally {
      if (mounted) _resumeAutoScroll();
    }
  }

  String _promoBadge() => switch (widget.lang) {
    AppLanguage.ru => 'ХИТ ДНЯ · -15%',
    AppLanguage.ky => 'КҮНДҮН ХИТИ · -15%',
    AppLanguage.en => 'DAILY HIT · -15%',
    AppLanguage.zh => '今日主推 · 85折',
  };

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_count == 0) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height:
              (MediaQuery.sizeOf(context).width < 420 ? 186 : 144) +
              (MediaQuery.textScalerOf(context).scale(16) - 16).clamp(0, 60) *
                  7,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollStartNotification &&
                  notification.dragDetails != null) {
                _pauseAutoScroll();
              } else if (notification is ScrollEndNotification &&
                  _pausedByUser) {
                _resumeAutoScroll();
              }
              return false;
            },
            child: PageView.builder(
              controller: _controller,
              itemCount: _count == 1 ? 1 : null,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) {
                final slot = index % _count;
                final intro = widget.intro;
                final reduce = MediaQuery.disableAnimationsOf(context);
                Widget frame(Widget child) => AnimatedBuilder(
                  animation: _controller,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: child,
                  ),
                  builder: (_, child) {
                    final delta =
                        reduce ||
                            !_controller.hasClients ||
                            !_controller.position.hasContentDimensions
                        ? 0.0
                        : ((_controller.page ?? 0) - index).clamp(-1.0, 1.0);
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, .001)
                        ..rotateY(delta * .16),
                      child: Transform.scale(
                        scale: 1 - delta.abs() * .07,
                        child: child,
                      ),
                    );
                  },
                );
                if (intro != null && slot == 0) return frame(intro);
                final dish = widget.dishes[slot - (intro == null ? 0 : 1)];
                final title = dish.name(widget.lang);
                return frame(
                  DepthSurface(
                    radius: 22,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openDish(dish),
                      child: SnowTrim(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ColoredBox(color: Color(0xff1c1815)),
                              Align(
                                alignment: Alignment.centerRight,
                                child: FractionallySizedBox(
                                  widthFactor: .72,
                                  heightFactor: 1,
                                  child: TweenAnimationBuilder<double>(
                                    key: ValueKey((index, index == _index)),
                                    duration: reduce || index != _index
                                        ? Duration.zero
                                        : const Duration(milliseconds: 3500),
                                    tween: Tween(
                                      begin: 1,
                                      end: reduce || index != _index ? 1 : 1.1,
                                    ),
                                    curve: Curves.easeInOut,
                                    child: DishArtwork(
                                      categoryKey: dish.categoryKey,
                                      label: title,
                                      imageAssetPath: dish.photoAsset,
                                      imageUrl: dish.photoUrl,
                                      imageBytes: dish.photoBytes,
                                      width: double.infinity,
                                      height: double.infinity,
                                      radius: 0,
                                    ),
                                    builder: (_, scale, child) =>
                                        Transform.scale(
                                          scale: scale,
                                          child: child,
                                        ),
                                  ),
                                ),
                              ),
                              const IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xff1c1815),
                                        Color(0xf51c1815),
                                        Color(0xaa1c1815),
                                        Color(0x001c1815),
                                      ],
                                      stops: [0, .29, .49, .83],
                                    ),
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: .65,
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      5,
                                      4,
                                      5,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (widget.showPromoBadge)
                                          Text(
                                            dish.discount == 15
                                                ? _promoBadge()
                                                : dish.discount > 0
                                                ? '−${dish.discount}%'
                                                : 'FoodPoint  ✦',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xffffcd86),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: .7,
                                            ),
                                          ),
                                        const SizedBox(height: 8),
                                        Text(
                                          title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 21,
                                            fontWeight: FontWeight.w800,
                                            height: 1.08,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          '${dish.price} ${widget.currency} · ${dish.grams} ${dish.categoryKey == 'drinks' ? 'мл' : 'г'}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xfff4e3ca),
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_count, (index) {
            final active = index == _index % _count;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: active
                    ? colors.primary
                    : colors.onSurface.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(99),
              ),
            );
          }),
        ),
      ],
    );
  }
}
