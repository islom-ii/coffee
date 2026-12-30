import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/features/cloud/domain/cafe.dart';

void main() {
  test('Guest alert is sent once per status, not for old orders or edits', () {
    final feed = GuestChanges();
    RowData row(String status) => {
      'id': 'a',
      'number': 14,
      'status': status,
      'type': 'delivery',
    };
    expect(feed.update([row('accepted')]), isEmpty);
    for (final status in [
      'cooking',
      'ready',
      'pickedUp',
      'onTheWay',
      'arrived',
      'completed',
    ]) {
      final data = row(status);
      expect(feed.update([data]).single, data);
      expect(
        feed.update([
          {...data, 'courier': 'Test'},
        ]),
        isEmpty,
      );
    }
    expect(guestNotice(row('arrived')), contains('уже у вас'));
    expect(
      guestNotice({...row('ready'), 'type': 'dineIn', 'tableNo': 6}),
      contains('столу №6'),
    );
    expect(
      guestNotice({...row('ready'), 'type': 'pickup'}),
      contains('стойке'),
    );
  });
}
