import 'dart:math';
import 'dart:ui';

import '../core/constants/game_constants.dart';
import 'contracts/game_simulation.dart';
import 'models/player.dart';
import 'models/tile_type.dart';
import 'systems/player_system.dart';
import 'systems/bomb_system.dart';
import 'systems/explosion_system.dart';
import 'systems/bonus_system.dart';

class GameState {
  late final List<List<TileType>> map;

  final List<Player> players = [];

  final PlayerSystem playerSystem = PlayerSystem();
  final BombSystem bombSystem = BombSystem();
  final ExplosionSystem explosionSystem = ExplosionSystem();
  final BonusSystem bonusSystem;

  double elapsedTime = 0.0;

  // Cases de départ (ligne, colonne), une par joueur.
  static const spawnTiles = [
    (1, 1),
    (1, GameConstants.mapColumns - 2),
    (GameConstants.mapRows - 2, 1),
    (GameConstants.mapRows - 2, GameConstants.mapColumns - 2),
  ];

  // Partie en ligne : la carte dépend de la graine, les joueurs du salon.
  GameState.forMatch(GameSetup setup, {required double crateDensity})
    : bonusSystem = BonusSystem(random: Random(setup.seed + 1)) {
    _generateRandomMap(Random(setup.seed), crateDensity);

    for (final slot in setup.players) {
      final (row, column) = spawnTiles[slot.spawnIndex % spawnTiles.length];
      players.add(
        Player(id: slot.playerId, position: Offset.zero)
          ..moveToTile(row, column),
      );
    }
  }

  // Partie locale à deux joueurs.
  GameState() : bonusSystem = BonusSystem() {
    _generateMap();

    // Création du premier joueur au centre de la case (1, 1).
    players.add(
      Player(
        id: 1,
        position: Offset(
          1.5 * GameConstants.tileSize,
          1.5 * GameConstants.tileSize,
        ),
      ),
    );
    players.add(
      Player(
        id: 2,
        position: Offset(
          13.5 * GameConstants.tileSize,
          11.5 * GameConstants.tileSize,
        ),
      )..diseaseEffect = DiseaseEffect.tinyFlames,);
  }

  void _generateRandomMap(Random random, double crateDensity) {
    map = List.generate(
      GameConstants.mapRows,
      (row) => List.generate(GameConstants.mapColumns, (column) {
        final isBorder =
            row == 0 ||
            column == 0 ||
            row == GameConstants.mapRows - 1 ||
            column == GameConstants.mapColumns - 1;

        if (isBorder || (row.isEven && column.isEven)) {
          return TileType.indestructibleWall;
        }

        // Chaque départ garde deux cases voisines libres pour s'abriter.
        final isNearSpawn = spawnTiles.any(
          (spawn) => (row - spawn.$1).abs() + (column - spawn.$2).abs() <= 1,
        );

        if (!isNearSpawn && random.nextDouble() < crateDensity) {
          return TileType.destructibleWall;
        }

        return TileType.empty;
      }),
    );
  }

  void _generateMap() {
    map = List.generate(
      GameConstants.mapRows,
      (row) => List.generate(GameConstants.mapColumns, (column) {
        if (row == 0 ||
            column == 0 ||
            row == GameConstants.mapRows - 1 ||
            column == GameConstants.mapColumns - 1) {
          return TileType.indestructibleWall;
        }

        if (row.isEven && column.isEven) {
          return TileType.indestructibleWall;
        }

        if ((row * 7 + column * 3) % 5 == 0) {
          return TileType.destructibleWall;
        }

        return TileType.empty;
      }),
    );

    const spawnZones = [
      [1, 1],
      [1, 2],
      [2, 1],
      [1, 13],
      [1, 12],
      [2, 13],
      [11, 1],
      [11, 2],
      [10, 1],
      [11, 13],
      [11, 12],
      [10, 13],
    ];

    for (final zone in spawnZones) {
      map[zone[0]][zone[1]] = TileType.empty;
    }
  }

  void update(double dt) {
    elapsedTime += dt;

    // 1. Déplacement des joueurs.
    for (final player in players) {
      playerSystem.update(player, dt, map, bombSystem, players);
    }

    // 2. Mise à jour du compte à rebours des bombes.
    bombSystem.update(dt, map);

    // 3. Calcul des explosions et des dégâts.
    explosionSystem.update(bombSystem.bombs, map, players, dt, bonusSystem);

    bonusSystem.collectBonuses(players);

    bombSystem.removeExplodedBombs();
  }
}
