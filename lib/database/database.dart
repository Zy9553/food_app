import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

class Foods extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get externalId => text().nullable()();

  TextColumn get name => text()();

  TextColumn get category => text().nullable()();

  RealColumn get caloriesPer100g => real()();

  RealColumn get proteinPer100g => real()();

  RealColumn get carbsPer100g => real()();

  RealColumn get fatPer100g => real()();

  TextColumn get source => text()(); // built_in / api / user
}

class FoodSearchStats extends Table {
  TextColumn get foodName => text()();

  IntColumn get searchCount => integer().withDefault(const Constant(0))();

  DateTimeColumn get lastSearchedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {foodName};
}

@DriftDatabase(tables: [Foods, FoodSearchStats])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (migrator, from, to) async {
          if (from < 2) {
            await migrator.addColumn(foods, foods.externalId);
            await migrator.createTable(foodSearchStats);
          }
        },
      );

  Future<void> seedInitialFoods() async {
    final countExp = foods.id.count();
    final query = selectOnly(foods)..addColumns([countExp]);
    final row = await query.getSingle();
    final count = row.read(countExp) ?? 0;

    if (count > 0) return;

    await batch((batch) {
      batch.insertAll(
        foods,
        [
          FoodsCompanion.insert(
            name: '蘋果',
            category: const Value('水果'),
            caloriesPer100g: 52,
            proteinPer100g: 0.3,
            carbsPer100g: 14,
            fatPer100g: 0.2,
            source: 'built_in',
          ),
          FoodsCompanion.insert(
            name: '白飯',
            category: const Value('主食'),
            caloriesPer100g: 130,
            proteinPer100g: 2.7,
            carbsPer100g: 28.0,
            fatPer100g: 0.3,
            source: 'built_in',
          ),
          FoodsCompanion.insert(
            name: '香蕉',
            category: const Value('水果'),
            caloriesPer100g: 89,
            proteinPer100g: 1.1,
            carbsPer100g: 22.8,
            fatPer100g: 0.3,
            source: 'built_in',
          ),
          FoodsCompanion.insert(
            name: '雞蛋',
            category: const Value('蛋豆魚肉'),
            caloriesPer100g: 155,
            proteinPer100g: 13.0,
            carbsPer100g: 1.1,
            fatPer100g: 11.0,
            source: 'built_in',
          ),
          FoodsCompanion.insert(
            name: '牛奶',
            category: const Value('乳品'),
            caloriesPer100g: 61,
            proteinPer100g: 3.2,
            carbsPer100g: 4.8,
            fatPer100g: 3.3,
            source: 'built_in',
          ),
          FoodsCompanion.insert(
            name: '雞胸肉',
            category: const Value('蛋白質'),
            caloriesPer100g: 165,
            proteinPer100g: 31.0,
            carbsPer100g: 0.0,
            fatPer100g: 3.6,
            source: 'built_in',
          ),
        ],
      );
    });
  }

  Future<List<Food>> getAllFoods() {
    return (select(foods)..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
  }

  Stream<List<Food>> watchAllFoods() {
    return (select(foods)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();
  }

  Future<List<Food>> searchFoods(String keyword) {
    final trimmed = keyword.trim();

    if (trimmed.isEmpty) {
      return getAllFoods();
    }

    return (select(foods)
          ..where((tbl) => tbl.name.like('%$trimmed%'))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<int> insertFood(FoodsCompanion food) {
    return into(foods).insert(food);
  }
}

QueryExecutor _openConnection() {
  return driftDatabase(
    name: 'food_app_db',
    native: const DriftNativeOptions(),
  );
}