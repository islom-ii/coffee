import 'package:material_ui/material_ui.dart';

import '../cafe_store.dart';

Future<void> editCafeRecord(
  BuildContext context,
  String group,
  String id,
  String title,
  List<String> fields, {
  String? number,
}) async {
  final records = cafe.data[group] ??= <String, dynamic>{};
  final record = Map<String, String>.from(records[id] ?? {});
  final form = GlobalKey<FormState>();
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final field in fields)
                TextFormField(
                  initialValue: record[field],
                  maxLines: field == number ? 1 : 3,
                  minLines: 1,
                  keyboardType: field == number
                      ? TextInputType.number
                      : TextInputType.text,
                  decoration: InputDecoration(labelText: field),
                  validator: (v) {
                    final input = v!.trim();
                    if (group != 'nutrition' && input.isEmpty) {
                      return 'Заполните поле';
                    }
                    if (field == number &&
                        input.isNotEmpty &&
                        (int.tryParse(input) ?? -1) < 0) {
                      return 'Введите целое число от 0';
                    }
                    return null;
                  },
                  onSaved: (v) {
                    record[field] = v!.trim();
                  },
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (records[id] != null)
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'remove'),
            child: const Text('Удалить запись'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              form.currentState!.save();
              Navigator.pop(ctx, 'save');
            }
          },
          child: const Text('Сохранить'),
        ),
      ],
    ),
  );
  if (result == null || !context.mounted) return;
  if (result == 'remove') {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить запись?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    records.remove(id);
  } else {
    records[id] = record;
  }
  cafe.save();
}

class CafeRegister extends StatelessWidget {
  final bool staff;
  const CafeRegister({super.key, this.staff = false});
  @override
  Widget build(BuildContext context) {
    final group = staff ? 'staff' : 'supplies';
    final fields = staff
        ? ['Имя', 'Должность', 'Смена']
        : ['Продукт', 'Количество', 'Единица'];
    final records = Map<String, dynamic>.from(cafe.data[group] ?? {});
    void edit(String id) => editCafeRecord(
      context,
      group,
      id,
      staff ? 'Сотрудник' : 'Остаток продукта',
      fields,
      number: staff ? null : fields[1],
    );
    return ExpansionTile(
      title: Text(staff ? 'Сотрудники и смены' : 'Продукты на складе'),
      subtitle: Text(staff ? 'График без выдачи прав доступа' : 'Ручной учёт'),
      children: [
        for (final e in records.entries)
          ListTile(
            title: Text(e.value[fields[0]]),
            subtitle: Text('${e.value[fields[1]]} · ${e.value[fields[2]]}'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => edit(e.key),
          ),
        TextButton.icon(
          onPressed: () =>
              edit(DateTime.now().microsecondsSinceEpoch.toString()),
          icon: const Icon(Icons.add),
          label: const Text('Добавить'),
        ),
      ],
    );
  }
}
