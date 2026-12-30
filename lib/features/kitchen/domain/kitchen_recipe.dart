import 'package:flutter/foundation.dart';

import 'dish_asset_map.dart';

class KitchenRecipe {
  final String id;
  final String title;
  final String categoryKey;
  final int price;
  final int grams;
  final List<String> ingredients;
  final List<String> steps;
  final int targetMinutes;
  final String? photoAssetPath;
  final Uint8List? photoBytes;

  const KitchenRecipe({
    required this.id,
    required this.title,
    required this.ingredients,
    required this.steps,
    this.categoryKey = 'pizza',
    this.price = 250,
    this.grams = 220,
    this.targetMinutes = 15,
    this.photoAssetPath,
    this.photoBytes,
  });
}

class KitchenDishComposer {
  static const _presets =
      <String, (String, String, List<String>, List<String>)>{
        'суши': (
          'sushi',
          'assets/dishes/sushi.jpg',
          ['Рис для суши 200 г', 'Лосось 110 г', 'Крем-чиз 40 г', 'Нори'],
          [
            'Сварить и заправить рис',
            'Сформировать роллы',
            'Нарезать на 8 частей',
          ],
        ),
        'самса': (
          'bakery',
          'assets/dishes/samsa.jpg',
          ['Слоёное тесто 110 г', 'Фарш 60 г', 'Лук 20 г', 'Зира, соль'],
          [
            'Смешать начинку',
            'Залепить треугольник',
            'Выпекать 28 мин при 200°C',
          ],
        ),
        'кофе': (
          'drinks',
          'assets/dishes/coffee.jpg',
          ['Эспрессо 36 мл', 'Молоко 260 мл'],
          ['Сварить шот эспрессо', 'Взбить молоко', 'Влить в стакан'],
        ),
        'чизкейк': (
          'desserts',
          'assets/dishes/cheesecake.jpg',
          ['Творожный сыр 110 г', 'Песочная основа 40 г', 'Сливки 15 г'],
          ['Достать из витрины', 'Проверить корж', 'Подать при 4°C'],
        ),
        'пирог': (
          'desserts',
          'assets/dishes/pie.jpg',
          ['Песочное тесто 90 г', 'Ягодная начинка 90 г'],
          ['Прогреть 60 сек', 'Посыпать пудрой', 'Выдать в боксе'],
        ),
        'торт': (
          'desserts',
          'assets/dishes/cake.jpg',
          ['Бисквит какао 95 г', 'Ганаш 80 г'],
          ['Нарезать порцию', 'Проверить глазурь', 'Уложить в контейнер'],
        ),
        'чай': (
          'drinks',
          'assets/dishes/tea.jpg',
          ['Чайный лист 8 г', 'Мята, лимон', 'Вода 500 мл'],
          ['Прогреть чайник', 'Заварить 4 мин при 90°C', 'Добавить цитрус'],
        ),
        'сок': (
          'drinks',
          'assets/dishes/juice.jpg',
          ['Свежие фрукты 330 мл', 'Лёд по вкусу'],
          ['Отжать на прессе', 'Процедить', 'Закрыть крышкой'],
        ),
      };
  static const _aliases = <String, List<String>>{
    'суши': ['sushi', 'ролл', 'роллы'],
    'самса': ['samsa'],
    'кофе': ['coffee', 'latte', 'латте'],
    'чизкейк': ['cheesecake'],
    'пирог': ['pie'],
    'торт': ['cake'],
    'чай': ['tea'],
    'сок': ['juice'],
  };

  static KitchenRecipe suggestFromTitle(String rawTitle) {
    final title = rawTitle.trim();
    final query = title.toLowerCase();
    for (final entry in _presets.entries) {
      if (query.contains(entry.key) ||
          (_aliases[entry.key]?.any(query.contains) ?? false)) {
        final (category, asset, ingredients, steps) = entry.value;
        return KitchenRecipe(
          id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
          title: title.isEmpty ? entry.key : title,
          categoryKey: category,
          photoAssetPath: asset,
          ingredients: List.of(ingredients),
          steps: List.of(steps),
        );
      }
    }

    return KitchenRecipe(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      title: title.isEmpty ? 'Новое блюдо' : title,
      categoryKey: 'pizza',
      photoAssetPath: DishAssetMap.pizza,
      ingredients: const ['Основной ингредиент 150 г', 'Соус 30 г', 'Специи'],
      steps: const [
        'Подготовить ингредиенты',
        'Приготовить на станции',
        'Проверить подачу',
      ],
    );
  }
}

final ValueNotifier<List<KitchenRecipe>> kitchenAddedDishes =
    ValueNotifier<List<KitchenRecipe>>([]);

const kitchenRecipes = <KitchenRecipe>[
  KitchenRecipe(
    id: 'sushi_set',
    title: 'Суши-сет Филадельфия',
    ingredients: ['Рис', 'Лосось', 'Сливочный сыр', 'Нори', 'Огурец'],
    steps: [
      'Сварить и заправить рис',
      'Сформировать роллы',
      'Нарезать и собрать сет',
    ],
    targetMinutes: 18,
  ),
  KitchenRecipe(
    id: 'samsa_meat',
    title: 'Самса с говядиной',
    ingredients: ['Тесто', 'Говядина', 'Лук', 'Зира'],
    steps: [
      'Подготовить начинку',
      'Сформировать самсу',
      'Выпекать до золотистой корочки',
    ],
    targetMinutes: 22,
  ),
  KitchenRecipe(
    id: 'coffee_latte',
    title: 'Кофе Латте',
    ingredients: ['Эспрессо', 'Молоко'],
    steps: ['Приготовить эспрессо', 'Взбить молоко', 'Влить молоко в кофе'],
    targetMinutes: 5,
  ),
  KitchenRecipe(
    id: 'cheesecake_ny',
    title: 'Чизкейк Нью-Йорк',
    ingredients: ['Сливочный сыр', 'Сливки', 'Сахар', 'Песочная основа'],
    steps: [
      'Проверить готовый чизкейк',
      'Порционировать',
      'Подать охлаждённым',
    ],
    targetMinutes: 4,
  ),
  KitchenRecipe(
    id: 'berry_pie',
    title: 'Пирог Ягодный',
    ingredients: ['Слоёное тесто', 'Ягоды', 'Сахар'],
    steps: ['Разогреть порцию', 'Добавить ягоды', 'Подать тёплым'],
    targetMinutes: 8,
  ),
  KitchenRecipe(
    id: 'choco_cake',
    title: 'Торт Шоколадный',
    ingredients: ['Шоколадный бисквит', 'Крем', 'Какао'],
    steps: ['Порционировать', 'Добавить крем', 'Оформить какао'],
    targetMinutes: 4,
  ),
  KitchenRecipe(
    id: 'tea_pot',
    title: 'Чай Авторский',
    ingredients: ['Чёрный чай', 'Мята', 'Лимон', 'Мёд'],
    steps: ['Заварить чай', 'Добавить мяту и лимон', 'Подать мёд отдельно'],
    targetMinutes: 7,
  ),
  KitchenRecipe(
    id: 'orange_juice',
    title: 'Сок Апельсиновый',
    ingredients: ['Апельсины'],
    steps: ['Вымыть апельсины', 'Выжать сок', 'Подать охлаждённым'],
    targetMinutes: 5,
  ),
];
