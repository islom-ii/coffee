import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:foodpoint/app/di/injection.dart';
import 'package:foodpoint/core/services/local_order_alerts.dart';
import 'package:foodpoint/core/widgets/foodpoint_osm_map.dart';
import 'package:foodpoint/features/cloud/data/services.dart';
import 'package:foodpoint/features/cloud/domain/cafe.dart';
import 'package:foodpoint/features/cloud/presentation/shell.dart';
import 'package:foodpoint/features/profile/domain/delivery_address.dart';
import 'package:foodpoint/features/profile/presentation/pages/guest_delivery_address_page.dart';

class FakeApi extends Mock implements Services {}

void main() {
  final api = FakeApi();
  setUpAll(() => di.registerSingleton<Services>(api));
  tearDownAll(() => di.reset());
  final now = DateTime.now().millisecondsSinceEpoch;
  RowData ticket(String status) => {
    'id': 'demo',
    'number': 17,
    'type': 'delivery',
    'createdAt': now,
    'scheduledAt': now,
    'persons': 1,
    'payment': 'cash',
    'total': 150,
    'comment': '',
    'status': status,
    'items': [
      {'title': 'Суп', 'quantity': 1, 'modifiers': [], 'done': false},
    ],
  };
  test('Delivery pin and demo notifications', () {
    expect(readPoint({'latitude': double.nan, 'longitude': 72}), isNull);
    expect(readPoint({'latitude': 0, 'longitude': 0}), isNull);
    expect(DeliveryAddress.from({'label': 'Без метки'}), isNull);
    expect(LocalOrderAlerts.message({'stage': 0}), contains('Кухня'));
    expect(
      LocalOrderAlerts.message({'stage': 2, 'pickup': true}),
      contains('стойке'),
    );
    expect(
      LocalOrderAlerts.message({'stage': 2, 'pickup': false, 'dispatch': 1}),
      contains('вызов'),
    );
    expect(
      LocalOrderAlerts.message({'stage': 2, 'pickup': false, 'dispatch': 2}),
      isNull,
    );
  });
  testWidgets(
    'Changing the street invalidates the pin. Guest and courier see the confirmed point',
    (t) async {
      t.view.physicalSize = const Size(390, 932);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const fixture = DeliveryAddress(
        label: 'Улица А, 1',
        latitude: 40.51,
        longitude: 72.801,
      );
      DeliveryAddress? result;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GuestDeliveryAddressPage(
              local: false,
              initial: fixture,
              onAddressSelected: (d) => result = d,
            ),
          ),
        ),
      );
      expect(find.textContaining('40.510000'), findsOneWidget);
      await t.enterText(find.byType(TextField).first, 'Улица Б, 16');
      await t.tap(find.text('Подтвердить адрес'));
      await t.pump();
      expect(result, isNull);
      final map = t.widget<FoodPointOsmMap>(find.byType(FoodPointOsmMap));
      expect(map.customerPoint, isNull);
      map.onTapMap!(oshCenter);
      await t.pump();
      await t.enterText(find.byType(TextField).last, 'Этаж 3');
      await t.tap(find.text('Подтвердить адрес'));
      await t.pump();
      expect(result!.point, oshCenter);
      expect(result!.label, 'Улица Б, 16');
      expect(currentDeliveryAddress.value, unsetAddress);
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: ListView(
              children: [
                Ticket({...ticket('ready'), ...result!.fields}, 'courier'),
              ],
            ),
          ),
        ),
      );
      await t.pump();
      expect(find.text('Этаж 3'), findsOneWidget);
      await t.tap(find.text('Маршрут на карте'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(
        t.widget<FoodPointOsmMap>(find.byType(FoodPointOsmMap)).customerPoint,
        oshCenter,
      );
      expect(find.text('Открыть навигатор'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Kitchen receives a redacted new order and can start without admin',
    (t) async {
      when(() => api.run('move', any())).thenAnswer((_) async => 'ok');
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(children: [Ticket(ticket('new'), 'kitchen')]),
          ),
        ),
      );
      await t.pump();
      await t.tap(find.text('Начать готовить'));
      await t.pump();
      verify(
        () => api.run('move', {'id': 'demo', 'to': 'cooking', 'reason': ''}),
      ).called(1);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(children: [Ticket(ticket('cooking'), 'kitchen')]),
          ),
        ),
      );
      expect(find.text('Готово · позвать курьера'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
