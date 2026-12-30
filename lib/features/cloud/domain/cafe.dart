import 'dart:convert';

import '../../../core/result.dart';

typedef RowData = Map<String, dynamic>;

enum DishTag {
  spicy('Острое'),
  vegan('Вегетарианское'),
  hit('Хит'),
  fresh('Новинка');

  const DishTag(this.title);
  final String title;
  String get code => this == fresh ? 'new' : name;
}

enum OrderType {
  delivery('Доставка'),
  pickup('Самовывоз'),
  dineIn('В зале');

  const OrderType(this.title);
  final String title;
}

enum BookingStatus {
  pending('Ожидает'),
  confirmed('Подтверждена'),
  rejected('Отклонена'),
  cancelled('Отменена'),
  visited('Пришли'),
  noShow('Не пришли');

  const BookingStatus(this.title);
  final String title;
}

enum LoyaltyLevel {
  bronze(0, 5),
  silver(20000, 7),
  gold(50000, 10);

  const LoyaltyLevel(this.threshold, this.rate);
  final int threshold, rate;
  static LoyaltyLevel forSpend(int spend) =>
      values.lastWhere((l) => spend >= l.threshold, orElse: () => bronze);
}

const statusNames = {
  'new': 'Новый',
  'accepted': 'Принят',
  'cooking': 'Готовится',
  'ready': 'Готов',
  'pickedUp': 'Заказ у курьера',
  'onTheWay': 'В пути',
  'arrived': 'Курьер прибыл',
  'completed': 'Выполнен',
  'cancelled': 'Отменён',
};

abstract interface class CafeRepository {
  Stream<Result<List<RowData>>> watch(
    String source,
    String branch,
    String role,
    int limit,
  );
  Future<Result<String>> send(String operation, RowData input);
}

abstract interface class UseCase<T, P> {
  Future<Result<T>> call(P params);
}

class WatchFeed {
  final CafeRepository repo;
  const WatchFeed(this.repo);
  Stream<Result<List<RowData>>> call(
    String source,
    String branch,
    String role,
    int limit,
  ) => repo.watch(source, branch, role, limit);
}

class Command implements UseCase<String, RowData> {
  final CafeRepository repo;
  final String operation;
  const Command(this.repo, this.operation);
  @override
  Future<Result<String>> call(RowData input) => repo.send(operation, input);
}

class ParseTableCode {
  int? call(String text, String branch, Iterable<int> tables) {
    try {
      final m = jsonDecode(text);
      if (m is! Map || m['branchId'] != branch) return null;
      final n = int.tryParse('${m['tableNo']}');
      return tables.contains(n) ? n : null;
    } on FormatException {
      return null;
    }
  }
}

class BranchOpen {
  bool call(RowData b, DateTime now) {
    final t = clock(now);
    return t.compareTo(b['openAt']) >= 0 && t.compareTo(b['closeAt']) < 0;
  }
}

String clock(DateTime d) => d.toIso8601String().substring(11, 16);
DateTime bishkek(int ms) => DateTime.fromMillisecondsSinceEpoch(
  ms,
  isUtc: true,
).add(const Duration(hours: 6));
DateTime get localNow => bishkek(DateTime.now().millisecondsSinceEpoch);
int instant(DateTime time) =>
    time.subtract(const Duration(hours: 6)).millisecondsSinceEpoch;

class Slots {
  List<DateTime> call(
    DateTime day,
    String open,
    String close, {
    bool inclusive = false,
  }) {
    final start = DateTime.utc(day.year, day.month, day.day);
    return [for (int i = 0; i < 48; i++) start.add(Duration(minutes: i * 30))]
        .where(
          (t) =>
              clock(t).compareTo(open) >= 0 &&
              clock(t).compareTo(close) < (inclusive ? 1 : 0),
        )
        .toList();
  }
}

class OrderTotal {
  int call(int sub, int delivery, int discount, int points) =>
      sub + delivery - discount - used(sub, discount, points);
  int used(int sub, int discount, int points) =>
      points.clamp(0, ((sub - discount) * .3).floor());
}

class BasketLine {
  final RowData dish;
  final List<RowData> options;
  final int quantity;
  const BasketLine(this.dish, this.options, this.quantity);
  String get key => jsonEncode([
    dish['id'],
    ...(options.map((o) => o['id'] as String).toList()..sort()),
  ]);
  int get unit =>
      options.fold<int>(dish['price'], (s, o) => s + (o['price'] as int));
  RowData get request => {
    'id': dish['id'],
    'n': quantity,
    'options': options.map((o) => o['id']).toList(),
  };
}

class CreateOrderUseCase extends Command {
  const CreateOrderUseCase(CafeRepository repo) : super(repo, 'order');
}

class ReserveTableUseCase extends Command {
  const ReserveTableUseCase(CafeRepository repo) : super(repo, 'book');
}

class UpdateBookingUseCase extends Command {
  const UpdateBookingUseCase(CafeRepository repo)
    : super(repo, 'bookingStatus');
}

class AssignCourierUseCase extends Command {
  const AssignCourierUseCase(CafeRepository repo) : super(repo, 'assign');
}

class CheckItemUseCase extends Command {
  const CheckItemUseCase(CafeRepository repo) : super(repo, 'check');
}

class MoveOrderUseCase extends Command {
  const MoveOrderUseCase(CafeRepository repo) : super(repo, 'move');
}

class WriteReviewUseCase extends Command {
  const WriteReviewUseCase(CafeRepository repo) : super(repo, 'review');
}

class AddStaffUseCase extends Command {
  const AddStaffUseCase(CafeRepository repo) : super(repo, 'staff');
}

class ValidatePromoUseCase extends Command {
  const ValidatePromoUseCase(CafeRepository repo) : super(repo, 'quote');
}

class EditMenuUseCase extends Command {
  const EditMenuUseCase(CafeRepository repo) : super(repo, 'menu');
}

class ToggleStopUseCase extends Command {
  const ToggleStopUseCase(CafeRepository repo) : super(repo, 'stop');
}

class SavePromoUseCase extends Command {
  const SavePromoUseCase(CafeRepository repo) : super(repo, 'promo');
}

class SavePreferencesUseCase extends Command {
  const SavePreferencesUseCase(CafeRepository repo) : super(repo, 'settings');
}

class SaveAddressUseCase extends Command {
  const SaveAddressUseCase(CafeRepository repo) : super(repo, 'address');
}

Map<String, Command> commands(CafeRepository repo) => {
  'order': CreateOrderUseCase(repo),
  'book': ReserveTableUseCase(repo),
  'bookingStatus': UpdateBookingUseCase(repo),
  'assign': AssignCourierUseCase(repo),
  'claim': Command(repo, 'claim'),
  'check': CheckItemUseCase(repo),
  'move': MoveOrderUseCase(repo),
  'review': WriteReviewUseCase(repo),
  'staff': AddStaffUseCase(repo),
  'quote': ValidatePromoUseCase(repo),
  'menu': EditMenuUseCase(repo),
  'stop': ToggleStopUseCase(repo),
  'promo': SavePromoUseCase(repo),
  'settings': SavePreferencesUseCase(repo),
  'address': SaveAddressUseCase(repo),
};

// First snapshot establishes a baseline. Item checkmarks, assignment and
// reconnects with the same status must not replay old guest banners.
class GuestChanges {
  Map<String, String>? _last;
  List<RowData> update(List<RowData> rows) {
    final previous = _last;
    _last = {
      for (final row in rows) row['id'] as String: row['status'] as String,
    };
    if (previous == null) return [];
    return [
      for (final row in rows)
        if (previous[row['id']] != row['status'] &&
            (previous.containsKey(row['id']) || row['status'] == 'new'))
          row,
    ];
  }
}

String guestNotice(RowData order) {
  final type = order['type'];
  final text = switch (order['status']) {
    'new' => 'Заказ отправлен в кафе',
    'accepted' => 'Кафе приняло ваш заказ',
    'cooking' => 'Кухня готовит ваш заказ',
    'ready' when type == 'delivery' => 'Заказ готов и ждёт курьера',
    'ready' when type == 'dineIn' =>
      "Ваш заказ готов! Скоро подадим к столу №${order['tableNo']}",
    'ready' => 'Заберите готовый заказ на стойке',
    'pickedUp' => 'Курьер забрал ваш заказ',
    'onTheWay' => 'Курьер едет к вам',
    'arrived' => 'Курьер уже у вас. Встретьте его, пожалуйста.',
    'completed' when type == 'delivery' => 'Заказ доставлен',
    'completed' when type == 'dineIn' => 'Заказ подан к столу',
    'completed' => 'Заказ выдан',
    _ => statusNames[order['status']] ?? 'Заказ обновлён',
  };
  return "№${order['number']} · $text";
}
