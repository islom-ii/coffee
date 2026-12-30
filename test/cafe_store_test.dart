import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/core/cafe_store.dart';
import 'package:foodpoint/features/menu/domain/menu_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Every menu image is distinct', () {
    expect(
      menuCatalog.map((d) => d.photoAsset).toSet().length,
      menuCatalog.length,
    );
  });
  test('Combined stock, pickup stages, loyalty and persistence', () async {
    SharedPreferences.setMockInitialValues({});
    final s = CafeStore();
    await s.load();
    s.member['birthday'] = s.today.substring(5);
    s.inventory['1'] = 2;
    bool buy(int n, {int spent = 0, bool gift = false}) => s.place(
      lines: [
        {'id': '1', 'count': 1},
        {'id': '1', 'count': n},
      ],
      total: 1000,
      spent: spent,
      pickup: true,
      address: '',
      gift: gift,
    );
    expect(buy(2), false);
    expect(s.inventory['1'], 2);
    expect(buy(1, gift: true), true);
    expect(s.birthday, false);
    expect(s.inventory['1'], 0);
    final o = s.orders.single;
    expect(s.advance(o, 'courier'), false);
    for (var i = 0; i < 3; i++) {
      expect(s.advance(o, 'kitchen'), true);
    }
    expect(s.advance(o, 'kitchen'), false);
    expect(s.points, 50);
    s.inventory['1'] = 4;
    expect(buy(1, spent: 51), false);
    expect(buy(1, spent: 30), true);
    final reopened = CafeStore();
    await reopened.load();
    expect(reopened.points, 20);
    expect(reopened.orders.length, 2);
    expect(reopened.inventory['1'], 2);
  });
  test('Delivery needs kitchen before courier', () {
    final s = CafeStore();
    s.place(
      lines: [
        {'id': '2', 'count': 1},
      ],
      total: 400,
      spent: 0,
      pickup: false,
      address: 'test',
    );
    final o = s.orders.single;
    expect(s.advance(o, 'kitchen'), true);
    expect(s.advance(o, 'kitchen'), true);
    expect(s.advance(o, 'courier'), false);
    expect(s.action(o), 'Позвать курьера');
    expect(s.advance(o, 'kitchen'), true);
    expect(s.advance(o, 'kitchen'), false);
    for (final action in ['Я пришёл', 'Забрал заказ', 'В путь']) {
      expect(s.action(o), action);
      expect(s.advance(o, 'courier'), true);
    }
    expect(CafeStore.status(o), 'В пути');
    expect(s.points, 0);
    expect(s.advance(o, 'courier'), true);
    expect(CafeStore.status(o), 'Курьер прибыл');
    expect(
      o['updates'].last['text'],
      'Курьер приехал! Заберите заказ у подъезда или выйдите на улицу.',
    );
    expect(s.points, 0);
    expect(s.advance(o, 'courier'), true);
    expect(s.points, 20);
  });

  test(
    'Bookings are per floor, slot and guest. Table service skips courier',
    () {
      final s = CafeStore();
      final b = <String, dynamic>{
        'floor': 2,
        'seat': 'T2_S3',
        'slot': '18:00–20:00',
        'date': '2099-01-01',
        'member': s.member['id'],
      };
      expect(s.reserve(b), true);
      expect(s.reserve({...b}), false);
      expect(s.reserve({...b, 'floor': 1}), true);
      expect(s.reserve({...b, 'slot': '20:00–22:00'}), true);
      bool place(Data booking) => s.place(
        lines: [
          {'id': '1', 'count': 1},
        ],
        total: 400,
        spent: 0,
        pickup: false,
        address: 'private',
        seat: booking,
      );
      expect(place({...b, 'member': 'other'}), false);
      expect(place(b), true);
      final order = s.orders.single;
      expect(order['address'], contains('2 этаж · стол 2 · место 3'));
      expect(order['address'], isNot(contains('private')));
      expect(
        CafeStore.guestUpdate({...order, 'stage': 2}),
        contains('к столу'),
      );
      expect(
        CafeStore.guestUpdate({
          ...order,
          'seat': null,
          'pickup': true,
          'stage': 2,
        }),
        contains('стойке'),
      );
      for (int i = 0; i < 3; i++) {
        expect(s.advance(order, 'courier'), false);
        expect(s.advance(order, 'kitchen'), true);
      }
      expect(CafeStore.status(order), 'Подано к столу');
    },
  );
}
