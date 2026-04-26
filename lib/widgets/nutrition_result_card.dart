import 'package:flutter/material.dart';

import '../models/food_nutrition.dart';
import 'nutrition_row.dart';

class NutritionResultCard extends StatelessWidget {
  final FoodNutrition result;

  const NutritionResultCard({
    super.key,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              result.foodName,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            NutritionRow(label: '熱量', value: '${result.calories} kcal'),
            NutritionRow(label: '蛋白質', value: '${result.protein} g'),
            NutritionRow(label: '脂肪', value: '${result.fat} g'),
            NutritionRow(label: '碳水', value: '${result.carbs} g'),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('下一步會做「儲存飲食紀錄」功能'),
                    ),
                  );
                },
                child: const Text('儲存這筆紀錄'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
