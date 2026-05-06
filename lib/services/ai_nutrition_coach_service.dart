import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AiNutritionCoachService {
  final FirebaseFunctions _functions;

  AiNutritionCoachService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  Future<String> sendMessage({
    required String message,
    required String dateKey,
  }) async {
    try {
      if (kDebugMode) {
        return await _sendMessageWithHttpEmulator(
          message: message,
          dateKey: dateKey,
        );
      }

      return await _sendMessageWithCallable(message: message, dateKey: dateKey);
    } on FirebaseFunctionsException catch (error) {
      throw AiNutritionCoachException(_mapError(error));
    } catch (error, stackTrace) {
      debugPrint('AI Coach error: $error');
      debugPrint('AI Coach stack: $stackTrace');
      throw const AiNutritionCoachException('AI 服務忙碌，請稍後再試');
    }
  }

  Future<String> _sendMessageWithCallable({
    required String message,
    required String dateKey,
  }) async {
    final callable = _functions.httpsCallable(
      'aiNutritionCoach',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
    );

    final result = await callable.call({
      'message': message,
      'dateKey': dateKey,
    });

    return _extractReply(result.data);
  }

  Future<String> _sendMessageWithHttpEmulator({
    required String message,
    required String dateKey,
  }) async {
    final projectId = Firebase.app().options.projectId?.trim();
    if (projectId == null || projectId.isEmpty) {
      throw const AiNutritionCoachException('找不到 Firebase 專案 ID');
    }

    final url = Uri.parse(
      'http://127.0.0.1:5001/$projectId/us-central1/aiNutritionCoach',
    );
    final body = {
      'data': {
        'message': message,
        'dateKey': dateKey,
      },
    };

    debugPrint('AI Coach URL: $url');
    debugPrint('AI Coach body: ${jsonEncode(body)}');

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const AiNutritionCoachException('請先登入後再使用');
    }

    final token = await user.getIdToken();

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );

      debugPrint('AI Coach status: ${response.statusCode}');
      debugPrint('AI Coach response: ${response.body}');

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = _tryExtractError(response.body) ?? 'AI 服務忙碌，請稍後再試';
        throw AiNutritionCoachException(message);
      }

      final payload = jsonDecode(response.body);
      return _extractReply(payload is Map ? payload : null);
    } catch (error, stackTrace) {
      debugPrint('AI Coach error: $error');
      debugPrint('AI Coach stack: $stackTrace');
      if (error is AiNutritionCoachException) rethrow;
      throw const AiNutritionCoachException('AI 服務忙碌，請稍後再試');
    }
  }

  String _extractReply(Object? payload) {
    if (payload is Map) {
      final data = payload['data'] ?? payload['result'] ?? payload;
      if (data is Map && data['reply'] is String) {
        final reply = (data['reply'] as String).trim();
        if (reply.isNotEmpty) {
          return reply;
        }
      }
    }

    throw const AiNutritionCoachException('AI 回覆格式錯誤');
  }

  String? _tryExtractError(String body) {
    try {
      final payload = jsonDecode(body);
      if (payload is Map && payload['error'] is Map) {
        final error = payload['error'] as Map;
        final message = error['message']?.toString().trim();
        if (message != null && message.isNotEmpty) {
          return message;
        }
      }
    } catch (_) {}
    return null;
  }

  String _mapError(FirebaseFunctionsException error) {
    switch (error.code) {
      case 'unauthenticated':
        return '請先登入後再使用';
      case 'invalid-argument':
        return error.message ?? '輸入內容有誤，請再試一次';
      case 'failed-precondition':
        return error.message ?? '請先完成基本資料設定';
      case 'resource-exhausted':
        return '目前請求太多，請稍後再試';
      default:
        return 'AI 服務忙碌，請稍後再試';
    }
  }
}

class AiNutritionCoachException implements Exception {
  final String message;

  const AiNutritionCoachException(this.message);

  @override
  String toString() => message;
}
