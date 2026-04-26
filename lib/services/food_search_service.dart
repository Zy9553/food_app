import '../models/food.dart';
import '../repository/firebase_food_repository.dart';
import '../repository/local_food_repository.dart';
import 'usda_food_api_service.dart';

class FoodSearchService {
  final LocalFoodRepository _localFoodRepository;
  final FirebaseFoodRepository _firebaseFoodRepository;
  final UsdaFoodApiService _usdaFoodApiService;

  FoodSearchService({
    required LocalFoodRepository localFoodRepository,
    required FirebaseFoodRepository firebaseFoodRepository,
    required UsdaFoodApiService usdaFoodApiService,
  }) : _localFoodRepository = localFoodRepository,
       _firebaseFoodRepository = firebaseFoodRepository,
       _usdaFoodApiService = usdaFoodApiService;

  Future<List<Food>> searchFood(String keyword) async {
    final trimmed = keyword.trim();

    // 1. search Drift local cache
    final localResults = await _localFoodRepository.searchFoods(trimmed);
    if (localResults.isNotEmpty) {
      return localResults;
    }

    // 2. search Firebase foods
    try {
      final firebaseResults = await _firebaseFoodRepository.searchFoods(
        trimmed,
      );
      if (firebaseResults.isNotEmpty) {
        return firebaseResults;
      }
    } catch (_) {
      // Keep search resilient in offline mode.
    }

    // 3. search USDA API
    try {
      final usdaResults = await _usdaFoodApiService.searchFoods(trimmed);
      if (usdaResults.isNotEmpty) {
        await _firebaseFoodRepository.saveFoods(usdaResults);
        return usdaResults;
      }
    } catch (_) {
      // Fall through and return empty list.
    }

    return [];
  }
}
