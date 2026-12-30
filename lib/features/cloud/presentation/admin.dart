part of 'shell.dart';

class Management extends StatelessWidget {
  final String branch;
  const Management(this.branch, {super.key});
  @override
  Widget build(BuildContext context) => ListView(
    children: [
      ListTile(
        title: const Text('Статистика'),
        leading: const Icon(Icons.insights),
        onTap: () => context.page(Stats(branch)),
      ),
      ListTile(
        title: const Text('Меню и стоп-лист'),
        leading: const Icon(Icons.restaurant_menu),
        onTap: () => context.page(Editor(branch)),
      ),
      ListTile(
        title: const Text('Промокоды'),
        onTap: () => context.page(const Promos()),
      ),
      ListTile(
        title: const Text('Категории'),
        onTap: () => context.page(const Categories()),
      ),
      ListTile(
        title: const Text('Назначить сотрудника'),
        subtitle: const Text('Приглашение по номеру и личному нику'),
        onTap: () => attempt(context, () async {
          final phone = await ask(context, 'Телефон сотрудника');
          if (phone == null || !context.mounted) return;
          if (!phone.validPhone) throw 'Укажите номер с кодом страны';
          final nick = await ask(context, 'Ник сотрудника · 3–32 символа');
          if (nick == null || !context.mounted) return;
          if (!_nickPattern.hasMatch(nick)) throw 'Ник должен содержать от 3 до 32 латинских букв, цифр или . _ -';
          final role = await showDialog<String>(
            context: context,
            builder: (c) => SimpleDialog(
              title: Text('$nick · $phone · $branch'),
              children: [
                for (final e in {
                  'kitchen': 'Кухня',
                  'courier': 'Курьер',
                }.entries)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(c, e.key),
                    child: Text(e.value),
                  ),
              ],
            ),
          );
          if (role != null) {
            await api.run('staff', {
              'role': role,
              'phone': phone,
              'nick': nick,
            });
            if (context.mounted) {
              context.note(
                'Приглашение создано. Сотрудник подтвердит номер и задаст личный пароль.',
              );
            }
          }
        }),
      ),
      FutureBuilder(
        future: api.getDoc('branches/$branch'),
        builder: (_, s) => ExpansionTile(
          title: const Text('QR-коды столиков'),
          children: [
            for (final t in s.data?['tables'] ?? [])
              ListTile(
                title: Text("Стол №${t['no']} · ${t['floor']} этаж"),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text("Стол №${t['no']}"),
                    scrollable: true,
                    content: SizedBox.square(
                      dimension: 210,
                      child: QrImageView(
                        data: jsonEncode({
                          'branchId': branch,
                          'tableNo': t['no'],
                        }),
                        size: 210,
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class Stats extends StatefulWidget {
  final String branch;
  const Stats(this.branch, {super.key});
  @override
  State<Stats> createState() => _StatsState();
}

class _StatsState extends State<Stats> {
  int days = 1;
  Future<List<RowData>> fetch() {
    final n = localNow;
    return api.range(
      widget.branch,
      instant(DateTime.utc(n.year, n.month, n.day - days + 1)),
    );
  }

  late Future<List<RowData>> data = fetch();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Статистика')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          children: [
            for (final k in {1: 'День', 7: 'Неделя', 30: '30 дней'}.entries)
              ChoiceChip(
                label: Text(k.value),
                selected: days == k.key,
                onSelected: (_) => setState(() {
                  days = k.key;
                  data = fetch();
                }),
              ),
          ],
        ),
        FutureBuilder(
          future: data,
          builder: (_, s) {
            if (s.hasError) {
              return TextButton(
                onPressed: () => setState(() => data = fetch()),
                child: const Text('Повторить'),
              );
            }
            if (!s.hasData) return const LinearProgressIndicator();
            final rows = s.data!
                .where((o) => o['status'] == 'completed')
                .toList();
            if (rows.isEmpty) return const Text('Нет завершённых заказов');
            final sum = rows.fold<int>(0, (a, o) => a + (o['total'] as int));
            final hours = List.filled(24, 0), counts = <String, int>{};
            for (final o in rows) {
              hours[bishkek(o['createdAt']).hour]++;
              for (final item in o['items']) {
                final title = item['title'];
                counts[title] =
                    (counts[title] ?? 0) + (item['quantity'] as int);
              }
            }
            final top = counts.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sum.money, style: context.theme.textTheme.headlineLarge),
                Text(
                  'Заказов ${rows.length} · средний чек ${(sum / rows.length).round().money}',
                ),
                for (final t in OrderType.values)
                  Text(
                    '${t.title} · ${(100 * rows.where((o) => o['type'] == t.name).length / rows.length).round()}%',
                  ),
                const SizedBox(height: 15),
                const Text('Заказы по часам'),
                SizedBox(
                  height: 200,
                  child: BarChart(
                    BarChartData(
                      barGroups: [
                        for (final (i, v) in hours.indexed)
                          BarChartGroupData(
                            x: i,
                            barRods: [BarChartRodData(toY: v.toDouble())],
                          ),
                      ],
                    ),
                  ),
                ),
                const Text('Популярные блюда'),
                for (final e in top.take(10))
                  ListTile(title: Text(e.key), trailing: Text('${e.value}')),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class Categories extends StatelessWidget {
  const Categories({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Категории'),
      actions: [
        IconButton(
          onPressed: () => attempt(context, () async {
            final name = await ask(context, 'Название');
            if (name == null || name.isEmpty) return;
            await api.run('menu', {
              'category': true,
              'fields': {
                'name': name,
                'order': DateTime.now().millisecondsSinceEpoch,
                'isHidden': false,
              },
            });
          }),
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    body: Feed('categories', (rows) {
      final sorted = rows.toList()
        ..sort((a, b) => a['order'].compareTo(b['order']));
      return ReorderableListView(
        onReorderItem: (i, j) => attempt(context, () async {
          sorted.insert(j, sorted.removeAt(i));
          for (final (pos, c) in sorted.indexed) {
            await api.run('menu', {
              'category': true,
              'id': c['id'],
              'fields': {'order': pos},
            });
          }
        }),
        children: [
          for (final c in sorted)
            SwitchListTile(
              key: ValueKey(c['id']),
              title: Text(c['name']),
              value: c['isHidden'] != true,
              onChanged: (v) => attempt(context, () async {
                await api.run('menu', {
                  'category': true,
                  'id': c['id'],
                  'fields': {'isHidden': !v},
                });
              }),
            ),
        ],
      );
    }),
  );
}

class Promos extends StatelessWidget {
  const Promos({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Промокоды'),
      actions: [
        IconButton(
          icon: const Icon(Icons.add),
          onPressed: () => edit(context, {}, true),
        ),
      ],
    ),
    body: Feed(
      'promoCodes',
      role: 'admin',
      (rows) => ListView(
        children: [
          for (final row in rows)
            ListTile(
              title: Text(row['id']),
              subtitle: Text(
                "Использовано ${row['usedCount']} из ${row['usageLimit']}",
              ),
              onTap: () => edit(context, row, true),
            ),
        ],
      ),
    ),
  );
}

class Editor extends StatelessWidget {
  final String branch;
  const Editor(this.branch, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Меню филиала'),
      actions: [
        IconButton(
          onPressed: () => edit(context, {}, false),
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    body: StreamBuilder(
      stream: api.collection('branches/$branch/stopList'),
      builder: (_, stops) => Feed(
        'dishes',
        role: 'admin',
        (rows) => ListView(
          children: [
            for (final d in rows)
              ListTile(
                title: Text(d['title']),
                subtitle: Text(d['isHidden'] ? 'Скрыто' : 'Доступно в филиале'),
                onTap: () => edit(context, d, false),
                trailing: Switch(
                  value: !((stops.data ?? []).any((r) => r['id'] == d['id'])),
                  onChanged: !stops.hasData
                      ? null
                      : (v) => attempt(context, () async {
                          await api.run('stop', {
                            'branchId': branch,
                            'id': d['id'],
                            'stop': !v,
                          });
                        }),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<void> edit(BuildContext context, RowData row, bool promo) async {
  final labels = promo
      ? {
          'id': 'Код',
          'value': 'Размер скидки',
          'minOrder': 'Минимум',
          'usageLimit': 'Лимит',
        }
      : {
          'title': 'Название',
          'description': 'Описание',
          'price': 'Цена',
          'weight': 'Вес',
          'kcal': 'Ккал',
          'protein': 'Белки',
          'fat': 'Жиры',
          'carbs': 'Углеводы',
          'allergens': 'Аллергены через запятую',
          'modifierGroups': 'Группы добавок (JSON)',
        };
  final draft = Map<String, dynamic>.from(row);
  final form = GlobalKey<FormState>();
  final cats = promo ? <RowData>[] : await api.collection('categories').first;
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (_, set) => AlertDialog(
        title: Text(promo ? 'Промокод' : 'Блюдо'),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final e in labels.entries)
                  TextFormField(
                    enabled: e.key != 'id' || row.isEmpty,
                    initialValue: e.key == 'modifierGroups'
                        ? jsonEncode(row[e.key] ?? [])
                        : e.key == 'allergens'
                        ? (row[e.key] ?? []).join(', ')
                        : row[e.key]?.toString() ?? '',
                    decoration: InputDecoration(labelText: e.value),
                    maxLines: e.key == 'modifierGroups' ? 4 : 1,
                    validator: (v) {
                      if (['title', 'id'].contains(e.key) &&
                          v!.trim().isEmpty) {
                        return 'Заполните';
                      }
                      if ([
                            'value',
                            'minOrder',
                            'usageLimit',
                            'weight',
                            'price',
                          ].contains(e.key) &&
                          (int.tryParse(v!) ?? -1) <
                              (e.key == 'minOrder' ? 0 : 1)) {
                        return 'Проверьте число';
                      }
                      return null;
                    },
                    onSaved: (v) {
                      if (e.key == 'modifierGroups') {
                        draft[e.key] = (jsonDecode(v!) as List);
                        return;
                      }
                      if (e.key == 'allergens') {
                        draft[e.key] = v!
                            .split(',')
                            .map((t) => t.trim())
                            .where((s) => s.isNotEmpty)
                            .toList();
                        return;
                      }
                      draft[e.key] =
                          ['id', 'title', 'description'].contains(e.key)
                          ? v!.trim()
                          : num.tryParse(v!);
                    },
                  ),
                if (promo) ...[
                  SwitchListTile(
                    title: const Text('Процентная скидка'),
                    value: draft['type'] != 'amount',
                    onChanged: (v) =>
                        set(() => draft['type'] = v ? 'percent' : 'amount'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final now = DateTime.now();
                      final date = await showDatePicker(
                        context: ctx,
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 730)),
                      );
                      if (date != null) {
                        set(
                          () => draft['validTo'] = instant(
                            DateTime.utc(date.year, date.month, date.day + 1),
                          ),
                        );
                      }
                    },
                    child: Text(
                      draft['validTo'] == null
                          ? 'Срок действия'
                          : 'До ${bishkek(draft['validTo']).formatted}',
                    ),
                  ),
                ] else ...[
                  DropdownButtonFormField<String>(
                    initialValue: draft['categoryId'],
                    items: [
                      for (final c in cats)
                        DropdownMenuItem<String>(
                          value: c['id'],
                          child: Text(c['name']),
                        ),
                    ],
                    onChanged: (v) => draft['categoryId'] = v,
                  ),
                  SwitchListTile(
                    title: const Text('Скрыть'),
                    value: draft['isHidden'] ?? false,
                    onChanged: (v) => set(() => draft['isHidden'] = v),
                  ),
                  Wrap(
                    children: [
                      for (final tag in DishTag.values)
                        FilterChip(
                          label: Text(tag.title),
                          selected: (draft['tags'] ?? []).contains(tag.code),
                          onSelected: (v) => set(() {
                            final t = List<String>.from(draft['tags'] ?? []);
                            if (v) {
                              t.add(tag.code);
                            } else {
                              t.remove(tag.code);
                            }
                            draft['tags'] = t;
                          }),
                        ),
                    ],
                  ),
                  TextButton(
                    onPressed: () => attempt(ctx, () async {
                      final f = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        maxWidth: 1280,
                        imageQuality: 85,
                      );
                      if (f != null) {
                        draft['photoUrl'] = await api.menuPhoto(
                          await f.readAsBytes(),
                        );
                      }
                    }),
                    child: const Text('Загрузить фото'),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => attempt(ctx, () async {
              if (!form.currentState!.validate()) return;
              form.currentState!.save();
              if (promo) {
                draft['type'] ??= 'percent';
                if (draft['validTo'] == null ||
                    draft['type'] == 'percent' && draft['value'] > 100) {
                  throw 'Проверьте срок и скидку';
                }
                if (row.isEmpty) {
                  draft['usedBy'] = [];
                  draft['usedCount'] = 0;
                } else {
                  draft.remove('usedBy');
                  draft.remove('usedCount');
                }
              } else {
                if (draft['categoryId'] == null) throw 'Выберите категорию';
                draft['isHidden'] ??= false;
                draft['order'] ??= DateTime.now().millisecondsSinceEpoch;
              }
              final id = draft.remove('id') as String?;
              await api.run(promo ? 'promo' : 'menu', {
                'id': promo ? id!.toUpperCase() : id,
                'fields': draft,
              });
              if (ctx.mounted) Navigator.pop(ctx);
            }),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    ),
  );
}
