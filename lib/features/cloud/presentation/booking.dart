part of 'shell.dart';

class Bookings extends StatefulWidget {
  final String branch, role;
  const Bookings(this.branch, this.role, {super.key});
  @override
  State<Bookings> createState() => _BookingsState();
}

class _BookingsState extends State<Bookings> {
  late final b = widget.branch, admin = widget.role == 'admin';
  late final locks = api.locks(b);
  late final info = api.getDoc('branches/$b');
  DateTime day = localNow.add(const Duration(days: 1));
  int? start, table;
  int guests = 2;
  String wish = '';
  bool busy = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(admin ? 'Брони филиала' : 'Мои брони')),
    body: Feed(
      'bookings',
      role: widget.role,
      branch: b,
      allowEmpty: true,
      (rows) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          ExpansionTile(
            initiallyExpanded: rows.isEmpty,
            title: Text(admin ? 'Схема зала' : 'Выбрать стол'),
            children: [
              ListTile(
                title: Text(day.formatted.split(' · ').first),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: day,
                    firstDate: localNow,
                    lastDate: localNow.add(const Duration(days: 30)),
                  );
                  if (date != null) {
                    setState(() {
                      day = date;
                      start = null;
                      table = null;
                    });
                  }
                },
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final s in Slots()(
                      day,
                      '10:00',
                      '22:00',
                      inclusive: true,
                    ))
                      if (s.isAfter(localNow))
                        ChoiceChip(
                          label: Text(clock(s)),
                          selected: start == instant(s),
                          onSelected: (_) => setState(() {
                            start = instant(s);
                            table = null;
                          }),
                        ),
                  ],
                ),
              ),
              if (!admin)
                Row(
                  children: [
                    Text('Гостей · $guests'),
                    IconButton(
                      onPressed: guests > 1
                          ? () => setState(() {
                              guests--;
                              table = null;
                            })
                          : null,
                      icon: const Icon(Icons.remove),
                    ),
                    IconButton(
                      onPressed: guests < 20
                          ? () => setState(() {
                              guests++;
                              table = null;
                            })
                          : null,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              if (start != null)
                FutureBuilder(
                  future: info,
                  builder: (_, snap) => StreamBuilder(
                    stream: locks,
                    builder: (_, l) {
                      if (l.hasError || snap.hasError) {
                        return const Text('Не удалось получить занятость');
                      }
                      if (!l.hasData || !snap.hasData) {
                        return const CircularProgressIndicator();
                      }
                      final taken = l.data!
                          .where(
                            (lock) => (lock['start'] - start!).abs() < 7200000,
                          )
                          .map((lock) => lock['tableNo'])
                          .toSet();
                      return Column(
                        children: [
                          for (final floor
                              in (snap.data!['tables'] as List)
                                  .map((t) => t['floor'])
                                  .toSet()) ...[
                            Text(
                              '$floor этаж',
                              style: context.theme.textTheme.titleMedium,
                            ),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final t in snap.data!['tables'])
                                  if (t['floor'] == floor)
                                    ChoiceChip(
                                      avatar: Icon(
                                        taken.contains(t['no'])
                                            ? Icons.lock
                                            : Icons.table_restaurant,
                                        color: taken.contains(t['no'])
                                            ? Colors.red
                                            : Colors.green,
                                      ),
                                      label: Text(
                                        "№${t['no']} · ${t['seats']} мест",
                                      ),
                                      selected: table == t['no'],
                                      onSelected:
                                          admin ||
                                              taken.contains(t['no']) ||
                                              t['seats'] < guests
                                          ? null
                                          : (_) =>
                                                setState(() => table = t['no']),
                                    ),
                              ],
                            ),
                          ],
                          if (!admin) ...[
                            TextField(
                              decoration: const InputDecoration(
                                labelText: 'Пожелания',
                              ),
                              onChanged: (v) => wish = v,
                            ),
                            FilledButton(
                              onPressed:
                                  busy || table == null || taken.contains(table)
                                  ? null
                                  : () async {
                                      setState(() => busy = true);
                                      await attempt(context, () async {
                                        await api.run('book', {
                                          'branchId': b,
                                          'tableNo': table,
                                          'guests': guests,
                                          'wish': wish,
                                          'start': start,
                                        });
                                        api.event('booking_created');
                                        if (context.mounted) {
                                          context.note('Заявка отправлена');
                                        }
                                      });
                                      if (mounted) {
                                        setState(() {
                                          busy = false;
                                          table = null;
                                        });
                                      }
                                    },
                              child: const Text('Забронировать на 2 часа'),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
          for (final row in rows)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text(
                      "Стол ${row['tableNo']} · ${bishkek(row['start']).formatted}",
                    ),
                    Text(
                      "${BookingStatus.values.byName(row['status']).title} · гостей ${row['guests']} · ${row['wish']}",
                    ),
                    Wrap(
                      children: [
                        for (final next in [
                          if (admin && row['status'] == 'pending') ...[
                            'confirmed',
                            'rejected',
                          ],
                          if (admin && row['status'] == 'confirmed') ...[
                            'visited',
                            'noShow',
                          ],
                          if (!admin &&
                              [
                                'confirmed',
                                'pending',
                              ].contains(row['status']) &&
                              row['start'] - instant(localNow) >= 7200000)
                            'cancelled',
                        ])
                          TextButton(
                            onPressed: () => attempt(context, () async {
                              await api.run('bookingStatus', {
                                'id': row['id'],
                                'to': next,
                              });
                            }),
                            child: Text(
                              const {
                                'confirmed': 'Подтвердить',
                                'rejected': 'Отклонить',
                                'visited': 'Пришли',
                                'noShow': 'Не пришли',
                                'cancelled': 'Отменить',
                              }[next]!,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
