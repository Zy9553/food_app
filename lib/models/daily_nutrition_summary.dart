import 'food_log_entry.dart';

class DailyNutritionSummary {
  final double totalCalories;
  final double totalCarbs;
  final double totalFat;
  final double totalProtein;

  const DailyNutritionSummary({
    required this.totalCalories,
    required this.totalCarbs,
    required this.totalFat,
    required this.totalProtein,
  });

  factory DailyNutritionSummary.fromEntries(List<FoodLogEntry> entries) {
    double totalCalories = 0;
    double totalCarbs = 0;
    double totalFat = 0;
    double totalProtein = 0;

    for (final entry in entries) {
      totalCalories += entry.calories;
      totalCarbs += entry.carbs;
      totalFat += entry.fat;
      totalProtein += entry.protein;
    }

    return DailyNutritionSummary(
      totalCalories: totalCalories,
      totalCarbs: totalCarbs,
      totalFat: totalFat,
      totalProtein: totalProtein,
    );
  }
}
