import 'package:foodpoint/core/cafe_store.dart';
import 'package:foodpoint/core/widgets/order_board.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/auth/user_session.dart';
import '../../../../core/localization/foodpoint_locale.dart';
import '../../../../core/widgets/glass_widgets.dart';
import '../../domain/delivery_address.dart';

class ProfileTabPage extends StatelessWidget {
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenDeliveryAddress;
  final VoidCallback onLogout;

  const ProfileTabPage({
    super.key,
    required this.onOpenSettings,
    required this.onOpenDeliveryAddress,
    required this.onLogout,
  });

  Future<void> _confirmLogout(
    BuildContext context,
    FoodPointStrings strings,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: Text(strings.logoutBtn),
        content: Text(strings.confirmLogout),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(strings.cancelBtn),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.logoutBtn),
          ),
        ],
      ),
    );
    if (confirmed == true) onLogout();
  }

  void _editProfile(BuildContext context, UserProfileSession session) {
    final nameController = TextEditingController(text: session.name);
    final identifier = TextEditingController(text: session.identifier);

    showDialog<void>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: const Text('Edit profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: identifier,
              readOnly: true,
              decoration: InputDecoration(
                labelText: session.login == null ? 'Телефон' : 'Логин',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              currentUserSession.value = session.copyWith(
                name: nameController.text.trim().isEmpty
                    ? session.name
                    : nameController.text.trim(),
              );
              cafe.member['name'] = currentUserSession.value!.name;
              cafe.save();
              Navigator.pop(dialogContext);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: foodPointLanguage,
      builder: (context, language, _) {
        final strings = FoodPointStrings(language);
        final colors = Theme.of(context).colorScheme;

        return ValueListenableBuilder<UserProfileSession?>(
          valueListenable: currentUserSession,
          builder: (context, session, _) {
            final user =
                session ??
                const UserProfileSession(
                  name: 'Guest',
                  phone: '+996 555 000 000',
                );

            return Scaffold(
              appBar: AppBar(title: Text(strings.navProfile)),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  GlassPanel(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: colors.primary,
                            foregroundColor: colors.onPrimary,
                            child: Text(
                              user.name.isEmpty
                                  ? 'F'
                                  : user.name[0].toUpperCase(),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(user.identifier),
                                const SizedBox(height: 4),
                                Text(
                                  '${user.role.toUpperCase()} · '
                                  '${strings.bonusesLabel}: '
                                  '${cafe.points} ${strings.currency}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: colors.onSurface.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _editProfile(context, user),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlassPanel(
                    child: ListTile(
                      leading: const Icon(Icons.qr_code_2),
                      title: const Text('Карта гостя'),
                      subtitle: const Text('5% бонусами за завершённый заказ'),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (dialog) => Dialog(
                          insetPadding: const EdgeInsets.all(16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: SizedBox(
                            width: 340,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                12,
                                20,
                                24,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Карта гостя',
                                          style: Theme.of(dialog)
                                              .textTheme
                                              .titleLarge,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: MaterialLocalizations.of(
                                          dialog,
                                        ).closeButtonTooltip,
                                        onPressed: () => Navigator.pop(dialog),
                                        icon: const Icon(Icons.close),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 224,
                                      ),
                                      child: AspectRatio(
                                        aspectRatio: 1,
                                        child: QrImageView(
                                          data: cafe.member['id'],
                                          padding: const EdgeInsets.all(24),
                                          semanticsLabel: 'QR-код карты гостя',
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SelectableText(
                                    cafe.member['id'],
                                    style: const TextStyle(
                                      letterSpacing: 1.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    '${cafe.points} бонусов',
                                    style: Theme.of(dialog)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(color: colors.primary),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Покажите QR-код на кассе. После завершения заказа вернётся 5% бонусами.',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: cafe,
                    builder: (context, _) => ListTile(
                      leading: const Icon(Icons.cake_outlined),
                      title: const Text('Подарок ко дню рождения'),
                      subtitle: Text(
                        'До 150 сом один раз в год · ${cafe.member['birthday'] ?? "Указать дату"}',
                      ),
                      onTap: () async {
                        final day = await showDatePicker(
                          context: context,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2000, 12, 31),
                          initialDate: DateTime(
                            2000,
                            DateTime.now().month,
                            DateTime.now().day,
                          ),
                          helpText: 'Выберите день и месяц. Год не сохраняется',
                        );
                        if (day != null) {
                          cafe.member['birthday'] = day
                              .toIso8601String()
                              .substring(5, 10);
                          cafe.save();
                        }
                      },
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: const Text('История и статус заказов'),
                    onTap: () => openOrders(context, 'guest'),
                  ),
                  GlassPanel(
                    child: ListTile(
                      leading: const Icon(Icons.settings_outlined),
                      title: Text(strings.settingsTitle),
                      subtitle: Text(
                        '${strings.languageTitle}: ${language.nativeName}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: onOpenSettings,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ValueListenableBuilder<DeliveryAddress>(
                    valueListenable: currentDeliveryAddress,
                    builder: (context, address, _) => GlassPanel(
                      child: ListTile(
                        leading: const Icon(Icons.location_on_outlined),
                        title: const Text('Адрес доставки'),
                        subtitle: Text(address.label),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: onOpenDeliveryAddress,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  GlassButton(
                    onPressed: () => _confirmLogout(context, strings),
                    icon: Icons.logout,
                    label: strings.logoutBtn,
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
