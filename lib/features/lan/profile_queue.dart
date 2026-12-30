import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../../core/cafe_store.dart';
import '../profile/domain/delivery_address.dart';
import 'kitchen_client.dart';

typedef Actor = ({String role, String id});

String randomToken() {
  final r = Random.secure();
  return base64Url.encode(List.generate(32, (_) => r.nextInt(256)));
}

/// Only the restaurant owns the queue. Phones receive projections for one account.
class ProfileQueue {
  final CafeStore store = CafeStore();
  final void Function(Data state)? persist;
  ProfileQueue({Data? saved, this.persist}) {
    if (saved != null) store.data = saved;
  }
  final _active = <String, DateTime>{};
  final String epoch = randomToken();
  int version = 0;
  Completer<void> _changed = Completer<void>();
  void changed() {
    persist?.call(store.data);
    version++;
    _changed.complete();
    _changed = Completer<void>();
  }

  void require(bool ok, [String reason = 'Проверьте данные заказа']) {
    if (!ok) throw KitchenError(reason);
  }

  static Data selection(Data b) => {
    for (final key in ['date', 'slot', 'floor', 'seat']) key: b[key],
  };

  Data checkSeat(dynamic raw) {
    require(raw is Data);
    final seat = selection(raw);
    require(
      RegExp(r'^T[1-6]_S[1-6]$').hasMatch('${seat['seat']}') &&
          [1, 2].contains(seat['floor']) &&
          ['16:00–18:00', '18:00–20:00', '20:00–22:00'].contains(seat['slot']),
    );
    final date = DateTime.tryParse('${seat['date']}');
    require(
      date != null &&
          date.toIso8601String().substring(0, 10) == seat['date'] &&
          date.isBefore(DateTime.now().add(const Duration(days: 31))) &&
          CafeStore.active(seat),
      'Время брони недоступно',
    );
    return seat;
  }

  Data? held(Data b) => store.bookings
      .cast<Data>()
      .where(
        (e) =>
            ['date', 'slot', 'floor', 'seat'].every((key) => e[key] == b[key]),
      )
      .firstOrNull;

  void book(Actor user, Data data) {
    require(user.role == 'guest');
    final seat = checkSeat(data);
    final current = held(seat);
    require(
      current == null || current['member'] == user.id,
      'Место уже занято. Выберите другое.',
    );
    if (current == null) {
      store.bookings.add({...seat, 'member': user.id});
      changed();
    }
  }

  void place(Actor user, Data data) {
    require(user.role == 'guest');
    final key = data['key'];
    require(key is String && RegExp(r'^[0-9a-f]{32}$').hasMatch(key));
    final same = store.orders
        .cast<Data>()
        .where((o) => o['key'] == key)
        .firstOrNull;
    if (same != null) {
      require(same['member'] == user.id);
      return;
    }
    final raw = data['lines'];
    require(raw is List && raw.isNotEmpty && raw.length <= 100);
    final lines = <Data>[];
    var sum = 0;
    for (final row in raw) {
      require(
        row is Data &&
            row['name'] is String &&
            row['name'].trim().isNotEmpty &&
            row['name'].length <= 300 &&
            row['count'] is int &&
            row['count'] > 0 &&
            row['count'] <= 100 &&
            row['price'] is int &&
            row['price'] > 0 &&
            row['price'] < 1000000,
      );
      sum += (row['count'] as int) * (row['price'] as int);
      lines.add({
        'name': row['name'],
        'count': row['count'],
        'price': row['price'],
      });
    }
    final price = data['total'];
    require(
      price is int && price > 0 && price <= sum && data['pickup'] is bool,
    );
    final seat = data['seat'] == null ? null : checkSeat(data['seat']);
    if (seat != null) {
      require(data['pickup'] == false, 'Выберите один способ получения');
      final owner = held(seat)?['member'];
      require(owner == null || owner == user.id, 'Это место уже забронировано');
      if (owner == null) store.bookings.add({...seat, 'member': user.id});
    }
    final delivery = seat == null && !data['pickup'];
    final location = delivery ? DeliveryAddress.from(data) : null;
    if (delivery) {
      require(
        location != null &&
            location.label.length >= 4 &&
            location.label.length <= 200 &&
            location.details.length <= 200,
        'Проверьте адрес и отметьте точку входа',
      );
    }
    final number = (store.data['number'] ?? 0) + 1;
    store.data['number'] = number;
    store.orders.insert(0, <String, dynamic>{
      'key': key,
      'number': number,
      'date': DateTime.now().toIso8601String(),
      'stage': 0,
      'dispatch': 0,
      'member': user.id,
      'live': true,
      'pickup': data['pickup'],
      'total': price,
      'spent': 0,
      'lines': lines,
      'seat': ?seat,
      'address': seat != null ? CafeStore.seatLabel(seat) : 'Самовывоз',
      if (location != null) ...location.fields,
    });
    changed();
  }

  void route() {
    final now = DateTime.now();
    _active.removeWhere((_, last) => now.difference(last).inSeconds > 45);
    bool edited = false;
    final loads = {for (final id in _active.keys) id: 0};
    for (final row in store.orders) {
      if (row['stage'] != 4 && loads.containsKey(row['driver'])) {
        loads[row['driver']] = loads[row['driver']]! + 1;
      }
    }
    for (final row in store.orders.reversed) {
      if (row['stage'] != 2 ||
          row['dispatch'] != 1 ||
          !CafeStore.delivery(row)) {
        continue;
      }
      if (loads.containsKey(row['driver']) || loads.isEmpty) continue;
      final id = loads.keys.reduce((a, b) => loads[a]! <= loads[b]! ? a : b);
      row['driver'] = id;
      loads[id] = loads[id]! + 1;
      edited = true;
    }
    if (edited) changed();
  }

  void advance(Actor actor, Data data) {
    final row = store.orders
        .cast<Data>()
        .where((o) => o['key'] == data['key'])
        .firstOrNull;
    if (row == null) throw const KitchenError('Заказ не найден');
    require(
      actor.role == 'kitchen' ||
          (actor.role == 'courier' && row['driver'] == actor.id),
      'Заказ недоступен',
    );
    require(
      row['stage'] == data['stage'] &&
          row['dispatch'] == data['dispatch'] &&
          store.advance(row, actor.role),
      'Заказ уже изменился',
    );
    if (row['stage'] == 4 && CafeStore.delivery(row)) {
      for (final key in ['latitude', 'longitude', 'details']) {
        row.remove(key);
      }
      row['address'] = 'Доставлено';
    }
    route();
    changed();
  }

  Data snapshot(Actor actor) {
    final orders = <Data>[];
    for (final row in store.orders.cast<Data>()) {
      if (actor.role == 'guest' && row['member'] != actor.id) continue;
      if (actor.role == 'courier' &&
          (row['driver'] != actor.id || !CafeStore.delivery(row))) {
        continue;
      }
      if (actor.role == 'kitchen' && store.nextStage(row, 'kitchen') == null) {
        continue;
      }
      if (actor.role == 'courier' && store.nextStage(row, 'courier') == null) {
        continue;
      }
      final copy = <String, dynamic>{
        for (final key in [
          'key',
          'number',
          'date',
          'stage',
          'dispatch',
          'pickup',
          'total',
          'live',
          'seat',
        ])
          if (row.containsKey(key)) key: row[key],
      };
      if (actor.role != 'guest') {
        copy['lines'] = row['lines'];
        copy['address'] = actor.role == 'kitchen' && CafeStore.delivery(row)
            ? 'Доставка'
            : row['address'];
        if (actor.role == 'courier') {
          for (final key in ['latitude', 'longitude', 'details']) {
            copy[key] = row[key];
          }
        }
      }
      orders.add(copy);
    }
    return {
      'epoch': epoch,
      'version': version,
      'orders': orders,
      if (actor.role == 'guest')
        'occupied': [
          for (final seat in store.bookings.cast<Data>())
            if (seat['member'] != actor.id && CafeStore.active(seat))
              selection(seat),
        ],
    };
  }

  Future<Data> call(Actor actor, String path, Data payload) async {
    if (actor.role == 'courier') {
      _active[actor.id] = DateTime.now();
      route();
    }
    switch (path) {
      case 'watch':
        if (payload['version'] == version && payload['epoch'] == epoch) {
          await _changed.future.timeout(
            const Duration(seconds: 10),
            onTimeout: () {},
          );
        }
        if (actor.role == 'courier') {
          route();
        }
      case 'order':
        place(actor, payload);
      case 'book':
        book(actor, payload);
      case 'advance':
        advance(actor, payload);
      default:
        throw const KitchenError('Неизвестное действие');
    }
    return snapshot(actor);
  }
}
