import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/food.dart';

class UsdaFoodApiService {
  final String apiKey;
  final http.Client _httpClient;

  UsdaFoodApiService({required this.apiKey, http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  Future<Food> getBestMatchFood(String keyword) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) {
      throw const UsdaApiException('食物名稱不可為空');
    }
    if (apiKey.isEmpty) {
      throw const UsdaApiException('尚未設定 USDA API Key');
    }

    final json = await _searchFoodsJson(trimmed, pageSize: 5);
    final foods = (json['foods'] as List<dynamic>? ?? const []);
    if (foods.isEmpty) {
      throw UsdaApiException('USDA 找不到 "$trimmed" 的資料');
    }

    final mappedFoods = foods
        .map((item) => _mapUsdaFood(item as Map<String, dynamic>))
        .where((food) => food.name.isNotEmpty)
        .toList();

    if (mappedFoods.isEmpty) {
      throw UsdaApiException('USDA 回傳資料格式異常：$trimmed');
    }

    return mappedFoods.first;
  }

  Future<List<Food>> searchFoods(String keyword, {int pageSize = 20}) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty || apiKey.isEmpty) {
      return [];
    }

    try {
      final json = await _searchFoodsJson(trimmed, pageSize: pageSize);
      final foods = (json['foods'] as List<dynamic>? ?? const []);

      return foods
          .map((item) => _mapUsdaFood(item as Map<String, dynamic>))
          .where((food) => food.name.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> _searchFoodsJson(
    String keyword, {
    required int pageSize,
  }) async {
    final trimmed = keyword.trim();

    final uri = Uri.https('api.nal.usda.gov', '/fdc/v1/foods/search', {
      'api_key': apiKey,
    });

    final response = await _httpClient
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'query': trimmed, 'pageSize': pageSize}),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw UsdaApiException(
        _extractErrorMessage(response.body, response.statusCode),
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const UsdaApiException('USDA 回傳格式無法解析');
    }

    return decoded;
  }

  Food _mapUsdaFood(Map<String, dynamic> raw) {
    final fdcId = raw['fdcId']?.toString() ?? '';
    final nutrients = (raw['foodNutrients'] as List<dynamic>? ?? const []);

    final calories = _readNutrient(
      nutrients,
      nutrientNumber: '1008',
      fallbackNames: const ['Energy'],
    );
    final protein = _readNutrient(
      nutrients,
      nutrientNumber: '1003',
      fallbackNames: const ['Protein'],
    );
    final carbs = _readNutrient(
      nutrients,
      nutrientNumber: '1005',
      fallbackNames: const ['Carbohydrate, by difference', 'Carbohydrate'],
    );
    final fat = _readNutrient(
      nutrients,
      nutrientNumber: '1004',
      fallbackNames: const [
        'Total lipid (fat)',
        'Fatty acids, total saturated',
      ],
    );

    return Food(
      id: fdcId.isEmpty ? 'usda_${raw['description']}' : 'usda_$fdcId',
      name: raw['description']?.toString() ?? '',
      category: raw['foodCategory']?.toString(),
      caloriesPer100g: calories,
      proteinPer100g: protein,
      carbsPer100g: carbs,
      fatPer100g: fat,
      source: 'usda',
      updatedAt: DateTime.now(),
    );
  }

  double _readNutrient(
    List<dynamic> nutrients, {
    required String nutrientNumber,
    required List<String> fallbackNames,
  }) {
    for (final item in nutrients) {
      final nutrient = item as Map<String, dynamic>;
      final number = nutrient['nutrientNumber']?.toString();
      if (number == nutrientNumber) {
        return _asDouble(nutrient['value']);
      }
    }

    for (final item in nutrients) {
      final nutrient = item as Map<String, dynamic>;
      final name = nutrient['nutrientName']?.toString().toLowerCase() ?? '';
      final match = fallbackNames.any(
        (candidate) => name.contains(candidate.toLowerCase()),
      );
      if (match) {
        return _asDouble(nutrient['value']);
      }
    }

    return 0;
  }

  double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _extractErrorMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          final fromError = error['message']?.toString();
          if (fromError != null && fromError.isNotEmpty) {
            return 'USDA API 錯誤: $fromError';
          }
        }

        final fromMessage = decoded['message']?.toString();
        if (fromMessage != null && fromMessage.isNotEmpty) {
          return 'USDA API 錯誤: $fromMessage';
        }
      }
    } catch (_) {
      // Ignore parsing errors and fall back to HTTP status.
    }

    return 'USDA API 請求失敗 (HTTP $statusCode)';
  }
}

class UsdaApiException implements Exception {
  final String message;

  const UsdaApiException(this.message);

  @override
  String toString() => message;
}
