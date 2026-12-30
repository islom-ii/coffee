import 'winter_dish_frame.dart';

import 'package:foodpoint/core/widgets/depth_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/foodpoint_locale.dart';

class NewYearPromoBanner extends StatelessWidget {
  final AppLanguage language;
  final VoidCallback onTapPromo;

  const NewYearPromoBanner({
    super.key,
    required this.onTapPromo,
    this.language = AppLanguage.ru,
  });

  @override
  Widget build(BuildContext context) {
    final scroll = Scrollable.maybeOf(context)?.position;
    final photo = WinterDishFrame(
      variant: 'holiday',
      child: Image.asset(
        'assets/dishes/cake.jpg',
        fit: BoxFit.cover,
        width: double.infinity,
      ),
    );
    final copy = switch (language) {
      AppLanguage.ru => ('Зимнее меню', 'Сет «Ёлка» и десерты'),
      AppLanguage.en => ('Winter menu', 'Tree set and desserts'),
      AppLanguage.ky => ('Кышкы меню', '«Балаты» сеты жана таттуулар'),
      AppLanguage.zh => ('冬季菜单', '圣诞树套餐与甜点'),
    };
    return DepthSurface(
      radius: 20,
      child: Material(
        color: const Color(0xff203a32),
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTapPromo,
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: .54,
                    heightFactor: 1,
                    child:
                        scroll == null ||
                            MediaQuery.disableAnimationsOf(context)
                        ? photo
                        : AnimatedBuilder(
                            animation: scroll,
                            child: photo,
                            builder: (_, child) => Transform.translate(
                              offset: Offset(
                                0,
                                (scroll.pixels * .09).clamp(-9, 9),
                              ),
                              child: Transform.scale(scale: 1.18, child: child),
                            ),
                          ),
                  ),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xff203a32),
                        Color(0xff203a32),
                        Color(0x00203a32),
                      ],
                      stops: [0, .46, .88],
                    ),
                  ),
                ),
              ),
              FractionallySizedBox(
                widthFactor: .74,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '−20%   ↗',
                        style: TextStyle(
                          color: Color(0xfff6d4a0),
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        copy.$1,
                        style: const TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 24,
                          color: Colors.white,
                          letterSpacing: -.6,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        copy.$2,
                        style: const TextStyle(
                          color: Color(0xffe1e9df),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
