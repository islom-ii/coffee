import 'dart:math';

import 'dish_item.dart';

int course(DishItem d) => switch (d.categoryKey) {
  'drinks' => 1,
  'desserts' => 2,
  _ => 0,
};

typedef MealSet = List<DishItem>;

extension MealPrices on MealSet {
  int get perGuest => fold(0, (sum, d) => sum + d.price);
  String get signature => map((d) => d.id).join('|');
}

// Reserve the cheapest remaining courses before choosing each dish.
// A locked course has exactly one candidate.
MealSet? composeMeal(
  List<DishItem> menu, {
  required int budget,
  required bool dessert,
  required Set<String> locked,
  required MealSet previous,
  required Random random,
}) {
  final groups = <List<DishItem>>[];
  for (int i = 0; i < (dessert ? 3 : 2); i++) {
    final pin = previous
        .where((d) => course(d) == i && locked.contains(d.id))
        .firstOrNull;
    final options = menu
        .where(
          (d) =>
              course(d) == i && !d.isStopped && (pin == null || d.id == pin.id),
        )
        .toList();
    if (options.isEmpty) return null;
    groups.add(options);
  }
  final minima = [
    for (final group in groups) group.map((d) => d.price).reduce(min),
  ];
  int reserve = minima.reduce((a, b) => a + b);
  if (reserve > budget) return null;
  final result = <DishItem>[];
  for (int i = 0; i < groups.length; i++) {
    reserve -= minima[i];
    final pool = groups[i].where((d) => d.price <= budget - reserve).toList();
    final alternatives = pool
        .where((d) => !previous.any((old) => old.id == d.id))
        .toList();
    final choices = alternatives.isEmpty ? pool : alternatives;
    final selected = choices[random.nextInt(choices.length)];
    result.add(selected);
    budget -= selected.price;
  }
  return result;
}
