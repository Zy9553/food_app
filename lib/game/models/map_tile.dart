import 'grid_position.dart';
import 'tile_type.dart';

class MapTile {
  final GridPosition position;
  final TileType type;

  const MapTile({
    required this.position,
    required this.type,
  });

  bool get isWalkable => type.isWalkable;
}
