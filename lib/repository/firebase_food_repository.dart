import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/food.dart';
import '../models/food_log_entry.dart';

class FirebaseFoodRepository {
  final FirebaseFirestore _firestore;

  FirebaseFoodRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _foodsCollection =>
      _firestore.collection('foods');

  CollectionReference<Map<String, dynamic>> _userFoodLogs(String userId) {
    return _firestore.collection('users').doc(userId).collection('food_logs');
  }

  CollectionReference<Map<String, dynamic>> _userCustomFoods(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('custom_foods');
  }

  DocumentReference<Map<String, dynamic>> _userDailyLog(
    String userId,
    String dateKey,
  ) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('daily_logs')
        .doc(dateKey);
  }

  CollectionReference<Map<String, dynamic>> _userDailyLogFoods(
    String userId,
    String dateKey,
  ) {
    return _userDailyLog(userId, dateKey).collection('foods');
  }

  Future<List<Food>> searchFoods(String keyword, {int limit = 20}) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return [];

    final lower = trimmed.toLowerCase();

    try {
      final snapshot = await _foodsCollection
          .orderBy('nameLowercase')
          .startAt([lower])
          .endAt(['$lower\uf8ff'])
          .limit(limit)
          .get();

      return snapshot.docs.map(_fromDoc).toList();
    } catch (_) {
      final fallback = await _foodsCollection.limit(100).get();
      return fallback.docs
          .map(_fromDoc)
          .where((food) => food.name.toLowerCase().contains(lower))
          .take(limit)
          .toList();
    }
  }

  Future<void> saveFood(Food food) async {
    final docId = _buildFoodDocId(food);
    final payload = food.toMap()
      ..['id'] = docId
      ..['nameLowercase'] = food.name.toLowerCase()
      ..['updatedAt'] = FieldValue.serverTimestamp();

    payload.putIfAbsent('createdAt', () => FieldValue.serverTimestamp());

    await _foodsCollection.doc(docId).set(payload, SetOptions(merge: true));
  }

  Future<void> saveFoods(List<Food> foods) async {
    for (final food in foods) {
      await saveFood(food);
    }
  }

  Future<void> saveCustomFood({
    required String userId,
    required Food food,
  }) async {
    final normalized = food.copyWith(
      source: 'custom',
      isCustom: true,
      ownerUserId: userId,
    );

    final docId = _buildFoodDocId(normalized);
    final payload = normalized.toMap()
      ..['id'] = docId
      ..['nameLowercase'] = normalized.name.toLowerCase()
      ..['updatedAt'] = FieldValue.serverTimestamp();

    payload.putIfAbsent('createdAt', () => FieldValue.serverTimestamp());

    await _userCustomFoods(
      userId,
    ).doc(docId).set(payload, SetOptions(merge: true));

    await saveFood(normalized);
  }

  Future<void> addFoodLog({
    required String userId,
    required Food food,
    required double grams,
    required DateTime eatenAt,
    required String mealType,
  }) async {
    final ratio = grams / 100;
    final data = {
      'foodId': food.id,
      'foodName': food.name,
      'source': food.source,
      'grams': grams,
      'mealType': mealType,
      'eatenAt': Timestamp.fromDate(eatenAt),
      'nutrition': {
        'calories': food.caloriesPer100g * ratio,
        'protein': food.proteinPer100g * ratio,
        'carbs': food.carbsPer100g * ratio,
        'fat': food.fatPer100g * ratio,
      },
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _userFoodLogs(userId).add(data);
  }

  Future<void> addDailyFoodLog({
    required String userId,
    required Food food,
    required double servingSize,
    DateTime? date,
    String? source,
  }) async {
    final targetDate = date ?? DateTime.now();
    final dateKey = _dateKey(targetDate);
    final ratio = servingSize / 100;

    final data = <String, dynamic>{
      'foodName': food.name,
      'calories': food.caloriesPer100g * ratio,
      'carbs': food.carbsPer100g * ratio,
      'fat': food.fatPer100g * ratio,
      'protein': food.proteinPer100g * ratio,
      'servingSize': servingSize,
      'source': source ?? food.source,
      'createdAt': FieldValue.serverTimestamp(),
    };

    await _userDailyLog(userId, dateKey).set({
      'date': dateKey,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _userDailyLogFoods(userId, dateKey).add(data);
  }

  Stream<List<FoodLogEntry>> watchDailyFoodLogs({
    required String userId,
    DateTime? date,
  }) {
    final dateKey = _dateKey(date ?? DateTime.now());

    return _userDailyLogFoods(userId, dateKey)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => FoodLogEntry.fromMap(doc.data(), id: doc.id))
              .toList(),
        );
  }

  Future<void> deleteDailyFoodLog({
    required String userId,
    required String foodLogId,
    DateTime? date,
  }) {
    final dateKey = _dateKey(date ?? DateTime.now());
    return _userDailyLogFoods(userId, dateKey).doc(foodLogId).delete();
  }

  Future<List<Food>> getCustomFoods(
    String userId, {
    String keyword = '',
    int limit = 20,
  }) async {
    final lower = keyword.trim().toLowerCase();

    final snapshot = await _userCustomFoods(userId)
        .orderBy('nameLowercase')
        .startAt([lower])
        .endAt(['$lower\uf8ff'])
        .limit(limit)
        .get();

    return snapshot.docs.map(_fromDoc).toList();
  }

  Food _fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    return Food.fromMap(doc.data(), fallbackId: doc.id);
  }

  String _buildFoodDocId(Food food) {
    final rawId = food.id.trim();
    if (rawId.isNotEmpty && !rawId.startsWith('local_')) {
      return _sanitizeDocId(rawId);
    }

    return _sanitizeDocId(food.name.toLowerCase());
  }

  String _sanitizeDocId(String raw) {
    final sanitized = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_\-\u4e00-\u9fff]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');

    if (sanitized.isEmpty) {
      return 'food_${DateTime.now().millisecondsSinceEpoch}';
    }

    return sanitized;
  }

  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
