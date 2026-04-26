import 'package:flutter/material.dart';

class FoodLogCard extends StatelessWidget {
  final String mealType;
  final String foodName;
  final String calories;

  const FoodLogCard({
    super.key,
    required this.mealType,
    required this.foodName,
    required this.calories,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const Icon(Icons.restaurant_menu),
        title: Text(foodName),
        subtitle: Text(mealType),
        trailing: Text(calories),
      ),
    );
  }
}
