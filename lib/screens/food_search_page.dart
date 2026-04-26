import 'package:flutter/material.dart';

import '../models/food_search_result.dart';
import '../repository/food_repository.dart';

class FoodSearchPage extends StatefulWidget {
  final FoodRepository repository;
  final String userId;

  const FoodSearchPage({
    super.key,
    required this.repository,
    required this.userId,
  });

  @override
  State<FoodSearchPage> createState() => _FoodSearchPageState();
}

class _FoodSearchPageState extends State<FoodSearchPage> {
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  List<FoodSearchResult> _results = [];
  final Set<String> _addingIds = <String>{};

  @override
  void initState() {
    super.initState();
    _loadCachedFoods();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCachedFoods() async {
    final cachedFoods = await widget.repository.getCachedFoods();
    if (!mounted) return;

    setState(() {
      _results = cachedFoods.map(FoodSearchResult.fromFood).toList();
      _isLoading = false;
    });
  }

  Future<void> _searchFoods([String? keyword]) async {
    final query = (keyword ?? _searchController.text).trim();

    setState(() {
      _isLoading = true;
    });

    final foods = query.isEmpty
        ? await widget.repository.getCachedFoods()
        : await widget.repository.searchFood(query);

    if (!mounted) return;

    setState(() {
      _results = foods.map(FoodSearchResult.fromFood).toList();
      _isLoading = false;
    });
  }

  Future<double?> _promptServingSize(FoodSearchResult result) async {
    var inputValue = '100';

    final rawValue = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('加入 ${result.foodName}'),
          content: TextFormField(
            initialValue: inputValue,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: '食物重量 (g)',
              hintText: '例如：150',
            ),
            onChanged: (value) {
              inputValue = value;
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(inputValue.trim()),
              child: const Text('加入'),
            ),
          ],
        );
      },
    );

    if (rawValue == null) {
      return null;
    }

    final normalized = rawValue
        .replaceAll(RegExp(r'[gG\s]'), '')
        .replaceAll(',', '.');
    final servingSize = double.tryParse(normalized);
    if (servingSize == null || !servingSize.isFinite || servingSize <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('請輸入有效的食物重量（克）')));
      }
      return null;
    }

    return servingSize;
  }

  Future<void> _addToDailyLog(
    FoodSearchResult result, {
    required double servingSize,
  }) async {
    if (_addingIds.contains(result.id)) {
      return;
    }

    setState(() {
      _addingIds.add(result.id);
    });

    try {
      await widget.repository.addDailyFoodLog(
        userId: widget.userId,
        food: result.toFood(),
        servingSize: servingSize,
        source: result.source,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${result.foodName} (${_safeFixed(servingSize, 0)}g) 已加入今日飲食紀錄',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('加入失敗: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _addingIds.remove(result.id);
        });
      }
    }
  }

  String _safeFixed(double value, int fractionDigits) {
    if (!value.isFinite) {
      return '0';
    }
    return value.toStringAsFixed(fractionDigits);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: '搜尋食物，例如：蘋果、白飯',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: const Icon(Icons.search),
                onPressed: _isLoading ? null : () => _searchFoods(),
              ),
            ),
            textInputAction: TextInputAction.search,
            onSubmitted: _searchFoods,
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _results.isEmpty
                ? const Center(child: Text('查無資料'))
                : ListView.separated(
                    itemCount: _results.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = _results[index];
                      final isAdding = _addingIds.contains(item.id);

                      return Card(
                        child: ListTile(
                          onLongPress: isAdding
                              ? null
                              : () async {
                                  final servingSize = await _promptServingSize(
                                    item,
                                  );
                                  if (servingSize == null) return;
                                  await _addToDailyLog(
                                    item,
                                    servingSize: servingSize,
                                  );
                                },
                          title: Text(item.foodName),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                '熱量 ${item.calories.toStringAsFixed(0)} kcal',
                              ),
                              Text(
                                '碳水 ${item.carbs.toStringAsFixed(1)} g | '
                                '脂肪 ${item.fat.toStringAsFixed(1)} g | '
                                '蛋白質 ${item.protein.toStringAsFixed(1)} g',
                              ),
                            ],
                          ),
                          trailing: FilledButton.tonal(
                            onPressed: isAdding
                                ? null
                                : () async {
                                    final servingSize =
                                        await _promptServingSize(item);
                                    if (servingSize == null) return;
                                    await _addToDailyLog(
                                      item,
                                      servingSize: servingSize,
                                    );
                                  },
                            child: Text(isAdding ? '加入中...' : '加入'),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
