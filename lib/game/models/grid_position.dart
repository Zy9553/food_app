import 'package:flutter/foundation.dart';

@immutable
class GridPosition {
  final int x;
  final int y;

  const GridPosition(this.x, this.y);

  int manhattanDistanceTo(GridPosition other) {
    return (x - other.x).abs() + (y - other.y).abs();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GridPosition && other.x == x && other.y == y;
  }

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}
