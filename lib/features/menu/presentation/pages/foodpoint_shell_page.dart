import 'dart:convert';

import '../../../lan/kitchen_client.dart';
import '../../../lan/profile_orders.dart';
import 'meal_set_page.dart';
import '../../domain/dish_mix.dart';
import '../widgets/dish_studio.dart';

import 'package:foodpoint/core/widgets/winter_snow_background.dart';
import 'package:foodpoint/core/widgets/depth_motion.dart';

import '../../../../core/auth/user_session.dart';

import 'package:foodpoint/core/cafe_store.dart';
import 'package:foodpoint/core/widgets/order_board.dart';

import '../../domain/menu_catalog.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/foodpoint_locale.dart';
import '../../../../core/widgets/glass_widgets.dart';
import '../../../../core/widgets/liquid_glass_tab_dock.dart';

import '../../domain/dish_item.dart';
import '../../domain/menu_availability.dart';
import '../../../bookings/presentation/pages/cafe_seat_map_booking_page.dart';
import '../../../kitchen/domain/kitchen_recipe.dart';
import '../../../profile/domain/delivery_address.dart';
import '../../../profile/presentation/pages/guest_delivery_address_page.dart';
import '../../../profile/presentation/pages/profile_tab_page.dart';
import '../widgets/dish_artwork.dart';
import '../widgets/cart_dish_tile.dart';
import '../widgets/glass_dish_card.dart';
import '../widgets/new_year_promo_banner.dart';
import '../widgets/promo_dishes_carousel.dart';

class FoodPointShellPage extends StatefulWidget {
  final bool isDark;
  final bool isHolidayThemeEnabled;
  final ValueChanged<bool> onToggleDark;

  final VoidCallback onLogout;
  final Future<void> Function({
    required String tableId,
    required String seatId,
    required String slot,
  })?
  onConfirmBooking;

  const FoodPointShellPage({
    super.key,
    required this.isDark,
    this.isHolidayThemeEnabled = true,
    required this.onToggleDark,

    required this.onLogout,
    this.onConfirmBooking,
  });

  @override
  State<FoodPointShellPage> createState() => _FoodPointShellPageState();
}

class _FoodPointShellPageState extends State<FoodPointShellPage> {
  final _cartAnchor = GlobalKey();
  final _stage = GlobalKey();
  final _flights = <Widget>[];
  void _fly(BuildContext source, DishItem dish) {
    if (MediaQuery.disableAnimationsOf(source)) return;
    final stage = _stage.currentContext?.findRenderObject() as RenderBox?;
    final target = _cartAnchor.currentContext?.findRenderObject() as RenderBox?;
    final origin = source.findRenderObject() as RenderBox?;
    if (stage == null ||
        target == null ||
        origin == null ||
        !target.hasSize ||
        !origin.hasSize) {
      return;
    }
    final key = UniqueKey();
    _flights.add(
      CartFlight(
        key: key,
        // The dish sheet lives in the navigator overlay, outside the menu stack.
        start: stage.globalToLocal(
          origin.localToGlobal(
            Offset(origin.size.width * .5, origin.size.height * .25),
          ),
        ),
        end: target.localToGlobal(
          target.size.center(Offset.zero),
          ancestor: stage,
        ),
        done: () {
          if (mounted) {
            setState(() => _flights.removeWhere((w) => w.key == key));
          }
        },
        child: DishArtwork(
          categoryKey: dish.categoryKey,
          label: '',
          imageAssetPath: dish.photoAsset,
          imageBytes: dish.photoBytes,
          imageUrl: dish.photoUrl,
          radius: 0,
        ),
      ),
    );
    if (_flights.length > 4) _flights.removeAt(0);
  }

  int _tabIndex = 0;
  final PageController _pageController = PageController();
  late final _favorites = Set<String>.from(cafe.member['favorites']);
  bool _promo = false;
  bool _spend = false;
  int _pointsFor(int subtotal) =>
      _spend ? cafe.points.clamp(0, subtotal ~/ 5) : 0;
  bool _favoritesOnly = false;
  bool _pickup = false;
  bool _sending = false;
  String? _retryKey, _retryCart;
  Data? _seat;
  void _orderHere(Data b) {
    if (!CafeStore.active(b)) return;
    setState(() {
      _seat = b;
      _pickup = false;
      _favoritesOnly = false;
      _category = 'all';
    });
    _selectTab(0);
  }

  Future<void> _chooseSeat() async {
    final available = cafe.reservations.toList();
    if (available.isEmpty) {
      _selectTab(3);
      return;
    }
    final seat = await showModalBottomSheet<Data>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final b in available)
              ListTile(
                leading: const Icon(Icons.chair_outlined),
                title: Text(CafeStore.seatLabel(b)),
                onTap: () => Navigator.pop(ctx, b),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Выбрать другое место'),
              onTap: () => Navigator.pop(ctx, <String, dynamic>{}),
            ),
          ],
        ),
      ),
    );
    if (!mounted || seat == null) return;
    if (seat.isEmpty) {
      _selectTab(3);
      return;
    }
    setState(() {
      _seat = seat;
      _pickup = false;
    });
  }

  List<(DishItem, int)> _lastOrder = [];
  String _category = 'all';
  String _query = '';
  final List<(DishItem, int)> _cart = [];
  (DishItem, int)? _removedLine;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _tabIndex) return;
    setState(() => _tabIndex = index);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(index);
      return;
    }
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  void _changeQuantity(DishItem dish, int delta, {BuildContext? source}) {
    if (_sending) return;
    if (delta > 0 &&
        cafe.inventory.containsKey(dish.id) &&
        _cart
                .where((e) => e.$1.id == dish.id)
                .fold<int>(delta, (s, e) => s + e.$2) >
            cafe.inventory[dish.id]) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Недостаточно порций в наличии')),
      );
      return;
    }
    if (source != null && delta > 0) _fly(source, dish);
    final index = _cart.indexWhere((entry) => entry.$1.lineKey == dish.lineKey);
    final next = (index < 0 ? 0 : _cart[index].$2) + delta;
    setState(() {
      final removed = _removedLine;
      _removedLine = null;
      if (next <= 0) {
        if (index >= 0) {
          _removedLine = (_cart.removeAt(index).$1, index);
        }
      } else if (index < 0) {
        // Undo keeps a customised dish in its original place in the list.
        final position = removed != null && identical(removed.$1, dish)
            ? removed.$2
            : _cart.length;
        _cart.insert(position, (dish, next));
      } else {
        _cart[index] = (dish, next);
      }
    });
  }

  Future<void> _openDish(DishItem dish, FoodPointStrings t) async {
    if (dish.isStopped) return;
    int quantity = 1;
    bool large = false;
    final info = Map<String, String>.from(
      cafe.data['nutrition']?[dish.id] ?? {},
    );
    final recipe = [
      ...kitchenRecipes,
      ...kitchenAddedDishes.value,
    ].where((r) => r.id == dish.id).firstOrNull;
    final pair = _menuDishes(kitchenAddedDishes.value)
        .where(
          (d) =>
              d.categoryKey ==
                  (dish.categoryKey == 'drinks' ? 'desserts' : 'drinks') &&
              !stoppedMenuItems.value.contains(d.id) &&
              cafe.inventory[d.id] != 0,
        )
        .firstOrNull;
    final mix = DishMix(dish, recipe?.ingredients ?? const []);
    DishItem selected() => mix.result(large);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: GlassPanel(
                      radius: 24,
                      blurSigma: 18,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dish.name(t.lang),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          DishStudio(
                            mix: mix,
                            large: large,
                            onChanged: () => setSheet(() {}),
                            photo: DishArtwork(
                              categoryKey: dish.categoryKey,
                              label: dish.name(t.lang),
                              imageAssetPath: dish.photoAsset,
                              imageUrl: dish.photoUrl,
                              imageBytes: dish.photoBytes,
                              width: double.infinity,
                              height: 250,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (recipe != null || info.isNotEmpty)
                            const Text(
                              'Базовый рецепт',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          if (recipe != null && (info['Состав'] ?? '').isEmpty)
                            Text(recipe.ingredients.join(' · ')),
                          for (final e in info.entries)
                            if (e.value.isNotEmpty)
                              Text('${e.key}: ${e.value}'),
                          if (recipe != null)
                            Text(
                              'Ориентир кухни · ${recipe.targetMinutes} мин',
                            ),
                          const Text(
                            'Аллергены и точный состав уточните у сотрудника кафе.',
                            style: TextStyle(fontSize: 12),
                          ),
                          if (dish.categoryKey == 'pizza')
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Большая · +150 г'),
                              subtitle: const Text('+150 сом'),
                              value: large,
                              onChanged: (v) => setSheet(() => large = v),
                            ),
                          if (pair != null)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(pair.name(t.lang)),
                              subtitle: Text(
                                'К заказу · ${pair.price} ${t.currency}',
                              ),
                              trailing: const Icon(Icons.add_circle_outline),
                              onTap: () {
                                _changeQuantity(pair, 1);
                                Navigator.pop(sheetContext);
                              },
                            ),
                          if (dish.discount > 0)
                            Text(
                              '−${dish.discount}%  ·  ${dish.originalPrice} → ${dish.price} ${t.currency}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          Text(
                            'Основа · ${dish.price} ${t.currency} · ${dish.grams} ${dish.categoryKey == 'drinks' ? 'мл' : 'г'}',
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                onPressed: quantity > 1
                                    ? () => setSheet(() => quantity--)
                                    : null,
                                icon: const Icon(Icons.remove),
                              ),
                              AnimatedSwitcher(
                                transitionBuilder: popTransition,
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                child: Text(
                                  '$quantity',
                                  key: ValueKey(quantity),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => setSheet(() => quantity++),
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (MediaQuery.viewInsetsOf(context).bottom == 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 15,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: () {
                          _changeQuantity(
                            selected(),
                            quantity,
                            source: sheetContext,
                          );
                          Navigator.pop(sheetContext);
                        },
                        child: Row(
                          children: [
                            const Icon(Icons.add_shopping_cart, size: 20),
                            const SizedBox(width: 10),
                            Expanded(child: Text(t.addToCart)),
                            const SizedBox(width: 8),
                            Flexible(
                              child: AnimatedSwitcher(
                                transitionBuilder: popTransition,
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 200),
                                child: Text(
                                  '${quantity > 1 ? "$quantity шт. · " : ""}${selected().price * quantity} ${t.currency}',
                                  key: ValueKey((quantity, selected().price)),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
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
    );
  }

  void _openSettings(FoodPointStrings t) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SettingsPage(
          isDark: widget.isDark,
          onToggleDark: widget.onToggleDark,
        ),
      ),
    );
  }

  Future<void> _openDeliveryAddress() async {
    await Navigator.of(context).push<DeliveryAddress>(
      MaterialPageRoute(builder: (_) => const GuestDeliveryAddressPage()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: foodPointLanguage,
      builder: (context, language, _) {
        final t = FoodPointStrings(language);
        final pages = [
          KeepAlivePage(
            child: ValueListenableBuilder<List<KitchenRecipe>>(
              valueListenable: kitchenAddedDishes,
              builder: (_, addedDishes, _) =>
                  ValueListenableBuilder<Set<String>>(
                    valueListenable: stoppedMenuItems,
                    builder: (_, stopped, _) => _buildMenuTab(
                      t,
                      searchMode: false,
                      stopped: stopped,
                      dishes: _menuDishes(addedDishes),
                    ),
                  ),
            ),
          ),
          KeepAlivePage(
            child: ValueListenableBuilder<List<KitchenRecipe>>(
              valueListenable: kitchenAddedDishes,
              builder: (_, addedDishes, _) =>
                  ValueListenableBuilder<Set<String>>(
                    valueListenable: stoppedMenuItems,
                    builder: (_, stopped, _) => _buildMenuTab(
                      t,
                      searchMode: true,
                      stopped: stopped,
                      dishes: _menuDishes(addedDishes),
                    ),
                  ),
            ),
          ),
          KeepAlivePage(child: _buildCartTab(t)),
          KeepAlivePage(child: _buildBookingTab()),
          KeepAlivePage(child: _buildProfileTab(t)),
        ];

        return Stack(
          key: _stage,
          fit: StackFit.expand,
          children: [
            Scaffold(
              extendBody: true,
              body: Padding(
                padding: EdgeInsets.only(
                  bottom: 90 + MediaQuery.paddingOf(context).bottom,
                ),
                child: PageView(
                  controller: _pageController,
                  physics: _tabIndex == 3
                      ? const NeverScrollableScrollPhysics()
                      : const BouncingScrollPhysics(),
                  onPageChanged: (index) {
                    if (index != _tabIndex) setState(() => _tabIndex = index);
                  },
                  children: pages,
                ),
              ),
              bottomNavigationBar: LiquidGlassTabDock(
                cartAnchor: _cartAnchor,
                currentIndex: _tabIndex,
                onSelect: _selectTab,
                cartBadge: _cart.fold<int>(0, (sum, item) => sum + item.$2),
                items: [
                  LiquidTabItem(
                    label: t.navMenu,
                    icon: Icons.restaurant_menu_outlined,
                    activeIcon: Icons.restaurant_menu,
                  ),
                  LiquidTabItem(
                    label: t.navSearch,
                    icon: Icons.search_outlined,
                    activeIcon: Icons.search,
                  ),
                  LiquidTabItem(
                    label: t.navCart,
                    icon: Icons.shopping_bag_outlined,
                    activeIcon: Icons.shopping_bag,
                  ),
                  LiquidTabItem(
                    label: t.navBooking,
                    icon: Icons.event_seat_outlined,
                    activeIcon: Icons.event_seat,
                  ),
                  LiquidTabItem(
                    label: t.navProfile,
                    icon: Icons.person_outline,
                    activeIcon: Icons.person,
                  ),
                ],
              ),
            ),
            ..._flights,
          ],
        );
      },
    );
  }

  List<DishItem> _menuDishes(List<KitchenRecipe> addedDishes) => [
    for (final recipe in addedDishes)
      DishItem(
        id: recipe.id,
        categoryKey: recipe.categoryKey,
        names: {
          for (final language in AppLanguage.values) language: recipe.title,
        },
        price: recipe.price,
        grams: recipe.grams,
        customPhotoAssetPath: recipe.photoAssetPath,
        photoBytes: recipe.photoBytes,
      ),
    for (final dish in menuCatalog)
      dish.withOffer(widget.isHolidayThemeEnabled),
  ];

  Future<void> _openMealSet(FoodPointStrings t) async {
    List<DishItem> menu(int guests) =>
        _menuDishes(kitchenAddedDishes.value).where((d) {
          if (d.isStopped || stoppedMenuItems.value.contains(d.id)) {
            return false;
          }
          final stock = cafe.inventory[d.id];
          final already = _cart
              .where((entry) => entry.$1.id == d.id)
              .fold<int>(0, (sum, e) => sum + e.$2);
          return stock == null || stock >= already + guests;
        }).toList();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MealSetPage(
          lang: t.lang,
          menu: menu,
          accept: (items, guests) {
            final live = menu(guests);
            if (!mounted ||
                items.any(
                  (d) => !live.any((e) => e.id == d.id && e.price == d.price),
                )) {
              return false;
            }
            for (final d in items) {
              _changeQuantity(d, guests);
            }
            _selectTab(2);
            return true;
          },
        ),
      ),
    );
  }

  Widget _buildMenuTab(
    FoodPointStrings t, {
    required bool searchMode,
    required Set<String> stopped,
    required List<DishItem> dishes,
  }) {
    final available = dishes.where(
      (dish) =>
          !dish.isStopped &&
          !stopped.contains(dish.id) &&
          cafe.inventory[dish.id] != 0,
    );
    final featured = <DishItem>[];
    if (!searchMode && !_favoritesOnly && _category == 'all') {
      final seen = <String>{};
      final candidates = [
        ...available.where((d) => d.discount > 0),
        ...available.where((d) => d.discount == 0),
      ];
      for (final dish in candidates) {
        if (seen.add(dish.categoryKey)) featured.add(dish);
      }
      featured.addAll(candidates.where((d) => !featured.contains(d)).toList());
    }
    final categories = [
      'all',
      'offers',
      if (widget.isHolidayThemeEnabled) 'holiday',
      'pizza',
      'burgers',
      'sushi',
      'bakery',
      'drinks',
      'desserts',
    ];
    final items = dishes.where((dish) {
      final categoryMatches =
          searchMode ||
          _category == 'all' ||
          dish.categoryKey == _category ||
          (_category == 'offers' && dish.discount > 0) ||
          (_category == 'holiday' && dish.discount == 20);
      final isAvailable =
          !dish.isStopped &&
          !stopped.contains(dish.id) &&
          cafe.inventory[dish.id] != 0;
      final queryMatches =
          !searchMode || _query.isEmpty || dish.matchesQuery(_query);
      return categoryMatches &&
          queryMatches &&
          isAvailable &&
          (searchMode || !_favoritesOnly || _favorites.contains(dish.id));
    }).toList();

    final combo = dishes
        .where(
          (d) =>
              const {'1', 'winter_0', '4'}.contains(d.id) &&
              !stopped.contains(d.id) &&
              cafe.inventory[d.id] != 0,
        )
        .toList();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fav = switch (t.lang) {
      AppLanguage.ru => 'Избранное',
      AppLanguage.ky => 'Тандалгандар',
      AppLanguage.en => 'Favorites',
      AppLanguage.zh => '收藏',
    };
    final width = MediaQuery.sizeOf(context).width;
    final columns = ((width + 20) / 190).floor().clamp(width < 310 ? 1 : 2, 6);
    return Scaffold(
      backgroundColor: SnowTrim.enabled(context)
          ? Colors.transparent
          : dark
          ? const Color(0xf5161614)
          : const Color(0xfaf7f4ee),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        centerTitle: false,
        title: Text(
          searchMode
              ? t.navSearch
              : _favoritesOnly
              ? fav
              : 'FoodPoint',
          style: const TextStyle(
            fontFamily: 'Georgia',
            fontWeight: FontWeight.w600,
            letterSpacing: -.7,
            fontSize: 25,
          ),
        ),
        actions: searchMode
            ? null
            : [
                ListenableBuilder(
                  listenable: cafe,
                  builder: (context, _) {
                    final unread = cafe.mine
                        .where((o) => o['unread'] == true)
                        .length;
                    return IconButton(
                      tooltip: 'Уведомления о заказах',
                      onPressed: () {
                        for (final order in cafe.mine) {
                          order['unread'] = false;
                        }
                        cafe.save();
                        openOrders(context, 'guest');
                      },
                      icon: Badge.count(
                        count: unread,
                        isLabelVisible: unread > 0,
                        child: const Icon(Icons.notifications_outlined),
                      ),
                    );
                  },
                ),
                IconButton(
                  tooltip: fav,
                  onPressed: () => setState(() {
                    _favoritesOnly = !_favoritesOnly;
                    _category = 'all';
                  }),
                  icon: Icon(
                    _favoritesOnly ? Icons.favorite : Icons.favorite_border,
                  ),
                ),
                IconButton(
                  tooltip: t.navSearch,
                  onPressed: () => _selectTab(1),
                  icon: const Icon(Icons.search),
                ),
                const SizedBox(width: 6),
              ],
      ),
      body: Column(
        children: [
          if (_seat != null)
            Material(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.chair_outlined),
                title: Text(CafeStore.seatLabel(_seat!)),
                trailing: const Icon(Icons.edit_outlined),
                onTap: _chooseSeat,
              ),
            ),
          if (searchMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: t.searchHint,
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
              ),
            )
          else
            SizedBox(
              height: 52,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: categories.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  if (index == 0) {
                    return ActionChip(
                      avatar: const Icon(
                        Icons.auto_awesome,
                        size: 18,
                        color: Color(0xff533207),
                      ),
                      backgroundColor: const Color(0xffffcf88),
                      shape: const StadiumBorder(),
                      side: BorderSide.none,
                      label: Text(
                        switch (t.lang) {
                          AppLanguage.ru => 'Мой сет',
                          AppLanguage.ky => 'Менин топтомум',
                          AppLanguage.en => 'My set',
                          AppLanguage.zh => '我的套餐',
                        },
                        style: const TextStyle(
                          color: Color(0xff321e08),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => _openMealSet(t),
                    );
                  }
                  final category = categories[index - 1];
                  return ChoiceChip(
                    showCheckmark: false,
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    backgroundColor: dark
                        ? const Color(0xff2b2a27)
                        : const Color(0xffebe7df),
                    selectedColor: dark
                        ? const Color(0xffeed6b0)
                        : const Color(0xff254938),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _category == category
                          ? (dark ? Colors.black : Colors.white)
                          : null,
                    ),
                    label: Text(t.categoryName(category)),
                    selected: _category == category,
                    onSelected: (_) => setState(() => _category = category),
                  );
                },
              ),
            ),
          Expanded(
            child: CustomScrollView(
              key: ValueKey(searchMode ? 'search:$_query' : _category),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                if (!searchMode && !_favoritesOnly && _category == 'all')
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        if (currentUserSession.value case final user?)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Добро пожаловать, ${user.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        PromoDishesCarousel(
                          intro: widget.isHolidayThemeEnabled
                              ? NewYearPromoBanner(
                                  language: t.lang,
                                  onTapPromo: () =>
                                      setState(() => _category = 'holiday'),
                                )
                              : null,
                          dishes: featured.take(7).toList(),
                          lang: t.lang,
                          currency: t.currency,
                          showPromoBadge: true,
                          active:
                              _tabIndex == 0 &&
                              !MediaQuery.disableAnimationsOf(context),
                          onOpenDish: (dish) => _openDish(dish, t),
                        ),
                      ],
                    ),
                  ),
                if (!searchMode && _category == 'offers' && combo.length == 3)
                  SliverToBoxAdapter(
                    child: Card(
                      margin: const EdgeInsets.all(16),
                      child: ListTile(
                        title: const Text('Семейное комбо'),
                        subtitle: const Text(
                          'Пепперони, Маргарита и два лимонада · купон −10% на корзину',
                        ),
                        trailing: const Icon(Icons.add_shopping_cart),
                        onTap: () {
                          for (final d in combo) {
                            _changeQuantity(d, d.id == '4' ? 2 : 1);
                          }
                          setState(() => _promo = true);
                          _selectTab(2);
                        },
                      ),
                    ),
                  ),
                if (items.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: GlassPanel(
                        child: Text(switch (t.lang) {
                          AppLanguage.ru => 'Ничего не найдено',
                          AppLanguage.ky => 'Эч нерсе табылган жок',
                          AppLanguage.en => 'No dishes found',
                          AppLanguage.zh => '没有找到菜品',
                        }),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 4,
                      mainAxisExtent:
                          (width / columns * .74).clamp(108, 220) +
                          74 +
                          MediaQuery.textScalerOf(context).scale(65),
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final dish = items[index];
                      final lines = _cart
                          .where((e) => e.$1.id == dish.id)
                          .toList();
                      void adjust(BuildContext source, int delta) {
                        if (lines.isEmpty) {
                          if (delta > 0) {
                            _changeQuantity(dish, 1, source: source);
                          }
                          return;
                        }
                        changeMenuLine(
                          source,
                          lines,
                          (line) =>
                              '${line.$1.name(t.lang)} · ${line.$1.price} ${t.currency} × ${line.$2}',
                          (line) =>
                              _changeQuantity(line.$1, delta, source: source),
                        );
                      }

                      return DepthEntrance(
                        key: ValueKey(dish.id),
                        order: index < columns * 2 ? index : 0,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Builder(
                            builder: (context) => GlassDishCard(
                              favorite: _favorites.contains(dish.id),
                              favoriteLabel: fav,
                              toggleFavorite: () => setState(() {
                                if (!_favorites.add(dish.id)) {
                                  _favorites.remove(dish.id);
                                }
                                cafe.member['favorites'] = _favorites.toList();
                                cafe.save();
                              }),
                              categoryKey: dish.categoryKey,
                              title: dish.name(t.lang),
                              photoAssetPath: dish.photoAsset,
                              photoUrl: dish.photoUrl,
                              photoBytes: dish.photoBytes,
                              priceLabel: '${dish.price} ${t.currency}',
                              originalPrice: dish.originalPrice,
                              discount: dish.discount,
                              detailLabel:
                                  '${dish.grams} ${dish.categoryKey == 'drinks' ? 'мл' : 'г'}',
                              onAdd: () => adjust(context, 1),
                              onRemove: () => adjust(context, -1),
                              removeLabel: t.decreaseQuantity,
                              addLabel: t.addToCart,
                              quantity: lines.fold<int>(
                                0,
                                (sum, e) => sum + e.$2,
                              ),
                              onTap: () => _openDish(dish, t),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _reviewOrder(FoodPointStrings t, int total, int gift) async {
    if (_sending) return;
    if (!_pickup &&
        _seat == null &&
        currentDeliveryAddress.value == unsetAddress) {
      await _openDeliveryAddress();
      if (!mounted || currentDeliveryAddress.value == unsetAddress) return;
    }
    final address = currentDeliveryAddress.value;
    if (_seat != null && !cafe.reservations.contains(_seat)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Время брони истекло. Выберите другое место.'),
        ),
      );
      return;
    }
    final spent = _pointsFor(total);
    total -= spent;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ваш заказ'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _seat != null
                    ? CafeStore.seatLabel(_seat!)
                    : _pickup
                    ? 'Самовывоз'
                    : address.full,
              ),
              const Divider(),
              for (final (dish, n) in _cart)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '${dish.name(t.lang)} × $n  ·  ${dish.price * n} ${t.currency}',
                  ),
                ),
              const Divider(),
              Text(
                'Итого за блюда: $total ${t.currency}',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              if (service.guest)
                const Text('После подтверждения заказ увидит кухня кафе.')
              else
                const Text(
                  'Локальный заказ на этом устройстве. Без оплаты и отправки в кафе.',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Изменить'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(service.guest ? 'Заказать' : 'Сохранить демо-заказ'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    if (_cart.any((e) => stoppedMenuItems.value.contains(e.$1.id))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Есть недоступные блюда. Проверьте корзину.'),
        ),
      );
      return;
    }
    final draft = <Data>[];
    final placed = cafe.place(
      preview: service.guest ? draft : null,
      lines: [
        for (final (d, n) in _cart)
          {'id': d.id, 'name': d.name(t.lang), 'count': n, 'price': d.price},
      ],
      total: total,
      spent: spent,
      gift: gift > 0,
      pickup: _pickup,
      address: address.label,
      details: address.details,
      latitude: address.latitude,
      longitude: address.longitude,
      seat: _seat,
    );
    if (!placed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Проверьте остатки порций и баланс бонусов'),
        ),
      );
      return;
    }
    if (service.guest) {
      final order = draft.single;
      final fingerprint = jsonEncode(
        {...order}
          ..remove('key')
          ..remove('date')
          ..remove('number'),
      );
      if (_retryCart == fingerprint && _retryKey != null) {
        order['key'] = _retryKey;
      }
      _retryCart = fingerprint;
      _retryKey = order['key'];
      setState(() => _sending = true);
      try {
        await service.submit(order);
        _retryCart = null;
        _retryKey = null;
      } on KitchenError catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
        return;
      } finally {
        if (mounted) setState(() => _sending = false);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Заказ №${order['number']} на кухне")),
      );
    }
    setState(() {
      _promo = false;
      _spend = false;
      _lastOrder = List.of(_cart);
      _removedLine = null;
      _cart.clear();
    });
  }

  Widget _buildCartTab(FoodPointStrings t) {
    final saved = _cart.fold<int>(
      0,
      (sum, e) =>
          sum + ((e.$1.originalPrice ?? e.$1.price) - e.$1.price) * e.$2,
    );
    final subtotal = _cart.fold<int>(
      0,
      (sum, item) => sum + item.$1.price * item.$2,
    );
    final coupon = _promo ? subtotal ~/ 10 : 0;
    final gift = cafe.birthday ? (subtotal - coupon - 1).clamp(0, 150) : 0;
    final total = subtotal - coupon - gift;
    return Scaffold(
      backgroundColor: SnowTrim.enabled(context)
          ? Colors.transparent
          : Theme.of(context).brightness == Brightness.dark
          ? const Color(0xf5161614)
          : const Color(0xfaf7f4ee),
      appBar: AppBar(
        title: Text(t.navCart),
        actions: [
          if (_removedLine case (final dish, _))
            TextButton.icon(
              onPressed: _sending
                  ? null
                  : () {
                      if (stoppedMenuItems.value.contains(dish.id)) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(t.soldOut)));
                        return;
                      }
                      _changeQuantity(dish, 1);
                    },
              icon: const Icon(Icons.undo_rounded),
              label: Text(t.restoreDish),
            ),
          IconButton(
            tooltip: 'Мои заказы',
            icon: const Icon(Icons.receipt_long),
            onPressed: () => openOrders(context, 'guest'),
          ),
        ],
      ),
      body: _cart.isEmpty
          ? Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.shopping_bag_outlined, size: 46),
                    const SizedBox(height: 14),
                    Text(
                      _lastOrder.isEmpty
                          ? 'Корзина пока пуста'
                          : service.guest
                          ? 'Заказ на кухне'
                          : 'Демо-заказ сохранён',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (_lastOrder.isNotEmpty) ...[
                      if (service.guest)
                        TextButton.icon(
                          onPressed: () => openOrders(context, 'guest'),
                          icon: const Icon(Icons.receipt_long),
                          label: const Text('Следить за заказом'),
                        )
                      else
                        const Text(
                          'История доступна в профиле. В кафе не отправлен.',
                        ),
                      for (final (dish, count) in _lastOrder)
                        Text('${dish.name(t.lang)} × $count'),
                      TextButton(
                        onPressed: () => setState(() {
                          _removedLine = null;
                          _cart.addAll(
                            _lastOrder.where(
                              (e) => !stoppedMenuItems.value.contains(e.$1.id),
                            ),
                          );
                        }),
                        child: const Text('Повторить доступные блюда'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SnowTrim(
                      child: FilledButton(
                        onPressed: () => _selectTab(0),
                        child: Text(t.navMenu),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: cartListPadding(context),
              itemCount: _cart.length + 1,
              itemBuilder: (_, index) {
                if (index == _cart.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      children: [
                        const ConnectionLabel(),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final label in [
                              'Доставка',
                              'Самовывоз',
                              'В зале',
                            ])
                              ChoiceChip(
                                showCheckmark: false,
                                label: Text(label),
                                selected:
                                    label ==
                                    (_seat != null
                                        ? 'В зале'
                                        : _pickup
                                        ? 'Самовывоз'
                                        : 'Доставка'),
                                onSelected: (_) {
                                  if (label == 'В зале') {
                                    _chooseSeat();
                                  } else {
                                    setState(() {
                                      _seat = null;
                                      _pickup = label == 'Самовывоз';
                                    });
                                  }
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_seat != null)
                          ListTile(
                            onTap: _chooseSeat,
                            leading: const Icon(Icons.chair),
                            title: Text(CafeStore.seatLabel(_seat!)),
                            trailing: const Icon(Icons.edit_outlined),
                          )
                        else if (!_pickup)
                          GlassPanel(
                            child: ListTile(
                              onTap: _openDeliveryAddress,
                              leading: const Icon(Icons.location_on_outlined),
                              title: const Text('Доставка по адресу'),
                              subtitle: Text(currentDeliveryAddress.value.full),
                            ),
                          ),
                        const SizedBox(height: 12),
                        CheckboxListTile(
                          title: const Text('Купон CAFE10'),
                          subtitle: Text(
                            _promo ? '−$coupon сом' : 'Ещё 10% на корзину',
                          ),
                          value: _promo,
                          onChanged: (v) => setState(() => _promo = v!),
                        ),
                        if (cafe.points > 0)
                          CheckboxListTile(
                            title: Text('Списать бонусы · ${cafe.points}'),
                            subtitle: const Text('До 20% суммы'),
                            value: _spend,
                            onChanged: (v) => setState(() => _spend = v!),
                          ),
                        if (gift > 0)
                          Text('Подарок ко дню рождения · −$gift сом'),
                        if (saved > 0)
                          Text(
                            '${t.categoryName("offers")}  −$saved ${t.currency}',
                          ),
                        Text(
                          '${total - _pointsFor(total)} ${t.currency}',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: SnowTrim(
                            child: FilledButton(
                              onPressed: _sending
                                  ? null
                                  : () => _reviewOrder(t, total, gift),
                              child: const Text('Проверить заказ'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final (dish, quantity) = _cart[index];
                final title = dish.baseName(t.lang);
                return CartDishTile(
                  key: ValueKey(dish.lineKey),
                  strings: t,
                  title: title,
                  options: dish.option,
                  weight:
                      '${dish.grams} ${dish.categoryKey == 'drinks' ? 'мл' : 'г'}',
                  artwork: DishArtwork(
                    categoryKey: dish.categoryKey,
                    label: title,
                    imageAssetPath: dish.photoAsset,
                    imageUrl: dish.photoUrl,
                    imageBytes: dish.photoBytes,
                    radius: 15,
                  ),
                  quantity: quantity,
                  unitPrice: dish.price,
                  originalPrice: dish.originalPrice,
                  onLess: _sending ? null : () => _changeQuantity(dish, -1),
                  onMore: _sending ? null : () => _changeQuantity(dish, 1),
                );
              },
            ),
    );
  }

  Widget _buildBookingTab() {
    return CafeSeatMapBookingPage(
      onConfirmBooking: widget.onConfirmBooking,
      onOrder: _orderHere,
    );
  }

  Widget _buildProfileTab(FoodPointStrings t) {
    return ProfileTabPage(
      onOpenSettings: () => _openSettings(t),
      onOpenDeliveryAddress: _openDeliveryAddress,
      onLogout: widget.onLogout,
    );
  }
}

class _SettingsPage extends StatelessWidget {
  final bool isDark;
  final ValueChanged<bool> onToggleDark;

  const _SettingsPage({required this.isDark, required this.onToggleDark});

  void _pickLanguage(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: GlassPanel(
          radius: 24,
          blurSigma: 18,
          child: ValueListenableBuilder<AppLanguage>(
            valueListenable: foodPointLanguage,
            builder: (_, current, _) => RadioGroup<AppLanguage>(
              groupValue: current,
              onChanged: (value) {
                if (value != null) {
                  foodPointLanguage.value = value;
                }
                Navigator.pop(sheetContext);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: AppLanguage.values
                    .map(
                      (language) => RadioListTile<AppLanguage>(
                        value: language,
                        title: Text(language.nativeName),
                        subtitle: Text(language.code),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: foodPointLanguage,
      builder: (context, language, _) {
        final t = FoodPointStrings(language);
        return Scaffold(
          appBar: AppBar(title: Text(t.settingsTitle)),
          body: ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(t.languageTitle),
                subtitle: Text(language.nativeName),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickLanguage(context),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: Text(t.darkThemeTitle),
                value: isDark,
                onChanged: onToggleDark,
              ),
            ],
          ),
        );
      },
    );
  }
}
