import 'food.dart';

class FoodSearchResult {
  final String id;
  final String foodName;
  final double calories;
  final double carbs;
  final double fat;
  final double protein;
  final String source;

  const FoodSearchResult({
    required this.id,
    required this.foodName,
    required this.calories,
    required this.carbs,
    required this.fat,
    required this.protein,
    required this.source,
  });

  factory FoodSearchResult.fromFood(Food food) {
    return FoodSearchResult(
      id: food.id,
      foodName: food.name,
      calories: food.caloriesPer100g,
      carbs: food.carbsPer100g,
      fat: food.fatPer100g,
      protein: food.proteinPer100g,
      source: food.source,
    );
  }

  Food toFood() {
    return Food(
      id: id,
      name: foodName,
      caloriesPer100g: calories,
      carbsPer100g: carbs,
      fatPer100g: fat,
      proteinPer100g: protein,
      source: source,
    );
  }
}
