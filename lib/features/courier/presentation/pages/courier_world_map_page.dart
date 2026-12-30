import 'dart:io';

import '../../../lan/profile_orders.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/cafe_store.dart';
import '../../../../core/services/osm_routing_service.dart';
import '../../../../core/widgets/foodpoint_osm_map.dart';
import '../../../../core/widgets/order_board.dart';
import '../../../profile/domain/delivery_address.dart';

class CourierWorldMapPage extends StatelessWidget {
  const CourierWorldMapPage({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: cafe,
    builder: (context, _) {
      final calls = cafe.staffTickets
          .where((o) => cafe.nextStage(o, 'courier') != null)
          .toList();
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Мои доставки · ${calls.length}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          const ConnectionLabel(),
          if (calls.isEmpty) ...[
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.storefront),
              title: Text('FoodPoint · Центр'),
              subtitle: Text('Нет вызовов. Новые заказы появятся здесь.'),
            ),
            const FoodPointOsmMap(
              center: oshCenter,
              branchPoint: oshCenter,
              height: 390,
              showRoute: false,
            ),
          ],
          for (final order in calls)
            StaffTicket(
              order,
              'courier',
              key: ValueKey(order['key']),
              onMap: DeliveryAddress.from(order) == null
                  ? null
                  : () => showRoutePage(context, order, origin: oshCenter),
            ),
        ],
      );
    },
  );
}

Future<void> showRoutePage(
  BuildContext context,
  Data order, {
  LatLng? origin,
}) async {
  final address = DeliveryAddress.from(order);
  if (address == null) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => DeliveryRoutePage(
        address: address,
        number: '${order['number']}',
        origin: origin,
      ),
    ),
  );
}

class DeliveryRoutePage extends StatefulWidget {
  final DeliveryAddress address;
  final String number;
  final LatLng? origin;
  const DeliveryRoutePage({
    super.key,
    required this.address,
    required this.number,
    this.origin,
  });
  @override
  State<DeliveryRoutePage> createState() => _DeliveryRoutePageState();
}

class _DeliveryRoutePageState extends State<DeliveryRoutePage> {
  RoadRoute? route;
  bool loading = false;
  String? error;
  @override
  void initState() {
    super.initState();
    if (widget.origin != null) load();
  }

  Future<void> load() async {
    if (loading || widget.origin == null) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await osmRoutingService.buildRoadRoute(
        widget.origin!,
        widget.address.point,
      );
      if (mounted) setState(() => route = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Дорожный маршрут недоступен. Метка входа сохранена.',
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> navigate() async {
    final p = widget.address.point;
    final target = '${p.latitude},${p.longitude}';
    final uri = Platform.isIOS
        ? Uri.https('maps.apple.com', '/', {'daddr': target, 'dirflg': 'd'})
        : Uri.https('www.google.com', '/maps/dir/', {
            'api': '1',
            'destination': target,
            'travelmode': 'driving',
          });
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось открыть навигатор. Скопируйте координаты.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.address, r = route;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('Доставка №${widget.number}')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
            children: [
              FoodPointOsmMap(
                center: d.point,
                branchPoint: widget.origin ?? d.point,
                showBranchMarker: widget.origin != null,
                customerPoint: d.point,
                height: (box.maxHeight * .56).clamp(290.0, 580.0),
                routePoints: r?.points,
              ),
              if (loading) const LinearProgressIndicator(),
              const SizedBox(height: 16),
              Text(d.label, style: text.titleLarge),
              if (d.details.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(d.details, style: text.titleMedium),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      r != null
                          ? 'От кафе · ${(r.distanceMeters / 1000).toStringAsFixed(1)} км · ≈ ${(r.durationSeconds / 60).ceil()} мин'
                          : error ??
                                (loading
                                    ? 'Строим маршрут…'
                                    : 'Путь от вашей позиции откроется в навигаторе'),
                    ),
                  ),
                  if (error != null)
                    IconButton(
                      tooltip: 'Повторить',
                      onPressed: load,
                      icon: const Icon(Icons.refresh),
                    ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      d.point.formattedPoint,
                      style: text.bodyMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Скопировать координаты',
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: d.point.formattedPoint),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Координаты скопированы'),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: navigate,
                icon: const Icon(Icons.navigation_rounded),
                label: const Text('Открыть навигатор'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
