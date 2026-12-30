import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/user_session.dart';
import '../../core/cafe_store.dart';
import 'kitchen_client.dart';
import 'kitchen_alerts.dart';
import 'profile_host.dart';
import 'profile_queue.dart';

final service = ProfileOrders();

class ProfileOrders extends ChangeNotifier {
  static const storage = 'foodpoint.restaurant.v1';
  static const offline =
      'Нет связи с кафе. Откройте FoodPoint на Mac и проверьте общую сеть Wi-Fi.';
  bool enabled = false, online = false, notifications = false;
  bool get phone => Platform.isIOS || Platform.isAndroid;
  bool get staffRemote => enabled && phone;
  ProfileHost? host;
  KitchenClient? client;
  KitchenClient? _staff;
  int generation = 0, version = -1;
  String epoch = '';
  Actor? user;
  String? fault;
  String? _guestKey;
  String? _staffToken;
  final _changing = <String>{};
  final notice = ValueNotifier<String?>(null);
  final seats = ValueNotifier<int>(0);
  bool get guest => enabled && user?.role == 'guest';

  Future<void> start(
    Future<UserProfileSession> Function(String, String) verify,
  ) async {
    if (!phone && !Platform.isMacOS) return;
    enabled = true;
    if (Platform.isMacOS) {
      final raw = cafe.prefs!.getString(storage);
      final queue = ProfileQueue(
        saved: raw == null ? null : jsonDecode(raw),
        persist: (data) {
          cafe.prefs!.setString(storage, jsonEncode(data));
        },
      );
      host = ProfileHost(queue, verify);
      try {
        await host!.start();
      } catch (e) {
        fault = 'Не удалось запустить связь с телефонами. Закройте вторую копию FoodPoint и откройте приложение снова.';
        debugPrint('Kitchen host: ${e.runtimeType}');
      }
    }
    currentUserSession.addListener(session);
    session();
  }

  Future<KitchenClient> locate() async {
    String? discovered;
    try {
      discovered = await localChannel
          .invokeMethod<String>('findKitchen')
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
    final address =
        discovered ?? cafe.prefs?.getString('kitchen.lastIP') ?? '192.168.1.14';
    return KitchenClient(address, servicePort: kitchenPort);
  }

  Future<UserProfileSession> staffLogin(String id, String password) async {
    final link = await locate();
    try {
      final data = await link.call('profile', {
        'login': id,
        'password': password,
      });
      if (!['kitchen', 'courier'].contains(data['role'])) {
        throw const KitchenError('Доступ закрыт');
      }
      _staff = link;
      _staffToken = data['token'];
      cafe.prefs?.setString('kitchen.lastIP', link.host);
      return UserProfileSession(
        name: data['name'],
        login: data['login'],
        phone: data['phone'],
        role: data['role'],
      );
    } on KitchenError catch (e) {
      link.close();
      throw e.message;
    } catch (_) {
      link.close();
      throw offline;
    }
  }

  Future<void> end(KitchenClient link) async {
    try {
      await link.call('logout', {});
    } catch (_) {
    } finally {
      link.close();
    }
  }

  void session() {
    final profile = currentUserSession.value;
    if (profile != null &&
        user?.role == profile.role &&
        user?.id == profile.accountId) {
      return;
    }
    final gen = ++generation;
    if (client != null) unawaited(end(client!));
    if (notifications) unawaited(KitchenAlerts.stop().catchError((_) {}));
    client = null;
    online = false;
    notifications = false;
    notice.value = null;
    user = null;
    _guestKey = null;
    version = -1;
    epoch = '';
    _changing.clear();
    cafe.liveTickets = null;
    cafe.otherSeats = [];
    if (profile == null) _staffToken = null;
    if (profile == null || profile.role == 'admin') {
      notifyListeners();
      return;
    }
    user = (role: profile.role, id: profile.accountId);
    if (profile.role != 'guest') {
      cafe.liveTickets = [];
      client = _staff;
      _staff = null;
    }
    if (phone) fault = null;
    notifyListeners();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (gen == generation) {
        unawaited(enableAlerts(gen));
        unawaited(listen(gen));
      }
    });
  }

  Future<void> enableAlerts(int gen) async {
    final role = user?.role;
    if (role == null) return;
    try {
      await KitchenAlerts.start(
        {'courier': 'Курьер', 'guest': 'Гость', 'kitchen': 'Кухня'}[role]!,
      );
      if (gen != generation) {
        await KitchenAlerts.stop();
        return;
      }
      notifications = true;
    } catch (_) {
      notifications = false;
    }
    notifyListeners();
  }

  Future<void> notify(Data order, String text) async {
    notice.value = "№ ${order['number']} · $text";
    if (!notifications) {
      if (Platform.isMacOS) await SystemSound.play(SystemSoundType.alert);
      return;
    }
    try {
      await KitchenAlerts.send(order['number'], text);
    } catch (_) {
      notifications = false;
      notifyListeners();
    }
  }

  Future<void> connect(int gen) async {
    final link = await locate();
    if (gen != generation) {
      link.close();
      return;
    }
    try {
      if (guest) {
        const storage = FlutterSecureStorage();
        final key = "foodpoint.restaurant.guest.${cafe.member['id']}";
        if (_guestKey == null) {
          String? value;
          try {
            value = await storage.read(key: key);
          } catch (_) {}
          if (value == null) {
            value = randomToken();
            try {
              await storage.write(key: key, value: value);
            } catch (_) {}
          }
          if (gen != generation) {
            link.close();
            return;
          }
          _guestKey = value;
        }
        await link.call('profile', {'guest': _guestKey});
      } else {
        if (_staffToken == null) {
          throw const KitchenError('Войдите в профиль сотрудника заново', true);
        }
        link.resume(_staffToken!);
      }
      if (gen != generation) {
        link.close();
        return;
      }
      client = link;
      cafe.prefs?.setString('kitchen.lastIP', link.host);
    } catch (_) {
      link.close();
      rethrow;
    }
  }

  Future<Data> send(String path, Data data) async {
    if (host != null) return host!.queue.call(user!, path, data);
    if (client == null) throw const KitchenError(offline);
    return client!.call(path, data);
  }

  Future<void> listen(int gen) async {
    while (gen == generation) {
      try {
        if (phone && client == null) await connect(gen);
        if (gen != generation) return;
        final result = await send('watch', {
          'epoch': epoch,
          'version': version,
        });
        if (gen != generation) return;
        apply(result);
      } catch (error) {
        if (gen != generation) return;
        online = false;
        client?.close();
        client = null;
        if (error is KitchenError && error.expired) {
          if (!guest) {
            fault = error.message;
            notifyListeners();
            return;
          }
        }
        notifyListeners();
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  void apply(Data state) {
    if (state['epoch'] == epoch && state['version'] < version) return;
    if (state['epoch'] == epoch && state['version'] == version && online) {
      return;
    }
    version = state['version'];
    epoch = state['epoch'];
    online = true;
    final rows = (state['orders'] as List).cast<Data>();
    if (guest) {
      final occupied = (state['occupied'] as List).cast<Data>();
      if (jsonEncode(occupied) != jsonEncode(cafe.otherSeats)) {
        cafe.otherSeats = occupied;
        seats.value++;
      }
      for (final row in rows) {
        final local = cafe.mine
            .where((e) => e['key'] == row['key'])
            .firstOrNull;
        if (local != null &&
            (row['stage'] != local['stage'] ||
                row['dispatch'] != local['dispatch'])) {
          cafe.receiveStatus(local, row);
          unawaited(notify(local, CafeStore.guestUpdate(local)));
        }
      }
    } else {
      final seen = cafe.staffTickets.map((o) => o['key']).toSet();
      cafe.liveTickets = rows;
      cafe.refreshService();
      for (final o in rows.reversed) {
        if (seen.contains(o['key'])) continue;
        if (user?.role == 'kitchen' && o['stage'] == 0) {
          unawaited(notify(o, "Новый заказ · ${o['address']}"));
        } else if (user?.role == 'courier' && o['dispatch'] == 1) {
          unawaited(notify(o, "Новая доставка · ${o['address']}"));
        }
      }
    }
    notifyListeners();
  }

  Future<Data> command(String path, Data data) async {
    if (!online) throw const KitchenError(offline);
    final gen = generation;
    try {
      final result = await send(path, data);
      if (gen != generation) throw const KitchenError('Профиль изменился');
      apply(result);
      return result;
    } on KitchenError {
      rethrow;
    } catch (_) {
      throw const KitchenError(offline);
    }
  }

  Future<void> book(Data seat) async {
    await command('book', ProfileQueue.selection(seat));
  }

  Future<void> submit(Data order) async {
    final payload = <String, dynamic>{
      for (final k in [
        'key',
        'seat',
        'lines',
        'total',
        'pickup',
        'address',
        'latitude',
        'longitude',
        'details',
      ])
        if (order.containsKey(k)) k: order[k],
    };
    final response = await command('order', payload);
    final row = (response['orders'] as List).firstWhere(
      (e) => e['key'] == order['key'],
    );
    order.addAll({'number': row['number'], 'live': true});
    cafe.commitOrder(order);
    cafe.receiveStatus(order, row);
  }

  Future<void> advance(Data row) async {
    final String key = row['key'];
    if (!_changing.add(key)) return;
    try {
      await command('advance', {
        'key': key,
        'stage': row['stage'],
        'dispatch': row['dispatch'],
      });
    } finally {
      _changing.remove(key);
    }
  }
}

class ConnectionLabel extends StatelessWidget {
  const ConnectionLabel({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      if (!service.enabled || service.user == null) {
        return const SizedBox.shrink();
      }
      final ready = service.online && service.fault == null;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              ready ? Icons.check_circle_outline : Icons.cloud_off_outlined,
              color: ready ? Colors.green : Colors.orange,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                service.fault ??
                    (ready ? 'Кафе на связи' : 'Ищем кафе в сети Wi-Fi…'),
              ),
            ),
            if (!service.notifications)
              IconButton(
                tooltip: 'Включить уведомления',
                icon: const Icon(Icons.notifications_off_outlined),
                onPressed: () async {
                  await service.enableAlerts(service.generation);
                  if (context.mounted && !service.notifications) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Разрешите уведомления FoodPoint в настройках.',
                        ),
                      ),
                    );
                  }
                },
              ),
          ],
        ),
      );
    },
  );
}
