import '../models/food.dart';
import '../models/food_log_entry.dart';
import '../services/food_search_service.dart';
import 'firebase_food_repository.dart';
import 'local_food_repository.dart';

class FoodRepository {
  final FoodSearchService _foodSearchService;
  final LocalFoodRepository _localFoodRepository;
  final FirebaseFoodRepository _firebaseFoodRepository;

  FoodRepository({
    required FoodSearchService foodSearchService,
    required LocalFoodRepository localFoodRepository,
    required FirebaseFoodRepository firebaseFoodRepository,
  }) : _foodSearchService = foodSearchService,
       _localFoodRepository = localFoodRepository,
       _firebaseFoodRepository = firebaseFoodRepository;

  Future<List<Food>> searchFood(String keyword) {
    return _foodSearchService.searchFood(keyword);
  }

  Future<List<Food>> getCachedFoods({int limit = 30}) {
    return _localFoodRepository.getCachedFoods(limit: limit);
  }

  Future<void> saveCustomFood({
    required String userId,
    required Food food,
  }) async {
    await _firebaseFoodRepository.saveCustomFood(userId: userId, food: food);
    await _localFoodRepository.cacheFood(
      food.copyWith(source: 'custom', isCustom: true, ownerUserId: userId),
    );
  }

  Future<void> addFoodLog({
    required String userId,
    required Food food,
    required double grams,
    required DateTime eatenAt,
    String mealType = 'snack',
  }) {
    return _firebaseFoodRepository.addFoodLog(
      userId: userId,
      food: food,
      grams: grams,
      eatenAt: eatenAt,
      mealType: mealType,
    );
  }

  Future<void> addDailyFoodLog({
    required String userId,
    required Food food,
    double servingSize = 100,
    DateTime? date,
    String? source,
  }) async {
    if (!servingSize.isFinite || servingSize <= 0) {
      throw const FormatException('食物克數格式錯誤');
    }

    await _firebaseFoodRepository.addDailyFoodLog(
      userId: userId,
      food: food,
      servingSize: servingSize,
      date: date,
      source: source,
    );

    await _localFoodRepository.cacheFood(
      food.copyWith(source: source ?? food.source),
    );
  }

  Stream<List<FoodLogEntry>> watchDailyFoodLogs({
    required String userId,
    DateTime? date,
  }) {
    return _firebaseFoodRepository.watchDailyFoodLogs(
      userId: userId,
      date: date,
    );
  }

  Future<void> deleteDailyFoodLog({
    required String userId,
    required String foodLogId,
    DateTime? date,
  }) {
    return _firebaseFoodRepository.deleteDailyFoodLog(
      userId: userId,
      foodLogId: foodLogId,
      date: date,
    );
  }
}
