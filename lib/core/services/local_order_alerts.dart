import 'dart:async';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';

import '../cafe_store.dart';

// For the single-device walkthrough only. Cloud orders use FCM instead.
class LocalOrderAlerts {
  static const _key = 'foodpoint.local.orderAlerts';
  static final plugin = FlutterLocalNotificationsPlugin();
  static final enabled = ValueNotifier<bool>(false);
  static bool get supported => Platform.isIOS || Platform.isAndroid;
  static Future<void>? _init;
  static Future<void> _configure() async {
    await plugin.initialize(
      settings: const InitializationSettings(
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  static Future<void> requestPermission() async {
    await (_init ??= _configure());
    final ok = Platform.isMacOS
        ? await plugin
              .resolvePlatformSpecificImplementation<
                MacOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true)
        : Platform.isIOS
        ? await plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true)
        : await plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission();
    if (ok != true) throw StateError('Permission not granted');
  }

  static Future<void> toggle(bool value) async {
    if (!supported) return;
    if (value) {
      await requestPermission();
    }
    await cafe.prefs?.setBool(_key, value);
    enabled.value = value;
    if (!value && _init != null) await plugin.cancelAll();
  }

  static String? message(Data order) {
    final stage = order['stage'], dispatch = order['dispatch'] ?? 0;
    if (stage == 0) return 'Кухня · новый заказ';
    if (stage == 2 && dispatch == 0) return CafeStore.guestUpdate(order);
    if (stage == 2 && dispatch == 1) return 'Курьер · новый вызов на доставку';
    if (stage == 3 && dispatch == 4) return 'Курьер прибыл';
    return null;
  }

  static void attach() {
    if (!supported) return;
    enabled.value = cafe.prefs?.getBool(_key) ?? false;
    final seen = <String, String>{};
    void update({bool initial = false}) {
      for (final order in cafe.orders.cast<Data>()) {
        final key = order['key'];
        if (key is! String) continue;
        final state = "${order['stage']}/${order['dispatch']}";
        if (seen[key] == state) continue;
        seen[key] = state;
        final text = message(order);
        if (!initial && enabled.value && text != null) {
          unawaited(_show(key, order['number'], text));
        }
      }
    }

    update(initial: true);
    cafe.addListener(() => update());
  }

  static Future<void> _show(String key, dynamic number, String text) async {
    try {
      await (_init ??= _configure());
      if (!enabled.value) return;
      await plugin.show(
        id: key.hashCode & 0x7fffffff,
        title: 'FoodPoint · демо №$number',
        body: text,
        notificationDetails: const NotificationDetails(
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentSound: true,
          ),
          android: AndroidNotificationDetails(
            'demo_orders',
            'Демо-заказы',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {
      debugPrint('Local notifications unavailable');
    }
  }
}

class DemoAlertSetting extends StatelessWidget {
  const DemoAlertSetting({super.key});
  @override
  Widget build(BuildContext context) {
    if (!LocalOrderAlerts.supported) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: LocalOrderAlerts.enabled,
      builder: (context, value, _) => SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const Text('Уведомления на устройстве'),
        subtitle: const Text(
          'Демо всех ролей на этом телефоне. Без отправки на другие устройства.',
        ),
        value: value,
        onChanged: (v) async {
          try {
            await LocalOrderAlerts.toggle(v);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Разрешите уведомления FoodPoint в настройках телефона.',
                  ),
                ),
              );
            }
          }
        },
      ),
    );
  }
}
