import 'dart:convert';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:foodpoint/features/menu/domain/menu_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/core/base/feed.dart';
import 'package:foodpoint/core/result.dart';
import 'package:foodpoint/features/cloud/data/firebase_repository.dart';
import 'package:foodpoint/features/cloud/domain/cafe.dart';
import 'package:foodpoint/features/cloud/presentation/cubits.dart';
import 'package:mocktail/mocktail.dart';

class Repo extends Mock implements CafeRepository {}

void main() {
  const dish = {'id': '1', 'price': 500};
  const cheese = {'id': 'cheese', 'price': 60},
      bacon = {'id': 'bacon', 'price': 90};
  final repo = Repo();
  test(
    'Branch QR',
    () => expect(
      ParseTableCode()('{"branchId":"osh","tableNo":4}', 'osh', [4]),
      4,
    ),
  );
  test(
    'QR from different branch',
    () => expect(
      ParseTableCode()('{"branchId":"b","tableNo":4}', 'a', [4]),
      isNull,
    ),
  );
  test(
    'Unreadable QR',
    () => expect(ParseTableCode()('foo', 'a', [1]), isNull),
  );
  test('Bonus cap', () => expect(OrderTotal().used(1000, 200, 500), 240));
  test(
    'Delivery excluded from bonus redemption',
    () => expect(OrderTotal()(1000, 100, 0, 9999), 800),
  );
  test(
    'Open time inclusive',
    () => expect(
      BranchOpen()({
        'openAt': '10:00',
        'closeAt': '22:00',
      }, DateTime.utc(2026, 1, 1, 10)),
      true,
    ),
  );
  test(
    'Close time exclusive',
    () => expect(
      BranchOpen()({
        'openAt': '10:00',
        'closeAt': '22:00',
      }, DateTime.utc(2026, 1, 1, 22)),
      false,
    ),
  );
  test(
    'Half hour booking slots',
    () => expect(
      Slots()(DateTime.utc(2026), '10:00', '22:00', inclusive: true),
      hasLength(25),
    ),
  );
  test('Gold threshold', () => expect(LoyaltyLevel.forSpend(50000).rate, 10));
  test('Silver threshold', () => expect(LoyaltyLevel.forSpend(20000).rate, 7));
  test(
    'Firestore identifier wins',
    () => expect(const DocumentDto('a', {'id': 'b'}).toEntity()['id'], 'a'),
  );
  test(
    'Full price per unit',
    () => expect(const BasketLine(dish, [cheese, bacon], 2).unit, 650),
  );
  test('Create order delegates once', () async {
    when(() => repo.send('order', any()))
        .thenAnswer((_) async => const Success('abc'));
    expect(await CreateOrderUseCase(repo)({}), isA<Success<String>>());
    verify(() => repo.send('order', any())).called(1);
  });
  test('Demo seed references actual files', () {
    final data =
        jsonDecode(File('functions/catalog.json').readAsStringSync()) as Map;
    final dishes = data.entries.where((e) => e.key.startsWith('dishes/'));
    expect(
      dishes.map((e) => e.key),
      unorderedEquals(menuCatalog.map((dish) => 'dishes/${dish.id}')),
    );
    for (final e in dishes) {
      expect(File(e.value['asset']).existsSync(), true);
    }
  });
  blocTest<BasketCubit, List<BasketLine>>(
    'Two modifier sets',
    build: BasketCubit.new,
    act: (c) => c
      ..change(dish, [cheese], 1)
      ..change(dish, [bacon], 1),
    expect: () => [hasLength(1), hasLength(2)],
  );
  blocTest<BasketCubit, List<BasketLine>>(
    'Equivalent sets',
    build: BasketCubit.new,
    act: (c) => c
      ..change(dish, [cheese, bacon], 1)
      ..change(dish, [bacon, cheese], 1),
    verify: (c) => expect(c.state.single.quantity, 2),
  );
  blocTest<BasketCubit, List<BasketLine>>(
    'Remove line',
    build: BasketCubit.new,
    act: (c) => c
      ..change(dish, [], 1)
      ..change(dish, [], -1),
    expect: () => [hasLength(1), isEmpty],
  );
  blocTest<BasketCubit, List<BasketLine>>(
    'Reset on branch change',
    build: BasketCubit.new,
    act: (c) => c
      ..change(dish, [], 1)
      ..clear(),
    verify: (c) => expect(c.state, isEmpty),
  );
  blocTest<FeedCubit, PaginatedState<RowData>>(
    'Page of twenty',
    build: () {
      when(() => repo.watch('orders', 'a', 'guest', 21)).thenAnswer(
        (_) => Stream.value(
          Success(List.generate(21, (i) => <String, dynamic>{'id': i})),
        ),
      );
      return FeedCubit(WatchFeed(repo), 'orders', 'a', 'guest');
    },
    act: (c) => c.load(),
    verify: (c) {
      expect(c.state.more, true);
      expect(c.state.data, hasLength(20));
    },
  );
  blocTest<FeedCubit, PaginatedState<RowData>>(
    'Recoverable failure',
    build: () {
      when(() => repo.watch('dishes', 'a', 'guest', 21))
          .thenAnswer((_) => Stream.value(const Err(ServerFailure('offline'))));
      return FeedCubit(WatchFeed(repo), 'dishes', 'a', 'guest');
    },
    act: (c) => c.load(),
    verify: (c) => expect(c.state.error, 'offline'),
  );
}
