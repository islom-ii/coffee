import 'package:foodpoint/core/cafe_store.dart';
import 'package:foodpoint/core/widgets/depth_motion.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;

import 'package:flutter/services.dart';
import 'package:foodpoint/features/menu/presentation/widgets/dish_artwork.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:foodpoint/features/menu/presentation/widgets/dish_studio.dart';
import 'package:foodpoint/features/menu/domain/dish_mix.dart';
import 'package:foodpoint/features/menu/domain/menu_catalog.dart';
import 'package:foodpoint/app.dart';
import 'package:foodpoint/core/auth/user_session.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    {
      final fonts =
          "${Platform.environment['FLUTTER_ROOT']!}/bin/cache/artifacts/material_fonts";
      for (final font in [
        ('Roboto', '$fonts/Roboto-Regular.ttf'),
        ('MaterialIcons', '$fonts/MaterialIcons-Regular.otf'),
      ]) {
        final loader = FontLoader(font.$1)
          ..addFont(
            Future.value(ByteData.sublistView(File(font.$2).readAsBytesSync())),
          );
        await loader.load();
      }
    }
  });
  testWidgets('Milk pours into latte and stays in the recipe', (tester) async {
    final mix = DishMix(
      menuCatalog.firstWhere((d) => d.id == 'coffee_latte'),
      [],
    )..toggle('Молоко');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 390,
              child: DishStudio(
                mix: mix,
                onChanged: () {},
                photo: const SizedBox(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    final milk = find.widgetWithText(FilterChip, 'Молоко');
    await tester.ensureVisible(milk);
    await tester.tap(milk);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 910));
    expect(mix.visible, contains('Молоко'));
    await previewIngredient(tester, 'milk');
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
    await tester.tap(milk);
    await tester.pump(const Duration(seconds: 3));
    expect(mix.visible, isNot(contains('Молоко')));
  });
  testWidgets('Camera tour finishes at the original zoom and yields to touch', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final mix = DishMix(menuCatalog.firstWhere((d) => d.id == '2'), []);
    Widget studio(bool reduced) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 800),
              disableAnimations: reduced,
            ),
            child: DishStudio(
              mix: mix,
              onChanged: () {},
              photo: const SizedBox(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(studio(false));
    await tester.pumpAndSettle();
    final macro = find.byTooltip('Макро · 180%');
    await tester.tap(macro);
    await tester.pumpAndSettle();
    expect(find.text('180%'), findsOneWidget);
    await tester.tap(macro);
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    final button = find.byTooltip('Обзор 360°');
    final model = find.byKey(const ValueKey('dish-orbit'));
    if (const bool.fromEnvironment('CAPTURE_TOUR')) {
      final target = tester.element(find.byType(DishStudio));
      await tester.runAsync(
        () => precacheImage(const AssetImage(foodAtlas), target),
      );
      await tester.runAsync(
        () => precacheImage(AssetImage(surfaceAsset(mix)!), target),
      );
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      final stage = tester.renderObject<RenderRepaintBoundary>(
        find
            .descendant(of: model, matching: find.byType(RepaintBoundary))
            .first,
      );
      for (int frame = 0; frame <= 124; frame++) {
        if (frame != 0) await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(() async {
          final image = await stage.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          await File('/private/tmp/foodpoint-tour-$frame.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
        });
      }
      await tester.pumpAndSettle();
    }
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3100));
    expect(find.text('124%'), findsOneWidget);
    expect(find.byTooltip('Остановить обзор'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 3200));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1650));
    await tester.drag(model, const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(button, findsOneWidget);
    expect(find.text('100%'), findsNothing);
    await tester.pumpWidget(studio(true));
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    expect(tester.takeException(), isNull);
  });
  test(
    'Different combinations remain separate and extras are charged once',
    () {
      final pizza = menuCatalog.first.withOffer(true);
      final mix = DishMix(pizza, []);
      mix.toggle('Колбаса');
      mix.toggle('Ананас');
      mix.toggle('Помидор');
      mix.request = 'Добавить рукколу';
      expect(mix.result(false).lineKey, isNot(pizza.lineKey));
      expect(mix.result(true).price, pizza.price + 150 + 50 + 40);
      expect(mix.result(false).option, contains('рукколу'));
      mix.toggle('Колбаса');
      mix.toggle('Ананас');
      mix.toggle('Помидор');
      mix.request = '';
      expect(mix.result(false).lineKey, pizza.lineKey);
    },
  );
  testWidgets(
    'Select pepperoni on model, replace with pineapple, zoom, rotate and add to cart',
    (tester) async {
      currentUserSession.value = const UserProfileSession(
        name: 'Test',
        phone: '+996555000000',
        role: 'guest',
      );
      await tester.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) => w is DishArtwork && w.label == 'Пепперони',
            )
            .hitTestable()
            .last,
      );
      await tester.pumpAndSettle();
      final view = find.byKey(const ValueKey('dish-orbit'));
      final center = tester.getCenter(view);
      await tester.tapAt(center - const Offset(0, 8));
      await tester.pumpAndSettle();
      expect(find.text('Заменить на'), findsOneWidget);
      final pineapple = find.text('Ананас +50');
      await tester.ensureVisible(pineapple);
      await tester.pumpAndSettle();
      await tester.tap(pineapple);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Добавлено · Ананас'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Добавлено · Ананас'), findsNothing);
      final mix = tester.widget<DishStudio>(find.byType(DishStudio)).mix;
      expect(mix.removed, contains('Колбаса'));
      expect(mix.added, contains('Ананас'));
      if (const bool.fromEnvironment('CAPTURE_INGREDIENTS')) {
        final context = tester.element(find.byType(DishStudio));
        await tester.runAsync(
          () => precacheImage(AssetImage(surfaceAsset(mix)!), context),
        );
        await tester.pumpAndSettle();
        await previewIngredient(tester, 'pineapple');
      }
      await tester.ensureVisible(view);
      await tester.pumpAndSettle();
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(view),
          scrollDelta: const Offset(0, -100),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('122%'), findsOneWidget);
      await tester.fling(view, const Offset(62, 12), 640);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Вернуть ракурс'));
      await tester.pumpAndSettle();
      expect(find.text('100%'), findsOneWidget);
      await tester.tapAt(tester.getCenter(view) - const Offset(0, 8));
      await tester.pumpAndSettle();
      expect(find.text('Убрать'), findsOneWidget);
      await tester.ensureVisible(find.text('Оставить'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Оставить'));
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byType(DishStudio),
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(field);
      await tester.enterText(field, 'Добавить рукколу');
      await tester.pumpAndSettle();
      final add = find.byIcon(Icons.add_shopping_cart);
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pump();
      expect(find.byType(CartFlight), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(CartFlight), findsNothing);
      await tester.tap(find.text('Корзина').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('убрать: Колбаса, +Ананас'), findsWidgets);
      await tester.tap(find.byTooltip('Убрать из корзины'));
      await tester.pumpAndSettle();
      expect(find.text('Корзина пока пуста'), findsOneWidget);
      await tester.tap(find.text('Вернуть'));
      await tester.pumpAndSettle();
      expect(find.textContaining('убрать: Колбаса, +Ананас'), findsWidgets);
      for (final label in [
        'Самовывоз',
        'Проверить заказ',
        'Сохранить демо-заказ',
      ]) {
        final action = find.text(label);
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        await tester.tap(action);
        await tester.pumpAndSettle();
      }
      final line = cafe.orders.single['lines'].single;
      expect(line['price'], 552);
      expect(
        line['name'],
        contains('убрать: Колбаса, +Ананас, пожелание: Добавить рукколу'),
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Render all menu categories and switch to photo', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final categories = <String>{};
    for (final dish in menuCatalog) {
      if (!categories.add(dish.categoryKey)) continue;
      final mix = DishMix(dish, []);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MediaQuery(
                data: MediaQueryData(
                  size: const Size(390, 844),
                  disableAnimations: dish.categoryKey == 'drinks',
                ),
                child: DishStudio(
                  key: ValueKey(dish.id),
                  mix: mix,
                  onChanged: () {},
                  photo: const Text('Снимок'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (dish.categoryKey != 'drinks') {
        final context = tester.element(find.byType(DishStudio));
        await tester.runAsync(
          () => precacheImage(const AssetImage(foodAtlas), context),
        );
        await tester.pumpAndSettle();
      }
      if (surfaceAsset(mix) != null) {
        final context = tester.element(find.byType(DishStudio));
        await tester.runAsync(
          () => precacheImage(AssetImage(surfaceAsset(mix)!), context),
        );
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull, reason: dish.categoryKey);
      if (const bool.fromEnvironment('CAPTURE_STUDIO')) {
        await expectLater(
          find
              .descendant(
                of: find.byKey(const ValueKey('dish-orbit')),
                matching: find.byType(RepaintBoundary),
              )
              .first,
          matchesGoldenFile('../docs/screens/studio-${dish.categoryKey}.png'),
        );
      }
      if (dish.categoryKey == 'pizza') {
        final view = find.byKey(const ValueKey('dish-orbit'));
        final boundary = find
            .descendant(of: view, matching: find.byType(RepaintBoundary))
            .first;
        final paint = find
            .descendant(of: view, matching: find.byType(CustomPaint))
            .first;
        final original = mix.result(false);
        final replay = find.text('Показать, как льётся соус');
        await tester.tap(replay);
        await tester.pump();
        double trailLength() {
          final canvas = TestRecordingCanvas();
          tester
              .widget<CustomPaint>(paint)
              .painter!
              .paint(canvas, tester.getSize(paint));
          return canvas.invocations
              .where((e) => e.invocation.memberName == #drawPath)
              .map((e) => e.invocation.positionalArguments.first as Path)
              .map(
                (path) => path
                    .computeMetrics()
                    .where((m) => !m.isClosed)
                    .fold<double>(0, (n, m) => n + m.length),
              )
              .fold<double>(0, (a, b) => a > b ? a : b);
        }

        for (final step in [('start', 240), ('pour', 980), ('end', 1420)]) {
          await tester.pump(Duration(milliseconds: step.$2));
          if (const bool.fromEnvironment('CAPTURE_STUDIO')) {
            await expectLater(
              boundary,
              matchesGoldenFile('../docs/screens/sauce-${step.$1}.png'),
            );
          }
          if (step.$1 == 'pour') {
            expect(trailLength(), greaterThan(300));
          }
          if (step.$1 == 'end') {
            expect(trailLength(), greaterThan(850));
          }
        }
        expect(mix.result(false).lineKey, original.lineKey);
        expect(mix.result(false).price, original.price);
        if (const bool.fromEnvironment('CAPTURE_POUR')) {
          await tester.tap(replay);
          await tester.pump();
          await capturePour(tester, boundary, 'pour');
        }
        final sauce = find.widgetWithText(FilterChip, 'Соус');
        await tester.ensureVisible(sauce);
        await tester.pumpAndSettle();
        await tester.tap(sauce);
        await tester.pumpAndSettle();
        expect(replay, findsNothing);
        expect(mix.visible, isNot(contains('Соус')));
        await tester.ensureVisible(sauce);
        await tester.pumpAndSettle();
        await tester.tap(sauce);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1220));
        expect(trailLength(), greaterThan(300));
        await tester.pumpAndSettle();
        expect(mix.visible, contains('Соус'));
        await tester.ensureVisible(find.text('Фото'));
        await tester.pumpAndSettle();
      }
      if (dish.categoryKey == 'burgers') {
        final model = find.byKey(const ValueKey('dish-orbit'));
        final boundary = find
            .descendant(of: model, matching: find.byType(RepaintBoundary))
            .first;
        final replay = find.text('Показать, как льётся соус');
        await tester.tap(replay);
        await tester.pump();
        if (const bool.fromEnvironment('CAPTURE_POUR')) {
          await capturePour(tester, boundary, 'melt');
        }
        await tester.pumpAndSettle();
        for (final step in [
          ('side', const Offset(96, 74)),
          ('above', const Offset(-96, -144)),
        ]) {
          final center = tester.getCenter(model);
          await tester.timedDrag(
            model,
            step.$2,
            const Duration(milliseconds: 480),
          );
          await tester.pumpAndSettle();
          expect(tester.getCenter(model), center);
          if (const bool.fromEnvironment('CAPTURE_STUDIO')) {
            await expectLater(
              boundary,
              matchesGoldenFile('../docs/screens/studio-burger-${step.$1}.png'),
            );
          }
        }
        await tester.tap(find.byTooltip('Вернуть ракурс'));
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(model) + const Offset(0, 60));
        await tester.pumpAndSettle();
        expect(find.text('Убрать'), findsOneWidget);
        await tester.tap(find.text('Убрать'));
        await tester.pumpAndSettle();
        expect(mix.removed, contains('Котлета'));
        await tester.tap(find.byTooltip('Приблизить'));
        await tester.pumpAndSettle();
        expect(find.text('118%'), findsOneWidget);
      }
      await tester.tap(find.text('Фото'));
      await tester.pumpAndSettle();
      expect(find.text('Снимок'), findsOneWidget);
    }
  });
}

Future<void> capturePour(
  WidgetTester tester,
  Finder boundary,
  String name,
) async {
  final stage = tester.renderObject<RenderRepaintBoundary>(boundary);
  for (int frame = 0; frame <= 51; frame++) {
    if (frame != 0) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.runAsync(() async {
      final image = await stage.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File('/private/tmp/foodpoint-$name-$frame.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
  }
}

Future<void> previewIngredient(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_INGREDIENTS')) return;
  final boundary = find
      .descendant(
        of: find.byKey(const ValueKey('dish-orbit')),
        matching: find.byType(RepaintBoundary),
      )
      .first;
  await expectLater(
    boundary,
    matchesGoldenFile('../docs/screens/ingredient-$name.png'),
  );
}
