import 'package:foodpoint/core/cafe_store.dart';
import 'package:foodpoint/features/menu/presentation/widgets/glass_dish_card.dart';
import 'package:foodpoint/features/menu/domain/menu_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/app.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:foodpoint/core/auth/user_session.dart';
import 'package:foodpoint/core/widgets/liquid_glass_tab_dock.dart';
import 'package:foodpoint/core/widgets/festive_lights_bar.dart';
import 'package:foodpoint/features/courier/presentation/pages/courier_world_map_page.dart';
import 'package:foodpoint/features/menu/domain/menu_availability.dart';
import 'package:foodpoint/features/kitchen/domain/kitchen_recipe.dart';
import 'package:foodpoint/features/menu/presentation/widgets/new_year_promo_banner.dart';
import 'package:flutter_map/flutter_map.dart';

void main() {
  testWidgets('Holiday carousel advances through seven dishes and loops', (
    tester,
  ) async {
    currentUserSession.value = const UserProfileSession(
      name: 'Test',
      phone: '+996555000000',
      role: 'guest',
    );
    await tester.pumpWidget(const FoodPointApp());
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final pages = find.byWidgetPredicate(
      (w) => w is PageView && w.controller?.viewportFraction == .92,
    );
    await tester.pump();
    final controller = tester.widget<PageView>(pages).controller!;
    for (var i = 1; i <= 8; i++) {
      await tester.pump(Duration(milliseconds: i == 1 ? 4000 : 3200));
      await tester.pump(const Duration(milliseconds: 800));
      expect(controller.page, closeTo(i, .01));
    }
    expect(find.byType(NewYearPromoBanner), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('Every dish photo is bundled as a local asset', () async {
    expect(menuCatalog.length, greaterThanOrEqualTo(43));
    expect(
      menuCatalog.map((dish) => dish.id).toSet().length,
      menuCatalog.length,
    );
    for (final dish in menuCatalog) {
      final assetPath = dish.photoAsset;
      final id = dish.id;
      expect(assetPath, isNotNull, reason: '$id must have a photo asset');
      final image = await rootBundle.load(assetPath!);
      expect(
        image.lengthInBytes,
        greaterThan(0),
        reason: '$assetPath is empty',
      );
    }
  });

  test('Seasonal pricing is applied only once', () {
    final tree = menuCatalog.singleWhere((dish) => dish.id == 'tree_set');
    expect(tree.withOffer(false).price, 1490);
    expect(tree.withOffer(true).withOffer(true).price, 1192);
    expect(
      menuCatalog.where((dish) => dish.withOffer(true).discount == 20).length,
      9,
    );
    expect(menuCatalog.first.withOffer(true).price, 502);
  });

  testWidgets('Registration is usable over the animated tree', (tester) async {
    currentUserSession.value = null;
    await tester.pumpWidget(const FoodPointApp());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(TextFormField).hitTestable(), findsNWidgets(2));
    await tester.enterText(find.byType(TextFormField).first, 'Алия');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Алия'), findsOneWidget);
    expect(find.text('Продолжить').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);

    expect(find.text('FoodPoint'), findsOneWidget);
    expect(find.text('Регистрация'), findsOneWidget);
  });

  testWidgets('Cart opens from the guest navigation', (tester) async {
    currentUserSession.value = const UserProfileSession(
      name: 'Test',
      phone: '+996555000000',
      role: 'guest',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));

    expect(find.byKey(const ValueKey('winter-snow')), findsNothing);
    expect(find.text('ХИТ ДНЯ · -15%'), findsWidgets);
    await tester.tap(find.text('Корзина').first);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Корзина'), findsWidgets);
  });

  testWidgets('Holiday decor opens the dessert promo selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentUserSession.value = const UserProfileSession(
      name: 'Test',
      phone: '+996555000000',
      role: 'guest',
    );
    await tester.pumpWidget(const FoodPointApp());
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.image(const AssetImage("assets/backgrounds/tree.jpg")),
      findsOneWidget,
    );
    expect(find.byType(FestiveLightsBar), findsNothing);
    expect(find.byType(NewYearPromoBanner), findsOneWidget);

    final menu = find
        .ancestor(
          of: find.byType(NewYearPromoBanner),
          matching: find.byType(Scaffold),
        )
        .first;
    expect(tester.widget<Scaffold>(menu).backgroundColor, Colors.transparent);
    expect(find.byKey(const ValueKey('winter-snow')), findsOneWidget);
    await tester.tap(find.byType(NewYearPromoBanner));
    await tester.pump();

    expect(find.text('Чизкейк'), findsWidgets);
    expect(find.text('Пепперони'), findsNothing);
    expect(find.textContaining('232 '), findsWidgets);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('В корзину').first);
    await tester.pump();
    await tester.tap(find.text('Корзина').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('232 сом'), findsWidgets);
    await tester.tap(find.byIcon(Icons.add).hitTestable().first);
    await tester.pump();
    expect(find.text('464 сом'), findsWidgets);
    expect(find.textContaining('−116 сом'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Favorites filter and pickup order repeat', (tester) async {
    currentUserSession.value = const UserProfileSession(
      name: 'Test',
      phone: '+996555000000',
      role: 'guest',
    );
    await tester.pumpWidget(const FoodPointApp());
    Future<void> tap(Finder target) async {
      if (target.hitTestable().evaluate().isEmpty) {
        await tester.ensureVisible(target);
      }
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
    }

    await tap(
      find.descendant(
        of: find.byType(GlassDishCard).hitTestable().first,
        matching: find.byTooltip('Избранное'),
      ),
    );
    await tap(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byTooltip('Избранное'),
      ),
    );
    expect(find.text('Пепперони').hitTestable(), findsOneWidget);
    expect(find.text('Бургер Smash').hitTestable(), findsNothing);
    await tap(find.byTooltip('В корзину').hitTestable().first);
    await tap(find.text('Корзина').first);
    await tap(find.text('Самовывоз'));
    expect(find.text('Доставка по адресу'), findsNothing);
    await tap(find.text('Проверить заказ'));
    expect(find.textContaining('502 сом'), findsWidgets);
    await tap(find.text('Сохранить демо-заказ'));
    expect(find.text('Демо-заказ сохранён'), findsOneWidget);
    await tap(find.text('Повторить доступные блюда'));
    expect(find.text('Проверить заказ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dish detail actions fit a narrow phone screen', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentUserSession.value = const UserProfileSession(
      name: 'Test',
      phone: '+996555000000',
      role: 'guest',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Пепперони').last);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.add_shopping_cart), findsOneWidget);
    final layoutException = tester.takeException();
    expect(layoutException, isNull);
  });

  testWidgets('Dragging the liquid dock switches the guest page', (
    tester,
  ) async {
    currentUserSession.value = const UserProfileSession(
      name: 'Test',
      phone: '+996555000000',
      role: 'guest',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));

    await tester.timedDrag(
      find.byType(LiquidGlassTabDock),
      const Offset(180, 0),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Staff role opens the staff dashboard with logout', (
    tester,
  ) async {
    currentUserSession.value = const UserProfileSession(
      name: 'Staff',
      phone: '+996555000000',
      role: 'kitchen',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));

    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.byTooltip('Выйти'), findsOneWidget);

    await tester.tap(find.byTooltip('Выйти'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Выйти'));
    await tester.pumpAndSettle();

    expect(find.text('Регистрация'), findsOneWidget);
  });

  testWidgets('Booking map selects and confirms an available seat', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentUserSession.value = const UserProfileSession(
      name: 'Guest',
      phone: '+996555000000',
      role: 'guest',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));

    final now = DateTime.now();
    cafe.bookings.add({
      'seat': 'T1_S2',
      'floor': 1,
      'date': (now.hour >= 22 ? now.add(const Duration(days: 1)) : now)
          .toIso8601String()
          .substring(0, 10),
      'slot': now.hour >= 20 && now.hour < 22 ? '20:00–22:00' : '18:00–20:00',
      'member': 'another',
    });
    await tester.tap(find.text('Бронь').first);
    await tester.pumpAndSettle();

    expect(find.text('ПАНОРАМНЫЕ ОКНА'), findsOneWidget);
    expect(find.textContaining('VIP-зона'), findsWidgets);
    expect(find.byTooltip('Стол T6 · место 6 · Свободен'), findsOneWidget);
    expect(
      find.text('Демо: бронь хранится только на этом устройстве.'),
      findsOneWidget,
    );
    await tester.tap(
      find.byTooltip('Стол T1 · место 2 · Занят'),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(find.text('Выберите место'), findsNothing);
    expect(find.text('Забронировать'), findsNothing);

    final hall = find
        .ancestor(
          of: find.text('ПАНОРАМНЫЕ ОКНА'),
          matching: find.byType(SingleChildScrollView),
        )
        .first;
    final height = tester.getSize(hall).height;
    final availableSeat = find.byTooltip('Стол T2 · место 2 · Свободен');
    await tester.ensureVisible(availableSeat);
    await tester.tap(availableSeat);
    await tester.pump();
    expect(find.textContaining('стол 2 · место 2'), findsOneWidget);

    expect(find.text('Забронировать').hitTestable(), findsOneWidget);
    expect(tester.getSize(hall).height, height);
    await tester.tap(find.text('Забронировать'));
    await tester.pumpAndSettle();
    expect(find.textContaining('✓ 1 этаж · стол 2 · место 2'), findsOneWidget);
    expect(tester.getSize(hall).height, height);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Забронировать'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Заказать еду'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('1 этаж · стол 2 · место 2').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('Kitchen tickets show recipe and can be marked ready', (
    tester,
  ) async {
    currentUserSession.value = const UserProfileSession(
      name: 'Kitchen',
      phone: '+996555000000',
      role: 'kitchen',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));

    expect(find.text('Суши-сет Филадельфия'), findsWidgets);
    expect(find.textContaining('SLA 18 мин'), findsOneWidget);
    await tester.tap(find.text('Отметить готовым').first);
    await tester.pump();

    expect(find.text('Готов'), findsOneWidget);
  });

  testWidgets('Kitchen can add a dish to the menu and recipe list', (
    tester,
  ) async {
    kitchenAddedDishes.value = [];
    currentUserSession.value = const UserProfileSession(
      name: 'Kitchen',
      phone: '+996555000000',
      role: 'kitchen',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));

    await tester.tap(find.byTooltip('Добавить блюдо'));
    await tester.pumpAndSettle();
    final titleField = find.widgetWithText(TextFormField, 'Название блюда');
    await tester.enterText(titleField, 'Самса тестовая');
    await tester.pump();
    await tester.ensureVisible(find.text('Добавить блюдо'));
    await tester.tap(find.text('Добавить блюдо'));
    await tester.pumpAndSettle();

    expect(kitchenAddedDishes.value, hasLength(1));
    expect(kitchenAddedDishes.value.single.title, 'Самса тестовая');
    expect(find.text('Самса тестовая'), findsOneWidget);

    expect(find.byTooltip('Switch role'), findsNothing);
    currentUserSession.value = const UserProfileSession(
      name: 'Guest',
      phone: '+996123456789',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Выпечка').first);
    await tester.tap(find.text('Выпечка').first);
    await tester.pumpAndSettle();
    expect(find.text('Самса тестовая'), findsWidgets);
  });

  testWidgets('Courier role renders the OpenStreetMap delivery route', (
    tester,
  ) async {
    currentUserSession.value = const UserProfileSession(
      name: 'Courier',
      phone: '+996555000000',
      role: 'courier',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));

    expect(find.byType(CourierWorldMapPage), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.textContaining('FoodPoint · Центр'), findsOneWidget);
    expect(find.text('Спутник'), findsOneWidget);
    await tester.tap(find.text('Спутник'));
    await tester.pump();
    expect(find.text('Улицы'), findsOneWidget);
  });

  testWidgets('Admin stop-list hides a dish from guest menu', (tester) async {
    stoppedMenuItems.value = <String>{};
    currentUserSession.value = const UserProfileSession(
      name: 'Admin',
      phone: '+996555000000',
      role: 'admin',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));

    await tester.tap(find.text('Меню и стоп-лист'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Switch role'), findsNothing);
    currentUserSession.value = const UserProfileSession(
      name: 'Guest',
      phone: '+996123456789',
    );
    await tester.pumpAndSettle();

    expect(find.text('Пепперони'), findsNothing);
    stoppedMenuItems.value = <String>{};
  });
}
