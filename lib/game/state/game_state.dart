import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/game_map.dart';
import '../models/grid_position.dart';
import '../models/player_state.dart';
import '../services/game_reward_service.dart';

class GameState extends ChangeNotifier {
  GameMap _map;
  PlayerState _player;
  final GameRewardService rewardService;
  final int moveMsPerTile;
  final Duration minMoveDuration;
  bool _isMoving = false;
  int _moveToken = 0;
  bool _isDisposed = false;

  GameState({
    required GameMap map,
    required PlayerState player,
    GameRewardService? rewardService,
    this.moveMsPerTile = 180,
    this.minMoveDuration = const Duration(milliseconds: 160),
  })  : _map = map,
        _player = player,
        rewardService = rewardService ?? const GameRewardService();

  GameMap get map => _map;
  PlayerState get player => _player;
  Duration get stepDuration => _resolveStepDuration();

  bool canMoveTo(GridPosition position) {
    return _map.isWalkable(position);
  }

  MoveResult tryMove(GridPosition target) {
    if (_isMoving) {
      return const MoveResult.blocked('角色移動中');
    }
    if (!_map.isWithinBounds(target)) {
      return const MoveResult.blocked('那格在地圖外');
    }
    if (!_map.isWalkable(target)) {
      return const MoveResult.blocked('那格無法通行');
    }
    if (target == _player.position) {
      return const MoveResult.blocked('已在該位置');
    }

    final path = _findShortestPath(_player.position, target);
    if (path == null || path.length < 2) {
      return const MoveResult.blocked('找不到可行走路徑');
    }

    final steps = path.sublist(1);
    final duration = _resolveStepDuration();
    _isMoving = true;
    final token = ++_moveToken;
    _performMove(token, steps, duration);
    return MoveResult.moved(duration, steps.length);
  }

  void applyMealRecord(
    MealRecordType mealType, {
    bool completedDaily = false,
  }) {
    var updated = rewardService.applyReward(
      _player,
      rewardService.rewardForMealRecord(mealType),
    );
    if (completedDaily) {
      updated = rewardService.applyReward(
        updated,
        rewardService.rewardForDailyCompletion(),
      );
    }
    _player = updated;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _moveToken++;
    super.dispose();
  }

  Duration _resolveStepDuration() {
    final duration = Duration(milliseconds: moveMsPerTile);
    if (duration < minMoveDuration) {
      return minMoveDuration;
    }
    return duration;
  }

  Future<void> _performMove(
    int token,
    List<GridPosition> steps,
    Duration stepDuration,
  ) async {
    for (final step in steps) {
      if (_isDisposed || token != _moveToken) {
        return;
      }
      _player = _player.copyWith(position: step);
      notifyListeners();
      await Future.delayed(stepDuration);
    }

    if (_isDisposed || token != _moveToken) {
      return;
    }
    _isMoving = false;
  }

  List<GridPosition>? _findShortestPath(
    GridPosition start,
    GridPosition goal,
  ) {
    final queue = ListQueue<GridPosition>();
    final visited = <GridPosition>{};
    final previous = <GridPosition, GridPosition?>{};

    queue.add(start);
    visited.add(start);
    previous[start] = null;

    while (queue.isNotEmpty) {
      final current = queue.removeFirst();
      if (current == goal) {
        return _rebuildPath(previous, goal);
      }

      for (final neighbor in _neighbors(current)) {
        if (visited.contains(neighbor)) {
          continue;
        }
        if (!_map.isWithinBounds(neighbor) || !_map.isWalkable(neighbor)) {
          continue;
        }
        visited.add(neighbor);
        previous[neighbor] = current;
        queue.add(neighbor);
      }
    }

    return null;
  }

  List<GridPosition> _neighbors(GridPosition position) {
    return [
      GridPosition(position.x + 1, position.y),
      GridPosition(position.x - 1, position.y),
      GridPosition(position.x, position.y + 1),
      GridPosition(position.x, position.y - 1),
    ];
  }

  List<GridPosition> _rebuildPath(
    Map<GridPosition, GridPosition?> previous,
    GridPosition goal,
  ) {
    final path = <GridPosition>[];
    GridPosition? current = goal;
    while (current != null) {
      path.add(current);
      current = previous[current];
    }
    return path.reversed.toList();
  }
}

class MoveResult {
  final bool moved;
  final Duration stepDuration;
  final Duration totalDuration;
  final String? message;

  const MoveResult._(
    this.moved,
    this.stepDuration,
    this.totalDuration,
    this.message,
  );

  factory MoveResult.moved(Duration stepDuration, int steps) {
    final total = Duration(
      milliseconds: stepDuration.inMilliseconds * steps,
    );
    return MoveResult._(true, stepDuration, total, null);
  }

  const MoveResult.blocked(String message)
      : this._(false, Duration.zero, Duration.zero, message);
}
