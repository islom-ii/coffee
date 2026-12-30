import 'package:foodpoint/core/widgets/winter_snow_background.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:foodpoint/core/widgets/depth_motion.dart';
import 'package:foodpoint/core/auth/user_session.dart';
import 'package:foodpoint/app.dart';

void main() {
  testWidgets('Dish snow accumulates before melting', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WinterSnowBackground(
          child: Center(
            child: SizedBox(
              width: 160,
              height: 240,
              child: SnowTrim(dish: true, child: SizedBox.expand()),
            ),
          ),
        ),
      ),
    );
    final trim = find.descendant(
      of: find.byType(SnowTrim),
      matching: find.byType(CustomPaint),
    );
    double depth() {
      final canvas = TestRecordingCanvas();
      tester
          .widget<CustomPaint>(trim)
          .painter!
          .paint(canvas, tester.getSize(trim));
      final ridge = canvas.invocations.firstWhere(
        (call) => call.invocation.memberName == #drawPath,
      );
      return (ridge.invocation.positionalArguments.first as Path)
          .getBounds()
          .height;
    }

    await tester.pump();
    final start = depth();
    await tester.pump(const Duration(seconds: 8));
    final peak = depth();
    expect(peak, greaterThan(start));
    expect(peak, greaterThan(7));
    await tester.pump(const Duration(seconds: 4));
    expect(depth(), lessThan(peak / 2));
  });

  testWidgets('Touch tilts the surface and release restores it', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(),
        child: DepthSurface(child: SizedBox.expand()),
      ),
    );
    double tilt() => tester
        .widget<Transform>(find.byType(Transform).first)
        .transform
        .entry(2, 0);
    final touch = await tester.startGesture(const Offset(32, 40));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 170));
    expect(tilt().abs(), greaterThan(.01));
    await touch.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 340));
    expect(tilt(), closeTo(0, .001));
  });
  testWidgets('Fast taps produce separate flights and clean up', (
    tester,
  ) async {
    currentUserSession.value = const UserProfileSession(
      name: 'Test',
      phone: '+996555000000',
    );
    await tester.pumpWidget(const FoodPointApp());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.ensureVisible(find.byTooltip('В корзину').first);
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.byWidgetPredicate((w) => w is SnowTrim && w.dish),
      findsWidgets,
    );
    final add = find.byTooltip('В корзину').hitTestable().first;
    for (int i = 0; i < 3; i++) {
      await tester.tap(add);
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(CartFlight), findsNWidgets(3));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byType(CartFlight), findsNothing);
    expect(find.text('3'), findsWidgets);
    final minus = find.byTooltip('Уменьшить количество').hitTestable().first;
    for (final count in [2, 1, 0]) {
      await tester.tap(minus);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      if (count > 0) expect(find.text('$count'), findsWidgets);
    }
    expect(find.byTooltip('Уменьшить количество'), findsNothing);
    await tester.tap(find.text('Корзина').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Корзина пока пуста'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Reduced motion keeps the card stationary', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: DepthEntrance(child: DepthSurface(child: SizedBox.expand())),
      ),
    );
    final gesture = await tester.startGesture(const Offset(40, 80));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isFalse);
    await gesture.up();
  });
}
