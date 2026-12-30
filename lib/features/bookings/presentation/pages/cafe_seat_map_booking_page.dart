import 'package:foodpoint/core/widgets/winter_snow_background.dart';
import 'package:foodpoint/core/cafe_store.dart';

import '../../../lan/profile_orders.dart';
import '../../../lan/kitchen_client.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/foodpoint_locale.dart';

import '../../domain/cafe_floor_models.dart';

class CafeSeatMapBookingPage extends StatefulWidget {
  final String branchName;
  final ValueChanged<Data>? onOrder;
  final Future<void> Function({
    required String tableId,
    required String seatId,
    required String slot,
  })?
  onConfirmBooking;

  const CafeSeatMapBookingPage({
    super.key,
    this.onOrder,
    this.branchName = 'FoodPoint · Центр',
    this.onConfirmBooking,
  });

  @override
  State<CafeSeatMapBookingPage> createState() => _CafeSeatMapBookingPageState();
}

class _CafeSeatMapBookingPageState extends State<CafeSeatMapBookingPage> {
  static const _slots = ['16:00–18:00', '18:00–20:00', '20:00–22:00'];
  static const _tables = [
    CafeTableZone(
      id: 'T1',
      title: '1',
      seatsCount: 6,
      zone: CafeZone.windows,
      nearWindow: true,
      xRatio: 0.25,
      yRatio: 0.19,
    ),
    CafeTableZone(
      id: 'T2',
      title: '2',
      seatsCount: 6,
      zone: CafeZone.windows,
      nearWindow: true,
      xRatio: 0.75,
      yRatio: 0.19,
    ),
    CafeTableZone(
      id: 'T3',
      title: '3',
      seatsCount: 6,
      zone: CafeZone.center,
      nearWindow: false,
      xRatio: 0.25,
      yRatio: 0.48,
    ),
    CafeTableZone(
      id: 'T4',
      title: '4',
      seatsCount: 6,
      zone: CafeZone.center,
      nearWindow: false,
      xRatio: 0.75,
      yRatio: 0.48,
    ),
    CafeTableZone(
      id: 'T5',
      title: '5',
      seatsCount: 6,
      zone: CafeZone.vip,
      nearWindow: false,
      xRatio: 0.25,
      yRatio: 0.77,
    ),
    CafeTableZone(
      id: 'T6',
      title: '6',
      seatsCount: 6,
      zone: CafeZone.vip,
      nearWindow: false,
      xRatio: 0.75,
      yRatio: 0.77,
    ),
  ];

  int _floor = 1;
  late String _date = DateTime.now().hour >= 22 ? _tomorrow : cafe.today;
  String get _tomorrow {
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day + 1,
    ).toIso8601String().substring(0, 10);
  }

  String _selectedSlot = DateTime.now().hour >= 20 && DateTime.now().hour < 22
      ? _slots.last
      : _slots[1];
  String? _selectedSeatId;
  bool _submitting = false;
  Data? _confirmed;
  Data _booking(String seat) => {
    'date': _date,
    'slot': _selectedSlot,
    'floor': _floor,
    'seat': seat,
    'member': cafe.member['id'],
  };
  void _reset() {
    _selectedSeatId = null;
    _confirmed = null;
  }

  bool _busy(String seat) => cafe.occupied(_booking(seat));
  List<CafeSeat> _seatsForTable(CafeTableZone table) {
    return List.generate(table.seatsCount, (index) {
      final number = index + 1;
      final id = '${table.id}_S$number';
      final status = _busy(id)
          ? SeatStatus.booked
          : _selectedSeatId == id
          ? SeatStatus.selected
          : SeatStatus.available;
      return CafeSeat(
        id: id,
        tableId: table.id,
        seatNumber: number,
        nearWindow: table.nearWindow && number <= 2,
        status: status,
      );
    });
  }

  void _selectSeat(CafeSeat seat) {
    if (_submitting) return;
    if (seat.status == SeatStatus.booked) {
      final own = cafe.reservations
          .where(
            (b) =>
                b['seat'] == seat.id &&
                b['date'] == _date &&
                b['slot'] == _selectedSlot &&
                (b['floor'] ?? 1) == _floor,
          )
          .firstOrNull;
      if (own != null) {
        setState(() {
          _confirmed = own;
          _selectedSeatId = null;
        });
      }
      return;
    }
    setState(() {
      _confirmed = null;
      _selectedSeatId = _selectedSeatId == seat.id ? null : seat.id;
    });
  }

  Future<void> _confirmBooking() async {
    final seatId = _selectedSeatId;
    if (seatId == null || _submitting) return;
    if (_busy(seatId) || !CafeStore.active(_booking(seatId))) {
      setState(_reset);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Место или время уже недоступно')),
      );
      return;
    }
    final tableId = seatId.split('_').first;
    setState(() => _submitting = true);

    try {
      await widget.onConfirmBooking?.call(
        tableId: tableId,
        seatId: seatId,
        slot: _selectedSlot,
      );
      if (!mounted) return;

      final booking = _booking(seatId);
      if (service.guest) {
        await service.book(booking);
        if (!mounted) return;
      }
      if (!cafe.reserve(booking)) throw Exception('Seat unavailable');
      setState(() {
        _selectedSeatId = null;
        _confirmed = booking;
      });
    } on KitchenError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_bookingFailure())));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _bookingSuccess(String tableId, String seatId) {
    final slot = _selectedSlot;
    return switch (foodPointLanguage.value) {
      AppLanguage.ru =>
        'Забронировано: $_floor этаж · стол ${tableId.substring(1)} · место ${seatId.split("_S").last} ($slot)',
      AppLanguage.ky => 'Брондолду: стол $tableId · орун $seatId ($slot)',
      AppLanguage.en => 'Booked: table $tableId · seat $seatId ($slot)',
      AppLanguage.zh => '预订成功：桌 $tableId · 座位 $seatId（$slot）',
    };
  }

  String _bookingFailure() => switch (foodPointLanguage.value) {
    AppLanguage.ru => 'Не удалось создать бронь. Попробуйте ещё раз.',
    AppLanguage.ky => 'Бронь түзүлгөн жок. Кайра аракет кылыңыз.',
    AppLanguage.en => 'Booking failed. Please try again.',
    AppLanguage.zh => '预订失败，请重试。',
  };

  String _windowLabel(AppLanguage language) => switch (language) {
    AppLanguage.ru => 'ПАНОРАМНЫЕ ОКНА',
    AppLanguage.ky => 'ПАНОРАМАЛЫК ТЕРЕЗЕЛЕР',
    AppLanguage.en => 'PANORAMIC WINDOWS',
    AppLanguage.zh => '全景落地窗',
  };

  String _entranceLabel(AppLanguage language) => switch (language) {
    AppLanguage.ru => 'ВХОД / БАР',
    AppLanguage.ky => 'КИРҮҮ / БАР',
    AppLanguage.en => 'ENTRANCE / BAR',
    AppLanguage.zh => '入口 / 酒吧',
  };

  String _legendLabel(AppLanguage language, SeatStatus status) =>
      switch ((language, status)) {
        (AppLanguage.ru, SeatStatus.available) => 'Свободен',
        (AppLanguage.ru, SeatStatus.selected) => 'Выбран',
        (AppLanguage.ru, SeatStatus.booked) => 'Занят',
        (AppLanguage.ky, SeatStatus.available) => 'Бош',
        (AppLanguage.ky, SeatStatus.selected) => 'Тандалды',
        (AppLanguage.ky, SeatStatus.booked) => 'Бош эмес',
        (AppLanguage.en, SeatStatus.available) => 'Available',
        (AppLanguage.en, SeatStatus.selected) => 'Selected',
        (AppLanguage.en, SeatStatus.booked) => 'Booked',
        (AppLanguage.zh, SeatStatus.available) => '空闲',
        (AppLanguage.zh, SeatStatus.selected) => '已选择',
        (AppLanguage.zh, SeatStatus.booked) => '已预订',
      };

  String _bookButtonLabel(AppLanguage language) => switch (language) {
    AppLanguage.ru => 'Забронировать',
    AppLanguage.ky => 'Брондоо',
    AppLanguage.en => 'Book seat',
    AppLanguage.zh => '预订座位',
  };

  String _demoNotice(AppLanguage language) => switch (language) {
    AppLanguage.ru => 'Демо: бронь хранится только на этом устройстве.',
    AppLanguage.ky => 'Демо: бронь ушул түзмөктө гана сакталат.',
    AppLanguage.en => 'Demo: bookings are stored on this device only.',
    AppLanguage.zh => '演示：预订仅保存在此设备上。',
  };

  String _tableLabel(AppLanguage language, String number) => switch (language) {
    AppLanguage.ru => 'Стол $number',
    AppLanguage.ky => 'Стол $number',
    AppLanguage.en => 'Table $number',
    AppLanguage.zh => '桌 $number',
  };

  String _zoneLabel(AppLanguage language, CafeZone zone) =>
      switch ((language, zone)) {
        (AppLanguage.ru, CafeZone.windows) => 'У окна',
        (AppLanguage.ru, CafeZone.center) => 'Центр',
        (AppLanguage.ru, CafeZone.vip) => 'VIP-зона',
        (AppLanguage.ky, CafeZone.windows) => 'Терезе жанында',
        (AppLanguage.ky, CafeZone.center) => 'Борбор',
        (AppLanguage.ky, CafeZone.vip) => 'VIP-зона',
        (AppLanguage.en, CafeZone.windows) => 'Windows',
        (AppLanguage.en, CafeZone.center) => 'Center',
        (AppLanguage.en, CafeZone.vip) => 'VIP area',
        (AppLanguage.zh, CafeZone.windows) => '靠窗区',
        (AppLanguage.zh, CafeZone.center) => '中央区',
        (AppLanguage.zh, CafeZone.vip) => '贵宾区',
      };

  Widget _table(CafeTableZone table, AppLanguage lang) {
    final seats = _seatsForTable(table);
    final count = seats.where((s) => s.status != SeatStatus.booked).length;
    final active = seats.any((s) => s.status == SeatStatus.selected);
    final colors = Theme.of(context).colorScheme;
    Widget row(int from) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final seat in seats.skip(from).take(3)) _chair(seat, lang),
      ],
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? const Color(0xff5486df) : colors.outlineVariant,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row(0),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xff543c2d),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _tableLabel(lang, table.title),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${_zoneLabel(lang, table.zone)} · $count/6',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xffefd7bc),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          row(3),
        ],
      ),
    );
  }

  Widget _chair(CafeSeat seat, AppLanguage lang) {
    final busy = seat.status == SeatStatus.booked;
    final selected = seat.status == SeatStatus.selected;
    final mine =
        busy &&
        cafe.reservations.any(
          (b) =>
              b['seat'] == seat.id &&
              b['date'] == _date &&
              b['slot'] == _selectedSlot &&
              (b['floor'] ?? 1) == _floor,
        );
    final color = selected
        ? const Color(0xff245cc2)
        : mine
        ? const Color(0xff81591e)
        : busy
        ? const Color(0xff993f43)
        : const Color(0xff176548);
    return Tooltip(
      message:
          'Стол ${seat.tableId} · место ${seat.seatNumber} · ${mine ? "Ваша бронь" : _legendLabel(lang, seat.status)}',
      child: Semantics(
        button: true,
        selected: selected,
        enabled: !busy || mine,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: busy && !mine ? null : () => _selectSeat(seat),
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: color,
                  border: const Border(
                    bottom: BorderSide(color: Colors.black26, width: 3),
                  ),
                ),
                child: busy || selected
                    ? Icon(
                        mine
                            ? Icons.person
                            : selected
                            ? Icons.check
                            : Icons.lock_outline,
                        color: Colors.white,
                        size: 18,
                      )
                    : Text(
                        '${seat.seatNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppLanguage>(
    valueListenable: foodPointLanguage,
    builder: (context, lang, _) => ValueListenableBuilder<int>(
      valueListenable: service.seats,
      builder: (context, revision, child) {
        final seats = [for (final t in _tables) ..._seatsForTable(t)];
        final free = seats.where((s) => s.status != SeatStatus.booked).length;
        final selection =
            _confirmed ??
            (_selectedSeatId == null ? null : _booking(_selectedSeatId!));
        final colors = Theme.of(context).colorScheme;
        return Scaffold(
          backgroundColor: SnowTrim.enabled(context)
              ? Colors.transparent
              : colors.surface,
          appBar: AppBar(
            backgroundColor: SnowTrim.enabled(context)
                ? Colors.transparent
                : colors.surface,
            titleSpacing: 10,
            title: selection == null
                ? Text(widget.branchName, style: const TextStyle(fontSize: 18))
                : Tooltip(
                    message: _confirmed == null
                        ? CafeStore.seatLabel(selection)
                        : _bookingSuccess(
                            selection['seat'].split('_').first,
                            selection['seat'],
                          ),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        "${_confirmed == null ? '' : '✓ '}${CafeStore.seatLabel(selection).split('\n').first}",
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
            actions: [
              if (selection != null &&
                  (_selectedSeatId != null || widget.onOrder != null))
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: _submitting
                      ? null
                      : _confirmed != null
                      ? () => widget.onOrder!(selection)
                      : _confirmBooking,
                  child: Text(
                    _confirmed != null
                        ? 'Заказать еду'
                        : _submitting
                        ? '…'
                        : _bookButtonLabel(lang),
                  ),
                ),
              const SizedBox(width: 10),
            ],
          ),
          body: SingleChildScrollView(
            key: ValueKey(_floor),
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      for (final n in [1, 2])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('$n этаж'),
                            showCheckmark: false,
                            selected: n == _floor,
                            onSelected: _submitting
                                ? null
                                : (_) => setState(() {
                                    _floor = n;
                                    _reset();
                                  }),
                          ),
                        ),
                      TextButton.icon(
                        icon: const Icon(Icons.today_outlined, size: 18),
                        label: Text(
                          _date == cafe.today
                              ? 'Сегодня'
                              : _date == _tomorrow
                              ? 'Завтра'
                              : _date,
                        ),
                        onPressed: _submitting
                            ? null
                            : () async {
                                final now = DateTime.now();
                                final date = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.parse(_date),
                                  firstDate: now,
                                  lastDate: now.add(const Duration(days: 30)),
                                );
                                if (date == null || !mounted) return;
                                setState(() {
                                  _date = date.toIso8601String().substring(
                                    0,
                                    10,
                                  );
                                  _reset();
                                  if (!CafeStore.active(_booking(''))) {
                                    _selectedSlot = _slots.last;
                                  }
                                });
                              },
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      for (final slot in _slots)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            showCheckmark: false,
                            label: Text(slot),
                            selected: slot == _selectedSlot,
                            onSelected:
                                _submitting ||
                                    !CafeStore.active({
                                      'slot': slot,
                                      'date': _date,
                                    })
                                ? null
                                : (_) => setState(() {
                                    _selectedSlot = slot;
                                    _reset();
                                  }),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 5,
                    children: [
                      for (final status in SeatStatus.values)
                        _LegendDot(
                          color: const [
                            Color(0xff27956e),
                            Color(0xffbb5256),
                            Color(0xff5486df),
                          ][status.index],
                          border: Colors.transparent,
                          label: _legendLabel(lang, status),
                        ),
                      if (cafe.reservations.isNotEmpty)
                        const _LegendDot(
                          color: Color(0xffb88435),
                          border: Colors.transparent,
                          label: 'Мои',
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    children: [
                      Text(
                        'Свободно $free из ${seats.length} · $_floor этаж',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _windowLabel(lang),
                        style: const TextStyle(letterSpacing: 2, fontSize: 11),
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (_, box) {
                          final columns = box.maxWidth >= 720
                              ? 3
                              : box.maxWidth >= 300
                              ? 2
                              : 1;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final table in _tables)
                                SizedBox(
                                  width:
                                      (box.maxWidth - 10 * (columns - 1)) /
                                      columns,
                                  child: _table(table, lang),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(_entranceLabel(lang)),
                      const SizedBox(height: 10),
                      if (service.guest)
                        const ConnectionLabel()
                      else if (widget.onConfirmBooking == null)
                        Text(
                          _demoNotice(lang),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final Color border;
  final String label;

  const _LegendDot({
    required this.color,
    required this.border,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: border, width: 1.4),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
