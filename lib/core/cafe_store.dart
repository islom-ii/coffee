import 'package:http/http.dart' as http;

import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth/user_session.dart';
import '../features/menu/domain/menu_availability.dart';

final cafe = CafeStore();
const demoStaff = bool.fromEnvironment(
  'FOODPOINT_DEMO_STAFF',
  defaultValue: !bool.fromEnvironment('dart.vm.product'),
);
const stages = ['В очереди', 'Готовится', 'Готов', 'В пути', 'Завершён'];
typedef Data = Map<String, dynamic>;

class CafeStore extends ChangeNotifier {
  static const useQueue =
      bool.fromEnvironment('FOODPOINT_LOCAL_QUEUE') && demoStaff;
  List<Data>? liveTickets;
  List<Data> otherSeats = [];
  Iterable<Data> get staffTickets => liveTickets ?? orders.cast<Data>();
  void refreshService() => notifyListeners();
  bool syncing = false;
  bool _pendingSync = false;
  String? syncError;
  Future<void> sync() async {
    if (!useQueue) return;
    if (syncing) {
      _pendingSync = true;
      return;
    }
    syncing = true;
    try {
      final batch = [
        for (final row in orders.where((o) => o['key'] != null).take(200))
          {
            for (final key in [
              'key',
              'date',
              'stage',
              'pickup',
              'dispatch',
              'seat',
              'total',
              'lines',
            ])
              key: row[key],
          },
      ];
      final response = await http
          .post(
            Uri.parse('http://127.0.0.1:8787/orders'),
            headers: {'Content-Type': 'application/json'},
            body: utf8.encode(jsonEncode(batch)),
          )
          .timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) throw const FormatException();
      final rows = (jsonDecode(utf8.decode(response.bodyBytes)) as List)
          .cast<Data>();
      for (final row in rows.reversed) {
        final local = orders
            .cast<Data>()
            .where((o) => o['key'] == row['key'])
            .firstOrNull;
        if (local == null) {
          orders.insert(0, {
            ...row,
            'address': row['seat'] != null
                ? seatLabel(row['seat'])
                : row['pickup']
                ? 'Самовывоз'
                : 'Доставка · адрес на устройстве гостя',
            'spent': 0,
          });
        } else {
          final before = status(local);
          local['number'] = row['number'];
          if ((local['dispatch'] ?? 0) < (row['dispatch'] ?? 0)) {
            local['dispatch'] = row['dispatch'];
          }
          if (local['stage'] < row['stage']) local['stage'] = row['stage'];
          if (before != status(local)) _record(local);
        }
      }
      syncError = null;
    } on Exception {
      syncError = 'Сервер недоступен. Изменения сохранены локально.';
    } finally {
      syncing = false;
      save();
      if (_pendingSync) {
        _pendingSync = false;
        await sync();
      }
    }
  }

  SharedPreferences? prefs;
  final _random = Random.secure();
  Data data = {};
  Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    final raw = prefs!.getString('cafe.v1');
    if (raw != null) data = jsonDecode(raw) as Data;
    stoppedMenuItems.value = Set.from(data['stopped'] ?? []);
    stoppedMenuItems.addListener(() {
      data['stopped'] = stoppedMenuItems.value.toList();
      save();
    });
  }

  void save() {
    prefs?.setString('cafe.v1', jsonEncode(data));
    notifyListeners();
  }

  String get today => DateTime.now().toIso8601String().substring(0, 10);
  Data get member {
    final key = currentUserSession.value?.accountId ?? 'guest';
    final profiles = data['profiles'] ??= <String, dynamic>{};
    return profiles[key] ??= <String, dynamic>{
      'id': 'FP-${Random.secure().nextInt(900000000) + 100000000}',
      'favorites': <String>[],
    };
  }

  List get orders => data['orders'] ??= [];
  List get bookings => data['bookings'] ??= [];
  Iterable<Data> get mine =>
      orders.cast<Data>().where((o) => o['member'] == member['id']);
  int get points => mine.fold<int>(
    0,
    (sum, o) =>
        sum +
        (o['stage'] == 4 ? (o['total'] as int) ~/ 20 : 0) -
        (o['spent'] as int),
  );
  bool get birthday =>
      member['birthday'] == today.substring(5) &&
      !mine.any(
        (o) => o['gift'] == true && o['date'].startsWith(today.substring(0, 4)),
      );
  Data get inventory => data['stock'] ??= <String, dynamic>{};
  static String seatLabel(Data b) {
    final parts = (b['seat'] as String).split('_S');
    return "${b['floor'] ?? 1} этаж · стол ${parts.first.substring(1)} · место ${parts.last}\n${b['date']} · ${b['slot']}";
  }

  static bool active(Data b) =>
      DateTime.parse("${b['date']}T${b['slot'].split('–').last}")
          .isAfter(DateTime.now());
  Iterable<Data> get reservations => bookings.cast<Data>().where(
    (b) => b['member'] == member['id'] && active(b),
  );
  bool occupied(Data b) => [...bookings, ...otherSeats].any(
    (e) =>
        e['date'] == b['date'] &&
        e['slot'] == b['slot'] &&
        (e['floor'] ?? 1) == (b['floor'] ?? 1) &&
        e['seat'] == b['seat'],
  );
  bool reserve(Data b) {
    if (!active(b) || occupied(b) || b['member'] != member['id']) return false;
    bookings.add(b);
    save();
    return true;
  }

  bool place({
    required List<Data> lines,
    required int total,
    required int spent,
    required bool pickup,
    required String address,
    String details = '',
    bool gift = false,
    Data? seat,
    double? latitude,
    double? longitude,
    List<Data>? preview,
  }) {
    final counts = <String, int>{};
    for (final l in lines) {
      final id = l['id'] as String;
      counts[id] = (counts[id] ?? 0) + (l['count'] as int);
    }
    if ((seat != null && !reservations.contains(seat)) ||
        (gift && !birthday) ||
        lines.isEmpty ||
        spent < 0 ||
        spent > points ||
        total <= 0 ||
        counts.entries.any(
          (e) =>
              e.value <= 0 ||
              stoppedMenuItems.value.contains(e.key) ||
              (inventory.containsKey(e.key) && inventory[e.key] < e.value),
        )) {
      return false;
    }
    final order = <String, dynamic>{
      'key': List.generate(
        16,
        (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join(),
      'number': orders.length + 1,
      'member': member['id'],
      'date': DateTime.now().toIso8601String(),
      'stage': 0,
      'gift': gift,
      'pickup': pickup && seat == null,
      'dispatch': 0,
      if (seat != null)
        'seat': {
          for (final k in ['date', 'slot', 'floor', 'seat']) k: seat[k],
        },
      if (!pickup && seat == null) ...{
        'details': details,
        'latitude': latitude,
        'longitude': longitude,
      },
      'address': seat != null
          ? seatLabel(seat)
          : pickup
          ? 'Самовывоз'
          : address,
      'total': total,
      'spent': spent,
      'lines': lines,
    };
    if (preview != null) {
      preview.add(order);
      return true;
    }
    commitOrder(order);
    return true;
  }

  void commitOrder(Data order) {
    if (orders.any((e) => e['key'] == order['key'])) return;
    for (final line in order['lines']) {
      final id = line['id'];
      if (inventory.containsKey(id)) inventory[id] -= line['count'];
    }
    orders.insert(0, order);
    _record(order);
    save();
    sync();
  }

  void receiveStatus(Data order, Data row) {
    if (order['stage'] == row['stage'] &&
        order['dispatch'] == row['dispatch']) {
      return;
    }
    order['stage'] = row['stage'];
    order['dispatch'] = row['dispatch'];
    if (row['stage'] == 4) order['completed'] = today;
    _record(order);
    save();
  }

  static String guestUpdate(Data o) {
    final table = o['seat'] != null;
    if (o['stage'] == 2 && !delivery(o)) {
      return table
          ? 'Ваш заказ готов! Скоро подадим к столу.'
          : 'Ваш заказ готов! Заберите его на стойке.';
    }
    return switch (status(o)) {
      'В очереди' => 'Заказ оформлен',
      'Готовится' => 'Кухня готовит ваш заказ',
      'Готов к отправке' => 'Заказ готов и ждёт курьера',
      'Заказ у курьера' => 'Курьер забрал ваш заказ',
      'В пути' => 'Курьер едет к вам',
      'Курьер прибыл' =>
        'Курьер приехал! Заберите заказ у подъезда или выйдите на улицу.',
      'Завершён' =>
        delivery(o) ? 'Заказ доставлен. Приятного аппетита!' : 'Заказ выдан',
      final text => text,
    };
  }

  void _record(Data order) {
    final updates = order['updates'] ??= <dynamic>[];
    updates.add({
      'at': DateTime.now().toIso8601String(),
      'text': guestUpdate(order),
    });
    order['unread'] = true;
  }

  bool advance(Data o, String role) {
    final next = nextStage(o, role);
    if (next == null) return false;
    if (next == 2 && o['stage'] == 2) o['dispatch'] = (o['dispatch'] ?? 0) + 1;
    if (next == 3 && o['stage'] == 3) o['dispatch'] = 4;
    o['stage'] = next;
    _record(o);
    if (next == 4) o['completed'] = today;
    save();
    sync();
    return true;
  }

  static bool delivery(Data o) => o['pickup'] == false && o['seat'] == null;
  static String status(Data o) {
    if (o['live'] == true && o['stage'] == 2 && o['dispatch'] == 2) {
      return 'Курьер принял заказ';
    }
    if (o['stage'] == 3 && o['dispatch'] == 4) return 'Курьер прибыл';
    if (o['stage'] == 2 && delivery(o)) {
      return const [
        'Готов к отправке',
        'Курьер вызван',
        'Курьер в кафе',
        'Заказ у курьера',
      ][o['dispatch'] ?? 0];
    }
    if (o['stage'] == 4 && o['seat'] != null) return 'Подано к столу';
    return stages[o['stage']];
  }

  static double progress(Data o) {
    if (!delivery(o)) return o['stage'] == 4 ? 1 : (o['stage'] + 1) / 4;
    return switch (o['stage']) {
      4 => 1,
      3 => o['dispatch'] == 4 ? .94 : .875,
      2 => (3 + (o['dispatch'] ?? 0)) / 8,
      _ => (o['stage'] + 1) / 8,
    };
  }

  int? nextStage(Data o, String role) {
    if (o['stage'] == 2) {
      if (!delivery(o)) return role == 'kitchen' ? 4 : null;
      final d = o['dispatch'] ?? 0;
      if (d == 0) return role == 'kitchen' ? 2 : null;
      return role == 'courier' ? (d < 3 ? 2 : 3) : null;
    }
    return switch ((role, o['stage'])) {
      ('kitchen', 0) => 1,
      ('kitchen', 1) => 2,
      ('courier', 3) when delivery(o) => o['dispatch'] == 4 ? 4 : 3,
      _ => null,
    };
  }

  String action(Data o) => switch (o['stage']) {
    0 => 'Начать готовить',
    1 => 'Готово',
    3 =>
      o['dispatch'] == 4
          ? 'Доставлено'
          : o['live'] == true
          ? 'Я приехал'
          : 'Я у гостя',
    2 when o['live'] == true && o['dispatch'] == 1 => 'Принять заказ',
    _ when o['seat'] != null => 'Подано к столу',
    _ when o['pickup'] == true => 'Выдать заказ',
    _ => const [
      'Позвать курьера',
      'Я пришёл',
      'Забрал заказ',
      'В путь',
    ][o['dispatch'] ?? 0],
  };
}
