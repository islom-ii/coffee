class MenuItem {
  final String id;
  final String name;
  final String category;
  final String description;
  final int price;
  final bool isAvailable;

  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.price,
    this.isAvailable = true,
  });
}

class MenuRepository {
  const MenuRepository();

  List<MenuItem> get items => const [
    MenuItem(
      id: '1',
      name: 'Black Burger',
      category: 'Burgers',
      description: 'Beef, cheddar, onion, signature sauce',
      price: 890,
    ),
    MenuItem(
      id: '2',
      name: 'Margherita',
      category: 'Pizza',
      description: 'Tomato, mozzarella, basil',
      price: 760,
    ),
    MenuItem(
      id: '3',
      name: 'Salmon Bowl',
      category: 'Bowls',
      description: 'Salmon, rice, avocado, vegetables',
      price: 1250,
    ),
    MenuItem(
      id: '4',
      name: 'Tiramisu',
      category: 'Desserts',
      description: 'Mascarpone, cocoa, espresso',
      price: 520,
    ),
  ];
}
