import 'winter_dish_frame.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

class DishArtwork extends StatelessWidget {
  final String categoryKey;
  final String label;
  final String? imageAssetPath;
  final String? imageUrl;
  final Uint8List? imageBytes;
  final double width;
  final double height;
  final double radius;

  const DishArtwork({
    super.key,
    required this.categoryKey,
    required this.label,
    this.imageAssetPath,
    this.imageUrl,
    this.imageBytes,
    this.width = 88,
    this.height = 88,
    this.radius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final background = colors.surfaceContainerHighest;
    final foreground = isDark ? Colors.white : const Color(0xFF0A0A0A);

    final fallback = Container(
      color: background,
      child: CustomPaint(
        painter: _DishArtPainter(categoryKey, foreground),
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: foreground.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: background,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Widget networkPhoto() {
      final url = imageUrl;
      if (url == null || url.isEmpty) return fallback;
      return Image.network(
        url,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        loadingBuilder: (context, child, progress) =>
            progress == null ? _photoWithLabel(child) : fallback,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }

    final bytes = imageBytes;
    final assetPath = imageAssetPath;
    final photo = bytes != null && bytes.isNotEmpty
        ? Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => fallback,
          )
        : assetPath == null || assetPath.isEmpty
        ? networkPhoto()
        : Image.asset(
            assetPath,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stackTrace) => networkPhoto(),
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: WinterDishFrame(
          variant: assetPath ?? imageUrl ?? categoryKey,
          child: photo,
        ),
      ),
    );
  }

  Widget _photoWithLabel(Widget photo) => Stack(
    fit: StackFit.expand,
    children: [
      photo,
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Color(0x99000000)],
          ),
        ),
      ),
      Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              shadows: [Shadow(blurRadius: 3, color: Colors.black)],
            ),
          ),
        ),
      ),
    ],
  );
}

class _DishArtPainter extends CustomPainter {
  final String categoryKey;
  final Color color;

  const _DishArtPainter(this.categoryKey, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final fill = Paint()
      ..color = color.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    final center = Offset(size.width * 0.5, size.height * 0.44);

    switch (categoryKey) {
      case 'pizza':
        canvas.drawCircle(center, size.shortestSide * 0.34, stroke);
        canvas.drawCircle(center, size.shortestSide * 0.24, fill);
        for (var i = 0; i < 6; i++) {
          final angle = i * 1.047;
          canvas.drawCircle(
            center +
                Offset(
                  size.shortestSide * 0.16 * (i % 2 == 0 ? 1 : -1),
                  size.shortestSide * 0.12 * (i - 2.5),
                ),
            3.5,
            Paint()..color = color.withValues(alpha: 0.5),
          );
          canvas.drawLine(
            center,
            center +
                Offset(
                  size.shortestSide * 0.26 * (i.isEven ? 1 : -1),
                  size.shortestSide * 0.18 * (angle / 6),
                ),
            stroke..strokeWidth = 1,
          );
        }
        break;
      case 'burgers':
        final width = size.width * 0.62;
        final left = (size.width - width) / 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, size.height * 0.24, width, 12),
            const Radius.circular(6),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left - 2, size.height * 0.40, width + 4, 9),
            const Radius.circular(4),
          ),
          Paint()..color = color.withValues(alpha: 0.45),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, size.height * 0.53, width, 11),
            const Radius.circular(5),
          ),
          fill,
        );
        break;
      case 'drinks':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              size.width * 0.33,
              size.height * 0.22,
              size.width * 0.34,
              size.height * 0.48,
            ),
            const Radius.circular(6),
          ),
          stroke,
        );
        canvas.drawLine(
          Offset(size.width * 0.55, size.height * 0.12),
          Offset(size.width * 0.48, size.height * 0.45),
          stroke..strokeWidth = 2.5,
        );
        break;
      default:
        canvas.drawCircle(center, size.shortestSide * 0.28, fill);
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: size.shortestSide * 0.28),
          0,
          3.14,
          false,
          stroke..strokeWidth = 2.2,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _DishArtPainter oldDelegate) =>
      oldDelegate.categoryKey != categoryKey || oldDelegate.color != color;
}
