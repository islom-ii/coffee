import 'drinks.dart';
import 'dish_item.dart';

/// Default garnishes for the local demonstration menu.
const _included = <String, List<String>>{
  '1': ['Колбаса', 'Сыр', 'Соус'],
  '2': ['Котлета', 'Сыр', 'Соус', 'Помидор', 'Салат'],
  '3': ['Курица', 'Соус', 'Салат'],
  '5': ['Ягоды'],
  'samsa_meat': ['Говядина', 'Лук', 'Зира'],
  'sushi_set': ['Лосось', 'Огурец', 'Сливочный сыр'],
  'cheesecake_ny': ['Ягоды'],
  'berry_pie': ['Ягоды'],
  'choco_cake': ['Шоколад'],
  'winter_0': ['Сыр', 'Помидор', 'Базилик'],
  'winter_1': ['Сыр'],
  'winter_2': ['Курица', 'Грибы', 'Сыр'],
  'winter_3': ['Говядина', 'Колбаса', 'Соус'],
  'winter_4': ['Помидор', 'Сыр', 'Оливки'],
  'winter_5': ['Сыр', 'Соус'],
  'winter_6': ['Котлета', 'Сыр', 'Огурец'],
  'winter_7': ['Котлета', 'Соус', 'Лук'],
  'winter_8': ['Курица', 'Соус', 'Салат'],
  'winter_9': ['Котлета', 'Грибы', 'Сыр'],
  'winter_10': ['Курица', 'Соус'],
  'winter_11': ['Огурец', 'Авокадо'],
  'winter_12': ['Лосось', 'Авокадо'],
  'winter_13': ['Креветка'],
  'winter_14': ['Огурец'],
  'winter_17': ['Тыква', 'Лук'],
  'winter_18': ['Курица', 'Лук'],
  'winter_19': ['Баранина', 'Лук'],
  'winter_20': ['Сыр'],
  'winter_26': ['Яблоко', 'Корица'],
  'winter_27': ['Орехи', 'Шоколад'],
  'winter_28': ['Ваниль'],
  'winter_29': ['Шоколад', 'Ягоды'],
};
const _savory = [
  'Салат',
  'Сыр',
  'Помидор',
  'Ананас',
  'Колбаса',
  'Грибы',
  'Оливки',
  'Базилик',
  'Лук',
  'Курица',
  'Соус',
];
const _sweet = [
  'Ягоды',
  'Шоколад',
  'Ананас',
  'Мята',
  'Карамель',
  'Корица',
  'Мёд',
  'Орехи',
];

class DishMix {
  final DishItem dish;
  final List<String> included;
  final removed = <String>{};
  final added = <String>{};
  String request = '';
  DishMix(this.dish, List<String> recipe)
    : included = List.of(
        drinks[dish.id]?.toppings ??
            _included[dish.id] ??
            (recipe.isNotEmpty
                ? recipe
                      .where(
                        (e) =>
                            !['Тесто', 'Рис', 'Нори', 'Эспрессо'].contains(e),
                      )
                      .toList()
                : dish.categoryKey == 'sushi'
                ? ['Лосось', 'Огурец']
                : <String>[]),
      );
  List<String> get suggested => {
    ...included,
    ...switch (dish.categoryKey) {
      'drinks' => [
        'Лёд',
        'Лимон',
        'Мята',
        'Лайм',
        'Мёд',
        'Ананас',
        'Ягоды',
        'Молоко',
      ],
      'desserts' => _sweet,
      'sushi' => [
        'Имбирь',
        'Авокадо',
        'Лосось',
        'Огурец',
        'Сливочный сыр',
        'Креветка',
        'Ананас',
      ],
      _ => _savory,
    },
  }.toList();
  List<String> get options => {
    ...suggested,
    ..._sweet,
    ..._savory,
    'Огурец',
    'Авокадо',
    'Имбирь',
    'Лимон',
    'Молоко',
    'Лёд',
    'Лосось',
    'Креветка',
    'Сливочный сыр',
  }.toList();
  String? get doublePortion => switch (dish.categoryKey) {
    'pizza' => 'Сыр',
    'burgers' || 'bakery' => 'Соус',
    'sushi' => 'Имбирь',
    _ => null,
  };
  bool extra = false;
  List<String> get visible => [
    ...included.where((s) => !removed.contains(s)),
    ...options.where(added.contains),
  ];
  int price(String s) => switch (s) {
    'Колбаса' || 'Курица' || 'Лосось' || 'Креветка' => 70,
    'Ананас' || 'Авокадо' || 'Ягоды' => 50,
    'Лёд' || 'Мята' || 'Лук' || 'Базилик' => 15,
    _ => 40,
  };
  void toggle(String s) {
    final set = included.contains(s) ? removed : added;
    if (!set.remove(s)) set.add(s);
    if (s == doublePortion) extra = false;
  }

  DishItem result(bool large) {
    final extras = options.where(added.contains);
    final labels = [
      if (large) 'Большая +150 г',
      for (final s in included.where(removed.contains)) 'убрать: $s',
      for (final s in extras) '+$s',
      if (extra) '+${doublePortion!} 30 г',
      if (request.trim().isNotEmpty) 'пожелание: ${request.trim()}',
    ];
    return dish.customize(
      labels.join(', '),
      extras.fold<int>(
        (large ? 150 : 0) + (extra ? 40 : 0),
        (n, s) => n + price(s),
      ),
      (large ? 150 : 0) + (extras.length + (extra ? 1 : 0)) * 30,
    );
  }
}
