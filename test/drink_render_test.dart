import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:foodpoint/features/menu/presentation/widgets/dish_studio.dart';
import 'package:foodpoint/features/menu/domain/dish_mix.dart';
import 'package:foodpoint/features/menu/domain/drinks.dart';

void main() {
  test('Russian brand names find the matching drink families', () {
    for (final e in {
      'кола': 'cola',
      'пепси': 'pepsi',
      'фанта': 'fanta',
      'спрайт': 'sprite',
    }.entries) {
      expect(
        drinkMenu.where((d) => d.matchesQuery(e.key)).map((d) => d.id),
        unorderedEquals(
          drinkMenu.where((d) => d.id.startsWith(e.value)).map((d) => d.id),
        ),
      );
    }
  });

  testWidgets('Ice drops, floats in coffee and can be removed', (tester) async {
    final mix = DishMix(drinkMenu.firstWhere((d) => d.id == 'cappuccino'), []);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DishStudio(
              mix: mix,
              onChanged: () {},
              photo: const SizedBox(),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final ice = find.text('Лёд +15');
    final view = find.byKey(const ValueKey('dish-orbit'));
    final paint = find
        .descendant(of: view, matching: find.byType(CustomPaint))
        .first;
    List<Offset> icePositions() {
      final canvas = TestRecordingCanvas();
      tester
          .widget<CustomPaint>(paint)
          .painter!
          .paint(canvas, tester.getSize(paint));
      return canvas.invocations
          .where((i) => i.invocation.memberName == #drawLine)
          .map((i) => i.invocation.positionalArguments.first as Offset)
          .toList();
    }

    expect(icePositions(), isEmpty);
    await tester.ensureVisible(ice);
    await tester.pump();
    await tester.tap(ice);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final falling = icePositions();
    expect(falling, hasLength(5));
    await tester.pump(const Duration(milliseconds: 1100));
    final floating = icePositions();
    expect(floating, hasLength(5));
    expect(floating.first.dy, greaterThan(falling.first.dy));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(icePositions(), isNot(equals(floating)));
    expect(mix.result(false).price, mix.dish.price + 15);
    await tester.ensureVisible(ice);
    await tester.pump();
    await tester.tap(ice);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(icePositions(), isEmpty);
    expect(mix.result(false).price, mix.dish.price);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Every drink renders, with optional menu asset export', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final dish in drinkMenu) {
      final mix = DishMix(dish, []);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MediaQuery(
                data: const MediaQueryData(
                  size: Size(420, 930),
                  disableAnimations: true,
                ),
                child: DishStudio(
                  key: ValueKey(dish.id),
                  mix: mix,
                  onChanged: () {},
                  photo: const SizedBox(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: dish.id);
      if (const bool.fromEnvironment('EXPORT_DRINKS')) {
        await expectLater(
          find
              .descendant(
                of: find.byKey(const ValueKey('dish-orbit')),
                matching: find.byType(RepaintBoundary),
              )
              .first,
          matchesGoldenFile('../${dish.photoAsset}'),
        );
      }
    }
  });
}
