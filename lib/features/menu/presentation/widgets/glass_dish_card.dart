import 'package:foodpoint/core/widgets/winter_snow_background.dart';
import 'package:foodpoint/core/widgets/depth_motion.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'dish_artwork.dart';

class GlassDishCard extends StatefulWidget {
  final String categoryKey;
  final String title;
  final bool favorite;
  final VoidCallback toggleFavorite;
  final String favoriteLabel;
  final int? originalPrice;
  final int discount;
  final int quantity;
  final VoidCallback onAdd;
  final String addLabel;
  final String removeLabel;
  final VoidCallback onRemove;
  final String? photoAssetPath;
  final String? photoUrl;
  final Uint8List? photoBytes;
  final String priceLabel;
  final String? detailLabel;
  final VoidCallback onTap;

  const GlassDishCard({
    super.key,
    required this.categoryKey,
    required this.title,
    required this.favorite,
    required this.toggleFavorite,
    required this.favoriteLabel,
    required this.onAdd,
    required this.addLabel,
    required this.onRemove,
    this.removeLabel = 'Уменьшить количество',
    required this.quantity,
    required this.discount,
    this.originalPrice,
    this.photoAssetPath,
    this.photoUrl,
    this.photoBytes,
    required this.priceLabel,
    required this.onTap,
    this.detailLabel,
  });

  @override
  State<GlassDishCard> createState() => _GlassDishCardState();
}

class _GlassDishCardState extends State<GlassDishCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? const Color(0xffeed6b0) : const Color(0xff254938);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return DepthSurface(
      child: AnimatedScale(
        scale: !reduced && _pressed ? 0.976 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: SnowTrim(
          dish: true,
          seed: widget.title.hashCode,
          child: Material(
            color: SnowTrim.enabled(context)
                ? (dark ? const Color(0xd5202528) : const Color(0xd9ffffff))
                : dark
                ? const Color(0xff252421)
                : Colors.white,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DishArtwork(
                          categoryKey: widget.categoryKey,
                          label: widget.title,
                          imageAssetPath: widget.photoAssetPath,
                          imageUrl: widget.photoUrl,
                          imageBytes: widget.photoBytes,
                          width: double.infinity,
                          height: double.infinity,
                          radius: 0,
                        ),
                        const Positioned(
                          left: 9,
                          bottom: 9,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Color(0xa6162623),
                                borderRadius: BorderRadius.all(
                                  Radius.circular(10),
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.view_in_ar_outlined,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      '3D',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (widget.discount > 0)
                          Positioned(
                            top: 10,
                            left: 8,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xff913f32),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 7,
                                ),
                                child: Text(
                                  '−${widget.discount}%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          right: 4,
                          top: 4,
                          child: IconButton.filled(
                            tooltip: widget.favoriteLabel,
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: widget.toggleFavorite,
                            icon: AnimatedSwitcher(
                              duration: reduced
                                  ? Duration.zero
                                  : const Duration(milliseconds: 260),
                              transitionBuilder: popTransition,
                              child: Icon(
                                widget.favorite
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                key: ValueKey(widget.favorite),
                                size: 19,
                                color: widget.favorite
                                    ? const Color(0xffffb9a6)
                                    : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(11, 10, 9, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: MediaQuery.textScalerOf(context).scale(38),
                          child: Text(
                            widget.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (widget.quantity > 0) ...[
                          SizedBox(
                            width: double.infinity,
                            height: MediaQuery.textScalerOf(context).scale(18),
                            child: FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: [
                                  Text(
                                    widget.priceLabel,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (widget.originalPrice != null) ...[
                                    const SizedBox(width: 5),
                                    Text(
                                      '${widget.originalPrice}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.onSurfaceVariant,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(width: 7),
                                  Text(
                                    widget.detailLabel ?? '',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Material(
                            color: accent,
                            borderRadius: BorderRadius.circular(24),
                            clipBehavior: Clip.antiAlias,
                            child: IconTheme(
                              data: IconThemeData(
                                color: dark ? Colors.black : Colors.white,
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    tooltip: widget.removeLabel,
                                    onPressed: widget.onRemove,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 42,
                                      height: 42,
                                    ),
                                    icon: const Icon(Icons.remove, size: 21),
                                  ),
                                  Expanded(
                                    child: Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: AnimatedSwitcher(
                                          duration: reduced
                                              ? Duration.zero
                                              : const Duration(
                                                  milliseconds: 160,
                                                ),
                                          transitionBuilder: popTransition,
                                          child: Text(
                                            '${widget.quantity}',
                                            key: ValueKey(widget.quantity),
                                            style: TextStyle(
                                              color: dark
                                                  ? Colors.black
                                                  : Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: widget.addLabel,
                                    onPressed: widget.onAdd,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 42,
                                      height: 42,
                                    ),
                                    icon: const Icon(Icons.add, size: 21),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ] else ...[
                          Text(
                            widget.detailLabel ?? '',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (widget.originalPrice != null)
                                      Text(
                                        '${widget.originalPrice}',
                                        style: TextStyle(
                                          color: colors.onSurfaceVariant,
                                          decoration:
                                              TextDecoration.lineThrough,
                                          fontSize: 11,
                                        ),
                                      ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        widget.priceLabel,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SnowTrim(
                                child: IconButton.filled(
                                  tooltip: widget.addLabel,
                                  onPressed: widget.onAdd,
                                  style: IconButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: dark
                                        ? Colors.black
                                        : Colors.white,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.add),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Each recipe may have several different sizes or sets of ingredients.
Future<void> changeMenuLine<T>(
  BuildContext context,
  List<T> lines,
  String Function(T) describe,
  void Function(T) change,
) async {
  if (lines.isEmpty) return;
  if (lines.length == 1) {
    change(lines.single);
    return;
  }
  final selected = await showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final line in lines)
            ListTile(
              title: Text(describe(line)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(sheet, line),
            ),
        ],
      ),
    ),
  );
  if (context.mounted && selected != null) change(selected);
}
