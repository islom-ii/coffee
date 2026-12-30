enum SeatStatus { available, booked, selected }

enum CafeZone { windows, center, vip }

class CafeSeat {
  final String id;
  final String tableId;
  final int seatNumber;
  final bool nearWindow;
  final SeatStatus status;

  const CafeSeat({
    required this.id,
    required this.tableId,
    required this.seatNumber,
    required this.nearWindow,
    required this.status,
  });
}

class CafeTableZone {
  final String id;
  final String title;
  final int seatsCount;
  final CafeZone zone;
  final bool nearWindow;
  final double xRatio;
  final double yRatio;

  const CafeTableZone({
    required this.id,
    required this.title,
    required this.seatsCount,
    required this.zone,
    required this.nearWindow,
    required this.xRatio,
    required this.yRatio,
  });
}
