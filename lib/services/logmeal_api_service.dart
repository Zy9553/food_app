import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class LogMealApiService {
  final String apiKey;
  final Uri recognitionUri;
  final http.Client _httpClient;

  LogMealApiService({
    required this.apiKey,
    Uri? recognitionUri,
    http.Client? httpClient,
  }) : recognitionUri =
           recognitionUri ??
           Uri.parse('https://api.logmeal.com/v2/image/segmentation/complete'),
       _httpClient = httpClient ?? http.Client();

  Future<List<LogMealFoodCandidate>> detectTopFoodCandidates(
    XFile image, {
    int limit = 3,
  }) async {
    final imageBytes = await image.readAsBytes();
    if (imageBytes.isEmpty) {
      throw const LogMealApiException('圖片內容為空，請重新選擇圖片');
    }

    if (apiKey.trim().isEmpty) {
      throw const LogMealApiException('尚未設定 LogMeal API Key');
    }

    final request = http.MultipartRequest('POST', recognitionUri)
      ..headers['Authorization'] = 'Bearer ${apiKey.trim()}'
      ..files.add(
        http.MultipartFile.fromBytes(
          'image',
          imageBytes,
          filename: image.name.isNotEmpty ? image.name : 'food.jpg',
        ),
      );

    final streamedResponse = await _httpClient
        .send(request)
        .timeout(const Duration(seconds: 20));
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode != 200) {
      throw LogMealApiException(
        _extractErrorMessage(response.body, response.statusCode),
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const LogMealApiException('LogMeal 回傳格式無法解析');
    }

    final candidates = _extractCandidates(decoded);
    if (candidates.isEmpty) {
      final fallbackName = _readName(decoded);
      if (fallbackName.isEmpty) {
        throw const LogMealApiException('LogMeal 未辨識出可用的食物名稱');
      }

      return [LogMealFoodCandidate(name: fallbackName, score: 0)];
    }

    final deduped = <String, _FoodCandidate>{};
    for (final candidate in candidates) {
      final key = candidate.name.toLowerCase();
      final existing = deduped[key];
      if (existing == null || candidate.score > existing.score) {
        deduped[key] = candidate;
      }
    }

    final sorted = deduped.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    final safeLimit = limit <= 0 ? 1 : limit;
    return sorted
        .take(safeLimit)
        .map((item) => LogMealFoodCandidate(name: item.name, score: item.score))
        .toList();
  }

  Future<String> detectFoodName(XFile image) async {
    final candidates = await detectTopFoodCandidates(image, limit: 1);
    if (candidates.isEmpty) {
      throw const LogMealApiException('LogMeal 未辨識出可用的食物名稱');
    }

    return candidates.first.name;
  }

  List<_FoodCandidate> _extractCandidates(Map<String, dynamic> payload) {
    final candidates = <_FoodCandidate>[];

    void collectCandidates(dynamic rawList) {
      if (rawList is! List<dynamic>) return;
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) continue;

        final name = _readName(item);
        if (name.isEmpty) continue;

        final score = _readScore(item);
        candidates.add(_FoodCandidate(name: name, score: score));
      }
    }

    collectCandidates(payload['recognition_results']);
    collectCandidates(payload['foodFamily']);
    collectCandidates(payload['top_classes']);
    collectCandidates(payload['results']);

    final segmentationResults = payload['segmentation_results'];
    if (segmentationResults is List<dynamic>) {
      for (final segment in segmentationResults) {
        if (segment is! Map<String, dynamic>) continue;
        collectCandidates(segment['recognition_results']);
        collectCandidates(segment['foodFamily']);

        final segmentName = _readName(segment);
        if (segmentName.isNotEmpty) {
          candidates.add(
            _FoodCandidate(name: segmentName, score: _readScore(segment)),
          );
        }
      }
    }

    return candidates;
  }

  String _readName(Map<String, dynamic> raw) {
    const candidateKeys = [
      'name',
      'foodName',
      'label',
      'class_name',
      'description',
    ];

    for (final key in candidateKeys) {
      final value = raw[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }

    return '';
  }

  double _readScore(Map<String, dynamic> raw) {
    const scoreKeys = ['prob', 'probability', 'confidence', 'score'];

    for (final key in scoreKeys) {
      final value = raw[key];
      if (value is num) {
        return value.toDouble();
      }
      final parsed = double.tryParse(value?.toString() ?? '');
      if (parsed != null) {
        return parsed;
      }
    }

    return 0;
  }

  String _extractErrorMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final message = decoded['message']?.toString();
        if (message != null && message.isNotEmpty) {
          return 'LogMeal API 錯誤: $message';
        }

        final error = decoded['error'];
        if (error is String && error.isNotEmpty) {
          return 'LogMeal API 錯誤: $error';
        }
      }
    } catch (_) {
      // Ignore parsing errors and fall back to HTTP status.
    }

    if (statusCode == 401) {
      return 'LogMeal 驗證失敗，請確認 token 是否正確且未過期';
    }

    if (statusCode == 403) {
      return 'LogMeal 拒絕此請求：請改用 APIUser (紅色) token，並確認方案可呼叫 image/segmentation/complete';
    }

    return 'LogMeal API 請求失敗 (HTTP $statusCode)';
  }
}

class LogMealApiException implements Exception {
  final String message;

  const LogMealApiException(this.message);

  @override
  String toString() => message;
}

class LogMealFoodCandidate {
  final String name;
  final double score;

  const LogMealFoodCandidate({required this.name, required this.score});
}

class _FoodCandidate {
  final String name;
  final double score;

  const _FoodCandidate({required this.name, required this.score});
}
