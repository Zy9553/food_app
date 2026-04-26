import 'package:flutter/material.dart';

import '../screens/add_food_page.dart';
import '../widgets/food_log_card.dart';
import '../widgets/nutrition_item.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的飲食紀錄'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '今天攝取總覽',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: const [
                    NutritionItem(title: '熱量', value: '1200 kcal'),
                    NutritionItem(title: '蛋白質', value: '80 g'),
                    NutritionItem(title: '脂肪', value: '35 g'),
                    NutritionItem(title: '碳水', value: '140 g'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              '今日飲食紀錄',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const FoodLogCard(
              mealType: '早餐',
              foodName: '鮪魚蛋餅',
              calories: '350 kcal',
            ),
            const FoodLogCard(
              mealType: '午餐',
              foodName: '雞胸肉便當',
              calories: '520 kcal',
            ),
            const FoodLogCard(
              mealType: '晚餐',
              foodName: '地瓜 + 沙拉',
              calories: '330 kcal',
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AddFoodPage(),
                    ),
                  );
                },
                child: const Text('新增飲食紀錄'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
