import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/cafe_store.dart';
import '../courier/presentation/pages/courier_world_map_page.dart';
import '../menu/domain/dish_item.dart';
import '../profile/domain/delivery_address.dart';
import '../profile/presentation/pages/guest_delivery_address_page.dart';
import 'kitchen_client.dart';
import 'kitchen_alerts.dart';

const _green = Color(0xffc0f876);
const _roles = {'guest': 'Гость', 'kitchen': 'Кухня', 'courier': 'Курьер'};

class CafeWifiButton extends StatelessWidget {
  final bool compact;
  const CafeWifiButton({super.key, this.compact = true});
  @override
  Widget build(BuildContext context) {
    void open() => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const CafeWifiPage()));
    return compact
        ? IconButton(
            tooltip: 'Кафе по Wi-Fi',
            onPressed: open,
            icon: const Icon(Icons.wifi_rounded),
          )
        : FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: Colors.black,
            ),
            onPressed: open,
            icon: const Icon(Icons.wifi_rounded),
            label: const Text('Кафе по Wi-Fi'),
          );
  }
}

class CafeWifiPage extends StatefulWidget {
  const CafeWifiPage({super.key});
  @override
  State<CafeWifiPage> createState() => _WifiState();
}

class _WifiState extends State<CafeWifiPage> {
  final ip = TextEditingController(
    text: cafe.prefs?.getString('kitchen.lastIP') ?? '192.168.1.14',
  );
  final code = TextEditingController();
  KitchenClient? client;
  String? role, error;
  bool busy = false, online = false, alerts = false, requested = true;
  int version = -1, tab = 0, table = 1;
  Ticket menu = {};
  List<Ticket> orders = [];
  List occupied = [];
  Ticket? booking;
  String mode = 'delivery';
  DeliveryAddress? address;
  final cart = <String, int>{};
  String? request;
  int get total => cart.entries.fold<int>(
    0,
    (sum, e) => sum + e.value * (menu[e.key][1] as int),
  );

  @override
  void dispose() {
    ip.dispose();
    code.dispose();
    client?.close();
    if (alerts) unawaited(KitchenAlerts.stop());
    super.dispose();
  }

  void toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> sound(bool value) async {
    try {
      if (value) {
        await KitchenAlerts.start(_roles[role]!);
      } else {
        await KitchenAlerts.stop();
      }
      if (!mounted || role == null) {
        if (value) await KitchenAlerts.stop();
        return;
      }
      setState(() => alerts = value);
    } catch (_) {
      if (mounted) setState(() => alerts = false);
      toast('Проверьте разрешение на уведомления в настройках телефона.');
    }
  }

  Future<void> alert(int number, String text) async {
    toast('№$number · $text');
    if (!alerts) return;
    try {
      await KitchenAlerts.send(number, text);
    } catch (_) {
      toast('Не удалось вывести системное уведомление');
    }
  }

  void update(Ticket result) {
    final next = result['version'] as int;
    if (!mounted || next < version) return;
    if (next == version && online) return;
    final list = (result['orders'] as List).cast<Ticket>();
    if (version >= 0) {
      final prev = {for (final o in orders) o['number']: o['stage'] as int};
      for (final o in list) {
        final message = ticketAlert(role!, o, prev[o['number']]);
        if (message != null) unawaited(alert(o['number'], message));
      }
    }
    setState(() {
      version = next;
      online = true;
      orders = list;
      booking = result['booking'];
      occupied = result['occupied'] ?? [];
      if (request != null && orders.any((e) => e['request'] == request)) {
        cart.clear();
        request = null;
        tab = 1;
        error = null;
      }
    });
  }

  String failure(Object e) => switch (e) {
    KitchenError err => err.message,
    HandshakeException _ => 'Не удалось проверить сертификат кухни. Проверьте адрес и версию FoodPoint.',
    _ => 'Нет связи. Проверьте Wi-Fi, адрес Mac и доступ к локальной сети.',
  };

  Future<void> connect() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    KitchenClient? link;
    try {
      if (code.text.length != 6) {
        throw const KitchenError('Введите 6 цифр с экрана кухни');
      }
      link = KitchenClient(ip.text.trim());
      final data = await link.call('join', {'code': code.text});
      if (!mounted) {
        link.close();
        return;
      }
      client = link;
      code.clear();
      role = data['role'];
      menu = data['menu'];
      cafe.prefs?.setString('kitchen.lastIP', link.host);
      update(data);
      unawaited(watch(link));
      if (requested) await sound(true);
    } catch (e) {
      link?.close();
      if (mounted) setState(() => error = failure(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> watch(KitchenClient link) async {
    while (mounted && link == client) {
      try {
        final data = await link.call('watch', {'version': version});
        if (!mounted || client != link) return;
        update(data);
      } catch (e) {
        if (!mounted || client != link) return;
        if (e is KitchenError && e.expired) {
          disconnect(e.message);
          return;
        }
        setState(() => online = false);
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  void disconnect([String? message]) {
    client?.close();
    client = null;
    if (alerts) unawaited(KitchenAlerts.stop());
    setState(() {
      alerts = false;
      online = false;
      role = null;
      version = -1;
      tab = 0;
      cart.clear();
      orders = [];
      menu = {};
      request = null;
      error = message;
      address = null;
      mode = 'delivery';
      booking = null;
      occupied = [];
      table = 1;
    });
  }

  Future<void> command(String path, Ticket payload) async {
    final link = client;
    if (link == null || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await link.call(path, payload);
      if (!mounted || link != client) return;
      update(result);
      if (path == 'book') {
        setState(() {
          mode = 'table';
        });
        toast(booking == null ? 'Бронь снята' : 'Место за вами на 30 минут');
      }
    } catch (e) {
      if (!mounted || client != link) return;
      if (e is KitchenError && path == 'place') request = null;
      final msg = failure(e);
      toast(msg);
      setState(() => error = msg);
    } finally {
      if (mounted && link == client) setState(() => busy = false);
    }
  }

  Future<void> exitRoom() async {
    if (role == null) {
      Navigator.pop(context);
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Выйти из смены?'),
        content: const Text(
          'Связь с кухней и уведомления остановятся. При новом входе начнётся новая сессия.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Остаться'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Выйти'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) disconnect();
  }

  @override
  Widget build(BuildContext context) {
    final joined = role != null;
    final guest = role == 'guest';
    return PopScope(
      canPop: !joined,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && joined) unawaited(exitRoom());
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: Icon(joined ? Icons.logout_rounded : Icons.arrow_back),
            onPressed: exitRoom,
          ),
          title: Text(joined ? _roles[role]! : 'Кафе по Wi-Fi'),
          actions: [
            if (joined)
              IconButton(
                tooltip: alerts
                    ? 'Выключить уведомления'
                    : 'Включить уведомления',
                onPressed: busy
                    ? null
                    : () async {
                        setState(() => busy = true);
                        await sound(!alerts);
                        if (mounted) setState(() => busy = false);
                      },
                icon: Icon(
                  alerts
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: !joined
                  ? login()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: online ? _green : Colors.orange.shade200,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                online ? Icons.wifi : Icons.wifi_off,
                                color: Colors.black,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  online
                                      ? 'Кухня на связи  ·  ${ip.text.trim()}'
                                      : 'Восстанавливаем связь…',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (busy) const LinearProgressIndicator(),
                        Expanded(child: guest && tab == 0 ? shop() : tickets()),
                      ],
                    ),
            ),
          ),
        ),
        bottomNavigationBar: !guest
            ? null
            : NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (v) => setState(() => tab = v),
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.restaurant_menu),
                    label: 'Меню и бронь',
                  ),
                  NavigationDestination(
                    icon: Badge.count(
                      count: orders.length,
                      isLabelVisible: orders.isNotEmpty,
                      child: const Icon(Icons.receipt_long_outlined),
                    ),
                    label: 'Мои заказы',
                  ),
                ],
              ),
      ),
    );
  }

  Widget login() => ListView(
    padding: const EdgeInsets.all(22),
    children: [
      const SizedBox(height: 14),
      const Align(
        alignment: Alignment.centerLeft,
        child: CircleAvatar(
          radius: 32,
          backgroundColor: _green,
          child: Icon(Icons.wifi_rounded, size: 35, color: Colors.black),
        ),
      ),
      const SizedBox(height: 20),
      Text(
        'Одна кухня для всех',
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      const Text(
        'Подключитесь к тому же Wi-Fi, что и Mac. На экране кухни найдите адрес и код гостя, курьера или повара.',
      ),
      const SizedBox(height: 28),
      TextField(
        controller: ip,
        enabled: !busy,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Адрес Mac',
          border: OutlineInputBorder(),
        ),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.]'))],
      ),
      const SizedBox(height: 16),
      TextField(
        controller: code,
        enabled: !busy,
        keyboardType: TextInputType.number,
        obscureText: true,
        decoration: const InputDecoration(
          labelText: 'Код роли · 6 цифр',
          border: OutlineInputBorder(),
        ),
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        onSubmitted: (_) => connect(),
      ),
      SwitchListTile.adaptive(
        title: const Text('Уведомления о заказах'),
        contentPadding: EdgeInsets.zero,
        subtitle: Text(
          Platform.isIOS
              ? 'На iPhone держите этот экран кафе открытым.'
              : 'На Android во время смены будет видна связь с кухней.',
        ),
        value: requested,
        onChanged: busy ? null : (v) => setState(() => requested = v),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      FilledButton(
        onPressed: busy ? null : connect,
        child: Text(busy ? 'Соединяемся…' : 'Подключиться'),
      ),
      const SizedBox(height: 16),
      const Text(
        'Учебная смена без оплаты. Заказы этой смены хранятся на Mac до закрытия кухни. Используйте тестовый адрес.',
      ),
    ],
  );

  Widget tickets() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    children: [
      if (orders.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 65),
          child: Column(
            children: [
              const Icon(Icons.receipt_long_outlined, size: 56),
              const SizedBox(height: 16),
              Text(switch (role) {
                'courier' => 'Ждём доставку. Когда кухня вызовет курьера, появится кнопка «Принять доставку».',
                'guest' => 'Здесь появятся ваши заказы. Выберите блюда в меню.',
                _ => 'Ждём заказы гостей…',
              }, textAlign: TextAlign.center),
            ],
          ),
        ),
      for (final o in orders)
        Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '№${o['number']}   ·   ${placeName(o)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                Text(
                  ticketStatus(o),
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: o['stage'] == 7
                      ? 1
                      : ((o['stage'] as int) + 1) /
                            (o['mode'] == 'delivery' ? 8 : 4),
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(5),
                ),
                const SizedBox(height: 14),
                if (o['lines'] != null)
                  Text(
                    (o['lines'] as List).join('\n'),
                    style: const TextStyle(height: 1.5),
                  ),
                if (o['lines'] == null)
                  const Text('Адрес откроется после принятия доставки.'),
                const SizedBox(height: 10),
                Text(
                  '${o['total']} сом',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (DeliveryAddress.from(o) != null) ...[
                  const Divider(),
                  Text(DeliveryAddress.from(o)!.full),
                  if (role == 'courier')
                    OutlinedButton.icon(
                      onPressed: () =>
                          showRoutePage(context, o, origin: oshCenter),
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Адрес и маршрут'),
                    ),
                ],
                if (o['action'] != null) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: busy || !online
                        ? null
                        : () => command('act', {
                            'number': o['number'],
                            'stage': o['stage'],
                          }),
                    child: Text(o['action']),
                  ),
                ],
              ],
            ),
          ),
        ),
    ],
  );

  Future<void> chooseAddress() async {
    final selected = await Navigator.push<DeliveryAddress>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            GuestDeliveryAddressPage(local: false, initial: address),
      ),
    );
    if (mounted && selected != null) setState(() => address = selected);
  }

  Future<void> submit() async {
    if (cart.isEmpty || busy) return;
    if (mode == 'delivery' && address == null) {
      await chooseAddress();
      if (address == null || !mounted) return;
    }
    if (mode == 'table' && (booking == null || booking!['until'] == 0)) {
      toast('Выберите и забронируйте место');
      return;
    }
    final seat = booking?['seat'];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Передать на кухню?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mode == 'delivery'
                    ? address!.full
                    : mode == 'table'
                    ? placeName({'seat': seat})
                    : 'Самовывоз',
              ),
              const Divider(),
              for (final item in cart.entries)
                Text('${item.value} × ${menu[item.key][0]}'),
              const Divider(),
              Text('$total сом · без оплаты'),
              if (mode == 'delivery')
                const Text(
                  'Адрес и точку на карте увидит принявший заказ курьер.',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Назад'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Заказать'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || role != 'guest') return;
    request ??= List.generate(
      16,
      (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await command('place', {
      'mode': mode,
      'cart': Map.of(cart),
      'request': request,
      if (mode == 'table') 'seat': seat,
      if (mode == 'delivery') ...address!.fields,
    });
  }

  Widget seats() {
    final hold = booking;
    if (hold != null) {
      final until = DateTime.fromMillisecondsSinceEpoch(hold['until'] * 1000);
      return Card(
        child: ListTile(
          title: Text(placeName(hold)),
          subtitle: Text(
            hold['until'] == 0
                ? 'Ожидайте подачу к столу'
                : 'Бронь до ${TimeOfDay.fromDateTime(until).format(context)}',
          ),
          trailing: hold['until'] == 0
              ? null
              : IconButton(
                  tooltip: 'Снять бронь',
                  icon: const Icon(Icons.close),
                  onPressed: busy || !online
                      ? null
                      : () => command('book', {'seat': 0}),
                ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Выберите стол и место на 30 минут'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 5,
          children: [
            for (int i = 1; i <= 8; i++)
              ChoiceChip(
                label: Text('Стол $i'),
                selected: table == i,
                showCheckmark: false,
                onSelected: (_) => setState(() => table = i),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            for (int i = 1; i <= 4; i++)
              Builder(
                builder: (_) {
                  final n = (table - 1) * 4 + i;
                  return OutlinedButton.icon(
                    onPressed: occupied.contains(n) || busy || !online
                        ? null
                        : () => command('book', {'seat': n}),
                    icon: const Icon(Icons.chair_alt),
                    label: Text(
                      occupied.contains(n) ? '$i · занято' : 'Занять $i',
                    ),
                  );
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget shop() => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final e in const {
                  'delivery': 'Доставка',
                  'table': 'В зале',
                  'pickup': 'С собой',
                }.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    showCheckmark: false,
                    selected: mode == e.key,
                    onSelected: busy || request != null
                        ? null
                        : (_) => setState(() => mode = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (mode == 'table') seats(),
            if (mode == 'delivery')
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.location_on_outlined),
                title: Text(address?.full ?? 'Указать адрес'),
                subtitle: const Text('Улица, дом и точка входа на карте'),
                trailing: const Icon(Icons.chevron_right),
                onTap: busy || request != null ? null : chooseAddress,
              ),
            if (mode == 'pickup')
              const Text('Заберите заказ на стойке, когда он будет готов.'),
            const SizedBox(height: 14),
            Text(
              'Меню кафе',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final e in menu.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        dishPhotoAssetFor(e.key)!,
                        width: 68,
                        height: 72,
                        fit: BoxFit.cover,
                        cacheWidth: 200,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.value[0],
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 5),
                          Text('${e.value[1]} сом'),
                        ],
                      ),
                    ),
                    if (cart.containsKey(e.key)) ...[
                      IconButton(
                        tooltip: 'Убрать',
                        onPressed: busy || request != null
                            ? null
                            : () => setState(() {
                                final n = cart[e.key]! - 1;
                                if (n == 0) {
                                  cart.remove(e.key);
                                } else {
                                  cart[e.key] = n;
                                }
                              }),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text('${cart[e.key]}'),
                    ],
                    IconButton.filled(
                      tooltip: 'Добавить',
                      onPressed: busy || request != null || cart[e.key] == 20
                          ? null
                          : () => setState(
                              () => cart[e.key] = (cart[e.key] ?? 0) + 1,
                            ),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      if (cart.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: busy || !online ? null : submit,
              child: Text(
                request == null
                    ? 'Оформить  ·  $total сом'
                    : 'Проверить отправку',
              ),
            ),
          ),
        ),
    ],
  );
}
