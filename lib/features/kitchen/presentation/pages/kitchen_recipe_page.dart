import '../../../../core/cafe_store.dart';
import '../../../lan/profile_orders.dart';
import '../../../../core/widgets/order_board.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/glass_widgets.dart';
import '../../../menu/domain/dish_item.dart';
import '../../../menu/presentation/widgets/dish_artwork.dart';
import '../../domain/kitchen_recipe.dart';

class KitchenRecipePage extends StatefulWidget {
  const KitchenRecipePage({super.key});

  @override
  State<KitchenRecipePage> createState() => _KitchenRecipePageState();
}

class _KitchenRecipePageState extends State<KitchenRecipePage> {
  static const _orderRecipeIds = [
    ('FP-104', 'sushi_set', 8),
    ('FP-105', 'samsa_meat', 13),
    ('FP-106', 'coffee_latte', 3),
    ('FP-107', 'cheesecake_ny', 2),
  ];

  late final Map<String, DateTime> _startedAt = {
    for (final (order, _, elapsedMinutes) in _orderRecipeIds)
      order: DateTime.now().subtract(Duration(minutes: elapsedMinutes)),
  };
  final Set<String> _readyOrders = {};
  Timer? _clock;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  String _elapsed(String order) {
    final duration = _now.difference(_startedAt[order]!);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<KitchenRecipe>>(
      valueListenable: kitchenAddedDishes,
      builder: (context, addedDishes, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Кухня · текущие заказы',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          ListenableBuilder(
            listenable: cafe,
            builder: (context, _) => Column(
              children: [
                const ConnectionLabel(),
                if (service.enabled && cafe.staffTickets.isEmpty)
                  const ListTile(
                    leading: Icon(Icons.restaurant),
                    title: Text('Ожидаем заказы гостей'),
                  ),
                for (final order in cafe.staffTickets)
                  if (cafe.nextStage(order, 'kitchen') != null)
                    StaffTicket(order, 'kitchen', key: ValueKey(order['key'])),
              ],
            ),
          ),
          const SizedBox(height: 4),
          FilledButton.icon(
            onPressed: () => openOrders(context, 'kitchen'),
            icon: const Icon(Icons.receipt_long),
            label: const Text('Все заказы кухни'),
          ),
          if (!service.enabled)
            const Text('Учебные карточки · таймер обновляется автоматически'),
          const SizedBox(height: 14),
          if (addedDishes.isNotEmpty) ...[
            Text(
              'Добавленные блюда',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            for (final recipe in addedDishes) _buildAddedDish(context, recipe),
          ],
          if (!service.enabled)
            for (final (order, recipeId, _) in _orderRecipeIds)
              _buildTicket(context, order, recipeId),
        ],
      ),
    );
  }

  Widget _buildAddedDish(BuildContext context, KitchenRecipe recipe) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassPanel(
        radius: 18,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                DishArtwork(
                  categoryKey: recipe.categoryKey,
                  label: recipe.title,
                  imageAssetPath: recipe.photoAssetPath,
                  imageBytes: recipe.photoBytes,
                  width: 58,
                  height: 58,
                  radius: 12,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      Text('${recipe.price} сом · ${recipe.grams} г'),
                    ],
                  ),
                ),
                const Chip(label: Text('В меню')),
              ],
            ),
            const SizedBox(height: 8),
            Text('Ингредиенты: ${recipe.ingredients.join(' · ')}'),
            const SizedBox(height: 4),
            for (var index = 0; index < recipe.steps.length; index++)
              Text('${index + 1}. ${recipe.steps[index]}'),
          ],
        ),
      ),
    );
  }

  Widget _buildTicket(BuildContext context, String order, String recipeId) {
    final recipe = kitchenRecipes.firstWhere((item) => item.id == recipeId);
    final isReady = _readyOrders.contains(order);
    final elapsedMinutes = _now.difference(_startedAt[order]!).inMinutes;
    final isLate = !isReady && elapsedMinutes >= recipe.targetMinutes;
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassPanel(
        radius: 20,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                DishArtwork(
                  categoryKey: recipeId == 'sushi_set'
                      ? 'sushi'
                      : recipeId == 'samsa_meat'
                      ? 'bakery'
                      : recipeId == 'coffee_latte'
                      ? 'drinks'
                      : 'desserts',
                  label: recipe.title,
                  imageAssetPath: dishPhotoAssetFor(recipeId),
                  imageUrl: dishPhotoUrlFor(recipeId),
                  width: 62,
                  height: 62,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#$order',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      Text(
                        recipe.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                Text(
                  isReady ? 'Готов' : _elapsed(order),
                  style: TextStyle(
                    color: isLate ? colors.error : colors.primary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${isLate ? 'SLA превышен' : 'SLA ${recipe.targetMinutes} мин'} · '
              '${recipe.ingredients.join(' · ')}',
              style: TextStyle(
                color: isLate ? colors.error : colors.onSurface,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            for (var index = 0; index < recipe.steps.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text('${index + 1}. ${recipe.steps[index]}'),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: GlassButton(
                icon: isReady ? Icons.check_circle_outline : Icons.done,
                emphasized: true,
                label: isReady ? 'Заказ готов' : 'Отметить готовым',
                onPressed: isReady
                    ? null
                    : () => setState(() => _readyOrders.add(order)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
