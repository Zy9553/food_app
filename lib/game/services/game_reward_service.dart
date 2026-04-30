import '../models/player_state.dart';

enum MealRecordType { breakfast, lunch, dinner }

class GameReward {
  final int coins;
  final int energy;
  final int experience;

  const GameReward({
    this.coins = 0,
    this.energy = 0,
    this.experience = 0,
  });

  bool get isEmpty => coins == 0 && energy == 0 && experience == 0;
}

class GameRewardService {
  const GameRewardService();

  GameReward rewardForMealRecord(MealRecordType type) {
    switch (type) {
      case MealRecordType.breakfast:
        return const GameReward(coins: 8, energy: 3);
      case MealRecordType.lunch:
        return const GameReward(experience: 10);
      case MealRecordType.dinner:
        return const GameReward(experience: 12);
    }
  }

  GameReward rewardForDailyCompletion() {
    return const GameReward(coins: 15, energy: 5, experience: 20);
  }

  PlayerState applyReward(PlayerState player, GameReward reward) {
    return player.copyWith(
      coins: player.coins + reward.coins,
      energy: player.energy + reward.energy,
      experience: player.experience + reward.experience,
    );
  }
}
