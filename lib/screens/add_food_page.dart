import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:image_picker/image_picker.dart';

import '../models/food.dart';
import '../models/food_nutrition.dart';
import '../repository/firebase_food_repository.dart';
import '../services/food_image_recognition_service.dart';
import '../services/logmeal_api_service.dart';
import '../services/usda_food_api_service.dart';
import '../widgets/nutrition_result_card.dart';

class AddFoodPage extends StatefulWidget {
  final FirebaseFoodRepository? firebaseFoodRepository;
  final FoodImageRecognitionService? foodImageRecognitionService;
  final String? userId;

  const AddFoodPage({
    super.key,
    this.firebaseFoodRepository,
    this.foodImageRecognitionService,
    this.userId,
  });

  @override
  State<AddFoodPage> createState() => _AddFoodPageState();
}

class _AddFoodPageState extends State<AddFoodPage> {
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _gramsController = TextEditingController(
    text: '100',
  );

  late final FirebaseFoodRepository _firebaseFoodRepository;
  late final FoodImageRecognitionService _foodImageRecognitionService;

  bool _isRecognizing = false;
  bool _isSaving = false;
  FoodNutrition? _result;
  Food? _foodToSave;
  String? _recognizedFoodName;
  Uint8List? _selectedImageBytes;

  String get _effectiveUserId {
    final widgetUserId = widget.userId?.trim() ?? '';
    if (widgetUserId.isNotEmpty) {
      return widgetUserId;
    }

    final envUserId = (dotenv.env['FOOD_APP_USER_ID'] ?? '').trim();
    if (envUserId.isNotEmpty) {
      return envUserId;
    }

    return 'demo_user';
  }

  @override
  void initState() {
    super.initState();

    _firebaseFoodRepository =
        widget.firebaseFoodRepository ?? FirebaseFoodRepository();
    _foodImageRecognitionService =
        widget.foodImageRecognitionService ??
        FoodImageRecognitionService(
          logMealApiService: LogMealApiService(
            apiKey: dotenv.env['LOGMEAL_API_KEY'] ?? '',
          ),
          usdaFoodApiService: UsdaFoodApiService(
            apiKey: dotenv.env['USDA_API_KEY'] ?? '',
          ),
        );
  }

  Future<void> _pickAndRecognize(ImageSource source) async {
    final pickedImage = await _imagePicker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 90,
    );

    if (pickedImage == null) {
      return;
    }

    final imageBytes = await pickedImage.readAsBytes();

    if (!mounted) return;
    setState(() {
      _isRecognizing = true;
      _selectedImageBytes = imageBytes;
      _recognizedFoodName = null;
      _result = null;
      _foodToSave = null;
    });

    try {
      final recognitionResult = await _foodImageRecognitionService.recognize(
        pickedImage,
      );

      if (!mounted) return;
      setState(() {
        _isRecognizing = false;
        _recognizedFoodName = recognitionResult.recognizedFoodName;
        _result = recognitionResult.nutrition;
        _foodToSave = recognitionResult.food.copyWith(source: 'logmeal_usda');
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isRecognizing = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_toReadableError(error))));
    }
  }

  Future<void> _confirmAndSave() async {
    final food = _foodToSave;
    final nutrition = _result;

    if (food == null || nutrition == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請先完成圖片辨識')));
      return;
    }

    final grams = double.tryParse(_gramsController.text.trim());
    if (grams == null || grams <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請輸入有效克數')));
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await _firebaseFoodRepository.saveFood(food);
      await _firebaseFoodRepository.addFoodLog(
        userId: _effectiveUserId,
        food: food,
        grams: grams,
        eatenAt: DateTime.now(),
        mealType: 'snack',
      );

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已寫入 Firebase 飲食紀錄')));

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('寫入失敗：${_toReadableError(error)}')),
      );
    }
  }

  String _toReadableError(Object error) {
    final message = error.toString();
    if (message.startsWith('Exception: ')) {
      return message.replaceFirst('Exception: ', '');
    }
    return message;
  }

  @override
  void dispose() {
    _gramsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('新增飲食紀錄'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '上傳食物照片',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isRecognizing || _isSaving
                        ? null
                        : () => _pickAndRecognize(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('拍照辨識'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isRecognizing || _isSaving
                        ? null
                        : () => _pickAndRecognize(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('相簿上傳'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_selectedImageBytes != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  _selectedImageBytes!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            const SizedBox(height: 16),
            if (_isRecognizing)
              const Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('辨識中，請稍候...'),
                  ],
                ),
              ),
            if (_result != null) ...[
              if (_recognizedFoodName != null &&
                  _recognizedFoodName!.trim().isNotEmpty)
                Text(
                  'LogMeal 辨識：$_recognizedFoodName\nUSDA 比對：${_result!.foodName}',
                  style: const TextStyle(fontSize: 14, color: Colors.black87),
                ),
              const SizedBox(height: 12),
              NutritionResultCard(result: _result!),
              const SizedBox(height: 16),
              TextField(
                controller: _gramsController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: '攝取克數',
                  suffixText: 'g',
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving || _isRecognizing
                      ? null
                      : _confirmAndSave,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(_isSaving ? '寫入中...' : '確認並寫入 Firebase'),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '紀錄將寫入 users/$_effectiveUserId/food_logs',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
