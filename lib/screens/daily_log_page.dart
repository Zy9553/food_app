import 'package:flutter/material.dart';

import '../models/daily_nutrition_summary.dart';
import '../models/food_log_entry.dart';
import '../repository/food_repository.dart';

class DailyLogPage extends StatefulWidget {
  final FoodRepository repository;
  final String userId;
  final VoidCallback? onOpenGameMap;

  const DailyLogPage({
    super.key,
    required this.repository,
    required this.userId,
    this.onOpenGameMap,
  });

  @override
  State<DailyLogPage> createState() => _DailyLogPageState();
}

class _DailyLogPageState extends State<DailyLogPage> {
  late final DateTime _today;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
  }

  Future<void> _deleteEntry(FoodLogEntry entry) {
    return widget.repository.deleteDailyFoodLog(
      userId: widget.userId,
      foodLogId: entry.id,
      date: _today,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FoodLogEntry>>(
      stream: widget.repository.watchDailyFoodLogs(
        userId: widget.userId,
        date: _today,
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('讀取今日紀錄失敗: ${snapshot.error}'),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final entries = snapshot.data ?? <FoodLogEntry>[];
        final summary = DailyNutritionSummary.fromEntries(entries);

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SummaryCard(summary: summary),
              if (widget.onOpenGameMap != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: widget.onOpenGameMap,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.map_outlined),
                        SizedBox(width: 8),
                        Text('前往遊戲地圖'),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                '今日食物紀錄 (${entries.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: entries.isEmpty
                    ? const Center(child: Text('今天尚未加入食物'))
                    : ListView.separated(
                        itemCount: entries.length,
                        separatorBuilder: (_, index) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return Dismissible(
                            key: ValueKey(entry.id),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red.shade400,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.delete_outline,
                                color: Colors.white,
                              ),
                            ),
                            onDismissed: (_) {
                              _deleteEntry(entry);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${entry.foodName} 已刪除'),
                                ),
                              );
                            },
                            child: Card(
                              child: ListTile(
                                title: Text(entry.foodName),
                                subtitle: Text(
                                  '熱量 ${_safeFixed(entry.calories, 0)} kcal | '
                                  '碳水 ${_safeFixed(entry.carbs, 1)} g | '
                                  '脂肪 ${_safeFixed(entry.fat, 1)} g | '
                                  '蛋白質 ${_safeFixed(entry.protein, 1)} g\n'
                                  '份量 ${_safeFixed(entry.servingSize, 0)} g'
                                  '${entry.createdAt != null ? ' | ${_formatTime(entry.createdAt!)}' : ''}',
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _deleteEntry(entry),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _safeFixed(double value, int fractionDigits) {
    if (!value.isFinite) {
      return '0';
    }
    return value.toStringAsFixed(fractionDigits);
  }
}

class _SummaryCard extends StatelessWidget {
  final DailyNutritionSummary summary;

  const _SummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final itemStyle = Theme.of(context).textTheme.bodyMedium;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '今日總攝取',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  label: Text(
                    '熱量 ${_safeFixed(summary.totalCalories, 0)} kcal',
                    style: itemStyle,
                  ),
                ),
                Chip(
                  label: Text(
                    '碳水 ${_safeFixed(summary.totalCarbs, 1)} g',
                    style: itemStyle,
                  ),
                ),
                Chip(
                  label: Text(
                    '脂肪 ${_safeFixed(summary.totalFat, 1)} g',
                    style: itemStyle,
                  ),
                ),
                Chip(
                  label: Text(
                    '蛋白質 ${_safeFixed(summary.totalProtein, 1)} g',
                    style: itemStyle,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _safeFixed(double value, int fractionDigits) {
    if (!value.isFinite) {
      return '0';
    }
    return value.toStringAsFixed(fractionDigits);
  }
}
