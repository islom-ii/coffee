import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/app.dart';
import 'package:foodpoint/core/cafe_store.dart';
import 'package:foodpoint/core/auth/user_session.dart';

void main() {
  setUp(() {
    cafe.data = {};
    currentUserSession.value = const UserProfileSession(
      name: 'Guest',
      phone: '+996555000000',
    );
  });
  Future<void> tap(WidgetTester t, Finder f) async {
    if (f.hitTestable().evaluate().isEmpty) {
      await t.ensureVisible(f);
    }
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(f);
    await t.pump();
    await t.pump(const Duration(milliseconds: 550));
  }

  Future<void> role(WidgetTester t, String name) async {
    currentUserSession.value = currentUserSession.value!.copyWith(role: name);
    await t.pump();
    await t.pump(const Duration(milliseconds: 450));
  }

  testWidgets('Guest order at second floor seat appears in kitchen', (t) async {
    await t.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));
    await tap(t, find.text('Бронь').first);
    await tap(t, find.text('2 этаж'));
    await tap(t, find.byTooltip('Стол T3 · место 4 · Свободен'));
    expect(find.textContaining('2 этаж · стол 3 · место 4'), findsOneWidget);
    await tap(t, find.text('Забронировать'));
    expect(cafe.bookings.length, 1);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await tap(t, find.text('Заказать еду'));
    await tap(t, find.byTooltip('В корзину').first);
    await tap(t, find.text('Корзина').first);
    await tap(t, find.text('Проверить заказ'));
    await tap(t, find.text('Сохранить демо-заказ'));
    expect(cafe.orders.single['seat']['floor'], 2);
    await role(t, 'kitchen');
    expect(find.textContaining('2 этаж · стол 3 · место 4'), findsOneWidget);
    await tap(t, find.text('Начать готовить'));
    await tap(t, find.text('Готово').first);
    await tap(t, find.text('Подано к столу').first);
    expect(cafe.orders.single['stage'], 4);
    expect(t.takeException(), isNull);
  });
  testWidgets('Dispatch to courier and complete delivery', (t) async {
    cafe.place(
      lines: [
        {'id': '1', 'name': 'Пицца', 'count': 1},
      ],
      total: 200,
      spent: 0,
      pickup: false,
      address: 'Тестовая улица, 1',
      latitude: 40.51,
      longitude: 72.79,
    );
    currentUserSession.value = currentUserSession.value!.copyWith(
      role: 'kitchen',
    );
    await t.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));
    expect(find.text('Тестовая улица, 1'), findsOneWidget);
    await tap(t, find.text('Начать готовить'));
    await tap(t, find.text('Готово').first);
    await tap(t, find.text('Позвать курьера'));
    await role(t, 'courier');
    expect(find.text('Тестовая улица, 1'), findsOneWidget);
    for (final label in [
      'Я пришёл',
      'Забрал заказ',
      'В путь',
      'Я у гостя',
      'Доставлено',
    ]) {
      await tap(t, find.text(label).first);
    }
    expect(cafe.orders.single['stage'], 4);
    expect(t.takeException(), isNull);
  });
}
