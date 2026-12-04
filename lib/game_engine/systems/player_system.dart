import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/bomb.dart';
import '../models/player.dart';
import '../models/tile_type.dart';
import 'bomb_system.dart';

class PlayerSystem {
  static const double playerRadius = 16.0;

  void update(
    Player player,
    double dt,
    List<List<TileType>> map,
    BombSystem bombSystem,
  ) {
    if (!player.isAlive) return;

    // Mise à jour de l'invincibilité.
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

    if (_tryMove(player, horizontalPosition, map, bombSystem)) {
      player.position = horizontalPosition;
    }

    // Déplacement vertical.
    final verticalPosition = Offset(
      player.position.dx,
      player.position.dy + player.velocity.dy * dt,
    );

    if (_tryMove(player, verticalPosition, map, bombSystem)) {
      player.position = verticalPosition;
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

  void checkDiseaseTransmission(List<Player> players) {
    for (int i = 0; i < players.length; i++) {
      final playerA = players[i];

      if (!playerA.isAlive || !playerA.hasDisease) continue;

      for (int j = 0; j < players.length; j++) {
        if (i == j) continue;

        final playerB = players[j];

        if (!playerB.isAlive) continue;
        if (playerB.hasDisease) continue;

        // Vérification du contact entre les deux joueurs.
        final distance = (playerA.position - playerB.position).distance;

        if (distance <= playerRadius * 2) {
          // Transmission de la maladie.
          playerB.diseaseEffect = playerA.diseaseEffect;

          // Le joueur initial guérit instantanément.
          playerA.diseaseEffect = null;

          break;
        }
      }
    }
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
