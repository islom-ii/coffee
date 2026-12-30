import 'package:material_ui/material_ui.dart';

import '../../../../core/auth/user_session.dart';
import '../../../../core/widgets/glass_widgets.dart';

class AdminProfileHubPage extends StatelessWidget {
  final VoidCallback? onOpenStaff;
  final VoidCallback onOpenStats;
  final VoidCallback onOpenMenu;
  final VoidCallback onOpenSettings;

  const AdminProfileHubPage({
    super.key,
    this.onOpenStaff,
    required this.onOpenStats,
    required this.onOpenMenu,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final session = currentUserSession.value;
    final colors = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlassPanel(
          radius: 22,
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: colors.primary.withValues(alpha: 0.14),
                child: Icon(
                  Icons.admin_panel_settings_outlined,
                  color: colors.primary,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session?.name ?? 'Администратор',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(session?.identifier ?? 'Профиль FoodPoint'),
                    const SizedBox(height: 4),
                    const Text(
                      'АДМИНИСТРАТОР',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (onOpenStaff != null && session?.role == 'admin') ...[
          const SizedBox(height: 14),
          GlassPanel(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.group_add_outlined),
              title: const Text('Сотрудники'),
              subtitle: const Text('Создать профиль повара или курьера'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onOpenStaff,
            ),
          ),
        ],
        const SizedBox(height: 14),
        const Row(
          children: [
            Expanded(
              child: _AdminMetric(
                title: 'Заказы сегодня',
                value: '24',
                icon: Icons.receipt_long_outlined,
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: _AdminMetric(
                title: 'Выручка · сом',
                value: '18 400',
                icon: Icons.payments_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Row(
          children: [
            Expanded(
              child: _AdminMetric(
                title: 'Брони',
                value: '12',
                icon: Icons.event_seat_outlined,
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: _AdminMetric(
                title: 'Ожидают',
                value: '3',
                icon: Icons.pending_actions_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GlassPanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _AdminAction(
                icon: Icons.analytics_outlined,
                title: 'Аналитика и отчёты',
                onTap: onOpenStats,
              ),
              const Divider(height: 1),
              _AdminAction(
                icon: Icons.restaurant_menu_outlined,
                title: 'Меню и стоп-лист',
                onTap: onOpenMenu,
              ),
              const Divider(height: 1),
              _AdminAction(
                icon: Icons.settings_outlined,
                title: 'Настройки',
                onTap: onOpenSettings,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Демо-данные: панель пока не подключена к серверной аналитике.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _AdminMetric extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _AdminMetric({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          Text(title, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _AdminAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _AdminAction({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
