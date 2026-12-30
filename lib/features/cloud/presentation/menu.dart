part of 'shell.dart';

Widget artwork(RowData dish, {double height = 160}) => Hero(
  tag: 'food-${dish['id']}',
  child: DishArtwork(
    categoryKey: dish['categoryId'],
    label: dish['title'],
    imageAssetPath: dish['photoUrl'] == null ? dish['asset'] : null,
    imageUrl: dish['photoUrl'],
    width: double.infinity,
    height: height,
  ),
);

class Menu extends StatefulWidget {
  final String branch;
  const Menu(this.branch, {super.key});
  @override
  State<Menu> createState() => _MenuState();
}

class _MenuState extends State<Menu> {
  late final stop = api.collection('branches/${widget.branch}/stopList');
  late final categories = api.collection('categories');
  final tags = <DishTag>{}, favorites = <String>{};
  final scroll = ScrollController();
  String query = '', category = '';
  double stride = 1, header = 132;
  int cols = 2;
  List<RowData> visible = [];
  List<RowData> groups = [];
  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      if (!scroll.hasClients || visible.isEmpty) return;
      final index = (((scroll.offset - header) / stride).floor() * cols).clamp(
        0,
        visible.length - 1,
      );
      final value = visible[index]['categoryId'];
      if (value != category) setState(() => category = value);
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: categories,
    builder: (_, cs) => StreamBuilder(
      stream: stop,
      builder: (_, ss) {
        if (ss.hasError || cs.hasError) {
          return Center(
            child: FilledButton(
              onPressed: () => setState(() {}),
              child: const Text('Повторить'),
            ),
          );
        }
        if (!ss.hasData || !cs.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final stopped = ss.data!.map((e) => e['id']).toSet();
        groups = cs.data!.where((c) => c['isHidden'] != true).toList()
          ..sort((a, b) => a['order'].compareTo(b['order']));
        int pos(RowData d) =>
            groups.indexWhere((g) => g['id'] == d['categoryId']);
        return Feed(
          'dishes',
          (rows) => LayoutBuilder(
            builder: (_, box) {
              cols = (box.maxWidth / 180).floor().clamp(2, 5);
              stride = 275;
              visible =
                  rows
                      .where(
                        (d) =>
                            pos(d) >= 0 &&
                            d['title'].toString().toLowerCase().contains(
                              query,
                            ) &&
                            tags.every(
                              (t) =>
                                  (d['tags'] as List? ?? []).contains(t.code),
                            ),
                      )
                      .toList()
                    ..sort(
                      (a, b) => pos(a) != pos(b)
                          ? pos(a) - pos(b)
                          : a['order'].compareTo(b['order']),
                    );
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Найти блюдо',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (v) => setState(() {
                        query = v.toLowerCase().trim();
                        scroll.jumpTo(0);
                      }),
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final tag in DishTag.values)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FilterChip(
                              avatar: Icon(
                                [
                                  Icons.local_fire_department,
                                  Icons.eco,
                                  Icons.star,
                                  Icons.fiber_new,
                                ][tag.index],
                                color: Colors.primaries[tag.index * 3],
                                size: 18,
                              ),
                              label: Text(tag.title),
                              selected: tags.contains(tag),
                              onSelected: (v) => setState(() {
                                if (v) {
                                  tags.add(tag);
                                } else {
                                  tags.remove(tag);
                                }
                                scroll.jumpTo(0);
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final g in groups)
                          TextButton(
                            onPressed: () {
                              final i = visible.indexWhere(
                                (d) => d['categoryId'] == g['id'],
                              );
                              if (i < 0) {
                                context.note(
                                  'Загрузите ещё или сбросьте фильтры',
                                );
                                return;
                              }
                              scroll.animateTo(
                                (header + (i ~/ cols) * stride).clamp(
                                  0,
                                  scroll.position.maxScrollExtent,
                                ),
                                duration: const Duration(milliseconds: 350),
                                curve: Curves.easeOut,
                              );
                            },
                            child: Text(
                              g['name'],
                              style: TextStyle(
                                fontWeight: category == g['id']
                                    ? FontWeight.w900
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: CustomScrollView(
                      controller: scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: header,
                            child: PageView(
                              children: [
                                for (final pair in [
                                  (
                                    'Бонусы за каждый заказ',
                                    'От 5% до 10% · карта гостя',
                                    'pizza',
                                  ),
                                  (
                                    'Обед в кафе',
                                    'Сканируйте QR-код на столе',
                                    'burger',
                                  ),
                                ])
                                  Container(
                                    margin: const EdgeInsets.all(10),
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(20),
                                      image: DecorationImage(
                                        image: AssetImage(
                                          'assets/dishes/${pair.$3}.jpg',
                                        ),
                                        fit: BoxFit.cover,
                                        colorFilter: const ColorFilter.mode(
                                          Colors.black54,
                                          BlendMode.darken,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          pair.$1,
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                        Text(
                                          pair.$2,
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (visible.isEmpty)
                          const SliverToBoxAdapter(
                            child: Center(child: Text('Блюда не найдены')),
                          ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          sliver: SliverGrid.builder(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cols,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  mainAxisExtent: stride - 10,
                                ),
                            itemCount: visible.length,
                            itemBuilder: (ctx, i) {
                              final d = visible[i];
                              final id = d['id'] as String;
                              final sold = stopped.contains(id);
                              void open() {
                                api.event('view_item', {'dish': id});
                                context.page(Detail(d, widget.branch));
                              }

                              return Hero(
                                tag: 'food-$id',
                                child: Material(
                                  color: Colors.transparent,
                                  child: IgnorePointer(
                                    ignoring: sold,
                                    child: ColorFiltered(
                                      colorFilter: ColorFilter.mode(
                                        sold ? Colors.grey : Colors.transparent,
                                        BlendMode.saturation,
                                      ),
                                      child:
                                          BlocBuilder<
                                            BasketCubit,
                                            List<BasketLine>
                                          >(
                                            builder: (ctx, all) {
                                              final lines = all
                                                  .where(
                                                    (line) =>
                                                        line.dish['id'] == id,
                                                  )
                                                  .toList();
                                              void adjust(int delta) {
                                                changeMenuLine(
                                                  ctx,
                                                  lines,
                                                  (line) => [
                                                    line.dish['title'],
                                                    ...line.options.map(
                                                      (o) => o['title'],
                                                    ),
                                                    '${line.unit.money} × ${line.quantity}',
                                                  ].join(' · '),
                                                  (line) => ctx
                                                      .read<BasketCubit>()
                                                      .change(
                                                        line.dish,
                                                        line.options,
                                                        delta,
                                                      ),
                                                );
                                              }

                                              return GlassDishCard(
                                                title: d['title'],
                                                categoryKey: d['categoryId'],
                                                photoAssetPath:
                                                    d['photoUrl'] == null
                                                    ? d['asset']
                                                    : null,
                                                photoUrl: d['photoUrl'],
                                                favorite: favorites.contains(
                                                  id,
                                                ),
                                                toggleFavorite: () =>
                                                    setState(() {
                                                      if (!favorites.add(id)) {
                                                        favorites.remove(id);
                                                      }
                                                    }),
                                                favoriteLabel: 'Избранное',
                                                onAdd: lines.isEmpty
                                                    ? open
                                                    : () => adjust(1),
                                                onRemove: () => adjust(-1),
                                                addLabel: lines.isEmpty
                                                    ? 'Выбрать'
                                                    : 'В корзину',
                                                quantity: lines.fold<int>(
                                                  0,
                                                  (sum, line) =>
                                                      sum + line.quantity,
                                                ),
                                                discount: 0,
                                                priceLabel: sold
                                                    ? 'Закончилось'
                                                    : (d['price'] as int).money,
                                                detailLabel: '${d['weight']} г',
                                                onTap: open,
                                              );
                                            },
                                          ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    ),
  );
}

class Detail extends StatefulWidget {
  final RowData dish;
  final String branch;
  const Detail(this.dish, this.branch, {super.key});
  @override
  State<Detail> createState() => _DetailState();
}

class _DetailState extends State<Detail> {
  late final d = widget.dish;
  late final model = menuCatalog
      .where(
        (item) =>
            item.id == d['id'] &&
            item.categoryKey == d['categoryId'] &&
            d['photoUrl'] == null &&
            item.photoAsset == d['asset'],
      )
      .firstOrNull;
  late final groups = (d['modifierGroups'] as List? ?? []).cast<RowData>();
  late final chosen = <String>{
    for (final g in groups)
      if (g['required'] == true) g['options'].first['id'] as String,
  };
  int n = 1;
  @override
  Widget build(BuildContext context) {
    final opts = <RowData>[
      for (final g in groups)
        for (final o in g['options'])
          if (chosen.contains(o['id'])) o,
    ];
    final line = BasketLine(d, opts, n);
    return Scaffold(
      appBar: AppBar(title: Text(d['title'])),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (model == null)
            artwork(d, height: 230)
          else
            DishStudio(
              key: ValueKey(d['id']),
              mix: DishMix(model!, const []),
              previewOnly: true,
              photo: artwork(d, height: 230),
              onChanged: () {},
            ),
          if (model != null)
            const Text(
              'Показана базовая подача без дополнительных опций.',
              style: TextStyle(fontSize: 12),
            ),
          const SizedBox(height: 12),
          Text(
            d['description'] ?? '',
            style: context.theme.textTheme.titleLarge,
          ),
          Text(
            "${d['weight']} г · ${d['kcal'] ?? '—'} ккал · Б ${d['protein'] ?? '—'} / Ж ${d['fat'] ?? '—'} / У ${d['carbs'] ?? '—'}",
          ),
          if ((d['allergens'] as List? ?? []).isEmpty)
            const Text('Состав и аллергены уточните у кафе')
          else
            Wrap(
              children: [
                for (final a in d['allergens'])
                  Chip(avatar: const Icon(Icons.info_outline), label: Text(a)),
              ],
            ),
          for (final g in groups) ...[
            Text(g['title'], style: context.theme.textTheme.titleMedium),
            Wrap(
              spacing: 6,
              children: [
                for (final o in g['options'])
                  FilterChip(
                    label: Text("${o['title']} · ${o['price']} сом"),
                    selected: chosen.contains(o['id']),
                    onSelected: (v) => setState(() {
                      if (g['type'] == 'single') {
                        for (final other in g['options']) {
                          chosen.remove(other['id']);
                        }
                      }
                      if (v || g['required'] == true) {
                        chosen.add(o['id']);
                      } else {
                        chosen.remove(o['id']);
                      }
                    }),
                  ),
              ],
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: n > 1 ? () => setState(() => n--) : null,
                icon: const Icon(Icons.remove),
              ),
              Text('$n'),
              IconButton(
                onPressed: n < 99 ? () => setState(() => n++) : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: StreamBuilder(
            stream: api.collection('branches/${widget.branch}/stopList'),
            builder: (_, s) {
              final sold = !s.hasData || s.data!.any((r) => r['id'] == d['id']);
              return FilledButton(
                onPressed: sold
                    ? null
                    : () {
                        context.read<BasketCubit>().change(d, opts, n);
                        api.event('add_to_cart', {
                          'dish': d['id'],
                          'quantity': n,
                          'modifiers': opts.map((o) => o['title']).join(','),
                        });
                        Navigator.pop(context);
                      },
                child: Text(
                  sold ? 'Недоступно' : 'В корзину · ${(line.unit * n).money}',
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class Cart extends StatefulWidget {
  final String branch;
  final RowData user;
  const Cart(this.branch, this.user, {super.key});
  @override
  State<Cart> createState() => _CartState();
}

class _CartState extends State<Cart> {
  late final info = api.getDoc('branches/${widget.branch}');
  late final stop = api.collection('branches/${widget.branch}/stopList');
  DeliveryAddress? destination;
  String draft = '';
  Future<void> chooseAddress(RowData branch) async {
    final selected = await context.page<DeliveryAddress>(
      GuestDeliveryAddressPage(
        local: false,
        initial: destination,
        text: draft,
        center: readPoint(branch) ?? oshCenter,
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      destination = selected;
      draft = selected.label;
    });
  }

  String comment = '', payment = 'cash', promo = '';
  String? zone;
  bool spend = false, busy = false;
  int persons = 1, discount = 0, quoted = -1;
  int? table;
  OrderType type = OrderType.delivery;
  int? time;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<BasketCubit, List<BasketLine>>(
    builder: (context, lines) {
      if (lines.isEmpty) return const Center(child: Text('Корзина пуста'));
      final basket = context.read<BasketCubit>();
      final sub = lines.fold<int>(0, (s, l) => s + l.unit * l.quantity);
      return FutureBuilder(
        future: info,
        builder: (_, b) {
          if (b.hasError) {
            return const Center(child: Text('Не удалось загрузить филиал'));
          }
          if (!b.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final branch = b.data!;
          final delivery = type == OrderType.delivery,
              inside = type == OrderType.dineIn;
          final now = localNow, open = BranchOpen()(branch, now);
          final day = now.add(Duration(days: open ? 0 : 1));
          final slots = Slots()(
            day,
            branch['openAt'],
            branch['closeAt'],
          ).where((s) => s.isAfter(now)).toList();
          final zones = (branch['deliveryZones'] as List).cast<RowData>();
          final selected = delivery
              ? zones.where((z) => z['name'] == zone).firstOrNull
              : null;
          final fee = (selected?['price'] ?? 0) as int;
          final applied = sub == quoted ? discount : 0;
          final points = spend ? (widget.user['bonusBalance'] ?? 0) as int : 0;
          final total = OrderTotal()(sub, fee, applied, points);
          return StreamBuilder(
            stream: stop,
            builder: (_, s) {
              final stopped = lines
                  .where(
                    (l) => s.data?.any((d) => d['id'] == l.dish['id']) ?? false,
                  )
                  .toList();
              return ListView(
                padding: cartListPadding(context),
                children: [
                  for (final l in lines)
                    CartDishTile(
                      key: ValueKey(l.key),
                      title: l.dish['title'],
                      options: l.options.map((o) => o['title']).join(' · '),
                      weight: l.dish['weight'] == null
                          ? ''
                          : "${l.dish['weight']} ${l.dish['categoryId'] == 'drinks' ? 'мл' : 'г'}",
                      artwork: DishArtwork(
                        categoryKey: l.dish['categoryId'],
                        label: l.dish['title'],
                        imageAssetPath: l.dish['photoUrl'] == null
                            ? l.dish['asset']
                            : null,
                        imageUrl: l.dish['photoUrl'],
                        radius: 15,
                      ),
                      quantity: l.quantity,
                      unitPrice: l.unit,
                      soldOut: stopped.contains(l),
                      onLess: busy
                          ? null
                          : () => basket.change(l.dish, l.options, -1),
                      onMore: busy || l.quantity >= 99
                          ? null
                          : () => basket.change(l.dish, l.options, 1),
                    ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final t in OrderType.values)
                        ChoiceChip(
                          label: Text(t.title),
                          selected: type == t,
                          onSelected: (_) => setState(() => type = t),
                        ),
                    ],
                  ),
                  if (delivery) ...[
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.place_outlined),
                        title: Text(
                          destination?.label ?? 'Укажите адрес доставки',
                        ),
                        subtitle: Text(
                          destination == null
                              ? 'Улица, дом и точка входа'
                              : destination!.details.isEmpty
                              ? 'Вход отмечен'
                              : destination!.details,
                        ),
                        trailing: const Icon(Icons.edit_location_alt_outlined),
                        onTap: busy ? null : () => chooseAddress(branch),
                      ),
                    ),
                    if (api.uid.isNotEmpty)
                      StreamBuilder(
                        stream: api.collection('users/${api.uid}/addresses'),
                        builder: (_, a) => Wrap(
                          spacing: 6,
                          children: [
                            for (final row in a.data ?? <RowData>[])
                              ActionChip(
                                label: Text(
                                  row['label'] ?? row['address'] ?? 'Адрес',
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onPressed: busy
                                    ? null
                                    : () {
                                        setState(() {
                                          destination = DeliveryAddress.from(
                                            row,
                                          );
                                          draft =
                                              row['label'] ??
                                              row['address'] ??
                                              '';
                                        });
                                        if (destination == null) {
                                          chooseAddress(branch);
                                        }
                                      },
                              ),
                            if (destination != null)
                              TextButton.icon(
                                icon: const Icon(Icons.bookmark_add_outlined),
                                onPressed: () => attempt(context, () async {
                                  await api.run('address', {
                                    'fields': {
                                      ...destination!.fields,
                                      'label': destination!.label,
                                    },
                                  });
                                  if (context.mounted) {
                                    context.note('Адрес сохранён');
                                  }
                                }),
                                label: const Text('Сохранить адрес'),
                              ),
                          ],
                        ),
                      ),
                    for (final z in zones)
                      ListTile(
                        onTap: () => setState(() => zone = z['name']),
                        selected: z == selected,
                        title: Text(z['name']),
                        subtitle: Text(
                          "От ${z['minOrder']} сом · доставка ${z['price']} сом",
                        ),
                        trailing: z == selected
                            ? const Icon(Icons.check)
                            : null,
                      ),
                  ],
                  if (inside)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.qr_code_scanner),
                      label: Text(
                        table == null ? 'Сканировать QR стола' : 'Стол №$table',
                      ),
                      onPressed: () async {
                        final result = await context.page<int>(
                          Scanner(widget.branch, [
                            for (final t in branch['tables']) t['no'],
                          ]),
                        );
                        if (result != null && mounted) {
                          setState(() => table = result);
                          api.event('qr_scanned');
                        }
                      },
                    ),
                  if (!open) const Text('Закрыто · доступен заказ на завтра'),
                  Wrap(
                    spacing: 6,
                    children: [
                      if (open)
                        ChoiceChip(
                          label: const Text('Как можно скорее'),
                          selected: time == null,
                          onSelected: (_) => setState(() => time = null),
                        ),
                      for (final slot in slots)
                        ChoiceChip(
                          label: Text(clock(slot)),
                          selected: time == instant(slot),
                          onSelected: (_) =>
                              setState(() => time = instant(slot)),
                        ),
                    ],
                  ),
                  if (inside)
                    const Text('Оплата у официанта')
                  else
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final p in ['cash', 'card'])
                          ChoiceChip(
                            label: Text(
                              p == 'cash' ? 'Наличные' : 'Карта · имитация',
                            ),
                            selected: p == payment,
                            onSelected: (_) => setState(() => payment = p),
                          ),
                      ],
                    ),
                  TextField(
                    maxLength: 250,
                    decoration: const InputDecoration(
                      labelText: 'Комментарий к заказу',
                    ),
                    onChanged: (v) => comment = v,
                  ),
                  Row(
                    children: [
                      Text('Приборы · $persons'),
                      IconButton(
                        onPressed: persons > 0
                            ? () => setState(() => persons--)
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      IconButton(
                        onPressed: persons < 50
                            ? () => setState(() => persons++)
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  if (api.uid.isNotEmpty) ...[
                    OutlinedButton(
                      onPressed: () => attempt(context, () async {
                        final code = await ask(context, 'Промокод');
                        if (code == null) return;
                        if (code.isEmpty) {
                          setState(() => quoted = -1);
                          return;
                        }
                        final value = await api.run('quote', {
                          'code': code.toUpperCase(),
                          'subtotal': sub,
                        });
                        if (mounted) {
                          setState(() {
                            quoted = sub;
                            discount = int.parse(value);
                            promo = code.toUpperCase();
                          });
                        }
                        api.event('promo_applied');
                      }),
                      child: Text(
                        applied > 0
                            ? '$promo · −$applied сом'
                            : 'Ввести промокод',
                      ),
                    ),
                    SwitchListTile(
                      title: Text(
                        "Бонусы · ${widget.user['bonusBalance'] ?? 0}",
                      ),
                      subtitle: Text(
                        'До 30% · списать ${OrderTotal().used(sub, applied, points)}',
                      ),
                      value: spend,
                      onChanged: (v) => setState(() => spend = v),
                    ),
                  ],
                  if (stopped.isNotEmpty)
                    const Text('Удалите недоступные позиции'),
                  FilledButton(
                    onPressed: busy || stopped.isNotEmpty || !s.hasData
                        ? null
                        : () async {
                            if (api.uid.isEmpty) {
                              context.page(const Login());
                              return;
                            }
                            if (delivery &&
                                (selected == null ||
                                    sub < selected['minOrder'] ||
                                    destination == null)) {
                              context.note(
                                'Проверьте адрес, район и минимальную сумму',
                              );
                              return;
                            }
                            if (inside && table == null) {
                              context.note('Отсканируйте QR стола');
                              return;
                            }
                            if (!open && time == null) {
                              context.note('Выберите время на завтра');
                              return;
                            }
                            setState(() => busy = true);
                            api.event('begin_checkout');
                            await attempt(context, () async {
                              final id = await api.run('order', {
                                'branchId': widget.branch,
                                'type': type.name,
                                'lines': lines.map((l) => l.request).toList(),
                                'total': total,
                                'spend': spend,
                                'promoCode': applied > 0 ? promo : null,
                                'zone': zone,
                                if (delivery) ...destination!.fields,
                                'payment': inside ? 'atTable' : payment,
                                'persons': persons,
                                'comment': comment,
                                'scheduledAt': time,
                                'tableNo': inside ? table : null,
                              });
                              basket.clear();
                              api.event('purchase', {
                                'value': total,
                                'currency': 'KGS',
                                'transaction_id': id,
                                'order_type': type.name,
                              });
                              if (points > 0) api.event('bonus_spent');
                              if (context.mounted) {
                                context.note(
                                  payment == 'card' && !inside
                                      ? 'Имитация оплаты успешна'
                                      : 'Заказ отправлен',
                                );
                                context.page(
                                  Orders(widget.branch, 'guest', focus: id),
                                );
                              }
                            });
                            if (mounted) setState(() => busy = false);
                          },
                    child: Text(
                      busy
                          ? (payment == 'card' ? 'Оплата…' : 'Оформляем…')
                          : api.uid.isEmpty
                          ? 'Войти для заказа'
                          : 'Оформить · ${total.money}',
                    ),
                  ),
                ],
              );
            },
          );
        },
      );
    },
  );
}

class Scanner extends StatefulWidget {
  final String branch;
  final List<int> tables;
  const Scanner(this.branch, this.tables, {super.key});
  @override
  State<Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<Scanner> {
  bool done = false;
  String? last;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('QR столика')),
    body: MobileScanner(
      onDetect: (capture) {
        final raw = capture.barcodes.firstOrNull?.rawValue;
        if (done || raw == null || last == raw) return;
        last = raw;
        final table = ParseTableCode()(raw, widget.branch, widget.tables);
        if (table == null) {
          context.note('QR другого филиала или неизвестный стол');
          return;
        }
        done = true;
        Navigator.pop(context, table);
      },
    ),
  );
}
