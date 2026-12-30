import 'package:foodpoint/core/widgets/winter_snow_background.dart';
import 'package:foodpoint/core/widgets/depth_motion.dart';

import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class LiquidTabItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const LiquidTabItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

class LiquidGlassTabDock extends StatefulWidget {
  final List<LiquidTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final Key? cartAnchor;
  final int cartBadge;

  const LiquidGlassTabDock({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelect,
    this.cartAnchor,
    this.cartBadge = 0,
  }) : assert(items.length >= 2);

  @override
  State<LiquidGlassTabDock> createState() => _LiquidGlassTabDockState();
}

class _LiquidGlassTabDockState extends State<LiquidGlassTabDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _springController;
  double _pillPosition = 0;
  bool _isDragging = false;
  int _lastHapticIndex = 0;

  @override
  void initState() {
    super.initState();
    _pillPosition = widget.currentIndex.toDouble();
    _lastHapticIndex = widget.currentIndex;
    _springController = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        setState(() => _pillPosition = _springController.value);
      });
  }

  @override
  void didUpdateWidget(covariant LiquidGlassTabDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging && oldWidget.currentIndex != widget.currentIndex) {
      _animateTo(widget.currentIndex.toDouble(), velocity: 0);
    }
  }

  void _animateTo(double target, {required double velocity}) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _springController.value = target;
      return;
    }
    final spring = SpringDescription(mass: 1, stiffness: 360, damping: 24);
    _springController.animateWith(
      SpringSimulation(spring, _pillPosition, target, velocity),
    );
  }

  void _hapticSelection() {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android)) {
      HapticFeedback.selectionClick();
    }
  }

  @override
  void dispose() {
    _springController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final barBackground = SnowTrim.enabled(context)
        ? (isDark ? const Color(0x9916222c) : const Color(0xaff5fbff))
        : isDark
        ? const Color(0xCC1E1E22)
        : const Color(0xD9F6F6F8);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.08);
    final bubbleFill = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.85);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final count = widget.items.length;
            final tabWidth = (constraints.maxWidth - 10) / count;
            final maxPosition = (count - 1).toDouble();
            final clampedPosition = _pillPosition.clamp(0.0, maxPosition);
            final bubbleLeft = 5 + clampedPosition * tabWidth;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) {
                _springController.stop();
                _isDragging = true;
                _hapticSelection();
                setState(() {});
              },
              onHorizontalDragUpdate: (details) {
                final delta = details.primaryDelta ?? 0;
                final nextPosition = (_pillPosition + delta / tabWidth).clamp(
                  0.0,
                  maxPosition,
                );
                final nearestIndex = nextPosition.round();
                if (nearestIndex != _lastHapticIndex) {
                  _lastHapticIndex = nearestIndex;
                  _hapticSelection();
                }
                setState(() => _pillPosition = nextPosition);
              },
              onHorizontalDragEnd: (details) {
                final velocityInTabs =
                    (details.primaryVelocity ?? 0) / tabWidth;
                final projectedPosition =
                    (_pillPosition + velocityInTabs * 0.12).clamp(
                      0.0,
                      maxPosition,
                    );
                final targetIndex = projectedPosition.round();
                _isDragging = false;
                _animateTo(
                  targetIndex.toDouble(),
                  velocity: velocityInTabs * 0.6,
                );
                if (targetIndex != widget.currentIndex) {
                  widget.onSelect(targetIndex);
                } else {
                  setState(() {});
                }
              },
              child: SnowTrim(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(34),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: Container(
                      height: 68,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: barBackground,
                        borderRadius: BorderRadius.circular(34),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDark ? 0.35 : 0.12,
                            ),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          Positioned(
                            left: bubbleLeft,
                            top: 0,
                            bottom: 0,
                            width: tabWidth,
                            child: Transform.scale(
                              scaleX: _isDragging ? 1.12 : 1,
                              scaleY: _isDragging ? 1.08 : 1,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: bubbleFill,
                                  borderRadius: BorderRadius.circular(28),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.28)
                                        : Colors.white.withValues(alpha: 0.95),
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: colors.primary.withValues(
                                        alpha: _isDragging ? 0.22 : 0.08,
                                      ),
                                      blurRadius: _isDragging ? 18 : 10,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: List.generate(count, (index) {
                              final item = widget.items[index];
                              final distance = (clampedPosition - index)
                                  .abs()
                                  .clamp(0.0, 1.0);
                              final activeFactor = 1 - distance;
                              final color = Color.lerp(
                                colors.onSurface.withValues(alpha: 0.62),
                                isDark ? Colors.white : colors.onSurface,
                                activeFactor,
                              )!;

                              return Expanded(
                                child: Semantics(
                                  button: true,
                                  selected: index == widget.currentIndex,
                                  label: item.label,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(28),
                                    onTap: () {
                                      if (!kIsWeb &&
                                          (defaultTargetPlatform ==
                                                  TargetPlatform.iOS ||
                                              defaultTargetPlatform ==
                                                  TargetPlatform.android)) {
                                        HapticFeedback.lightImpact();
                                      }
                                      _lastHapticIndex = index;
                                      _animateTo(
                                        index.toDouble(),
                                        velocity: 1.2,
                                      );
                                      widget.onSelect(index);
                                    },
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Transform.scale(
                                          scale: 0.95 + activeFactor * 0.12,
                                          child: Badge(
                                            key: index == 2
                                                ? widget.cartAnchor
                                                : null,
                                            isLabelVisible:
                                                index == 2 &&
                                                widget.cartBadge > 0,
                                            label: AnimatedSwitcher(
                                              duration:
                                                  MediaQuery.disableAnimationsOf(
                                                    context,
                                                  )
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 250,
                                                    ),
                                              transitionBuilder: popTransition,
                                              child: Text(
                                                '${widget.cartBadge}',
                                                key: ValueKey(widget.cartBadge),
                                              ),
                                            ),
                                            child: Icon(
                                              activeFactor > 0.5
                                                  ? item.activeIcon
                                                  : item.icon,
                                              size: 22,
                                              color: color,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: activeFactor > 0.5
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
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
    );
  }
}

class KeepAlivePage extends StatefulWidget {
  final Widget child;

  const KeepAlivePage({super.key, required this.child});

  @override
  State<KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
