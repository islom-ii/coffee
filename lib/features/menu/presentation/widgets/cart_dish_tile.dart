import 'package:foodpoint/core/localization/foodpoint_locale.dart';
import 'package:foodpoint/core/widgets/depth_motion.dart';
import 'package:material_ui/material_ui.dart';

EdgeInsets cartListPadding(BuildContext context) => EdgeInsets.symmetric(
  horizontal: ((MediaQuery.sizeOf(context).width - 720) / 2).clamp(
    12.0,
    double.infinity,
  ),
  vertical: 12,
);

/// Both carts keep their own pricing and stock rules. This view only edits one line.
class CartDishTile extends StatelessWidget {
  const CartDishTile({
    super.key,
    required this.title,
    required this.artwork,
    required this.quantity,
    required this.unitPrice,
    required this.onLess,
    required this.onMore,
    this.strings = const FoodPointStrings(AppLanguage.ru),
    this.weight = '',
    this.options = '',
    this.originalPrice,
    this.soldOut = false,
  });

  final String title, weight, options;
  final Widget artwork;
  final int quantity, unitPrice;
  final int? originalPrice;
  final bool soldOut;
  final FoodPointStrings strings;
  final VoidCallback? onLess, onMore;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? const Color(0xfffffaf3) : const Color(0xff202520);
    final muted = dark ? const Color(0xffc8c2b9) : const Color(0xff606961);
    final accent = dark ? const Color(0xfff4d5a4) : const Color(0xff204d39);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final currency = strings.currency;
    final detailStyle = TextStyle(color: muted, fontSize: 13, height: 1.2);
    final breakdown = '$quantity × $unitPrice $currency';
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            color: ink,
            fontSize: 17,
            height: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (options.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(options, style: TextStyle(color: ink, fontSize: 14)),
          ),
        if (weight.isNotEmpty || quantity > 1)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            // Keep the buttons stationary when the per-portion breakdown appears.
            child: scale > 1.2
                ? Text(
                    [
                      if (weight.isNotEmpty) weight,
                      if (quantity > 1) breakdown,
                    ].join(' · '),
                    style: detailStyle,
                  )
                : Row(
                    children: [
                      if (weight.isNotEmpty) Text(weight, style: detailStyle),
                      if (quantity > 1)
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              weight.isEmpty ? breakdown : '  ·  $breakdown',
                              style: detailStyle,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        if (soldOut)
          Text(
            strings.soldOut,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
    final price = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${unitPrice * quantity} $currency',
          style: TextStyle(
            color: accent,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            height: 1.18,
          ),
        ),
        if (originalPrice != null && originalPrice! > unitPrice)
          Text(
            '${originalPrice! * quantity} $currency',
            style: TextStyle(
              color: muted,
              fontSize: 13,
              decoration: TextDecoration.lineThrough,
              decorationColor: muted,
            ),
          ),
      ],
    );
    final counter = Material(
      color: dark ? const Color(0xff3b3934) : const Color(0xffedf1ec),
      borderRadius: BorderRadius.circular(28),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            style: IconButton.styleFrom(
              fixedSize: const Size.square(48),
              foregroundColor: ink,
            ),
            onPressed: onLess,
            tooltip: quantity == 1
                ? strings.removeFromCart
                : strings.decreaseQuantity,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 38,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 150),
                  transitionBuilder: popTransition,
                  child: Text(
                    '$quantity',
                    key: ValueKey(quantity),
                    style: TextStyle(
                      color: ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton.filled(
            style: IconButton.styleFrom(
              fixedSize: const Size.square(48),
              backgroundColor: accent,
              foregroundColor: dark ? const Color(0xff302312) : Colors.white,
            ),
            onPressed: soldOut ? null : onMore,
            tooltip: strings.increaseQuantity,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xf523221f) : const Color(0xfafffffd),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: ink.withValues(alpha: .12)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final wide = width >= 510 * scale.clamp(1.0, 2.0);
          final stacked = width < 308 || scale > 1.2;
          final side = wide
              ? 80.0
              : stacked
              ? 64.0
              : (width - 242).clamp(68.0, 96.0);
          final photo = SizedBox.square(
            dimension: side,
            child: ExcludeSemantics(child: artwork),
          );
          const gap = SizedBox(width: 12);
          if (wide) {
            return Row(
              children: [
                photo,
                gap,
                Expanded(child: info),
                gap,
                SizedBox(
                  width: 112 * scale.clamp(1.0, 2.0),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(fit: BoxFit.scaleDown, child: price),
                  ),
                ),
                const SizedBox(width: 20),
                counter,
              ],
            );
          }
          final actions = width < 250 || (scale > 1.45 && width < 360)
              ? Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [price, counter],
                )
              : Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(fit: BoxFit.scaleDown, child: price),
                      ),
                    ),
                    const SizedBox(width: 8),
                    counter,
                  ],
                );
          const space = SizedBox(height: 10);
          if (stacked) {
            return Column(
              children: [
                Row(
                  children: [
                    photo,
                    gap,
                    Expanded(child: info),
                  ],
                ),
                space,
                actions,
              ],
            );
          }
          return Row(
            children: [
              photo,
              gap,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [info, space, actions],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
