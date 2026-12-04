import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/bomb.dart';
import '../models/player.dart';
import '../models/tile_type.dart';

class PlayerSystem {
  static const double playerRadius = 16.0;

  void update(
    Player player,
    double dt,
    List<List<TileType>> map,
    List<Bomb> bombs,
  ) {
    if (!player.isAlive) return;
    if (player.invincibilityTimer > 0) {
      player.invincibilityTimer -= dt;

      if (player.invincibilityTimer < 0) {
        player.invincibilityTimer = 0;
      }
    }

    // Déplacement horizontal.
    final horizontalPosition = Offset(
      player.position.dx + player.velocity.dx * dt,
      player.position.dy,
    );

    if (!_isBlocked(horizontalPosition, map) &&
        !_isBombBlocked(horizontalPosition, player.position, bombs)) {
      player.position = horizontalPosition;
    }

    // Déplacement vertical.
    final verticalPosition = Offset(
      player.position.dx,
      player.position.dy + player.velocity.dy * dt,
    );

    if (!_isBlocked(verticalPosition, map) &&
        !_isBombBlocked(verticalPosition, player.position, bombs)) {
      player.position = verticalPosition;
    }
  }

  // Vérifie les collisions avec les murs.
  bool _isBlocked(
    Offset position,
    List<List<TileType>> map,
  ) {
    final radius = playerRadius;
    final tileSize = GameConstants.tileSize;

    final points = [
      Offset(position.dx - radius, position.dy - radius),
      Offset(position.dx + radius, position.dy - radius),
      Offset(position.dx - radius, position.dy + radius),
      Offset(position.dx + radius, position.dy + radius),
    ];

    for (final point in points) {
      final column = (point.dx / tileSize).floor();
      final row = (point.dy / tileSize).floor();

      if (row < 0 ||
          row >= map.length ||
          column < 0 ||
          column >= map[row].length) {
        return true;
      }

      final tile = map[row][column];

      if (tile == TileType.indestructibleWall ||
          tile == TileType.destructibleWall) {
        return true;
      }
    }

    return false;
  }

  // Vérifie si le joueur tente d'entrer sur une bombe.
  bool _isBombBlocked(
    Offset newPosition,
    Offset currentPosition,
    List<Bomb> bombs,
  ) {
    final tileSize = GameConstants.tileSize;

    final newColumn = (newPosition.dx / tileSize).floor();
    final newRow = (newPosition.dy / tileSize).floor();

    final currentColumn = (currentPosition.dx / tileSize).floor();
    final currentRow = (currentPosition.dy / tileSize).floor();

    for (final bomb in bombs) {
      if (bomb.hasExploded) continue;

      final bombColumn =
          (bomb.position.dx / tileSize).floor();

      final bombRow =
          (bomb.position.dy / tileSize).floor();

      final enteringBombTile =
          newRow == bombRow &&
          newColumn == bombColumn &&
          (currentRow != bombRow || currentColumn != bombColumn);

      if (enteringBombTile) {
        return true;
      }
    }

    return false;
  }
}
