class Food {
  final String id;
  final String name;
  final String? category;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final String source;
  final bool isCustom;
  final String? ownerUserId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Food({
    required this.id,
    required this.name,
    this.category,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    required this.source,
    this.isCustom = false,
    this.ownerUserId,
    this.createdAt,
    this.updatedAt,
  });

  factory Food.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
  }) {
    return Food(
      id: (map['id']?.toString().trim().isNotEmpty ?? false)
          ? map['id'].toString()
          : (fallbackId ?? ''),
      name: map['name']?.toString() ?? '',
      category: map['category']?.toString(),
      caloriesPer100g: _toDouble(map['caloriesPer100g']),
      proteinPer100g: _toDouble(map['proteinPer100g']),
      carbsPer100g: _toDouble(map['carbsPer100g']),
      fatPer100g: _toDouble(map['fatPer100g']),
      source: map['source']?.toString() ?? 'unknown',
      isCustom: map['isCustom'] == true,
      ownerUserId: map['ownerUserId']?.toString(),
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'caloriesPer100g': caloriesPer100g,
      'proteinPer100g': proteinPer100g,
      'carbsPer100g': carbsPer100g,
      'fatPer100g': fatPer100g,
      'source': source,
      'isCustom': isCustom,
      'ownerUserId': ownerUserId,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    }..removeWhere((_, value) => value == null);
  }

  Food copyWith({
    String? id,
    String? name,
    String? category,
    double? caloriesPer100g,
    double? proteinPer100g,
    double? carbsPer100g,
    double? fatPer100g,
    String? source,
    bool? isCustom,
    String? ownerUserId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Food(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      caloriesPer100g: caloriesPer100g ?? this.caloriesPer100g,
      proteinPer100g: proteinPer100g ?? this.proteinPer100g,
      carbsPer100g: carbsPer100g ?? this.carbsPer100g,
      fatPer100g: fatPer100g ?? this.fatPer100g,
      source: source ?? this.source,
      isCustom: isCustom ?? this.isCustom,
      ownerUserId: ownerUserId ?? this.ownerUserId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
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
