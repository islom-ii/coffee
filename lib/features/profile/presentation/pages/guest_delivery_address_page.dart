import 'dart:io';

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/services/osm_routing_service.dart';
import '../../../../core/widgets/foodpoint_osm_map.dart';
import '../../domain/delivery_address.dart';

class GuestDeliveryAddressPage extends StatefulWidget {
  final ValueChanged<DeliveryAddress>? onAddressSelected;
  final DeliveryAddress? initial;
  final String text;
  final bool local;
  final LatLng center;
  const GuestDeliveryAddressPage({
    super.key,
    this.onAddressSelected,
    this.initial,
    this.local = true,
    this.text = '',
    this.center = oshCenter,
  });
  @override
  State<GuestDeliveryAddressPage> createState() =>
      _GuestDeliveryAddressPageState();
}

class _GuestDeliveryAddressPageState extends State<GuestDeliveryAddressPage> {
  late final DeliveryAddress? initial =
      widget.initial ??
      (widget.local && currentDeliveryAddress.value != unsetAddress
          ? currentDeliveryAddress.value
          : null);
  late final street = TextEditingController(
    text: initial?.label ?? widget.text,
  );
  late final details = TextEditingController(text: initial?.details ?? '');
  late LatLng? pin = initial?.point;
  late LatLng center = pin ?? widget.center;
  List<DeliveryAddress> results = [];
  int revision = 0, searchId = 0;
  bool searching = false;
  String? error;

  @override
  void dispose() {
    street.dispose();
    details.dispose();
    super.dispose();
  }

  void edit(String _) => setState(() {
    searchId++;
    searching = false;
    results = [];
    error = pin == null ? null : 'Адрес изменён. Отметьте вход ещё раз.';
    // Never reuse a point from another street after typing a new address.
    pin = null;
  });
  void choose(LatLng point, {String? title}) {
    FocusScope.of(context).unfocus();
    setState(() {
      searchId++;
      searching = false;
      results = [];
      error = null;
      pin = point;
      if (title != null) {
        center = point;
        revision++;
        street.text = title;
      }
    });
  }

  Future<void> search() async {
    final query = street.text.trim();
    if (query.length < 3) {
      setState(() => error = 'Введите город, улицу и дом');
      return;
    }
    final id = ++searchId;
    FocusScope.of(context).unfocus();
    setState(() {
      searching = true;
      error = null;
      results = [];
    });
    try {
      final list = await osmRoutingService.search(query, center);
      if (!mounted || id != searchId) return;
      setState(() {
        results = list;
        if (list.isEmpty) error = 'Адрес не найден. Отметьте вход на карте.';
      });
    } catch (_) {
      if (mounted && id == searchId) {
        setState(() => error = 'Поиск недоступен. Укажите точку вручную.');
      }
    } finally {
      if (mounted && id == searchId) setState(() => searching = false);
    }
  }

  void save() {
    final label = street.text.trim(), p = pin;
    FocusScope.of(context).unfocus();
    if (label.length < 4 ||
        label.length > 200 ||
        p == null ||
        readPoint({'latitude': p.latitude, 'longitude': p.longitude}) == null) {
      setState(
        () => error = label.length < 4 || label.length > 200
            ? 'Укажите улицу и дом (4–200 символов)'
            : 'Отметьте точку входа на карте',
      );
      return;
    }
    final d = DeliveryAddress(
      label: label,
      latitude: p.latitude,
      longitude: p.longitude,
      details: details.text.trim(),
    );
    if (widget.local) currentDeliveryAddress.value = d;
    widget.onAddressSelected?.call(d);
    Navigator.pop(context, d);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Адрес доставки')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (error != null)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(error!, style: TextStyle(color: colors.error)),
                  ),
                ),
              FilledButton.icon(
                onPressed: save,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Подтвердить адрес'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          TextField(
            controller: street,
            onChanged: edit,
            maxLength: 200,
            textInputAction: Platform.isIOS
                ? TextInputAction.search
                : TextInputAction.done,
            onSubmitted: Platform.isIOS ? (_) => search() : null,
            decoration: InputDecoration(
              labelText: 'Город, улица и дом',
              hintText: 'Ош, улица …, дом …',
              counterText: '',
              border: const OutlineInputBorder(),
              suffixIcon: Platform.isIOS
                  ? IconButton(
                      tooltip: 'Найти на карте',
                      icon: const Icon(Icons.search),
                      onPressed: searching ? null : search,
                    )
                  : null,
            ),
          ),
          if (searching) const LinearProgressIndicator(),
          for (final d in results)
            ListTile(
              leading: const Icon(Icons.place_outlined),
              title: Text(d.label),
              onTap: () => choose(d.point, title: d.label),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: details,
            maxLength: 120,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              counterText: '',
              labelText: 'Подъезд, этаж, квартира',
              hintText: 'Например, подъезд 2, этаж 3, кв. 12',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Отметьте вход на карте',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            Platform.isIOS
                ? 'Найдите адрес через лупу или коснитесь нужного входа. Поиск передаёт Apple только первую строку.'
                : 'После ввода улицы и дома коснитесь карты у входа. Уточните точку, увеличив масштаб.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          FoodPointOsmMap(
            key: ValueKey(revision),
            center: center,
            initialZoom: 16,
            height: 320,
            branchPoint: center,
            customerPoint: pin,
            showBranchMarker: false,
            showRoute: false,
            onTapMap: choose,
          ),
          const SizedBox(height: 10),
          if (pin != null) Text('Вход · ${pin!.formattedPoint}'),
        ],
      ),
    );
  }
}
