import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/features/kitchen/domain/kitchen_recipe.dart';

void main() {
  test('dish title suggests a category, local photo, and recipe', () {
    final suggestion = KitchenDishComposer.suggestFromTitle('Самса с мясом');

    expect(suggestion.categoryKey, 'bakery');
    expect(suggestion.photoAssetPath, 'assets/dishes/samsa.jpg');
    expect(suggestion.ingredients, isNotEmpty);
    expect(suggestion.steps, isNotEmpty);
  });

  test('unknown dish title receives editable starter steps', () {
    final suggestion = KitchenDishComposer.suggestFromTitle('Фирменное блюдо');

    expect(suggestion.categoryKey, 'pizza');
    expect(suggestion.ingredients, isNotEmpty);
    expect(suggestion.steps, isNotEmpty);
  });

  test('English dish names also receive matching recipe suggestions', () {
    final suggestion = KitchenDishComposer.suggestFromTitle('Latte coffee');

    expect(suggestion.categoryKey, 'drinks');
    expect(suggestion.photoAssetPath, 'assets/dishes/coffee.jpg');
  });
}
