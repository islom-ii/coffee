class DishAssetMap {
  static const sushi = 'assets/dishes/sushi.jpg';
  static const samsa = 'assets/dishes/samsa.jpg';
  static const coffee = 'assets/dishes/coffee.jpg';
  static const cheesecake = 'assets/dishes/cheesecake.jpg';
  static const pie = 'assets/dishes/pie.jpg';
  static const cake = 'assets/dishes/cake.jpg';
  static const tea = 'assets/dishes/tea.jpg';
  static const juice = 'assets/dishes/juice.jpg';
  static const pizza = 'assets/dishes/pizza.jpg';
  static const burger = 'assets/dishes/burger.jpg';
  static const lemonade = 'assets/dishes/lemonade.jpg';

  static const all = [
    sushi,
    samsa,
    coffee,
    cheesecake,
    pie,
    cake,
    tea,
    juice,
    pizza,
    burger,
    lemonade,
  ];

  static String resolve({required String categoryKey}) => switch (categoryKey) {
    'sushi' => sushi,
    'bakery' => samsa,
    'drinks' => tea,
    'desserts' => cheesecake,
    'burgers' => burger,
    _ => pizza,
  };
}
