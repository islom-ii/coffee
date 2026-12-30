import 'package:material_ui/material_ui.dart';

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/app.dart';
import 'package:foodpoint/core/auth/user_session.dart';
import 'package:foodpoint/features/menu/domain/meal_set.dart';
import 'package:foodpoint/features/menu/domain/menu_catalog.dart';
import 'package:foodpoint/features/menu/presentation/pages/meal_set_page.dart';

void main() {
  test('Budget reserves money for every course and respects locks', () {
    final menu = menuCatalog.where((d) => !d.isStopped).toList();
    final floor = [
      for (int i = 0; i < 3; i++)
        menu.where((d) => course(d) == i).map((d) => d.price).reduce(min),
    ].reduce((a, b) => a + b);
    final rng = Random(5);
    final set = composeMeal(
      menu,
      budget: floor,
      dessert: true,
      locked: {},
      previous: [],
      random: rng,
    )!;
    expect(set.perGuest, floor);
    expect(
      composeMeal(
        menu,
        budget: floor - 1,
        dessert: true,
        locked: {},
        previous: [],
        random: rng,
      ),
      isNull,
    );
    expect(
      composeMeal(
        menu,
        budget: 1800,
        dessert: false,
        locked: {set.first.id},
        previous: set,
        random: rng,
      )!.first.id,
      set.first.id,
    );
  });
  testWidgets('Guest opens meal builder, saves and adds a set for two', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentUserSession.value = const UserProfileSession(
      name: 'Test',
      phone: '+996700112233',
    );
    await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Мой сет').first);
    await tester.pumpAndSettle();
    expect(find.byType(MealSetPage), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add_circle_outline).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Сохранить сет'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Мои подборки'), findsOneWidget);
    await tester.tap(find.text('Всё в корзину'));
    await tester.pumpAndSettle();
    expect(find.byType(MealSetPage), findsNothing);
    expect(find.text('2'), findsAtLeastNWidgets(3));
  });
}
