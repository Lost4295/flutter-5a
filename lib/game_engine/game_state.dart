import 'dart:math';
import 'dart:ui';

import 'contracts/game_simulation.dart';
import 'models/player.dart';
import 'map_generator.dart';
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

  // Partie en ligne : la carte dépend de la graine, les joueurs du salon.
  GameState.forMatch(
    GameSetup setup, {
    required double crateDensity,
    TileMap? map,
  }) : bonusSystem = BonusSystem(random: Random(setup.seed + 1)) {
    this.map =
        map ?? generateMatchMap((seed: setup.seed, crateDensity: crateDensity));

    for (final slot in setup.players) {
      final (row, column) = spawnTiles[slot.spawnIndex % spawnTiles.length];
      players.add(
        Player(id: slot.playerId, position: Offset.zero)
          ..moveToTile(row, column),
      );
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
