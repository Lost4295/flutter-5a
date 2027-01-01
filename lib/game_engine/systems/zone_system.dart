import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/player.dart';
import '../models/tile_type.dart';
import 'bomb_system.dart';
import 'bonus_system.dart';

// Un bloc annoncé, qui va bientôt tomber sur une case.
class FallingBlock {
  final int row;
  final int column;
  double remainingTime;

  FallingBlock(this.row, this.column, this.remainingTime);
}

// Réduit la zone de jeu en fin de partie : des blocs incassables tombent un à
// un, en spirale, du bord vers le centre.
class ZoneSystem {
  ZoneSystem(List<List<TileType>> map, {required this.startTime})
    : _tiles = _spiral(map);

  final double startTime;

  // Cases à remplir, dans l'ordre de chute.
  final List<(int, int)> _tiles;

  // Blocs annoncés mais pas encore tombés.
  final List<FallingBlock> falling = [];

  double _elapsed = 0.0;
  int _announced = 0;

  void update(
    double dt,
    List<List<TileType>> map,
    List<Player> players,
    BombSystem bombSystem,
    BonusSystem bonusSystem,
  ) {
    _elapsed += dt;

    for (final block in falling) {
      block.remainingTime -= dt;
      if (block.remainingTime <= 0) {
        _land(block, map, players, bombSystem, bonusSystem);
      }
    }
    falling.removeWhere(_hasLanded);

    while (_announced < _tiles.length &&
        _elapsed >= startTime + _announced * GameConstants.zoneBlockInterval) {
      final (row, column) = _tiles[_announced++];
      falling.add(FallingBlock(row, column, GameConstants.zoneWarningTime));
    }
  }

  static bool _hasLanded(FallingBlock block) => block.remainingTime <= 0;

  void _land(
    FallingBlock block,
    List<List<TileType>> map,
    List<Player> players,
    BombSystem bombSystem,
    BonusSystem bonusSystem,
  ) {
    map[block.row][block.column] = TileType.indestructibleWall;

    bool isUnder(Offset position) => _tileOf(position) == (block.row, block.column);

    bombSystem.bombs.removeWhere((bomb) => isUnder(bomb.position));
    bonusSystem.bonuses.removeWhere((bonus) => isUnder(bonus.position));

    for (final player in players) {
      if (!player.isAlive) continue;

      if (isUnder(player.position)) {
        // Écrasé : ni bouclier ni vie en plus ne peuvent sauver le joueur.
        player.health = 0;
        player.velocity = Offset.zero;
        player.eliminate();
      } else {
        _pushOut(player, block);
      }
    }
  }

  // Un joueur qui dépasse sur la case bouchée est ramené dans la sienne, sinon
  // il resterait coincé dans le mur.
  void _pushOut(Player player, FallingBlock block) {
    const tileSize = GameConstants.tileSize;
    const reach = GameConstants.playerRadius + 0.01;

    final overlaps =
        player.position.dx + reach > block.column * tileSize &&
        player.position.dx - reach < (block.column + 1) * tileSize &&
        player.position.dy + reach > block.row * tileSize &&
        player.position.dy - reach < (block.row + 1) * tileSize;
    if (!overlaps) return;

    final (row, column) = _tileOf(player.position);
    player.position = Offset(
      player.position.dx.clamp(
        column * tileSize + reach,
        (column + 1) * tileSize - reach,
      ),
      player.position.dy.clamp(
        row * tileSize + reach,
        (row + 1) * tileSize - reach,
      ),
    );
  }

  static (int, int) _tileOf(Offset position) => (
    (position.dy / GameConstants.tileSize).floor(),
    (position.dx / GameConstants.tileSize).floor(),
  );

  // Parcourt la carte anneau par anneau, dans le sens des aiguilles d'une
  // montre, en sautant les murs déjà présents.
  static List<(int, int)> _spiral(List<List<TileType>> map) {
    final tiles = <(int, int)>[];

    void add(int row, int column) {
      if (map[row][column] != TileType.indestructibleWall) {
        tiles.add((row, column));
      }
    }

    var top = 0;
    var left = 0;
    var bottom = map.length - 1;
    var right = map.first.length - 1;

    while (top <= bottom && left <= right) {
      for (var column = left; column <= right; column++) {
        add(top, column);
      }
      for (var row = top + 1; row <= bottom; row++) {
        add(row, right);
      }
      if (top < bottom) {
        for (var column = right - 1; column >= left; column--) {
          add(bottom, column);
        }
      }
      if (left < right) {
        for (var row = bottom - 1; row > top; row--) {
          add(row, left);
        }
      }
      top++;
      left++;
      bottom--;
      right--;
    }

    return tiles;
  }
}
