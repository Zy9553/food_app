import 'package:image_picker/image_picker.dart';

import '../models/food.dart';
import '../models/food_nutrition.dart';
import 'logmeal_api_service.dart';
import 'usda_food_api_service.dart';

class FoodImageRecognitionService {
  final LogMealApiService _logMealApiService;
  final UsdaFoodApiService _usdaFoodApiService;

  FoodImageRecognitionService({
    required LogMealApiService logMealApiService,
    required UsdaFoodApiService usdaFoodApiService,
  }) : _logMealApiService = logMealApiService,
       _usdaFoodApiService = usdaFoodApiService;

  Future<List<FoodRecognitionOption>> recognizeTopOptions(
    XFile image, {
    int limit = 3,
  }) async {
    final candidates = await _logMealApiService.detectTopFoodCandidates(
      image,
      limit: limit,
    );

    final options = <FoodRecognitionOption>[];
    final seen = <String>{};

    for (final candidate in candidates) {
      Food matchedFood;
      try {
        matchedFood = await _usdaFoodApiService.getBestMatchFood(candidate.name);
      } catch (_) {
        continue;
      }

      final dedupeKey = matchedFood.name.trim().toLowerCase();
      if (dedupeKey.isEmpty || seen.contains(dedupeKey)) {
        continue;
      }

      seen.add(dedupeKey);
      final food = matchedFood.copyWith(source: 'logmeal_usda');

      options.add(
        FoodRecognitionOption(
          logMealName: candidate.name,
          confidence: candidate.score,
          food: food,
          nutritionPer100g: buildNutritionForGrams(food: food, grams: 100),
        ),
      );

      if (options.length >= limit) {
        break;
      }
    }

    if (options.isEmpty) {
      throw const LogMealApiException('無法取得可用的辨識結果，請更換照片重試');
    }

    return options;
  }

  FoodNutrition buildNutritionForGrams({
    required Food food,
    required double grams,
  }) {
    final ratio = grams / 100;
    return FoodNutrition(
      foodName: food.name,
      calories: (food.caloriesPer100g * ratio).round(),
      protein: (food.proteinPer100g * ratio).round(),
      fat: (food.fatPer100g * ratio).round(),
      carbs: (food.carbsPer100g * ratio).round(),
    );
  }

  Future<FoodImageRecognitionResult> recognize(XFile image) async {
    final options = await recognizeTopOptions(image, limit: 1);
    final selected = options.first;

    return FoodImageRecognitionResult(
      recognizedFoodName: selected.logMealName,
      food: selected.food,
      nutrition: selected.nutritionPer100g,
    );
  }
}

class FoodRecognitionOption {
  final String logMealName;
  final double confidence;
  final Food food;
  final FoodNutrition nutritionPer100g;

  const FoodRecognitionOption({
    required this.logMealName,
    required this.confidence,
    required this.food,
    required this.nutritionPer100g,
  });
}

class FoodImageRecognitionResult {
  final String recognizedFoodName;
  final Food food;
  final FoodNutrition nutrition;

  const FoodImageRecognitionResult({
    required this.recognizedFoodName,
    required this.food,
    required this.nutrition,
  });
}
