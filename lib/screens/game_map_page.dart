import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/models/game_map.dart';
import '../game/models/grid_position.dart';
import '../game/models/map_tile.dart';
import '../game/models/player_state.dart';
import '../game/models/tile_type.dart';
import '../game/state/game_state.dart';

class GameMapPage extends StatefulWidget {
  const GameMapPage({super.key});

  @override
  State<GameMapPage> createState() => _GameMapPageState();
}

class _GameMapPageState extends State<GameMapPage> {
  late final GameState _gameState;
  Duration _playerMoveDuration = const Duration(milliseconds: 180);

  @override
  void initState() {
    super.initState();
    _gameState = GameState(
      map: GameMap.basic(width: 14, height: 14),
      player: const PlayerState(
        position: GridPosition(1, 1),
        coins: 12,
        energy: 6,
        experience: 0,
      ),
    );
    _playerMoveDuration = _gameState.stepDuration;
  }

  @override
  void dispose() {
    _gameState.dispose();
    super.dispose();
  }

  void _handleTileTap(MapTile tile) {
    final result = _gameState.tryMove(tile.position);
    if (!result.moved) {
      _showSnackBar(result.message ?? '無法移動');
      return;
    }
    setState(() {
      _playerMoveDuration = result.stepDuration;
    });

    if (tile.type == TileType.shop) {
      Future.delayed(result.totalDuration, () {
        _showSnackBar('商店即將開放');
      });
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _gameState,
      builder: (context, _) {
        final player = _gameState.player;
        return Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _MapBoard(
                  map: _gameState.map,
                  player: player,
                  moveDuration: _playerMoveDuration,
                  onTileTap: _handleTileTap,
                ),
              ),
            ),
            Positioned(
              left: 12,
              top: 12,
              child: SafeArea(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: _MapHeader(player: player),
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 12,
              child: SafeArea(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: const _QuestPreviewCard(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MapHeader extends StatelessWidget {
  final PlayerState player;

  const _MapHeader({required this.player});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white.withOpacity(0.82),
      surfaceTintColor: Colors.white,
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '冒險角色',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatChip(
                  icon: Icons.location_on_outlined,
                  label: '座標 (${player.position.x}, ${player.position.y})',
                  color: const Color(0xFF4C9BE8),
                ),
                _StatChip(
                  icon: Icons.monetization_on_outlined,
                  label: 'Coins ${player.coins}',
                  color: const Color(0xFFE1A948),
                ),
                _StatChip(
                  icon: Icons.bolt_outlined,
                  label: 'Energy ${player.energy}',
                  color: const Color(0xFF5CCF99),
                ),
                _StatChip(
                  icon: Icons.stars_outlined,
                  label: 'EXP ${player.experience}',
                  color: const Color(0xFF7D8AA2),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _MapLegend extends StatelessWidget {
  const _MapLegend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: const [
        _LegendItem(type: TileType.grass, label: '草地'),
        _LegendItem(type: TileType.road, label: '道路'),
        _LegendItem(type: TileType.blocked, label: '障礙'),
        _LegendItem(type: TileType.shop, label: '商店'),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final TileType type;
  final String label;

  const _LegendItem({
    required this.type,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final style = _tileStyleFor(type);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: style.color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFFD0D0D0)),
          ),
        ),
        const SizedBox(width: 6),
        Text(label),
      ],
    );
  }
}

class _MapBoard extends StatefulWidget {
  final GameMap map;
  final PlayerState player;
  final Duration moveDuration;
  final ValueChanged<MapTile> onTileTap;

  const _MapBoard({
    required this.map,
    required this.player,
    required this.moveDuration,
    required this.onTileTap,
  });

  @override
  State<_MapBoard> createState() => _MapBoardState();
}

class _MapBoardState extends State<_MapBoard>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();
  late final AnimationController _cameraController;
  Animation<Matrix4>? _cameraAnimation;
  GridPosition? _lastFollowed;
  Size? _lastViewportSize;
  double? _lastTileSize;
  double? _lastBoardWidth;
  double? _lastBoardHeight;
  bool _followScheduled = false;

  @override
  void initState() {
    super.initState();
    _cameraController = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _cameraController.dispose();
    _transformController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _MapBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moveDuration != widget.moveDuration) {
      _cameraController.duration = widget.moveDuration;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileSize = _resolveTileSize(constraints);
        final boardWidth = tileSize * widget.map.width;
        final boardHeight = tileSize * widget.map.height;
        final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
        _scheduleFollow(
          widget.player.position,
          tileSize,
          viewportSize,
          boardWidth,
          boardHeight,
        );

        final board = SizedBox(
          width: boardWidth,
          height: boardHeight,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(color: const Color(0xFFF8F3E8)),
                ),
                for (final tile in widget.map.tiles)
                  Positioned(
                    left: tile.position.x * tileSize,
                    top: tile.position.y * tileSize,
                    child: _MapTile(
                      tile: tile,
                      size: tileSize,
                      onTap: () => widget.onTileTap(tile),
                    ),
                  ),
                _PlayerMarker(
                  player: widget.player,
                  tileSize: tileSize,
                  moveDuration: widget.moveDuration,
                ),
              ],
            ),
          ),
        );

        return InteractiveViewer(
          transformationController: _transformController,
          constrained: false,
          scaleEnabled: false,
          boundaryMargin: const EdgeInsets.all(120),
          child: board,
        );
      },
    );
  }

  void _scheduleFollow(
    GridPosition position,
    double tileSize,
    Size viewportSize,
    double boardWidth,
    double boardHeight,
  ) {
    if (_lastFollowed == position &&
        _lastTileSize == tileSize &&
        _lastViewportSize == viewportSize &&
        _lastBoardWidth == boardWidth &&
        _lastBoardHeight == boardHeight) {
      return;
    }

    _lastFollowed = position;
    _lastTileSize = tileSize;
    _lastViewportSize = viewportSize;
    _lastBoardWidth = boardWidth;
    _lastBoardHeight = boardHeight;

    if (_followScheduled) return;
    _followScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _followScheduled = false;
      if (!mounted || _lastFollowed == null) return;
      _animateToPosition(
        _lastFollowed!,
        _lastTileSize!,
        _lastViewportSize!,
        _lastBoardWidth!,
        _lastBoardHeight!,
      );
    });
  }

  void _animateToPosition(
    GridPosition position,
    double tileSize,
    Size viewportSize,
    double boardWidth,
    double boardHeight,
  ) {
    final target = _buildTargetMatrix(
      position,
      tileSize,
      viewportSize,
      boardWidth,
      boardHeight,
    );

    final current = _transformController.value;
    if (_matricesClose(current, target)) {
      _transformController.value = target;
      return;
    }

    _cameraController.stop();
    _cameraController.duration = widget.moveDuration;
    _cameraAnimation = Matrix4Tween(
      begin: current,
      end: target,
    ).animate(CurvedAnimation(
      parent: _cameraController,
      curve: Curves.easeOutCubic,
    ))
      ..addListener(() {
        _transformController.value = _cameraAnimation!.value;
      });
    _cameraController.forward(from: 0);
  }

  Matrix4 _buildTargetMatrix(
    GridPosition position,
    double tileSize,
    Size viewportSize,
    double boardWidth,
    double boardHeight,
  ) {
    final playerX = (position.x + 0.5) * tileSize;
    final playerY = (position.y + 0.5) * tileSize;

    var translateX = viewportSize.width / 2 - playerX;
    var translateY = viewportSize.height / 2 - playerY;

    if (boardWidth <= viewportSize.width) {
      translateX = (viewportSize.width - boardWidth) / 2;
    } else {
      final minX = viewportSize.width - boardWidth;
      translateX = translateX.clamp(minX, 0.0);
    }

    if (boardHeight <= viewportSize.height) {
      translateY = (viewportSize.height - boardHeight) / 2;
    } else {
      final minY = viewportSize.height - boardHeight;
      translateY = translateY.clamp(minY, 0.0);
    }

    return Matrix4.identity()..translate(translateX, translateY);
  }

  bool _matricesClose(Matrix4 a, Matrix4 b) {
    const tolerance = 0.5;
    for (var i = 0; i < 16; i++) {
      if ((a.storage[i] - b.storage[i]).abs() > tolerance) {
        return false;
      }
    }
    return true;
  }

  double _resolveTileSize(BoxConstraints constraints) {
    const preferredSize = 46.0;
    final byWidth = constraints.maxWidth / 6.5;
    final tileSize = math.min(preferredSize, byWidth);
    return tileSize.clamp(36.0, 52.0).toDouble();
  }
}

class _MapTile extends StatelessWidget {
  final MapTile tile;
  final double size;
  final VoidCallback onTap;

  const _MapTile({
    required this.tile,
    required this.size,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = _tileStyleFor(tile.type);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: style.color,
          border: Border.all(color: const Color(0xFFF1F1F1), width: 0.8),
        ),
        child: style.icon == null
            ? null
            : Center(
                child: Icon(
                  style.icon,
                  size: size * 0.5,
                  color: style.iconColor,
                ),
              ),
      ),
    );
  }
}

class _PlayerMarker extends StatelessWidget {
  final PlayerState player;
  final double tileSize;
  final Duration moveDuration;

  const _PlayerMarker({
    required this.player,
    required this.tileSize,
    required this.moveDuration,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedPositioned(
      duration: moveDuration,
      curve: Curves.easeOutCubic,
      left: player.position.x * tileSize,
      top: player.position.y * tileSize,
      child: SizedBox(
        width: tileSize,
        height: tileSize,
        child: Center(
          child: Container(
            width: tileSize * 0.65,
            height: tileSize * 0.65,
            decoration: BoxDecoration(
              color: const Color(0xFF47B8A7),
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x4D000000),
                  blurRadius: 6,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Icon(
              Icons.directions_walk,
              size: tileSize * 0.4,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestPreviewCard extends StatefulWidget {
  const _QuestPreviewCard();

  @override
  State<_QuestPreviewCard> createState() => _QuestPreviewCardState();
}

class _QuestPreviewCardState extends State<_QuestPreviewCard> {
  bool _isCollapsed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 160),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _isCollapsed
          ? _CollapsedQuestButton(
              key: const ValueKey('quest-collapsed'),
              onPressed: _toggleCollapsed,
            )
          : _ExpandedQuestCard(
              key: const ValueKey('quest-expanded'),
              onCollapse: _toggleCollapsed,
            ),
    );
  }

  void _toggleCollapsed() {
    setState(() {
      _isCollapsed = !_isCollapsed;
    });
  }
}

class _CollapsedQuestButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _CollapsedQuestButton({
    super.key,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.9),
      elevation: 3,
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        icon: const Icon(Icons.menu),
        tooltip: '展開任務',
      ),
    );
  }
}

class _ExpandedQuestCard extends StatelessWidget {
  final VoidCallback onCollapse;

  const _ExpandedQuestCard({
    super.key,
    required this.onCollapse,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '今日任務 (預留)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: onCollapse,
                  icon: const Icon(Icons.expand_less),
                  tooltip: '收合任務',
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text('完成早餐紀錄：+8 coins'),
            const Text('完成午餐紀錄：+10 EXP'),
            const Text('完成晚餐紀錄：+12 EXP'),
            const Text('完成三餐：解鎖新區域'),
          ],
        ),
      ),
    );
  }
}

class _TileStyle {
  final Color color;
  final IconData? icon;
  final Color iconColor;

  const _TileStyle({
    required this.color,
    this.icon,
    required this.iconColor,
  });
}

_TileStyle _tileStyleFor(TileType type) {
  switch (type) {
    case TileType.grass:
      return const _TileStyle(
        color: Color(0xFFD7F0D1),
        iconColor: Color(0xFF2E7D32),
      );
    case TileType.road:
      return const _TileStyle(
        color: Color(0xFFE8DECC),
        iconColor: Color(0xFF6D5D4B),
      );
    case TileType.blocked:
      return const _TileStyle(
        color: Color(0xFFC9C9C9),
        icon: Icons.block,
        iconColor: Color(0xFF6F6F6F),
      );
    case TileType.shop:
      return const _TileStyle(
        color: Color(0xFFFFE2B8),
        icon: Icons.storefront,
        iconColor: Color(0xFF9B5B2C),
      );
  }
}
