import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/core/auth/user_session.dart';
import 'package:foodpoint/core/cafe_store.dart';
import 'package:foodpoint/features/lan/profile_host.dart';
import 'package:foodpoint/features/lan/profile_queue.dart';
import 'package:foodpoint/features/lan/kitchen_client.dart';

const guest = (role: 'guest', id: 'test1');
const another = (role: 'guest', id: 'test2');
const kitchen = (role: 'kitchen', id: 'cook');
const courier = (role: 'courier', id: 'courier1');
const second = (role: 'courier', id: 'courier2');
final booking = <String, dynamic>{
  'date': DateTime.now()
      .add(const Duration(days: 1))
      .toIso8601String()
      .substring(0, 10),
  'floor': 2,
  'seat': 'T3_S4',
  'slot': '18:00–20:00',
};
Data sample({Data? seat, bool pickup = false}) => <String, dynamic>{
  'key': 'abcdef0123456789abcdef0123456789',
  'total': 540,
  'lines': [
    <String, dynamic>{'name': 'Пепперони', 'count': 1, 'price': 590},
  ],
  'pickup': pickup,
  'seat': ?seat,
  'address': 'Тестовая 1',
  'details': 'Второй вход',
  'latitude': 40.51,
  'longitude': 72.80,
};
Data ticket(ProfileQueue queue, Actor actor) =>
    queue.snapshot(actor)['orders'].single;
Data action(Data row) => {
  for (final k in ['key', 'stage', 'dispatch']) k: row[k],
};

void main() {
  late ProfileQueue queue;
  setUp(() => queue = ProfileQueue());
  test(
    'Call assigns one courier, arrival tells the right guest where to collect',
    () async {
      await queue.call(courier, 'watch', {});
      await queue.call(second, 'watch', {});
      await queue.call(guest, 'order', sample());
      await queue.call(guest, 'order', sample());
      expect(queue.store.orders, hasLength(1));
      expect(queue.snapshot(another)['orders'], isEmpty);
      expect(queue.snapshot(courier)['orders'], isEmpty);
      expect(ticket(queue, kitchen)['address'], 'Доставка');
      expect(ticket(queue, kitchen).containsKey('details'), isFalse);
      final first = action(ticket(queue, kitchen));
      queue.advance(kitchen, first);
      expect(() => queue.advance(kitchen, first), throwsA(isA<KitchenError>()));
      queue.advance(kitchen, action(ticket(queue, kitchen)));
      expect(CafeStore.guestUpdate(ticket(queue, guest)), contains('готов'));
      expect(queue.snapshot(courier)['orders'], isEmpty);
      queue.advance(kitchen, action(ticket(queue, kitchen)));
      expect(queue.snapshot(second)['orders'], isEmpty);
      expect(ticket(queue, courier)['address'], 'Тестовая 1');
      expect(ticket(queue, courier)['details'], 'Второй вход');
      expect(
        () => queue.advance(second, action(ticket(queue, courier))),
        throwsA(isA<KitchenError>()),
      );
      for (final text in [
        'Принять заказ',
        'Забрал заказ',
        'В путь',
        'Я приехал',
      ]) {
        final row = ticket(queue, courier);
        expect(queue.store.action(row), text);
        queue.advance(courier, action(row));
      }
      expect(CafeStore.guestUpdate(ticket(queue, guest)), contains('подъезда'));
      expect(CafeStore.guestUpdate(ticket(queue, guest)), contains('улицу'));
      queue.advance(courier, action(ticket(queue, courier)));
      expect(ticket(queue, guest)['stage'], 4);
      expect(queue.snapshot(courier)['orders'], isEmpty);
      expect(queue.store.orders.first.containsKey('latitude'), isFalse);
    },
  );
  test(
    'Guest books a seat, kitchen serves the table without any courier',
    () async {
      queue.book(guest, booking);
      expect(queue.snapshot(another)['occupied'], hasLength(1));
      expect(() => queue.book(another, booking), throwsA(isA<KitchenError>()));
      expect(
        () => queue.place(another, sample(seat: booking)),
        throwsA(isA<KitchenError>()),
      );
      queue.place(guest, sample(seat: booking));
      expect(
        ticket(queue, kitchen)['address'],
        contains('2 этаж · стол 3 · место 4'),
      );
      await queue.call(courier, 'watch', {});
      for (final text in ['Начать готовить', 'Готово', 'Подано к столу']) {
        final row = ticket(queue, kitchen);
        expect(queue.store.action(row), text);
        queue.advance(kitchen, action(row));
        expect(queue.snapshot(courier)['orders'], isEmpty);
      }
      expect(CafeStore.status(ticket(queue, guest)), 'Подано к столу');
    },
  );
  test(
    'Unattended call reaches courier signing in later, survives reload',
    () async {
      queue.place(guest, sample());
      for (var i = 0; i < 3; i++) {
        queue.advance(kitchen, action(ticket(queue, kitchen)));
      }
      final restored = ProfileQueue(
        saved: jsonDecode(jsonEncode(queue.store.data)),
      );
      await restored.call(courier, 'watch', {});
      expect(ticket(restored, courier)['details'], 'Второй вход');
    },
  );
  test('Pickup stays on kitchen screen until handover', () async {
    queue.place(guest, sample(pickup: true));
    for (var i = 0; i < 3; i++) {
      queue.advance(kitchen, action(ticket(queue, kitchen)));
    }
    expect(ticket(queue, guest)['stage'], 4);
    expect(queue.snapshot(courier)['orders'], isEmpty);
  });
  test(
    'Reject invalid coordinates, guest status edits and staff-created orders',
    () {
      expect(
        () => queue.place(kitchen, sample()),
        throwsA(isA<KitchenError>()),
      );
      expect(
        () => queue.place(guest, sample()..['latitude'] = 91),
        throwsA(isA<KitchenError>()),
      );
      queue.place(guest, sample());
      expect(
        () => queue.advance(guest, action(ticket(queue, guest))),
        throwsA(isA<KitchenError>()),
      );
    },
  );

  final ip = Platform.environment['FOODPOINT_INTEGRATION_LAN'];
  test('Native TLS transport with three independent profile clients', () async {
    final base =
        "${Platform.environment['HOME']}/Library/Application Support/FoodPoint-LAN";
    final ctx = SecurityContext()
      ..useCertificateChain('$base/kitchen.crt')
      ..usePrivateKey('$base/kitchen.key');
    final app = ProfileHost(queue, (id, pw) async {
      if (pw != 'sample' || !['kitchen', 'courier'].contains(id))
        throw const FormatException();
      return UserProfileSession(name: id, login: id, phone: '', role: id);
    });
    await app.bind(ctx);
    KitchenClient make() => KitchenClient(ip!, servicePort: kitchenPort);
    final g = make(), k = make(), c = make();
    try {
      await g.call('profile', {'guest': randomToken()});
      await expectLater(
        c.call('profile', {'login': 'courier', 'password': 'wrong'}),
        throwsA(isA<KitchenError>()),
      );
      await k.call('profile', {'login': 'kitchen', 'password': 'sample'});
      await c.call('profile', {'login': 'courier', 'password': 'sample'});
      Future<Data> watch(KitchenClient link) => link.call('watch', {});
      final base = await watch(k);
      await watch(c);
      final pending = k.call('watch', {
        'version': base['version'],
        'epoch': base['epoch'],
      });
      await g.call('order', sample());
      final received = (await pending)['orders'].single;
      expect(received['address'], 'Доставка');
      for (var i = 0; i < 3; i++) {
        await k.call('advance', action((await watch(k))['orders'].single));
      }
      for (var i = 0; i < 4; i++) {
        final received = (await watch(c))['orders'].single;
        expect(received['details'], 'Второй вход');
        await c.call('advance', action(received));
      }
      expect(
        CafeStore.guestUpdate((await watch(g))['orders'].single),
        contains('приехал'),
      );
      await c.call('advance', action((await watch(c))['orders'].single));
      await g.call('book', booking);
      await g.call(
        'order',
        sample(seat: booking)..['key'] = '00000000000000000000000000000002',
      );
      for (var i = 0; i < 3; i++) {
        await k.call('advance', action((await watch(k))['orders'].single));
      }
      expect((await watch(c))['orders'], isEmpty);
      expect(
        CafeStore.status((await watch(g))['orders'].first),
        'Подано к столу',
      );
    } finally {
      g.close();
      k.close();
      c.close();
      await app.server?.close(force: true);
    }
  }, skip: ip == null);
}
