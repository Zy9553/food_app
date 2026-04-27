import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:image_picker/image_picker.dart';

import '../models/food_nutrition.dart';
import '../repository/firebase_food_repository.dart';
import '../services/food_image_recognition_service.dart';
import '../services/logmeal_api_service.dart';
import '../services/usda_food_api_service.dart';
import '../widgets/nutrition_result_card.dart';

enum _PortionInputMode { grams, servings }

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
  final TextEditingController _amountController = TextEditingController(
    text: '100',
  );

  late final FirebaseFoodRepository _firebaseFoodRepository;
  late final FoodImageRecognitionService _foodImageRecognitionService;

  bool _isRecognizing = false;
  bool _isSaving = false;
  List<FoodRecognitionOption> _recognitionOptions = const [];
  int? _selectedOptionIndex;
  FoodNutrition? _previewNutrition;
  _PortionInputMode _portionInputMode = _PortionInputMode.grams;
  Uint8List? _selectedImageBytes;

  static const double _gramsPerServing = 100;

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
            apiKey:
                dotenv.env['LOGMEAL_API_USER_TOKEN'] ??
                dotenv.env['LOGMEAL_API_KEY'] ??
                '',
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
      _recognitionOptions = const [];
      _selectedOptionIndex = null;
      _previewNutrition = null;
      _portionInputMode = _PortionInputMode.grams;
      _amountController.text = '100';
    });

    try {
      final options = await _foodImageRecognitionService.recognizeTopOptions(
        pickedImage,
        limit: 3,
      );

      final initialPreview = _buildPreviewNutrition(
        options: options,
        selectedIndex: 0,
      );

      if (!mounted) return;
      setState(() {
        _isRecognizing = false;
        _recognitionOptions = options;
        _selectedOptionIndex = 0;
        _previewNutrition = initialPreview;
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

  FoodRecognitionOption? get _selectedOption {
    final index = _selectedOptionIndex;
    if (index == null || index < 0 || index >= _recognitionOptions.length) {
      return null;
    }

    return _recognitionOptions[index];
  }

  void _onSelectOption(int index) {
    final preview = _buildPreviewNutrition(
      options: _recognitionOptions,
      selectedIndex: index,
    );

    setState(() {
      _selectedOptionIndex = index;
      _previewNutrition = preview;
    });
  }

  void _onAmountChanged(String _) {
    final preview = _buildPreviewNutrition(
      options: _recognitionOptions,
      selectedIndex: _selectedOptionIndex,
    );

    setState(() {
      _previewNutrition = preview;
    });
  }

  void _onPortionModeChanged(_PortionInputMode mode) {
    if (_portionInputMode == mode) {
      return;
    }

    _amountController.text =
        mode == _PortionInputMode.grams ? '100' : '1';

    final preview = _buildPreviewNutrition(
      options: _recognitionOptions,
      selectedIndex: _selectedOptionIndex,
    );

    setState(() {
      _portionInputMode = mode;
      _previewNutrition = preview;
    });
  }

  FoodNutrition? _buildPreviewNutrition({
    required List<FoodRecognitionOption> options,
    required int? selectedIndex,
  }) {
    if (selectedIndex == null ||
        selectedIndex < 0 ||
        selectedIndex >= options.length) {
      return null;
    }

    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      return null;
    }

    final grams = _portionInputMode == _PortionInputMode.grams
        ? amount
        : amount * _gramsPerServing;

    return _foodImageRecognitionService.buildNutritionForGrams(
      food: options[selectedIndex].food,
      grams: grams,
    );
  }

  Future<void> _confirmAndSave() async {
    final selected = _selectedOption;
    if (selected == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請先選擇正確的食物項目')));
      return;
    }

    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請輸入有效份量')));
      return;
    }

    final grams = _portionInputMode == _PortionInputMode.grams
        ? amount
        : amount * _gramsPerServing;

    setState(() {
      _isSaving = true;
    });

    try {
      await _firebaseFoodRepository.saveFood(selected.food);
      await _firebaseFoodRepository.addDailyFoodLog(
        userId: _effectiveUserId,
        food: selected.food,
        servingSize: grams,
        date: DateTime.now(),
        source: 'logmeal_usda',
      );

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已加入今日飲食紀錄')));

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
    _amountController.dispose();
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
                    Text('辨識中，正在取得 LogMeal Top 3...'),
                  ],
                ),
              ),
            if (_recognitionOptions.isNotEmpty) ...[
              const Text(
                'LogMeal Top 3 食物結果',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ...List.generate(_recognitionOptions.length, (index) {
                final option = _recognitionOptions[index];
                final confidence = (option.confidence * 100).clamp(0, 100);
                final isSelected = _selectedOptionIndex == index;

                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: ListTile(
                    onTap: _isSaving ? null : () => _onSelectOption(index),
                    title: Text(option.logMealName),
                    subtitle: Text(
                      'USDA: ${option.food.name} | 信心值 ${confidence.toStringAsFixed(1)}%',
                    ),
                    trailing: Icon(
                      isSelected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Colors.grey,
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),
              const Text(
                '輸入份量',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('克數 (g)'),
                    selected: _portionInputMode == _PortionInputMode.grams,
                    onSelected: _isSaving
                        ? null
                        : (_) => _onPortionModeChanged(_PortionInputMode.grams),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('份數'),
                    selected: _portionInputMode == _PortionInputMode.servings,
                    onSelected: _isSaving
                        ? null
                        : (_) =>
                            _onPortionModeChanged(_PortionInputMode.servings),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: _onAmountChanged,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText:
                      _portionInputMode == _PortionInputMode.grams ? '攝取克數' : '攝取份數',
                  suffixText:
                      _portionInputMode == _PortionInputMode.grams ? 'g' : '份',
                  helperText: _portionInputMode == _PortionInputMode.servings
                      ? '目前換算：1 份 = ${_gramsPerServing.toStringAsFixed(0)} g'
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              if (_previewNutrition != null) ...[
                NutritionResultCard(result: _previewNutrition!),
                const SizedBox(height: 12),
              ],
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
                  label: Text(_isSaving ? '寫入中...' : '加入今日飲食紀錄'),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '紀錄將寫入 users/$_effectiveUserId/daily_logs',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
