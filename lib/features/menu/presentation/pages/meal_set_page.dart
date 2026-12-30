import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/cafe_store.dart';
import '../../../../core/localization/foodpoint_locale.dart';
import '../../domain/dish_item.dart';
import '../../domain/meal_set.dart';
import '../widgets/dish_artwork.dart';

const _gold = Color(0xffffcb82);
const _ink = Color(0xff151310);

class MealSetPage extends StatefulWidget {
  const MealSetPage({
    super.key,
    required this.menu,
    required this.accept,
    required this.lang,
  });
  final List<DishItem> Function(int) menu;
  final bool Function(MealSet, int) accept;
  final AppLanguage lang;
  @override
  State<MealSetPage> createState() => _MealSetPageState();
}

class _MealSetPageState extends State<MealSetPage> {
  final rng = math.Random();
  int burst = 0;
  int guests = 1, limit = 0, active = 0;
  bool sweet = true;
  MealSet items = [];
  Set<String> locks = {};
  final history = <(MealSet, int, int, bool, Set<String>)>[];
  String tr(String ru, String ky, String en, String zh) =>
      switch (widget.lang) {
        AppLanguage.ru => ru,
        AppLanguage.ky => ky,
        AppLanguage.en => en,
        AppLanguage.zh => zh,
      };
  String get title => tr('Мой сет', 'Менин топтомум', 'My set', '我的套餐');
  String get unavailable => tr(
    'Не хватает порций или бюджета. Измените условия.',
    'Порция же бюджет жетишсиз',
    'Check stock and budget',
    '库存或预算不足',
  );
  String get currency => tr('сом', 'сом', 'KGS', '索姆');
  List<String> get saved => List<String>.from(cafe.member['mealSets'] ?? []);
  Duration duration(int ms) =>
      Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : ms);
  @override
  void initState() {
    super.initState();
    final menu = widget.menu(1);
    sweet = menu.any((d) => course(d) == 2);
    items =
        composeMeal(
          menu,
          budget: 1 << 30,
          dessert: sweet,
          locked: {},
          previous: [],
          random: rng,
        ) ??
        [];
  }

  void notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  void remember() {
    if (history.length >= 24) history.removeAt(0);
    history.add((items, guests, limit, sweet, {...locks}));
  }

  void undo() {
    final (old, n, b, s, pins) = history.removeLast();
    setState(() {
      items = old;
      guests = n;
      limit = b;
      sweet = s;
      locks = pins;
      active = 0;
    });
  }

  void shuffle({int? count, int? budget, bool? dessert, int? only}) {
    final n = count ?? guests, b = budget ?? limit, s = dessert ?? sweet;
    final menu = widget.menu(n);
    final fixed = {
      ...locks,
      if (only != null)
        for (final d in items)
          if (course(d) != only) d.id,
    };
    if (count != null || dessert != null) {
      for (final d in items) {
        if (menu.any((x) => x.id == d.id)) fixed.add(d.id);
      }
    }
    final next = composeMeal(
      menu,
      budget: b == 0 ? 1 << 30 : b,
      dessert: s,
      locked: fixed,
      previous: items,
      random: rng,
    );
    if (next == null) {
      notice(unavailable);
      return;
    }
    if (next.signature == items.signature && n == guests && b == limit) {
      notice(
        tr(
          'Других вариантов нет. Снимите замок или измените бюджет.',
          'Башка тандоо жок',
          'Unlock a dish or change the budget',
          '请解锁菜品或调整预算',
        ),
      );
      return;
    }
    remember();
    setState(() {
      items = next;
      guests = n;
      limit = b;
      sweet = s;
      active = math.min(active, next.length - 1);
      locks.retainAll(next.map((e) => e.id));
    });
    HapticFeedback.selectionClick();
  }

  void bookmark() {
    final list = saved;
    if (!list.remove(items.signature)) list.insert(0, items.signature);
    cafe.member['mealSets'] = list;
    cafe.save();
    setState(() {});
    if (list.contains(items.signature)) burst++;
    HapticFeedback.lightImpact();
  }

  Future<void> library() async {
    final menu = widget.menu(guests);
    final key = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final id in saved)
                Builder(
                  builder: (_) {
                    final ids = id.split('|');
                    final matches = [
                      for (final k in ids) ...menu.where((d) => d.id == k),
                    ];
                    final ok = matches.length == ids.length;
                    return ListTile(
                      title: Text(
                        ok
                            ? matches
                                  .map((d) => d.name(widget.lang))
                                  .join(' + ')
                            : unavailable,
                      ),
                      subtitle: ok
                          ? Text('${matches.perGuest} $currency')
                          : null,
                      onTap: ok ? () => Navigator.pop(ctx, id) : null,
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          cafe.member['mealSets'] = saved..remove(id);
                          cafe.save();
                          refresh(() {});
                          if (saved.isEmpty) Navigator.pop(ctx);
                        },
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      if (key == null) return;
      final selected = [
        for (final k in key.split('|')) menu.firstWhere((x) => x.id == k),
      ];
      if (limit != 0 && selected.perGuest > limit) {
        notice(unavailable);
        return;
      }
      remember();
      items = selected;
      locks = {};
      active = 0;
      sweet = items.length == 3;
    });
  }

  Future<void> choose(int i) async {
    final d = items[i];
    final choices =
        widget
            .menu(guests)
            .where(
              (e) =>
                  course(e) == i &&
                  (limit == 0 || items.perGuest - d.price + e.price <= limit),
            )
            .toList()
          ..sort((a, b) => a.price.compareTo(b.price));
    final next = await showModalBottomSheet<DishItem>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: choices.length,
          itemBuilder: (_, j) {
            final entry = choices[j];
            return ListTile(
              leading: art(entry, 48, 48),
              title: Text(entry.name(widget.lang)),
              trailing: Text('${entry.price} $currency'),
              selected: entry.id == d.id,
              onTap: () => Navigator.pop(ctx, entry),
            );
          },
        ),
      ),
    );
    if (next == null || !mounted || next.id == d.id) return;
    remember();
    setState(() {
      items = [...items]..[i] = next;
      active = i;
    });
  }

  Widget art(DishItem d, double w, double h) => DishArtwork(
    categoryKey: d.categoryKey,
    label: '',
    imageAssetPath: d.photoAsset,
    imageBytes: d.photoBytes,
    imageUrl: d.photoUrl,
    width: w,
    height: h,
    radius: 12,
  );
  @override
  Widget build(BuildContext context) {
    final marked = saved.contains(items.signature);
    final total = items.perGuest * guests;
    final per = tr('на гостя', 'ар бирине', 'per guest', '每人');
    final selected = items.isEmpty ? null : items[active];
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: _ink,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _gold,
          brightness: Brightness.dark,
        ).copyWith(primary: _gold),
      ),
      child: Scaffold(
        backgroundColor: _ink,
        appBar: AppBar(
          backgroundColor: _ink,
          foregroundColor: Colors.white,
          title: Text(title),
          actions: [
            IconButton(
              tooltip: tr('Отменить', 'Артка', 'Undo', '撤销'),
              onPressed: history.isEmpty ? null : undo,
              icon: const Icon(Icons.undo),
            ),
            if (saved.isNotEmpty)
              IconButton(
                tooltip: tr(
                  'Мои подборки',
                  'Топтомдорум',
                  'Saved sets',
                  '收藏套餐',
                ),
                onPressed: library,
                icon: const Icon(Icons.collections_bookmark_outlined),
              ),
            if (selected != null)
              IconButton(
                tooltip: tr('Сохранить сет', 'Сактоо', 'Save set', '收藏'),
                onPressed: bookmark,
                icon: AnimatedSwitcher(
                  duration: duration(280),
                  transitionBuilder: (child, a) => ScaleTransition(
                    scale: CurvedAnimation(
                      parent: a,
                      curve: Curves.easeOutBack,
                    ),
                    child: child,
                  ),
                  child: Icon(
                    marked ? Icons.bookmark : Icons.bookmark_outline,
                    key: ValueKey(marked),
                    color: _gold,
                  ),
                ),
              ),
          ],
        ),
        body: selected == null
            ? Center(child: Text(unavailable))
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    children: [
                      GestureDetector(
                        onLongPress: locks.contains(selected.id)
                            ? null
                            : () => shuffle(only: active),
                        onHorizontalDragEnd: (e) {
                          if ((e.primaryVelocity ?? 0).abs() < 90) return;
                          setState(
                            () => active =
                                (active + (e.primaryVelocity! < 0 ? 1 : -1)) %
                                items.length,
                          );
                        },
                        onTap: () => setState(
                          () => active = (active + 1) % items.length,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(26),
                          child: SizedBox(
                            height: 218,
                            child: AnimatedSwitcher(
                              duration: duration(510),
                              transitionBuilder: (child, a) =>
                                  _Reveal(animation: a, child: child),
                              child: Stack(
                                key: ValueKey(selected.id),
                                fit: StackFit.expand,
                                children: [
                                  _DepthPhoto(
                                    child: art(selected, double.infinity, 218),
                                  ),
                                  const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Color(0x33000000),
                                          Color(0x12000000),
                                          Color(0xf5000000),
                                        ],
                                        stops: [0, .38, 1],
                                      ),
                                    ),
                                  ),
                                  if (marked &&
                                      burst > 0 &&
                                      !MediaQuery.disableAnimationsOf(context))
                                    IgnorePointer(
                                      child: TweenAnimationBuilder<double>(
                                        key: ValueKey(burst),
                                        duration: duration(950),
                                        tween: Tween(begin: 0.0, end: 1.0),
                                        builder: (_, v, _) =>
                                            CustomPaint(painter: _Sparks(v)),
                                      ),
                                    ),
                                  Positioned(
                                    top: 10,
                                    right: 10,
                                    child: IconButton.filled(
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.black54,
                                        foregroundColor: _gold,
                                      ),
                                      tooltip: tr(
                                        'Заменить случайно',
                                        'Башкасын тандоо',
                                        'Surprise me',
                                        '随机更换',
                                      ),
                                      onPressed: locks.contains(selected.id)
                                          ? null
                                          : () => shuffle(only: active),
                                      icon: Icon(
                                        locks.contains(selected.id)
                                            ? Icons.lock
                                            : Icons.auto_awesome,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 18,
                                    top: 16,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        child: Text(
                                          '0${active + 1}   /   0${items.length}',
                                          style: const TextStyle(
                                            color: _gold,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 18,
                                    right: 16,
                                    bottom: 17,
                                    child: Text(
                                      selected.name(widget.lang),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontFamily: 'Georgia',
                                        fontSize: 26,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(tr('Гостей', 'Коноктор', 'Guests', '人数')),
                          IconButton(
                            onPressed: guests > 1
                                ? () => shuffle(count: guests - 1)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text('$guests'),
                          IconButton(
                            onPressed: guests < 6
                                ? () => shuffle(count: guests + 1)
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                          const Spacer(),
                          Flexible(
                            child: Text(
                              tr('Десерт', 'Десерт', 'Dessert', '甜品'),
                            ),
                          ),
                          Switch(
                            value: sweet,
                            onChanged: (v) => shuffle(dessert: v),
                          ),
                        ],
                      ),
                      Text(
                        tr(
                          'Бюджет на гостя, сом',
                          'Бир конокко, сом',
                          'Budget per guest, KGS',
                          '每人预算（索姆）',
                        ),
                        style: const TextStyle(color: Colors.white70),
                      ),
                      Wrap(
                        spacing: 7,
                        children: [
                          for (final b in [0, 400, 600, 900, 1200])
                            ChoiceChip(
                              showCheckmark: false,
                              label: Text(b == 0 ? '∞' : '$b'),
                              selected: limit == b,
                              onSelected: (_) => shuffle(budget: b),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (int i = 0; i < items.length; i++) tile(i),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final text = [
                            'FoodPoint × $guests',
                            for (final d in items)
                              '${d.name(widget.lang)} × $guests · ${d.price * guests} $currency',
                            '$total $currency',
                          ].join('\n');
                          await Clipboard.setData(ClipboardData(text: text));
                          if (mounted) {
                            notice(
                              tr(
                                'Состав и цены скопированы',
                                'Көчүрүлдү',
                                'Copied',
                                '已复制',
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy),
                        label: Text(
                          tr(
                            'Скопировать для друзей',
                            'Достор үчүн көчүрүү',
                            'Copy for friends',
                            '复制给朋友',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        bottomNavigationBar: selected == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text('${items.perGuest} $currency $per'),
                          ),
                          TweenAnimationBuilder<double>(
                            duration: duration(360),
                            tween: Tween(end: total.toDouble()),
                            builder: (_, v, _) => Text(
                              '${v.round()} $currency',
                              style: const TextStyle(
                                fontSize: 23,
                                color: _gold,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          IconButton.filledTonal(
                            tooltip: tr(
                              'Другой сет',
                              'Башка топтом',
                              'Shuffle',
                              '换一套',
                            ),
                            onPressed: () => shuffle(),
                            icon: const Icon(Icons.shuffle),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: _gold,
                                foregroundColor: _ink,
                                minimumSize: const Size(0, 50),
                              ),
                              onPressed: () {
                                if (widget.accept(items, guests)) {
                                  Navigator.pop(context);
                                } else {
                                  notice(unavailable);
                                }
                              },
                              icon: const Icon(Icons.shopping_bag_outlined),
                              label: Text(
                                tr(
                                  'Всё в корзину',
                                  'Себетке',
                                  'Add entire set',
                                  '加入购物车',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget tile(int i) {
    final d = items[i], pin = locks.contains(d.id);
    return AnimatedContainer(
      duration: duration(240),
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: active == i ? const Color(0xff392d21) : const Color(0xff23211f),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: active == i ? _gold : Colors.transparent),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextButton(
              onPressed: () => setState(() => active = i),
              child: Row(
                children: [
                  art(d, 43, 46),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.name(widget.lang),
                          style: const TextStyle(color: Colors.white),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${d.price} $currency',
                          style: const TextStyle(color: _gold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: tr('Закрепить', 'Бекитүү', 'Lock', '锁定'),
            onPressed: () => setState(() {
              if (!locks.add(d.id)) locks.remove(d.id);
            }),
            icon: Icon(
              pin ? Icons.lock : Icons.lock_open_outlined,
              color: pin ? _gold : Colors.white54,
              size: 19,
            ),
          ),
          IconButton(
            tooltip: tr('Заменить', 'Алмаштыруу', 'Replace', '替换'),
            onPressed: pin ? null : () => choose(i),
            icon: const Icon(Icons.swap_horiz),
          ),
        ],
      ),
    );
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (_, child) {
      final t = Curves.easeOutCubic.transform(animation.value);
      final x = animation.value * 3 - 1.5;
      return Opacity(
        opacity: t,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .001)
            ..rotateY((1 - t) * .32)
            ..scaleByDouble(1.18 - .18 * t, 1.18 - .18 * t, 1, 1),
          child: Stack(
            fit: StackFit.expand,
            children: [
              child!,
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(x - .42, -.2),
                    end: Alignment(x + .42, .2),
                    colors: const [
                      Colors.transparent,
                      Color(0x50ffe9bb),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _DepthPhoto extends StatefulWidget {
  const _DepthPhoto({required this.child});
  final Widget child;
  @override
  State<_DepthPhoto> createState() => _DepthPhotoState();
}

class _DepthPhotoState extends State<_DepthPhoto> {
  Offset target = Offset.zero;
  void move(Offset local, Size size) {
    final p = local - size.center(Offset.zero);
    setState(
      () => target = Offset(
        (p.dx / size.width).clamp(-.5, .5) * 2,
        (p.dy / size.height).clamp(-.5, .5) * 2,
      ),
    );
  }

  void reset() => setState(() => target = Offset.zero);
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return LayoutBuilder(
      builder: (_, box) => Listener(
        onPointerHover: (e) => move(e.localPosition, box.biggest),
        onPointerMove: (e) => move(e.localPosition, box.biggest),
        onPointerUp: (_) => reset(),
        onPointerCancel: (_) => reset(),
        child: MouseRegion(
          onExit: (_) => reset(),
          child: TweenAnimationBuilder<Offset>(
            tween: Tween(begin: Offset.zero, end: target),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
            child: RepaintBoundary(child: widget.child),
            builder: (_, p, child) => Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .00055)
                ..rotateX(p.dy * .048)
                ..rotateY(-p.dx * .045)
                ..scaleByDouble(1.1, 1.1, 1, 1)
                ..translateByDouble(-p.dx * 8, -p.dy * 5, 0, 1),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _Sparks extends CustomPainter {
  const _Sparks(this.t);
  final double t;
  @override
  void paint(Canvas c, Size size) {
    if (t >= 1) return;
    final rng = math.Random(32);
    final brush = Paint()..strokeCap = StrokeCap.round;
    for (int i = 0; i < 55; i++) {
      final a = -math.pi * rng.nextDouble();
      final v = 90 + rng.nextDouble() * 245;
      final p =
          size.center(Offset(0, size.height * .22)) +
          Offset(math.cos(a) * v * t, math.sin(a) * v * t + 185 * t * t);
      final d = Offset(math.cos(a + t * 6), math.sin(a + t * 6)) * 3;
      c.drawLine(
        p - d,
        p + d,
        brush
          ..strokeWidth = 1 + rng.nextDouble() * 2
          ..color = (i % 3 == 0 ? Colors.white : _gold).withValues(
            alpha: 1 - t * t,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_Sparks old) => old.t != t;
}
