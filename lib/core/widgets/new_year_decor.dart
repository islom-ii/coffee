import 'package:material_ui/material_ui.dart';

import 'realistic_pine_tree_3d.dart';

class PineTreesCornerOverlay extends StatelessWidget {
  const PineTreesCornerOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final opacity = Theme.of(context).brightness == Brightness.dark
        ? 0.92
        : 0.68;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: -16,
            bottom: 80,
            child: Opacity(
              opacity: opacity,
              child: const RealisticPineTree3D(width: 140, height: 200),
            ),
          ),
          Positioned(
            right: -16,
            bottom: 80,
            child: Opacity(
              opacity: opacity,
              child: const RealisticPineTree3D(
                width: 148,
                height: 210,
                flipX: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
