import 'dart:convert';
import 'dart:io';

import 'package:foodpoint/features/lan/kitchen_client.dart';

Future<void> main() async {
  final config = jsonDecode(stdin.readLineSync()!);
  final guest = KitchenClient(config['host']),
      kitchen = KitchenClient(config['host']),
      courier = KitchenClient(config['host']);
  void check(bool ok) {
    if (!ok) throw StateError('Unexpected LAN state');
  }

  try {
    await guest.call('join', {'code': config['guest']});
    await kitchen.call('join', {'code': config['kitchen']});
    final start = await courier.call('join', {'code': config['courier']});
    final received = kitchen.call('watch', {'version': start['version']});
    final preview = courier.call('watch', {'version': start['version']});
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final timer = Stopwatch()..start();
    final placed = await guest.call('place', {
      'mode': 'delivery',
      'cart': {'1': 1},
      'latitude': 40.51,
      'longitude': 72.81,
      'address': 'Тестовая 1',
      'request': 'wifi-test-001',
    });
    final first = (await received)['orders'].first;
    check(
      first['stage'] == 0 &&
          !first.containsKey('address') &&
          (await preview)['orders'].first['action'] == null,
    );
    stdout.writeln(
      'New order received by kitchen and courier after ${timer.elapsedMilliseconds} ms on Mac',
    );
    final ready = guest.call('watch', {'version': placed['version']});
    await kitchen.call('act', {'number': 1, 'stage': 0});
    check((await ready)['orders'].first['stage'] == 1);
    final cooked = await kitchen.call('act', {'number': 1, 'stage': 1});
    check((await guest.call('watch', {}))['orders'].first['stage'] == 2);
    final dispatch = courier.call('watch', {'version': cooked['version']});
    await kitchen.call('act', {'number': 1, 'stage': 2});
    check((await dispatch)['orders'].first['action'] != null);
    for (final stage in [3, 4, 5, 6]) {
      final result = await courier.call('act', {'number': 1, 'stage': stage});
      if (stage < 6) check(result['orders'].first['address'] == 'Тестовая 1');
    }
    check((await guest.call('watch', {}))['orders'].first['stage'] == 7);
    await guest.call('book', {'seat': 17});
    await guest.call('place', {
      'mode': 'table',
      'seat': 17,
      'cart': {'2': 2},
      'request': 'wifi-test-002',
    });
    check((await kitchen.call('watch', {}))['orders'].first['seat'] == 17);
    for (final stage in [0, 1, 2]) {
      await kitchen.call('act', {'number': 2, 'stage': stage});
    }
    check((await courier.call('watch', {}))['orders'].length == 1);
    final served = await guest.call('watch', {});
    check(served['orders'].first['stage'] == 7 && served['booking'] == null);
    stdout.writeln(
      'PASS: delivery, guest status, courier, reservation and table service',
    );
  } finally {
    guest.close();
    kitchen.close();
    courier.close();
  }
}
