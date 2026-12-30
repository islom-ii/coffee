import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/services/local_order_alerts.dart';

class KitchenAlerts {
  static final _plugin = LocalOrderAlerts.plugin;
  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  static Future<void> start(String role) async {
    await LocalOrderAlerts.requestPermission();
    if (Platform.isAndroid) {
      await _android!.startForegroundService(
        id: 829001,
        title: 'FoodPoint · $role',
        body: 'Связь с кухней по Wi-Fi. Для отключения выйдите из профиля.',
        startType: AndroidServiceStartType.startNotSticky,
        foregroundServiceTypes: const {
          AndroidServiceForegroundType.foregroundServiceTypeConnectedDevice,
        },
        notificationDetails: const AndroidNotificationDetails(
          'kitchen_link',
          'Связь с кухней',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          playSound: false,
          enableVibration: false,
        ),
      );
    }
  }

  static Future<void> stop() async {
    if (Platform.isAndroid) await _android?.stopForegroundService();
  }

  static Future<void> send(int number, String text) => _plugin.show(
    id: 829100 + number,
    title: 'FoodPoint · Заказ №$number',
    body: text,
    notificationDetails: const NotificationDetails(
      macOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentSound: true,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentSound: true,
      ),
      android: AndroidNotificationDetails(
        'kitchen_live_v1',
        'Заказы по Wi-Fi',
        importance: Importance.high,
        priority: Priority.high,
        visibility: NotificationVisibility.private,
        category: AndroidNotificationCategory.status,
      ),
    ),
  );
}
