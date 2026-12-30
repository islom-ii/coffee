import 'cafe_management.dart';
import '../../features/lan/profile_orders.dart';
import '../../features/lan/kitchen_client.dart';

import 'package:material_ui/material_ui.dart';

import '../cafe_store.dart';
import '../services/local_order_alerts.dart';
import '../../features/menu/domain/menu_catalog.dart';
import '../localization/foodpoint_locale.dart';

class OrderBoard extends StatelessWidget {
  final String role;
  const OrderBoard(this.role, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: cafe,
    builder: (context, _) {
      final all = role == 'guest'
          ? cafe.mine
          : role == 'admin'
          ? cafe.orders.cast<Data>()
          : cafe.staffTickets;
      final rows = all.where(
        (o) =>
            role == 'admin' ||
            role == 'guest' ||
            cafe.nextStage(o, role) != null,
      );
      final today = all.where(
        (o) =>
            (o['completed'] ?? o['date']).startsWith(cafe.today) &&
            o['stage'] == 4,
      );
      final revenue = today.fold<int>(0, (s, o) => s + (o['total'] as int));
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          actions: [
            if (CafeStore.useQueue)
              IconButton(onPressed: cafe.sync, icon: const Icon(Icons.sync)),
          ],
          title: Text(role == 'admin' ? 'Сводка за сегодня' : 'Заказы'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (service.enabled && role != 'admin')
              const ConnectionLabel()
            else
              Text(
                cafe.syncError ??
                    (CafeStore.useQueue
                        ? 'Тестовая очередь · SQLite'
                        : 'Локальный режим · данные этого устройства'),
              ),
            if (!service.enabled) const DemoAlertSetting(),
            if (role == 'admin') ...[
              Text(
                '$revenue сом',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              Text(
                'Завершено: ${today.length}   ·   Средний чек: ${today.isEmpty ? 0 : (revenue / today.length).round()} сом',
              ),
              const CafeRegister(staff: true),
              const CafeRegister(),
              ExpansionTile(
                title: const Text('Бронирования'),
                children: [
                  for (final b in cafe.bookings)
                    ListTile(title: Text(CafeStore.seatLabel(b))),
                ],
              ),
              ExpansionTile(
                title: const Text('Остатки порций'),
                children: [
                  for (final dish in menuCatalog)
                    ListTile(
                      title: Text(dish.name(AppLanguage.ru)),
                      subtitle: Text(
                        'Остаток: ${cafe.inventory[dish.id] ?? "без лимита"}',
                      ),
                      onTap: () async {
                        final form = GlobalKey<FormState>();
                        String input = '';
                        final accepted = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(dish.name(AppLanguage.ru)),
                            content: Form(
                              key: form,
                              child: TextFormField(
                                initialValue:
                                    cafe.inventory[dish.id]?.toString() ?? '',
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Порции · пусто без лимита',
                                ),
                                validator: (s) =>
                                    s!.isNotEmpty && (int.tryParse(s) ?? -1) < 0
                                    ? 'Введите целое число от 0'
                                    : null,
                                onSaved: (v) => input = v!,
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () {
                                  if (form.currentState!.validate()) {
                                    form.currentState!.save();
                                    Navigator.pop(ctx, true);
                                  }
                                },
                                child: const Text('Сохранить'),
                              ),
                            ],
                          ),
                        );
                        if (accepted == true) {
                          if (input.isEmpty) {
                            cafe.inventory.remove(dish.id);
                          } else {
                            cafe.inventory[dish.id] = int.parse(input);
                          }
                          cafe.save();
                        }
                      },
                    ),
                ],
              ),
            ],
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Здесь пока нет заказов'),
              ),
            for (final o in rows)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "№ ${o['number']}   ·   ${CafeStore.status(o)}",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: CafeStore.progress(o)),
                        duration: const Duration(milliseconds: 400),
                        builder: (_, v, _) => LinearProgressIndicator(value: v),
                      ),
                      if (role == 'guest' && o['updates'] != null)
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.notifications_active_outlined,
                          ),
                          title: Text(CafeStore.guestUpdate(o)),
                          children: [
                            for (final event in (o['updates'] as List).reversed)
                              ListTile(
                                dense: true,
                                leading: Text(
                                  event['at'].toString().substring(11, 16),
                                ),
                                title: Text(event['text']),
                              ),
                          ],
                        ),
                      const SizedBox(height: 10),
                      Text(
                        o['date']
                            .toString()
                            .substring(0, 16)
                            .replaceFirst('T', ' '),
                      ),
                      Text(
                        o['address'],
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (role != 'kitchen' && (o['details'] ?? '').isNotEmpty)
                        Text(o['details']),
                      for (final line in o['lines'])
                        Text("${line['name']} × ${line['count']}"),
                      Text(
                        "${o['total']} сом",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (cafe.nextStage(o, role) != null) OrderAction(o, role),
                      if (role == 'guest' && o['stage'] == 4) ...[
                        Text('Начислено бонусов: ${o['total'] ~/ 20}'),
                        Wrap(
                          children: [
                            for (int i = 1; i <= 5; i++)
                              IconButton(
                                onPressed: () {
                                  o['rating'] = i;
                                  cafe.save();
                                },
                                icon: Icon(
                                  (o['rating'] ?? 0) >= i
                                      ? Icons.star
                                      : Icons.star_border,
                                ),
                              ),
                          ],
                        ),
                        TextFormField(
                          initialValue: o['review'],
                          maxLength: 300,
                          decoration: const InputDecoration(
                            labelText: 'Отзыв о заказе',
                          ),
                          onFieldSubmitted: (v) {
                            o['review'] = v.trim();
                            cafe.save();
                          },
                        ),
                      ],
                      if (role == 'admin' && o['rating'] != null)
                        Text("★ ${o['rating']}  ${o['review'] ?? ''}"),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

void openOrders(BuildContext context, String role) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => OrderBoard(role)));

class OrderAction extends StatelessWidget {
  final Data order;
  final String role;
  const OrderAction(this.order, this.role, {super.key});
  @override
  Widget build(BuildContext context) {
    final stage = order['stage'], dispatch = order['dispatch'];
    return FilledButton(
      onPressed: () async {
        if (order['stage'] != stage || order['dispatch'] != dispatch) return;
        if (service.enabled && order['live'] == true) {
          try {
            await service.advance(order);
          } on KitchenError catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(e.message)));
            }
          }
          return;
        }
        if (cafe.advance(order, role)) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                duration: const Duration(seconds: 2),
                content: Text(
                  "№ ${order['number']} · ${CafeStore.status(order)}",
                ),
              ),
            );
        }
      },
      child: Text(cafe.action(order)),
    );
  }
}

class StaffTicket extends StatelessWidget {
  final Data order;
  final String role;
  final VoidCallback? onMap;
  const StaffTicket(this.order, this.role, {super.key, this.onMap});
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "№ ${order['number']}   ·   ${CafeStore.status(order)}",
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 10),
          Text(order['address'], style: Theme.of(context).textTheme.titleLarge),
          if (role == 'courier' && (order['details'] ?? '').isNotEmpty)
            Text(order['details']),
          const Divider(),
          for (final l in order['lines']) Text("${l['count']} × ${l['name']}"),
          const SizedBox(height: 12),
          if (onMap != null)
            OutlinedButton.icon(
              onPressed: onMap,
              icon: const Icon(Icons.route),
              label: const Text('Маршрут на карте'),
            ),
          OrderAction(order, role),
        ],
      ),
    ),
  );
}
