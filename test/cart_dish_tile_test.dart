import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/app.dart';
import 'package:foodpoint/core/auth/user_session.dart';
import 'package:foodpoint/features/menu/presentation/widgets/cart_dish_tile.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Cart reprices a discounted dish, removes and restores it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentUserSession.value = const UserProfileSession(
      name: 'Test',
      phone: '+996555000000',
      role: 'guest',
    );
    addTearDown(() => currentUserSession.value = null);
    await tester.pumpWidget(const FoodPointApp());
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.byTooltip('В корзину').first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('В корзину').hitTestable().first);
    await tester.pump();
    await tester.tap(find.text('Корзина').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    final row = find.byType(CartDishTile);
    Finder inRow(Finder what) => find.descendant(of: row, matching: what);
    expect(inRow(find.text('Пепперони')), findsOneWidget);
    expect(inRow(find.text('502 сом')), findsOneWidget);
    final plus = inRow(find.byIcon(Icons.add));
    final minus = inRow(find.byIcon(Icons.remove));
    final plusCenter = tester.getCenter(plus);
    for (final q in [2, 3]) {
      await tester.tap(plus);
      await tester.pump(const Duration(milliseconds: 40));
      expect(inRow(find.text('${502 * q} сом')), findsOneWidget);
      expect(inRow(find.text('${590 * q} сом')), findsOneWidget);
      expect(tester.getCenter(plus), plusCenter);
    }
    for (final q in [2, 1, 0]) {
      await tester.tap(minus);
      await tester.pump(const Duration(milliseconds: 60));
      if (q > 0) expect(inRow(find.text('${502 * q} сом')), findsOneWidget);
    }
    expect(row, findsNothing);
    expect(find.text('Корзина пока пуста'), findsOneWidget);
    await tester.tap(find.text('Вернуть'));
    await tester.pump();
    expect(inRow(find.text('502 сом')), findsOneWidget);
    expect(find.text('Вернуть'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Dish controls fit phones, large text and desktop and respect stock',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var changes = 0;
      for (final (width, scale) in [
        (320, 1.0),
        (320, 1.8),
        (360, 1.0),
        (1000, 1.0),
      ]) {
        tester.view.physicalSize = Size(width.toDouble(), 900);
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width.toDouble(), 900),
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: Scaffold(
                body: Builder(
                  builder: (context) => ListView(
                    padding: cartListPadding(context),
                    children: [
                      CartDishTile(
                        title: 'Суши-сет Филадельфия',
                        weight: '450 г',
                        options: 'Без лука · Дополнительный соус',
                        quantity: 12,
                        unitPrice: 1150,
                        artwork: const SizedBox.shrink(),
                        soldOut: true,
                        onLess: () => changes--,
                        onMore: () => changes++,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Закончилось'), findsOneWidget);
        expect(find.text('13800 сом'), findsOneWidget);
        for (final button in tester.widgetList<IconButton>(
          find.byType(IconButton),
        )) {
          final size = tester.getSize(find.byWidget(button));
          expect(size.shortestSide, greaterThanOrEqualTo(48));
        }
        final current = changes;
        await tester.tap(find.byIcon(Icons.add));
        expect(changes, current);
        await tester.tap(find.byIcon(Icons.remove));
        expect(changes, current - 1);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
