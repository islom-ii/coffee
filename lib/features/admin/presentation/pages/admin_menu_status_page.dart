import '../../../../core/widgets/cafe_management.dart';
import '../../../../core/localization/foodpoint_locale.dart';
import '../../../menu/domain/menu_catalog.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/glass_widgets.dart';
import '../../../menu/domain/menu_availability.dart';

class AdminMenuStatusPage extends StatelessWidget {
  const AdminMenuStatusPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Меню и стоп-лист')),
      body: ValueListenableBuilder<Set<String>>(
        valueListenable: stoppedMenuItems,
        builder: (context, stopped, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Отключённые позиции скрываются из меню гостя.'),
            const SizedBox(height: 10),
            for (final (id, title) in menuCatalog.map(
              (d) => (d.id, d.name(AppLanguage.ru)),
            ))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassPanel(
                  padding: EdgeInsets.zero,
                  child: SwitchListTile(
                    secondary: IconButton(
                      tooltip: 'Состав и пищевая ценность',
                      icon: const Icon(Icons.edit_note),
                      onPressed: () => editCafeRecord(
                        context,
                        'nutrition',
                        id,
                        title,
                        ['Состав', 'Аллергены', 'Ккал на порцию'],
                        number: 'Ккал на порцию',
                      ),
                    ),
                    title: Text(title),
                    subtitle: Text(
                      stopped.contains(id) ? 'Стоп-лист' : 'Доступно',
                    ),
                    value: !stopped.contains(id),
                    onChanged: (available) {
                      final updated = Set<String>.of(stopped);
                      if (available) {
                        updated.remove(id);
                      } else {
                        updated.add(id);
                      }
                      stoppedMenuItems.value = updated;
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
