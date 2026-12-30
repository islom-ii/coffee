import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/features/lan/cafe_wifi_page.dart';
import 'package:foodpoint/features/lan/kitchen_client.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Only a private LAN IPv4 address can be used for a paired kitchen', () {
    for (final address in [
      '127.0.0.1',
      '::1',
      '172.32.1.4',
      '192.168.4.3:8790',
      '1.1.1.1',
      '10.0.0.1/',
      'https://example.org',
      '0.0.0.0',
    ]) {
      expect(KitchenClient.isPrivate(address), isFalse);
    }
    for (final address in ['192.168.1.14', '172.20.10.2', '10.1.1.3']) {
      expect(KitchenClient.isPrivate(address), isTrue);
    }
  });
  test(
    'New order, readiness, courier call and table service stay separate',
    () {
      final row = <String, dynamic>{'mode': 'delivery', 'stage': 0};
      expect(ticketAlert('kitchen', row, null), contains('Новый заказ'));
      expect(ticketAlert('courier', row, null), contains('Новая доставка'));
      expect(ticketAlert('courier', row, 0), isNull);
      row['stage'] = 2;
      expect(ticketAlert('guest', row, 1), contains('готов'));
      expect(ticketAlert('courier', row, 1), isNull);
      row['stage'] = 3;
      expect(ticketAlert('courier', row, 2), contains('вызывает'));
      row.addAll({'mode': 'table', 'stage': 0, 'seat': 17});
      expect(ticketAlert('courier', row, null), isNull);
      expect(ticketAlert('kitchen', row, null), contains('Стол 5 · место 1'));
      row['stage'] = 2;
      expect(ticketAlert('guest', row, 1), contains('к столу'));
      row['stage'] = 7;
      expect(ticketAlert('guest', row, 2), equals('Подано к столу'));
    },
  );
  testWidgets(
    'Wi-Fi pairing fits a small phone and prompts before contacting the Mac',
    (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: CafeWifiPage()));
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNWidgets(2));
      await t.scrollUntilVisible(
        find.text('Подключиться'),
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Подключиться'));
      await t.pumpAndSettle();
      expect(find.textContaining('Введите 6 цифр'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
