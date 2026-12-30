import 'package:material_ui/material_ui.dart';

enum AppLanguage {
  ru('Русский', 'RU'),
  ky('Кыргызча', 'KY'),
  en('English', 'EN'),
  zh('中文 (简体)', 'ZH');

  final String nativeName;
  final String code;
  const AppLanguage(this.nativeName, this.code);
}

final ValueNotifier<AppLanguage> foodPointLanguage = ValueNotifier<AppLanguage>(
  AppLanguage.ru,
);

class FoodPointStrings {
  final AppLanguage lang;
  const FoodPointStrings(this.lang);

  String get navMenu => switch (lang) {
    AppLanguage.ru => 'Меню',
    AppLanguage.ky => 'Меню',
    AppLanguage.en => 'Menu',
    AppLanguage.zh => '菜单',
  };
  String get navSearch => switch (lang) {
    AppLanguage.ru => 'Поиск',
    AppLanguage.ky => 'Издөө',
    AppLanguage.en => 'Search',
    AppLanguage.zh => '搜索',
  };
  String get navCart => switch (lang) {
    AppLanguage.ru => 'Корзина',
    AppLanguage.ky => 'Себет',
    AppLanguage.en => 'Cart',
    AppLanguage.zh => '购物车',
  };
  String get navBooking => switch (lang) {
    AppLanguage.ru => 'Бронь',
    AppLanguage.ky => 'Брон',
    AppLanguage.en => 'Booking',
    AppLanguage.zh => '订座',
  };
  String get navProfile => switch (lang) {
    AppLanguage.ru => 'Профиль',
    AppLanguage.ky => 'Профиль',
    AppLanguage.en => 'Profile',
    AppLanguage.zh => '我的',
  };
  String get searchHint => switch (lang) {
    AppLanguage.ru => 'Найти блюдо…',
    AppLanguage.ky => 'Тамак издөө…',
    AppLanguage.en => 'Search dish…',
    AppLanguage.zh => '搜索菜品…',
  };
  String get soldOut => switch (lang) {
    AppLanguage.ru => 'Закончилось',
    AppLanguage.ky => 'Түгөндү',
    AppLanguage.en => 'Sold out',
    AppLanguage.zh => '已售罄',
  };
  String get currency => switch (lang) {
    AppLanguage.en => 'KGS',
    AppLanguage.zh => '索姆',
    _ => 'сом',
  };
  String get decreaseQuantity => switch (lang) {
    AppLanguage.ru => 'Уменьшить количество',
    AppLanguage.ky => 'Санын азайтуу',
    AppLanguage.en => 'Decrease quantity',
    AppLanguage.zh => '减少数量',
  };
  String get increaseQuantity => switch (lang) {
    AppLanguage.ru => 'Увеличить количество',
    AppLanguage.ky => 'Санын көбөйтүү',
    AppLanguage.en => 'Increase quantity',
    AppLanguage.zh => '增加数量',
  };
  String get restoreDish => switch (lang) {
    AppLanguage.ru => 'Вернуть',
    AppLanguage.ky => 'Кайтаруу',
    AppLanguage.en => 'Undo',
    AppLanguage.zh => '撤销',
  };
  String get removeFromCart => switch (lang) {
    AppLanguage.ru => 'Убрать из корзины',
    AppLanguage.ky => 'Себеттен алып салуу',
    AppLanguage.en => 'Remove from cart',
    AppLanguage.zh => '从购物车移除',
  };
  String get addToCart => switch (lang) {
    AppLanguage.ru => 'В корзину',
    AppLanguage.ky => 'Себетке',
    AppLanguage.en => 'Add to cart',
    AppLanguage.zh => '加入购物车',
  };
  String get settingsTitle => switch (lang) {
    AppLanguage.ru => 'Настройки',
    AppLanguage.ky => 'Жөндөөлөр',
    AppLanguage.en => 'Settings',
    AppLanguage.zh => '设置',
  };
  String get languageTitle => switch (lang) {
    AppLanguage.ru => 'Язык',
    AppLanguage.ky => 'Тил',
    AppLanguage.en => 'Language',
    AppLanguage.zh => '语言',
  };
  String get darkThemeTitle => switch (lang) {
    AppLanguage.ru => 'Тёмная тема',
    AppLanguage.ky => 'Караңгы тема',
    AppLanguage.en => 'Dark theme',
    AppLanguage.zh => '深色模式',
  };
  String get bonusesLabel => switch (lang) {
    AppLanguage.ru => 'Бонусы',
    AppLanguage.ky => 'Бонустар',
    AppLanguage.en => 'Bonuses',
    AppLanguage.zh => '积分',
  };
  String get logoutBtn => switch (lang) {
    AppLanguage.ru => 'Выйти',
    AppLanguage.ky => 'Чыгуу',
    AppLanguage.en => 'Log out',
    AppLanguage.zh => '退出登录',
  };
  String get cancelBtn => switch (lang) {
    AppLanguage.ru => 'Отмена',
    AppLanguage.ky => 'Жокко чыгаруу',
    AppLanguage.en => 'Cancel',
    AppLanguage.zh => '取消',
  };
  String get confirmLogout => switch (lang) {
    AppLanguage.ru => 'Выйти из аккаунта',
    AppLanguage.ky => 'Аккаунттан чыгуу',
    AppLanguage.en => 'Sign out of this account?',
    AppLanguage.zh => '确定退出此账户吗？',
  };
  String get logoutFailed => switch (lang) {
    AppLanguage.ru => 'Не удалось выйти. Попробуйте ещё раз.',
    AppLanguage.ky => 'Чыгуу ишке ашкан жок. Кайра аракет кылыңыз.',
    AppLanguage.en => 'Could not sign out. Please try again.',
    AppLanguage.zh => '退出失败，请重试。',
  };

  String categoryName(String key) => switch (key) {
    'all' => switch (lang) {
      AppLanguage.ru => 'Все',
      AppLanguage.ky => 'Баары',
      AppLanguage.en => 'All',
      AppLanguage.zh => '全部',
    },
    'offers' => switch (lang) {
      AppLanguage.ru => 'Акции',
      AppLanguage.ky => 'Акциялар',
      AppLanguage.en => 'Offers',
      AppLanguage.zh => '优惠',
    },
    'holiday' => switch (lang) {
      AppLanguage.ru => 'Новый год',
      AppLanguage.ky => 'Жаңы жыл',
      AppLanguage.en => 'New Year',
      AppLanguage.zh => '新年',
    },
    'pizza' => switch (lang) {
      AppLanguage.ru => 'Пицца',
      AppLanguage.ky => 'Пицца',
      AppLanguage.en => 'Pizza',
      AppLanguage.zh => '披萨',
    },
    'burgers' => switch (lang) {
      AppLanguage.ru => 'Бургеры',
      AppLanguage.ky => 'Бургерлер',
      AppLanguage.en => 'Burgers',
      AppLanguage.zh => '汉堡',
    },
    'drinks' => switch (lang) {
      AppLanguage.ru => 'Напитки',
      AppLanguage.ky => 'Суусундуктар',
      AppLanguage.en => 'Drinks',
      AppLanguage.zh => '饮品',
    },
    'sushi' => switch (lang) {
      AppLanguage.ru => 'Суши',
      AppLanguage.ky => 'Суши',
      AppLanguage.en => 'Sushi',
      AppLanguage.zh => '寿司',
    },
    'bakery' => switch (lang) {
      AppLanguage.ru => 'Выпечка',
      AppLanguage.ky => 'Нан азыктары',
      AppLanguage.en => 'Bakery',
      AppLanguage.zh => '烘焙',
    },
    _ => switch (lang) {
      AppLanguage.ru => 'Десерты',
      AppLanguage.ky => 'Десерттер',
      AppLanguage.en => 'Desserts',
      AppLanguage.zh => '甜点',
    },
  };
}
