class FoodLogEntry {
  final String id;
  final String foodName;
  final double calories;
  final double carbs;
  final double fat;
  final double protein;
  final double servingSize;
  final String source;
  final DateTime? createdAt;

  const FoodLogEntry({
    required this.id,
    required this.foodName,
    required this.calories,
    required this.carbs,
    required this.fat,
    required this.protein,
    required this.servingSize,
    required this.source,
    this.createdAt,
  });

  factory FoodLogEntry.fromMap(Map<String, dynamic> map, {required String id}) {
    return FoodLogEntry(
      id: id,
      foodName: map['foodName']?.toString() ?? '',
      calories: _toDouble(map['calories']),
      carbs: _toDouble(map['carbs']),
      fat: _toDouble(map['fat']),
      protein: _toDouble(map['protein']),
      servingSize: _toDouble(map['servingSize']),
      source: map['source']?.toString() ?? 'unknown',
      createdAt: _parseDateTime(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'foodName': foodName,
      'calories': calories,
      'carbs': carbs,
      'fat': fat,
      'protein': protein,
      'servingSize': servingSize,
      'source': source,
      'createdAt': createdAt,
    }..removeWhere((_, value) => value == null);
  }

  static double _toDouble(dynamic value) {
    if (value is num) {
      final parsed = value.toDouble();
      return parsed.isFinite ? parsed : 0;
    }
    final parsed = double.tryParse(value?.toString() ?? '');
    if (parsed == null || !parsed.isFinite) {
      return 0;
    }
    return parsed;
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);

    try {
      final converted = (value as dynamic).toDate();
      if (converted is DateTime) {
        return converted;
      }
    } catch (_) {}

    return null;
  }
}
