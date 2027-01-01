import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/player.dart';
import '../models/tile_type.dart';
import 'bomb_system.dart';

class PlayerSystem {
  static const double playerRadius = GameConstants.playerRadius;

  void update(
    Player player,
    double dt,
    List<List<TileType>> map,
    BombSystem bombSystem,
    List<Player> players,
  ) {
    if (!player.isAlive) return;

    // Mise à jour de l'invincibilité.
    if (player.invincibilityTimer > 0) {
      player.invincibilityTimer -= dt;

      if (player.invincibilityTimer < 0) {
        player.invincibilityTimer = 0;
      }
    }

    if (player.recoveryTimer > 0) {
      player.recoveryTimer -= dt;

      if (player.recoveryTimer < 0) {
        player.recoveryTimer = 0;
      }
    }

    // Déplacement horizontal.
    if (player.velocity.dx != 0) {
      final horizontalPosition = Offset(
        player.position.dx + player.velocity.dx * dt,
        player.position.dy,
      );

      if (_tryMove(player, horizontalPosition, map, bombSystem) &&
          !_collidesWithAnotherPlayer(player, horizontalPosition, players)) {
        player.position = horizontalPosition;
      }
    }

    // Déplacement vertical.
    if (player.velocity.dy != 0) {
      final verticalPosition = Offset(
        player.position.dx,
        player.position.dy + player.velocity.dy * dt,
      );

      if (_tryMove(player, verticalPosition, map, bombSystem) &&
          !_collidesWithAnotherPlayer(player, verticalPosition, players)) {
        player.position = verticalPosition;
      }
    }
  }

  bool _tryMove(
    Player player,
    Offset newPosition,
    List<List<TileType>> map,
    BombSystem bombSystem,
  ) {
    if (_isBlocked(newPosition, map)) {
      return false;
    }

    final tileSize = GameConstants.tileSize;

    final newColumn = (newPosition.dx / tileSize).floor();
    final newRow = (newPosition.dy / tileSize).floor();

    final currentColumn = (player.position.dx / tileSize).floor();
    final currentRow = (player.position.dy / tileSize).floor();

    // Recherche d'une bombe sur la case visée.
    for (final bomb in bombSystem.bombs) {
      if (bomb.hasExploded) continue;

      final bombColumn = (bomb.position.dx / tileSize).floor();
      final bombRow = (bomb.position.dy / tileSize).floor();

      final enteringBombTile =
          newRow == bombRow &&
          newColumn == bombColumn &&
          (currentRow != bombRow || currentColumn != bombColumn);

      if (!enteringBombTile) continue;

      // Sans Coup de pied, la bombe bloque le joueur.
      if (!player.hasKick) {
        return false;
      }

      // Direction dans laquelle le joueur pousse la bombe.
      final direction = newPosition - player.position;

      // La bombe commence à rouler.
      bombSystem.kickBomb(bomb, direction);

      // Le joueur ne traverse pas la bombe.
      return false;
    }

    return true;
  }

  bool _isBlocked(Offset position, List<List<TileType>> map) {
    final radius = playerRadius;

    return _isSolidAt(position.dx - radius, position.dy - radius, map) ||
        _isSolidAt(position.dx + radius, position.dy - radius, map) ||
        _isSolidAt(position.dx - radius, position.dy + radius, map) ||
        _isSolidAt(position.dx + radius, position.dy + radius, map);
  }

  static bool _isSolidAt(double x, double y, List<List<TileType>> map) {
    final tileSize = GameConstants.tileSize;
    final column = (x / tileSize).floor();
    final row = (y / tileSize).floor();

    if (row < 0 ||
        row >= map.length ||
        column < 0 ||
        column >= map[row].length) {
      return true;
    }

    final tile = map[row][column];

    return tile == TileType.indestructibleWall ||
        tile == TileType.destructibleWall;
  }


  bool _collidesWithAnotherPlayer(
    Player player,
    Offset position,
    List<Player> players,
  ) {
    for (final other in players) {
      if (other.id == player.id || !other.isAlive) continue;

      final distance = (position - other.position).distance;

      if (distance < playerRadius * 2) {
        return true;
      }
    }

    return false;
  }
}
