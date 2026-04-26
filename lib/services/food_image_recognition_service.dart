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

  Future<FoodImageRecognitionResult> recognize(XFile image) async {
    final recognizedFoodName = await _logMealApiService.detectFoodName(image);
    final matchedFood = await _usdaFoodApiService.getBestMatchFood(
      recognizedFoodName,
    );

    final nutrition = FoodNutrition(
      foodName: matchedFood.name,
      calories: matchedFood.caloriesPer100g.round(),
      protein: matchedFood.proteinPer100g.round(),
      fat: matchedFood.fatPer100g.round(),
      carbs: matchedFood.carbsPer100g.round(),
    );

    return FoodImageRecognitionResult(
      recognizedFoodName: recognizedFoodName,
      food: matchedFood,
      nutrition: nutrition,
    );
  }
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
