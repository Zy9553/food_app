import 'package:drift/drift.dart';

import '../database/database.dart' as local_db;
import '../models/food.dart';

class LocalFoodRepository {
  final local_db.AppDatabase _db;

  LocalFoodRepository(this._db);

  Future<List<Food>> getCachedFoods({int limit = 30}) async {
    return searchFoods('', limit: limit);
  }

  Future<List<Food>> searchFoods(String keyword, {int limit = 20}) async {
    final trimmed = keyword.trim();
    final rows = await _db.searchFoods(trimmed);
    if (rows.isEmpty) return [];

    final stats = await _readStatsMap(rows.map((row) => row.name).toList());

    final foods = rows.map(_toDomain).toList();
    foods.sort((a, b) {
      final customDiff = _customRank(b).compareTo(_customRank(a));
      if (customDiff != 0) return customDiff;

      final countA = stats[a.name]?.searchCount ?? 0;
      final countB = stats[b.name]?.searchCount ?? 0;
      final countDiff = countB.compareTo(countA);
      if (countDiff != 0) return countDiff;

      final timeA = stats[a.name]?.lastSearchedAt;
      final timeB = stats[b.name]?.lastSearchedAt;
      if (timeA != null && timeB != null) {
        final timeDiff = timeB.compareTo(timeA);
        if (timeDiff != 0) return timeDiff;
      }
      if (timeA == null && timeB != null) return 1;
      if (timeA != null && timeB == null) return -1;

      return a.name.compareTo(b.name);
    });

    final limited = foods.take(limit).toList();
    if (trimmed.isNotEmpty) {
      await _touchSearchStats(limited);
    }

    return limited;
  }

  Future<void> cacheFoods(List<Food> foods) async {
    for (final food in foods) {
      await cacheFood(food);
    }
  }

  Future<void> cacheFood(Food food) async {
    final existing = await _findExistingFood(food);

    final companion = local_db.FoodsCompanion(
      externalId: Value(_externalId(food)),
      name: Value(food.name),
      category: Value(food.category),
      caloriesPer100g: Value(food.caloriesPer100g),
      proteinPer100g: Value(food.proteinPer100g),
      carbsPer100g: Value(food.carbsPer100g),
      fatPer100g: Value(food.fatPer100g),
      source: Value(food.source),
    );

    if (existing == null) {
      await _db.insertFood(
        local_db.FoodsCompanion.insert(
          externalId: Value(_externalId(food)),
          name: food.name,
          category: Value(food.category),
          caloriesPer100g: food.caloriesPer100g,
          proteinPer100g: food.proteinPer100g,
          carbsPer100g: food.carbsPer100g,
          fatPer100g: food.fatPer100g,
          source: food.source,
        ),
      );
      return;
    }

    await (_db.update(_db.foods)..where((tbl) => tbl.id.equals(existing.id)))
        .write(companion);
  }

  Future<local_db.Food?> _findExistingFood(Food food) async {
    final externalId = _externalId(food);

    if (externalId != null) {
      final byExternalId = await (_db.select(_db.foods)
            ..where((tbl) => tbl.externalId.equals(externalId))
            ..limit(1))
          .getSingleOrNull();

      if (byExternalId != null) return byExternalId;
    }

    return (_db.select(_db.foods)
          ..where((tbl) => tbl.name.equals(food.name))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<Map<String, local_db.FoodSearchStat>> _readStatsMap(
    List<String> foodNames,
  ) async {
    if (foodNames.isEmpty) return {};

    final rows = await (_db.select(_db.foodSearchStats)
          ..where((tbl) => tbl.foodName.isIn(foodNames)))
        .get();

    return {
      for (final row in rows) row.foodName: row,
    };
  }

  Future<void> _touchSearchStats(List<Food> foods) async {
    for (final food in foods) {
      final now = DateTime.now();
      final existing = await (_db.select(_db.foodSearchStats)
            ..where((tbl) => tbl.foodName.equals(food.name))
            ..limit(1))
          .getSingleOrNull();

      if (existing == null) {
        await _db.into(_db.foodSearchStats).insert(
              local_db.FoodSearchStatsCompanion.insert(
                foodName: food.name,
                searchCount: const Value(1),
                lastSearchedAt: Value(now),
              ),
            );
      } else {
        await (_db.update(_db.foodSearchStats)
              ..where((tbl) => tbl.foodName.equals(food.name)))
            .write(
          local_db.FoodSearchStatsCompanion(
            searchCount: Value(existing.searchCount + 1),
            lastSearchedAt: Value(now),
          ),
        );
      }
    }
  }

  Food _toDomain(local_db.Food row) {
    return Food(
      id: row.externalId ?? 'local_${row.id}',
      name: row.name,
      category: row.category,
      caloriesPer100g: row.caloriesPer100g,
      proteinPer100g: row.proteinPer100g,
      carbsPer100g: row.carbsPer100g,
      fatPer100g: row.fatPer100g,
      source: row.source,
      isCustom: row.source == 'custom',
    );
  }

  int _customRank(Food food) {
    return food.isCustom ? 1 : 0;
  }

  String? _externalId(Food food) {
    final id = food.id.trim();
    if (id.isEmpty || id.startsWith('local_')) {
      return null;
    }
    return id;
  }
}
