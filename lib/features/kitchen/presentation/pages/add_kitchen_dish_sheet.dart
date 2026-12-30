import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/glass_widgets.dart';
import '../../domain/dish_asset_map.dart';
import '../../domain/kitchen_recipe.dart';

Future<KitchenRecipe?> showAddKitchenDishSheet(BuildContext context) {
  return showModalBottomSheet<KitchenRecipe>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _AddKitchenDishSheet(),
  );
}

class _AddKitchenDishSheet extends StatefulWidget {
  @override
  State<_AddKitchenDishSheet> createState() => _AddKitchenDishSheetState();
}

class _AddKitchenDishSheetState extends State<_AddKitchenDishSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _priceController = TextEditingController(text: '250');
  final _gramsController = TextEditingController(text: '220');
  final _ingredientsController = TextEditingController();
  final _stepsController = TextEditingController();
  final _picker = ImagePicker();
  String _category = 'pizza';
  String _assetPath = DishAssetMap.pizza;
  Uint8List? _photoBytes;
  bool _manualRecipe = false;

  static const _categories = <String, String>{
    'pizza': 'Пицца',
    'burgers': 'Бургеры',
    'sushi': 'Суши',
    'bakery': 'Выпечка',
    'drinks': 'Напитки',
    'desserts': 'Десерты',
  };

  @override
  void initState() {
    super.initState();
    _applySuggestion('');
    _titleController.addListener(_onTitleChanged);
  }

  @override
  void dispose() {
    _titleController
      ..removeListener(_onTitleChanged)
      ..dispose();
    _priceController.dispose();
    _gramsController.dispose();
    _ingredientsController.dispose();
    _stepsController.dispose();
    super.dispose();
  }

  void _onTitleChanged() {
    if (!_manualRecipe) _applySuggestion(_titleController.text);
  }

  void _applySuggestion(String title) {
    final suggestion = KitchenDishComposer.suggestFromTitle(title);
    void apply() {
      _category = suggestion.categoryKey;
      _assetPath = suggestion.photoAssetPath ?? DishAssetMap.pizza;
      _photoBytes = null;
      _ingredientsController.text = suggestion.ingredients.join('\n');
      _stepsController.text = suggestion.steps.join('\n');
    }

    if (mounted) {
      setState(apply);
    } else {
      apply();
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 82,
      );
      if (image == null || !mounted) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _manualRecipe = true;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось открыть фото: ${error.message}')),
      );
    }
  }

  List<String> _lines(String text) => text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final title = _titleController.text.trim();
    final suggestion = KitchenDishComposer.suggestFromTitle(title);
    Navigator.of(context).pop(
      KitchenRecipe(
        id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        categoryKey: _category,
        price: int.parse(_priceController.text),
        grams: int.parse(_gramsController.text),
        ingredients: _lines(_ingredientsController.text),
        steps: _lines(_stepsController.text),
        targetMinutes: suggestion.targetMinutes,
        photoAssetPath: _assetPath,
        photoBytes: _photoBytes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: GlassPanel(
            radius: 24,
            blurSigma: 18,
            padding: const EdgeInsets.all(18),
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Новое блюдо',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Будет добавлено в меню и список кухни. '
                      'Демо-сохранение действует до перезапуска приложения.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 84,
                            height: 84,
                            child: _photoBytes == null
                                ? Image.asset(
                                    _assetPath,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const ColoredBox(
                                      color: Color(0xFFE8EAF0),
                                      child: Icon(Icons.restaurant),
                                    ),
                                  )
                                : Image.memory(_photoBytes!, fit: BoxFit.cover),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DropdownButtonFormField<String>(
                                initialValue: _category,
                                decoration: const InputDecoration(
                                  labelText: 'Категория',
                                  isDense: true,
                                ),
                                items: _categories.entries
                                    .map(
                                      (entry) => DropdownMenuItem(
                                        value: entry.key,
                                        child: Text(entry.value),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() {
                                    _category = value;
                                    _assetPath = DishAssetMap.resolve(
                                      categoryKey: value,
                                    );
                                    _photoBytes = null;
                                    _manualRecipe = true;
                                  });
                                },
                              ),
                              TextButton.icon(
                                onPressed: _pickPhoto,
                                icon: const Icon(Icons.photo_library_outlined),
                                label: const Text('Выбрать фото'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _assetPath,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Или фото из набора FoodPoint',
                      ),
                      items: DishAssetMap.all
                          .map(
                            (asset) => DropdownMenuItem(
                              value: asset,
                              child: Text(asset.split('/').last),
                            ),
                          )
                          .toList(),
                      onChanged: (asset) {
                        if (asset == null) return;
                        setState(() {
                          _assetPath = asset;
                          _photoBytes = null;
                          _manualRecipe = true;
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Название блюда',
                        prefixIcon: Icon(Icons.restaurant_menu),
                      ),
                      validator: (value) => (value?.trim().length ?? 0) < 2
                          ? 'Введите название (минимум 2 символа)'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _priceController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Цена · сом',
                            ),
                            validator: (value) {
                              final number = int.tryParse(value ?? '');
                              return number == null || number <= 0
                                  ? 'Укажите цену'
                                  : null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _gramsController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Вес · г',
                            ),
                            validator: (value) {
                              final number = int.tryParse(value ?? '');
                              return number == null || number <= 0
                                  ? 'Укажите вес'
                                  : null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _ingredientsController,
                      minLines: 2,
                      maxLines: 5,
                      onChanged: (_) => _manualRecipe = true,
                      decoration: const InputDecoration(
                        labelText: 'Ингредиенты · по одному на строку',
                      ),
                      validator: (value) => _lines(value ?? '').isEmpty
                          ? 'Добавьте хотя бы один ингредиент'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _stepsController,
                      minLines: 2,
                      maxLines: 5,
                      onChanged: (_) => _manualRecipe = true,
                      decoration: const InputDecoration(
                        labelText: 'Шаги приготовления · по одному на строку',
                      ),
                      validator: (value) => _lines(value ?? '').isEmpty
                          ? 'Добавьте хотя бы один шаг'
                          : null,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          _manualRecipe = false;
                          _applySuggestion(_titleController.text);
                        },
                        child: const Text('Подобрать рецепт по названию'),
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: GlassButton(
                        onPressed: _save,
                        icon: Icons.add,
                        emphasized: true,
                        label: 'Добавить блюдо',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
