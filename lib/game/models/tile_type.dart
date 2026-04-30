enum TileType { grass, road, blocked, shop }

extension TileTypeX on TileType {
  bool get isWalkable => this != TileType.blocked;
}
