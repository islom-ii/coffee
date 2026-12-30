import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:mocktail/mocktail.dart';
import 'package:foodpoint/features/cloud/domain/cafe.dart';
import 'package:foodpoint/features/cloud/data/services.dart';
import 'package:foodpoint/features/cloud/presentation/cubits.dart';
import 'package:foodpoint/features/cloud/presentation/shell.dart';
import 'package:foodpoint/app/di/injection.dart';
import 'package:foodpoint/core/result.dart';

class MockApi extends Mock implements Services {}

class MockRepo extends Mock implements CafeRepository {}

void main() {
  const capture = bool.fromEnvironment('CAPTURE');
  final fixtures =
      jsonDecode(File('functions/catalog.json').readAsStringSync()) as RowData;
  List<RowData> docs(String name) => [
    for (final e in fixtures.entries)
      if (e.key.startsWith('$name/'))
        <String, dynamic>{...e.value, 'id': e.key.split('/').last},
  ];
  final dishes = docs('dishes'), branches = docs('branches');
  final date = DateTime.utc(2026, 12, 25, 7, 30).millisecondsSinceEpoch;
  RowData order(String status, int n) => {
    'id': 'demo$n',
    'number': n,
    'type': 'delivery',
    'payment': 'cash',
    'status': status,
    'total': 690,
    'address': 'Центр · Тестовая, 15',
    'items': [
      {
        'title': 'Пепперони',
        'quantity': 1,
        'done': false,
        'modifiers': [
          {'title': '30 см'},
        ],
      },
    ],
    'statusHistory': [
      {'status': status, 'at': date},
    ],
    'scheduledAt': date + 1800000,
    'createdAt': date,
    'acceptedAt': DateTime.now().millisecondsSinceEpoch - 360000,
    'comment': 'Без лука',
    'persons': 2,
  };
  final user = <String, dynamic>{
    'role': 'guest',
    'bonusBalance': 245,
    'totalSpent': 23700,
    'loyaltyLevel': 'Silver',
  };
  setUpAll(() async {
    final services = MockApi(), repo = MockRepo();
    di.registerSingleton<Services>(services);
    di.registerSingleton(WatchFeed(repo));
    when(() => services.uid).thenReturn('guest');
    when(() => services.branch).thenReturn('osh_center');
    when(() => services.collection(any()))
        .thenAnswer((i) => Stream.value(docs(i.positionalArguments.first)));
    when(() => services.getDoc('branches/osh_center'))
        .thenAnswer((_) async => branches.first);
    when(() => services.locks(any())).thenAnswer((_) => Stream.value([]));
    when(() => repo.watch(any(), any(), any(), any())).thenAnswer((i) {
      final name = i.positionalArguments[0], role = i.positionalArguments[2];
      return Stream.value(
        Success<List<RowData>>(switch (name) {
          'orders' =>
            role == 'kitchen'
                ? [
                    order('accepted', 27),
                    order('cooking', 28),
                    order('ready', 29),
                  ]
                : [order('ready', 28), order('completed', 26)],
          'bonusHistory' => [
            {'amount': 34, 'createdAt': date},
          ],
          _ => docs(name),
        }),
      );
    });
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
  tearDownAll(() => di.reset());
  for (final w in [360, 430]) {
    testWidgets('Cloud screens at $w', (tester) async {
      tester.view.physicalSize = Size(w.toDouble(), w == 360 ? 640 : 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final basket = BasketCubit()
        ..change(dishes.first, [
          {'id': 's25', 'title': '25 см', 'price': 0},
        ], 1);
      addTearDown(basket.close);
      for (final pair in <(String, Widget)>[
        ('access', const Login()),
        ('branches', Branches(onSelect: (_) async {})),
        ('menu', const Menu('osh_center')),
        ('dish', Detail(dishes.first, 'osh_center')),
        ('cart', Cart('osh_center', user)),
        ('booking', const Bookings('osh_center', 'guest')),
        ('orders', const Orders('osh_center', 'guest')),
        ('loyalty', Rewards(user)),
        ('admin', const Orders('osh_center', 'admin')),
        ('kitchen', const Orders('osh_center', 'kitchen')),
        ('courier', const Orders('osh_center', 'courier')),
      ]) {
        if (capture && w == 430) {
          tester.view.physicalSize = pair.$1 == 'kitchen'
              ? const Size(1100, 680)
              : const Size(430, 932);
        }
        final key = GlobalKey();
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => BlocProvider.value(
              value: basket,
              child: RepaintBoundary(
                key: key,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: ThemeData(
                    colorScheme: ColorScheme.fromSeed(
                      seedColor: const Color(0xff8e622d),
                      brightness: Brightness.dark,
                    ),
                    fontFamily: 'Roboto',
                  ),
                  home: Scaffold(body: pair.$2),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        if (pair.$1 == 'dish') {
          expect(find.text('Блюдо в 3D'), findsOneWidget);
          expect(find.text('Все добавки'), findsNothing);
        }
        if (pair.$1 == 'booking') {
          await tester.tap(find.text('10:00').first);
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: pair.$1);
        if (capture && w == 430) {
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 180));
          });
          await tester.pump();
          await expectLater(
            find.byKey(key),
            matchesGoldenFile('../docs/screens/${pair.$1}.png'),
          );
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
