import 'grid_position.dart';
import 'map_tile.dart';
import 'tile_type.dart';

class GameMap {
  final int width;
  final int height;
  final List<MapTile> tiles;

  const GameMap({
    required this.width,
    required this.height,
    required this.tiles,
  });

  factory GameMap.basic({int width = 10, int height = 10}) {
    final tiles = <MapTile>[];
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final type = _basicTileType(x, y, width, height);
        tiles.add(
          MapTile(position: GridPosition(x, y), type: type),
        );
      }
    }
    return GameMap(width: width, height: height, tiles: tiles);
  }

  bool isWithinBounds(GridPosition position) {
    return position.x >= 0 &&
        position.x < width &&
        position.y >= 0 &&
        position.y < height;
  }

  MapTile tileAt(GridPosition position) {
    if (!isWithinBounds(position)) {
      return MapTile(position: position, type: TileType.blocked);
    }
    final index = position.y * width + position.x;
    return tiles[index];
  }

  bool isWalkable(GridPosition position) {
    return isWithinBounds(position) && tileAt(position).isWalkable;
  }

  static TileType _basicTileType(int x, int y, int width, int height) {
    if (x == 0 || y == 0 || x == width - 1 || y == height - 1) {
      return TileType.road;
    }
    if (x == width - 3 && y == 2) {
      return TileType.shop;
    }
    if ((x == 3 && y == 3) ||
        (x == 6 && y == 4) ||
        (x == 5 && y == 7) ||
        (x == 2 && y == 6)) {
      return TileType.blocked;
    }
    if (x == 4 || y == 4) {
      return TileType.road;
    }
    return TileType.grass;
  }
}
