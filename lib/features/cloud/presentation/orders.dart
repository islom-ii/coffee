part of 'shell.dart';

class CourierCalls extends StatelessWidget {
  final String branch;
  final String? focus;
  const CourierCalls(this.branch, {this.focus, super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: focus == null ? null : AppBar(title: const Text('Вызов курьера')),
    body: Feed(
      'deliveryCalls',
      branch: branch,
      role: 'courier',
      allowEmpty: true,
      (rows) {
        final calls = [...rows];
        final first = calls.indexWhere((item) => item['id'] == focus);
        if (first > 0) calls.insert(0, calls.removeAt(first));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Готовы к выдаче · ${calls.length}',
              style: context.theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            if (focus != null && first == -1)
              const Text('Вызов больше недоступен. Проверьте свои заказы.'),
            if (calls.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(
                  child: Text('Новые вызовы появятся здесь автоматически.'),
                ),
              ),
            for (final call in calls)
              _CallCard(call, branch, key: ValueKey(call['id'])),
          ],
        );
      },
    ),
  );
}

class _CallCard extends StatefulWidget {
  final RowData data;
  final String branch;
  const _CallCard(this.data, this.branch, {super.key});
  @override
  State<_CallCard> createState() => _CallCardState();
}

class _CallCardState extends State<_CallCard> {
  bool busy = false;
  Future<void> claim() async {
    if (busy) return;
    final id = widget.data['id'] as String, branch = widget.branch;
    // The call disappears from the feed in the same commit as assignment.
    final nav = Navigator.of(context),
        messenger = ScaffoldMessenger.of(context);
    final owner = api.uid;
    setState(() => busy = true);
    try {
      await api.run('claim', {'id': id});
      if (nav.mounted && owner == api.uid) {
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => Orders(branch, 'courier', focus: id),
          ),
        );
      }
    } catch (e) {
      if (messenger.mounted && owner == api.uid) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              e is String
                  ? e
                  : 'Не удалось принять вызов. Проверьте свои заказы.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.data;
    return Card(
      margin: const EdgeInsets.only(top: 14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "№ ${call['number']} · ${call['zone']}",
              style: context.theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              "Готов с ${clock(bishkek(call['readyAt']))} · адрес откроется после принятия",
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: busy ? null : claim,
              icon: const Icon(Icons.delivery_dining),
              label: Text(busy ? 'Назначаем…' : 'Принять доставку'),
            ),
          ],
        ),
      ),
    );
  }
}

class CourierMapList extends StatelessWidget {
  final String branch;
  const CourierMapList(this.branch, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Карта доставок')),
    body: Feed('orders', branch: branch, role: 'courier', allowEmpty: true, (
      rows,
    ) {
      final active = rows
          .where((o) => !['completed', 'cancelled'].contains(o['status']))
          .toList();
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (active.isEmpty)
            const Text(
              'Нет активных доставок. Примите заказ во вкладке «Вызовы».',
            ),
          for (final o in active)
            Card(
              child: ListTile(
                leading: const Icon(Icons.route),
                title: Text("№ ${o['number']} · ${o['address']}"),
                subtitle: Text(
                  readPoint(o) == null ? 'В заказе нет метки' : o.label,
                ),
                trailing: const Icon(Icons.map_outlined),
                onTap: readPoint(o) == null
                    ? null
                    : () => showRoutePage(
                        context,
                        o,
                        origin: readPoint(o['origin']),
                      ),
              ),
            ),
        ],
      );
    }),
  );
}

class Orders extends StatefulWidget {
  final String branch, role;
  final String? focus;
  final bool alerts;
  const Orders(
    this.branch,
    this.role, {
    this.focus,
    this.alerts = true,
    super.key,
  });
  @override
  State<Orders> createState() => _OrdersState();
}

class _OrdersState extends State<Orders> {
  late final b = widget.branch, r = widget.role;
  String? filter;
  Set<String>? seen;
  void notice(List<RowData> rows) {
    if (widget.focus != null || !(r == 'kitchen' || r == 'admin')) return;
    final ids = rows.map((o) => o['id'] as String).toSet();
    final fresh =
        seen != null &&
        rows.any((o) => o['status'] == 'new' && !seen!.contains(o['id']));
    seen = ids;
    if (fresh &&
        widget.alerts &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      HapticFeedback.mediumImpact();
    }
  }

  Widget board(List<RowData> rows) {
    final lanes = <String, List<RowData>>{
      'В очереди': rows
          .where((o) => ['new', 'accepted'].contains(o['status']))
          .toList(),
      'Готовятся': rows.where((o) => o['status'] == 'cooking').toList(),
      'На выдаче': rows.where((o) => o['status'] == 'ready').toList(),
    };
    return LayoutBuilder(
      builder: (_, box) {
        Widget header(String name, int n) => Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Text('$name · $n', style: context.theme.textTheme.titleMedium),
        );
        if (box.maxWidth < 940) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 30),
            children: [
              for (final lane in lanes.entries)
                if (lane.value.isNotEmpty) ...[
                  header(lane.key, lane.value.length),
                  for (final o in lane.value)
                    Ticket(o, r, key: ValueKey(o['id'])),
                ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final lane in lanes.entries)
              Expanded(
                child: Column(
                  children: [
                    header(lane.key, lane.value.length),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final o in lane.value)
                            Ticket(o, r, key: ValueKey(o['id'])),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.focus == null ? null : AppBar(title: const Text('Заказ')),
    body: Feed(
      widget.focus == null ? 'orders' : 'order:${widget.focus}',
      role: r,
      branch: b,
      allowEmpty: true,
      (rows) {
        notice(rows);
        if (rows.isEmpty) {
          return Center(
            child: Text(
              widget.focus == null
                  ? 'Новые заказы появятся здесь автоматически'
                  : 'Заказ больше не активен',
            ),
          );
        }
        if (widget.focus != null) {
          return ListView(
            padding: const EdgeInsets.all(10),
            children: [Ticket(rows.first, r)],
          );
        }
        if (r == 'kitchen') return board(rows);
        final shift = rows.where(
          (o) =>
              o['status'] == 'completed' &&
              o['payment'] == 'cash' &&
              DateUtils.isSameDay(
                bishkek(o['completedAt'] ?? o['createdAt']),
                localNow,
              ),
        );
        return Column(
          children: [
            if (r == 'courier')
              Text(
                'Наличные за день · ${shift.fold<int>(0, (s, o) => s + (o['total'] as int))} сом',
              ),
            if (r == 'admin')
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final k in [null, ...statusNames.keys])
                      ChoiceChip(
                        label: Text(
                          "${statusNames[k] ?? 'Все'} · ${rows.where((o) => k == null || o['status'] == k).length}",
                        ),
                        selected: filter == k,
                        onSelected: (_) => setState(() => filter = k),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(10),
                children: [
                  for (final o in rows)
                    if (filter == null || filter == o['status'])
                      Ticket(o, r, key: ValueKey(o['id'])),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class Ticket extends StatelessWidget {
  final RowData o;
  final String role;
  const Ticket(this.o, this.role, {super.key});
  @override
  Widget build(BuildContext context) {
    final id = o['id'],
        s = o['status'],
        admin = role == 'admin',
        guest = role == 'guest',
        kds = role == 'kitchen',
        courier = role == 'courier';
    final lines = (o['items'] as List).cast<RowData>();
    final delivery = o['type'] == 'delivery', inside = o['type'] == 'dineIn';
    final path = [
      'new',
      'accepted',
      'cooking',
      'ready',
      if (delivery) ...['pickedUp', 'onTheWay', 'arrived'],
      'completed',
    ];
    Widget move(String next, String title) => FilledButton(
      onPressed: () => attempt(context, () async {
        final reason = next == 'cancelled'
            ? (admin ? await ask(context, 'Причина отмены') : 'Отменено гостем')
            : '';
        if (reason == null) return;
        await api.run('move', {'id': id, 'to': next, 'reason': reason});
        if (next == 'ready') {
          api.event('kds_order_ready', {
            'minutes':
                (DateTime.now().millisecondsSinceEpoch -
                    (o['acceptedAt'] ?? o['createdAt'])) ~/
                60000,
          });
        }
      }),
      child: Text(title),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  delivery
                      ? Icons.delivery_dining
                      : inside
                      ? Icons.table_restaurant
                      : Icons.shopping_bag_outlined,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "№ ${o['number']} · ${o.label}",
                    style: context.theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            if (s != 'cancelled')
              TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: 0,
                  end: (path.indexOf(s) + 1) / path.length,
                ),
                duration: const Duration(milliseconds: 450),
                builder: (_, v, _) => LinearProgressIndicator(value: v),
              ),
            if (kds)
              StreamBuilder(
                stream: Stream.periodic(const Duration(seconds: 10)),
                builder: (_, snap) {
                  final m =
                      (DateTime.now().millisecondsSinceEpoch -
                          (o['acceptedAt'] ?? o['createdAt'])) ~/
                      60000;
                  return Text(
                    '$m мин',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: m >= 25
                          ? Colors.red
                          : m >= 15
                          ? Colors.amber
                          : null,
                    ),
                  );
                },
              ),
            Text(
              delivery
                  ? kds
                        ? (s == 'ready'
                              ? (o['courierAssigned'] == true
                                    ? 'Доставка · курьер назначен'
                                    : 'Доставка · ожидаем курьера')
                              : 'Доставка')
                        : o['address']
                  : inside
                  ? "Стол ${o['tableNo']}"
                  : 'Самовывоз',
            ),
            if (delivery && !kds && (o['details'] ?? '').isNotEmpty)
              SelectableText(
                o['details'],
                style: context.theme.textTheme.titleMedium,
              ),
            Text(
              "К ${bishkek(o['scheduledAt']).formatted} · приборов ${o['persons']}",
            ),
            if (o['comment'] != '')
              Text(o['comment'], style: context.theme.textTheme.titleMedium),
            for (final (i, l) in lines.indexed)
              Row(
                children: [
                  if (kds)
                    Checkbox(
                      value: l['done'],
                      onChanged: s != 'cooking'
                          ? null
                          : (v) => attempt(context, () async {
                              await api.run('check', {
                                'id': id,
                                'index': i,
                                'done': v,
                              });
                            }),
                    ),
                  Expanded(
                    child: Text(
                      "${l['quantity']} × ${l['title']}  ${(l['modifiers'] as List).map((m) => m['title']).join(', ')}",
                      style: kds ? context.theme.textTheme.titleLarge : null,
                    ),
                  ),
                ],
              ),
            Text(
              "${o['total']} сом · ${o['payment'] == 'cash'
                  ? 'Наличные'
                  : inside
                  ? 'У официанта'
                  : 'Карта (демо)'}",
            ),
            if (o['cancelReason'] != null) Text(o['cancelReason']),
            if (o['courier'] != null) Text("Курьер · ${o['courier']}"),
            if (guest)
              ExpansionTile(
                title: const Text('Этапы заказа'),
                children: [
                  for (final step in o['statusHistory'])
                    ListTile(
                      title: Text(statusNames[step['status']]!),
                      subtitle: Text(bishkek(step['at']).formatted),
                    ),
                ],
              ),
            Wrap(
              spacing: 6,
              children: [
                if (admin && s == 'new') move('accepted', 'Принять'),
                if ((guest && s == 'new') ||
                    (admin && !['completed', 'cancelled'].contains(s)))
                  move('cancelled', admin ? 'Отклонить' : 'Отменить'),
                if (kds && (s == 'new' || s == 'accepted'))
                  move('cooking', 'Начать готовить'),
                if (kds && s == 'cooking')
                  move(
                    'ready',
                    delivery ? 'Готово · позвать курьера' : 'Готово',
                  ),
                if ((admin || kds) && s == 'ready' && !delivery)
                  move('completed', inside ? 'Подано к столу' : 'Выдать'),
                if (admin &&
                    delivery &&
                    ['accepted', 'ready', 'cooking'].contains(s))
                  OutlinedButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      builder: (c) => Feed(
                        'users',
                        branch: o['branchId'],
                        role: role,
                        (users) => ListView(
                          children: [
                            for (final u in users)
                              ListTile(
                                title: Text(u['name']),
                                onTap: () => attempt(c, () async {
                                  await api.run('assign', {
                                    'id': id,
                                    'courierId': u['id'],
                                  });
                                  if (c.mounted) Navigator.pop(c);
                                }),
                              ),
                          ],
                        ),
                      ),
                    ),
                    child: const Text('Назначить курьера'),
                  ),
                if (courier && s == 'ready') move('pickedUp', 'Забрал заказ'),
                if (courier && s == 'pickedUp') move('onTheWay', 'В путь'),
                if (courier && s == 'onTheWay') move('arrived', 'Я у гостя'),
                if (courier && s == 'arrived')
                  move('completed', 'Передал заказ'),
                if (courier && !['completed', 'cancelled'].contains(s))
                  if (readPoint(o) != null)
                    OutlinedButton.icon(
                      onPressed: () => showRoutePage(
                        context,
                        o,
                        origin: readPoint(o['origin']),
                      ),
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Маршрут на карте'),
                    )
                  else
                    TextButton(
                      onPressed: () => maps(o['address']),
                      child: const Text('Найти адрес в 2ГИС'),
                    ),
                if (!['completed', 'cancelled'].contains(s) &&
                    ((courier && o['phone'] != null) ||
                        guest && o['courierPhone'] != null))
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri(
                        scheme: 'tel',
                        path: courier ? o['phone'] : o['courierPhone'],
                      ),
                    ),
                    child: const Text('Позвонить'),
                  ),
                if (guest)
                  TextButton(
                    onPressed: () =>
                        context.page(Chat(o['branchId'], api.uid, order: id)),
                    child: const Text('Поддержка'),
                  ),
                if (guest && s == 'completed')
                  TextButton(
                    onPressed: () => review(context, id),
                    child: const Text('Оценить'),
                  ),
                if (guest)
                  TextButton(
                    onPressed: () => attempt(context, () async {
                      final basket = context.read<BasketCubit>();
                      int skipped = 0;
                      for (final l in lines) {
                        final dish = await api.getDoc("dishes/${l['dishId']}");
                        if (dish == null ||
                            dish['isHidden'] == true ||
                            await api.getDoc(
                                  "branches/${widgetBranch()}/stopList/${l['dishId']}",
                                ) !=
                                null) {
                          skipped++;
                          continue;
                        }
                        final opts = <RowData>[
                          for (final g in dish['modifierGroups'] ?? [])
                            for (final op in g['options'])
                              if ((l['modifiers'] as List).any(
                                (m) => m['id'] == op['id'],
                              ))
                                op,
                        ];
                        if (opts.length != l['modifiers'].length) {
                          skipped++;
                          continue;
                        }
                        basket.change(
                          {...dish, 'id': l['dishId']},
                          opts,
                          l['quantity'],
                        );
                      }
                      api.event('reorder');
                      if (context.mounted) {
                        context.note(
                          skipped > 0
                              ? 'Пропущено недоступных позиций: $skipped'
                              : 'Добавлено по текущим ценам',
                        );
                      }
                    }),
                    child: const Text('Повторить'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String widgetBranch() => api.branch;
}

void review(BuildContext context, String id) {
  int rating = 5;
  String text = '';
  final tags = <String>{};
  showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (_, set) => AlertDialog(
        title: Text('Оценка · $rating'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Slider(
                value: rating.toDouble(),
                min: 1,
                max: 5,
                divisions: 4,
                onChanged: (v) => set(() => rating = v.round()),
              ),
              Wrap(
                children: [
                  for (final t in ['Вкусно', 'Быстро', 'Холодное'])
                    FilterChip(
                      label: Text(t),
                      selected: tags.contains(t),
                      onSelected: (v) =>
                          set(() => v ? tags.add(t) : tags.remove(t)),
                    ),
                ],
              ),
              TextField(onChanged: (v) => text = v),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => attempt(ctx, () async {
              await api.run('review', {
                'id': id,
                'rating': rating,
                'tags': tags.toList(),
                'text': text,
              });
              api.event('review_left');
              if (ctx.mounted) Navigator.pop(ctx);
            }),
            child: const Text('Отправить'),
          ),
        ],
      ),
    ),
  );
}

class Rewards extends StatelessWidget {
  final RowData user;
  const Rewards(this.user, {super.key});
  @override
  Widget build(BuildContext context) {
    final spent = user['totalSpent'] as int,
        level = LoyaltyLevel.forSpend(spent);
    return Scaffold(
      appBar: AppBar(title: const Text('Карта гостя')),
      body: Column(
        children: [
          QrImageView(data: api.uid, size: 145, backgroundColor: Colors.white),
          Text(
            "${user['loyaltyLevel']} · ${level.rate}% · ${user['bonusBalance']} бонусов",
          ),
          if (level != LoyaltyLevel.gold) ...[
            LinearProgressIndicator(
              value:
                  (spent - level.threshold) /
                  (LoyaltyLevel.values[level.index + 1].threshold -
                      level.threshold),
            ),
            Text(
              'До следующего уровня ${LoyaltyLevel.values[level.index + 1].threshold - spent} сом',
            ),
          ],
          Expanded(
            child: Feed(
              'bonusHistory',
              (r) => ListView(
                children: [
                  for (final v in r)
                    ListTile(
                      title: Text("${v['amount']} бонусов"),
                      subtitle: Text(bishkek(v['createdAt']).formatted),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
