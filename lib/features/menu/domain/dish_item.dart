import 'dart:typed_data';

import '../../../core/localization/foodpoint_locale.dart';

const _dishPhotoUrls = <String, String>{
  '1': 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=640&q=80',
  '2': 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=640&q=80',
  '3': 'https://images.unsplash.com/photo-1606755962773-d324e0a13086?auto=format&fit=crop&w=640&q=80',
  '4': 'https://images.unsplash.com/photo-1497534446932-c925b458314e?auto=format&fit=crop&w=640&q=80',
  '5': 'https://images.unsplash.com/photo-1533134242443-d4fd215305ad?auto=format&fit=crop&w=640&q=80',
  'sushi_set': 'https://images.unsplash.com/photo-1579871494447-9811cf80d66c?auto=format&fit=crop&w=640&q=80',
  'samsa_meat': 'https://images.unsplash.com/photo-1509440159596-0249088772ff?auto=format&fit=crop&w=640&q=80',
  'coffee_latte': 'https://images.unsplash.com/photo-1461023058943-07fcbe16d735?auto=format&fit=crop&w=640&q=80',
  'cheesecake_ny': 'https://images.unsplash.com/photo-1578985545062-69928b1d9587?auto=format&fit=crop&w=640&q=80',
  'berry_pie': 'https://images.unsplash.com/photo-1464305795204-6f5bbfc7fb81?auto=format&fit=crop&w=640&q=80',
  'choco_cake': 'https://images.unsplash.com/photo-1578985545062-69928b1d9587?auto=format&fit=crop&w=640&q=80',
  'tea_pot': 'https://images.unsplash.com/photo-1544787219-7f47ccb76574?auto=format&fit=crop&w=640&q=80',
  'orange_juice': 'https://images.unsplash.com/photo-1600271886742-f049cd451bba?auto=format&fit=crop&w=640&q=80',
};

const _dishPhotoAssets = <String, String>{
  '1': 'assets/dishes/pizza.jpg',
  '2': 'assets/dishes/burger.jpg',
  '3': 'assets/dishes/chicken_burger.jpg',
  '4': 'assets/dishes/lemonade.jpg',
  '5': 'assets/dishes/cheesecake.jpg',
  'sushi_set': 'assets/dishes/sushi.jpg',
  'samsa_meat': 'assets/dishes/samsa.jpg',
  'coffee_latte': 'assets/dishes/coffee.jpg',
  'cheesecake_ny': 'assets/dishes/ny.png',
  'berry_pie': 'assets/dishes/pie.jpg',
  'choco_cake': 'assets/dishes/cake.jpg',
  'tea_pot': 'assets/dishes/tea.jpg',
  'orange_juice': 'assets/dishes/juice.jpg',
};

String? dishPhotoUrlFor(String id) => _dishPhotoUrls[id];
String? dishPhotoAssetFor(String id) => _dishPhotoAssets[id];

class DishItem {
  final String id;
  final String categoryKey;
  final Map<AppLanguage, String> names;
  final int price;
  final int discount;
  final int? originalPrice;

  DishItem withOffer(bool holiday) {
    final percent = holiday && (categoryKey == 'desserts' || id == 'tree_set')
        ? 20
        : const {'1', '2', '4', 'coffee_latte', 'sushi_set'}.contains(id)
        ? 15
        : 0;
    if (percent == 0 || originalPrice != null) return this;
    return DishItem(
      id: id,
      categoryKey: categoryKey,
      names: names,
      grams: grams,
      customPhotoAssetPath: customPhotoAssetPath,
      photoBytes: photoBytes,
      isStopped: isStopped,
      originalPrice: price,
      discount: percent,
      price: (price * (100 - percent) / 100).round(),
    );
  }

  final String option;
  bool matchesQuery(String query) {
    if (names.values.any((name) => name.toLowerCase().contains(query))) {
      return true;
    }
    if (categoryKey != 'drinks') return false;
    final alias = switch (id.split('_').first) {
      'cola' =>
        id == 'cola_zero'
            ? 'кока кола зеро кока-кола зеро'
            : 'кока кола кока-кола',
      'pepsi' => 'пепси',
      'fanta' => 'фанта',
      'sprite' => 'спрайт',
      'juice' => 'сок',
      'espresso' ||
      'americano' ||
      'cappuccino' ||
      'flat' ||
      'mocha' ||
      'ice' ||
      'cold' ||
      'coffee' => 'кофе',
      _ => '',
    };
    return alias.contains(query);
  }

  String get lineKey => '$id/$option';
  DishItem customize(String label, int extra, int weight) => DishItem(
    id: id,
    categoryKey: categoryKey,
    names: names,
    price: price + extra,
    grams: grams + weight,
    photoBytes: photoBytes,
    customPhotoAssetPath: customPhotoAssetPath,
    discount: discount,
    originalPrice: originalPrice == null ? null : originalPrice! + extra,
    option: label,
  );
  final int grams;
  final bool isStopped;
  final String? customPhotoAssetPath;
  final Uint8List? photoBytes;

  const DishItem({
    required this.id,
    required this.categoryKey,
    required this.names,
    required this.price,
    this.option = '',
    this.discount = 0,
    this.originalPrice,
    required this.grams,
    this.isStopped = false,
    this.customPhotoAssetPath,
    this.photoBytes,
  });

  String baseName(AppLanguage lang) =>
      names[lang] ?? names[AppLanguage.ru] ?? '';

  String name(AppLanguage lang) =>
      baseName(lang) + (option.isEmpty ? '' : ' · $option');

  String? get photoAsset => customPhotoAssetPath ?? dishPhotoAssetFor(id);
  String? get photoUrl => dishPhotoUrlFor(id);
}
