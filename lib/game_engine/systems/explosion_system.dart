import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/bomb.dart';
import '../models/explosion.dart';
import '../models/player.dart';
import '../models/tile_type.dart';
import './bonus_system.dart';

class ExplosionSystem {
  final List<Explosion> explosions = [];

  final Set<int> _processedBombIds = {};
  final Map<Explosion, Set<int>> _damagedPlayersByExplosion = {};
  final List<Bomb> _pendingBombs = [];
  final List<int> _staleBombIds = [];

  void update(
    List<Bomb> bombs,
    List<List<TileType>> map,
    List<Player> players,
    double dt,
    BonusSystem bonusSystem,
  ) {
    // Traite les explosions et les réactions en chaîne.
    while (true) {
      _pendingBombs.clear();
      for (final bomb in bombs) {
        if (bomb.hasExploded && !_processedBombIds.contains(bomb.id)) {
          _pendingBombs.add(bomb);
        }
      }

      if (_pendingBombs.isEmpty) break;

      for (final bomb in _pendingBombs) {
        _processedBombIds.add(bomb.id);

        _createExplosion(bomb, bombs, map, players, bonusSystem);
      }
    }

    // Met à jour la durée des flammes.

    // Vérifie les dégâts tant que les flammes sont actives.
    for (final explosion in explosions) {
      final damagedPlayers = _damagedPlayersByExplosion[explosion];

      if (damagedPlayers != null) {
        final tileSize = GameConstants.tileSize;

        final row = (explosion.position.dy / tileSize).floor();
        final column = (explosion.position.dx / tileSize).floor();

        _damagePlayersAt(row, column, players, damagedPlayers);
      }

      explosion.remainingTime -= dt;
    }

    // Supprime les flammes expirées et leurs données.
    for (final explosion in explosions) {
      if (explosion.remainingTime <= 0) {
        _damagedPlayersByExplosion.remove(explosion);
      }
    }

    explosions.removeWhere(_isExpired);

    // Nettoie les identifiants des bombes supprimées.
    _staleBombIds.clear();
    for (final id in _processedBombIds) {
      if (!_containsBomb(bombs, id)) {
        _staleBombIds.add(id);
      }
    }
    for (final id in _staleBombIds) {
      _processedBombIds.remove(id);
    }
  }

  static bool _isExpired(Explosion explosion) => explosion.remainingTime <= 0;

  static bool _containsBomb(List<Bomb> bombs, int id) {
    for (final bomb in bombs) {
      if (bomb.id == id) return true;
    }
    return false;
  }

  void _createExplosion(
    Bomb bomb,
    List<Bomb> bombs,
    List<List<TileType>> map,
    List<Player> players,
    BonusSystem bonusSystem,
  ) {
    final tileSize = GameConstants.tileSize;

    final centerColumn = (bomb.position.dx / tileSize).floor();
    final centerRow = (bomb.position.dy / tileSize).floor();

    // Un joueur ne subit les dégâts de cette bombe qu'une fois.
    final damagedPlayers = <int>{};

    _addExplosion(
      centerRow,
      centerColumn,
      players,
      damagedPlayers,
      bonusSystem,
      map,
    );

    const directions = [
      [0, -1], // Haut
      [0, 1], // Bas
      [-1, 0], // Gauche
      [1, 0], // Droite
    ];

    for (final direction in directions) {
      for (int distance = 1; distance <= bomb.explosionRange; distance++) {
        final row = centerRow + direction[1] * distance;
        final column = centerColumn + direction[0] * distance;

        // Arrêt aux limites de la carte.
        if (row < 0 ||
            row >= map.length ||
            column < 0 ||
            column >= map[row].length) {
          break;
        }

        final tile = map[row][column];

        // Les murs indestructibles bloquent les flammes.
        if (tile == TileType.indestructibleWall) {
          break;
        }

        // Les murs destructibles sont détruits et bloquent les flammes.
        if (tile == TileType.destructibleWall) {
          map[row][column] = TileType.empty;

          _addExplosion(row, column, players, damagedPlayers, bonusSystem, map);
          bonusSystem.trySpawnBonus(row, column);

          break;
        }

        // Déclenche les bombes touchées.
        for (final otherBomb in bombs) {
          final bombRow = (otherBomb.position.dy / tileSize).floor();

          final bombColumn = (otherBomb.position.dx / tileSize).floor();

          if (!otherBomb.hasExploded &&
              bombRow == row &&
              bombColumn == column) {
            otherBomb.hasExploded = true;
          }
        }

        _addExplosion(row, column, players, damagedPlayers, bonusSystem, map);
      }
    }
  }


void _addExplosion(
  int row,
  int column,
  List<Player> players,
  Set<int> damagedPlayers,
  BonusSystem bonusSystem,
  List<List<TileType>> map,
) {
  final tileSize = GameConstants.tileSize;

  final position = Offset(
    (column + 0.5) * tileSize,
    (row + 0.5) * tileSize,
  );

  final explosion = Explosion(position: position);

  explosions.add(explosion);

  // Toutes les flammes de cette bombe partagent
  // la même liste de joueurs déjà touchés.
  _damagedPlayersByExplosion[explosion] = damagedPlayers;

  bonusSystem.handleExplosionAt(row, column, map);

  _damagePlayersAt(
    row,
    column,
    players,
    damagedPlayers,
  );
}

void _damagePlayersAt(
  int row,
  int column,
  List<Player> players,
  Set<int> damagedPlayers,
) {
  final tileSize = GameConstants.tileSize;

  for (final player in players) {
    if (!player.isAlive || player.isInvincible) continue;
    if (damagedPlayers.contains(player.id)) continue;

    final playerRow =
        (player.position.dy / tileSize).floor();

    final playerColumn =
        (player.position.dx / tileSize).floor();

    if (playerRow == row && playerColumn == column) {
      damagedPlayers.add(player.id);

      player.health--;

      if (player.health <= 0) {
        player.isAlive = false;
        player.velocity = Offset.zero;
        player.health = 0;
      } else {
        player.recoveryTimer = GameConstants.recoveryDuration;
      }
    }
  }
}
}
