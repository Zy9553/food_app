import 'package:flutter/foundation.dart';

import 'grid_position.dart';

@immutable
class PlayerState {
  final GridPosition position;
  final int coins;
  final int energy;
  final int experience;

  const PlayerState({
    required this.position,
    this.coins = 0,
    this.energy = 0,
    this.experience = 0,
  });

  PlayerState copyWith({
    GridPosition? position,
    int? coins,
    int? energy,
    int? experience,
  }) {
    return PlayerState(
      position: position ?? this.position,
      coins: coins ?? this.coins,
      energy: energy ?? this.energy,
      experience: experience ?? this.experience,
    );
  }
}
