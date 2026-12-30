import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:foodpoint/features/bookings/presentation/pages/cafe_seat_map_booking_page.dart';

void main() {
  Future<void> open(WidgetTester tester, {bool inPageView = false}) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: inPageView
            ? Scaffold(
                body: Padding(
                  padding: const EdgeInsets.only(bottom: 90),
                  child: PageView(
                    controller: PageController(initialPage: 3),
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (var i = 0; i < 3; i++) const SizedBox.shrink(),
                      const CafeSeatMapBookingPage(),
                    ],
                  ),
                ),
                bottomNavigationBar: const SizedBox(height: 90),
              )
            : const CafeSeatMapBookingPage(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('booking plan keeps available seat targets tappable', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('3D'), findsNothing);
    expect(find.text('Схема'), findsNothing);
    expect(find.byType(FlutterMap), findsNothing);
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(find.byType(Slider), findsNothing);
    final seat = find.byTooltip('Стол T2 · место 2 · Свободен');
    await tester.ensureVisible(seat);
    await tester.tap(seat);
    await tester.pump();
    expect(find.textContaining('стол 2 · место 2'), findsOneWidget);
  });

  testWidgets('booking plan keeps taps inside a page view', (tester) async {
    await open(tester, inPageView: true);
    expect(find.text('3D'), findsNothing);
    expect(find.text('Схема'), findsNothing);
    expect(find.byType(FlutterMap), findsNothing);
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(find.byType(Slider), findsNothing);
    final seat = find.byTooltip('Стол T2 · место 2 · Свободен');
    await tester.ensureVisible(seat);
    await tester.tap(seat);
    await tester.pump();
    expect(find.textContaining('стол 2 · место 2'), findsOneWidget);
  });
}
