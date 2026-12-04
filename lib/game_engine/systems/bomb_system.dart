
import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/bomb.dart';
import '../models/player.dart';
import '../models/tile_type.dart';

class BombSystem {
  final List<Bomb> bombs = [];

  int _nextBombId = 1;

  static const double bombMovementSpeed = 4.0;

  bool placeBomb(Player player) {
    if (!player.isAlive) return false;

    final playerBombs = bombs.where(
      (bomb) =>
          bomb.ownerId == player.id && !bomb.hasExploded,
    );

    if (playerBombs.length >= player.bombCapacity) {
      return false;
    }

    final position = _snapToTileCenter(player.position);

    final alreadyExists = bombs.any(
      (bomb) =>
          !bomb.hasExploded &&
          bomb.position == position,
    );

    if (alreadyExists) return false;

    bombs.add(
      Bomb(
        id: _nextBombId++,
        ownerId: player.id,
        position: position,
        explosionRange: player.explosionRange,
        remainingTime: GameConstants.bombExplosionDelay,
      ),
    );

    return true;
  }

  // Démarre le déplacement d'une bombe.
  bool kickBomb(Bomb bomb, Offset direction) {
    if (bomb.hasExploded || bomb.isMoving) return false;
    if (direction == Offset.zero) return false;

    final normalizedDirection =
        direction / direction.distance;

    bomb.velocity = normalizedDirection *
        (bombMovementSpeed * GameConstants.tileSize);

    bomb.isMoving = true;

    return true;
  }

  void update(double dt, List<List<TileType>> map) {
    for (final bomb in bombs) {
      if (bomb.hasExploded) continue;

      // Le compte à rebours continue même si la bombe roule.
      bomb.remainingTime -= dt;

      if (bomb.remainingTime <= 0) {
        bomb.hasExploded = true;
        bomb.isMoving = false;
        continue;
      }

      if (bomb.isMoving) {
        _moveBomb(bomb, dt, map);
      }
    }
  }

  void _moveBomb(
    Bomb bomb,
    double dt,
    List<List<TileType>> map,
  ) {
    final oldPosition = bomb.position;
    final newPosition = oldPosition + bomb.velocity * dt;

    final tileSize = GameConstants.tileSize;

    final newColumn = (newPosition.dx / tileSize).floor();
    final newRow = (newPosition.dy / tileSize).floor();

    // Vérifie les limites de la carte.
    if (newRow < 0 ||
        newRow >= map.length ||
        newColumn < 0 ||
        newColumn >= map[newRow].length) {
      _stopBomb(bomb);
      return;
    }

    final tile = map[newRow][newColumn];

    // Les murs bloquent les bombes.
    if (tile == TileType.indestructibleWall ||
        tile == TileType.destructibleWall) {
      _stopBomb(bomb);
      return;
    }

    // Une bombe ne peut pas traverser une autre bombe.
    final anotherBomb = bombs.any(
      (other) =>
          other.id != bomb.id &&
          !other.hasExploded &&
          (other.position - newPosition).distance < tileSize,
    );

    if (anotherBomb) {
      _stopBomb(bomb);
      return;
    }

    bomb.position = newPosition;
  }

  void _stopBomb(Bomb bomb) {
    bomb.position = _snapToTileCenter(bomb.position);
    bomb.velocity = Offset.zero;
    bomb.isMoving = false;
  }

  Offset _snapToTileCenter(Offset position) {
    final tileSize = GameConstants.tileSize;

    final column = (position.dx / tileSize).floor();
    final row = (position.dy / tileSize).floor();

    return Offset(
      (column + 0.5) * tileSize,
      (row + 0.5) * tileSize,
    );
  }

  void removeExplodedBombs() {
    bombs.removeWhere((bomb) => bomb.hasExploded);
  }
}