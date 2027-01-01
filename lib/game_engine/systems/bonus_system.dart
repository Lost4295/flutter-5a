import 'dart:math';
import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/bonus.dart';
import '../models/player.dart';
import '../models/tile_type.dart';

class BonusSystem {
  final List<Bonus> bonuses = [];

  BonusSystem({Random? random}) : _random = random ?? Random();

  final Random _random;

  // Prévient quand un joueur ramasse un bonus.
  void Function(Player player, Bonus bonus)? onCollected;

  int _nextBonusId = 1;

  // Probabilité d'apparition d'un bonus après destruction d'un mur.
  static const double bonusDropChance = GameConstants.bonusSpawnChance;

  // Tente de faire apparaître un bonus sur une case.
  void trySpawnBonus(int row, int column) {
    final roll = _random.nextDouble();

    // 2 % de chance d'obtenir une Flamme d'or.
    if (roll < GameConstants.flameDropChance) {
      bonuses.add(
        Bonus(
          id: _nextBonusId++,
          type: BonusType.goldenFlame,
          position: _tileCenter(row, column),
        ),
      );
      return;
    }

    // 30 % de chance d'obtenir un bonus classique.
    if (_random.nextDouble() >= bonusDropChance) return;

    final normalTypes = [
      BonusType.explosionRange,
      BonusType.speed,
      BonusType.bombCapacity,
      BonusType.vest,
      BonusType.kick,
      BonusType.disease, // Bonus de maladie
      BonusType.extraLife, // Nouvelle vie
    ];

    final type = normalTypes[_random.nextInt(normalTypes.length)];

    bonuses.add(
      Bonus(id: _nextBonusId++, type: type, position: _tileCenter(row, column)),
    );
  }

  // Vérifie si un joueur récupère un bonus.
  void collectBonuses(List<Player> players) {
    for (final player in players) {
      if (!player.isAlive) continue;

      final playerRow = (player.position.dy / GameConstants.tileSize).floor();
      final playerColumn = (player.position.dx / GameConstants.tileSize)
          .floor();

      for (var index = 0; index < bonuses.length;) {
        final bonus = bonuses[index];
        final bonusRow = (bonus.position.dy / GameConstants.tileSize).floor();
        final bonusColumn = (bonus.position.dx / GameConstants.tileSize)
            .floor();

        if (playerRow != bonusRow || playerColumn != bonusColumn) {
          index++;
          continue;
        }

        _applyBonus(player, bonus);
        bonuses.removeAt(index);
        onCollected?.call(player, bonus);
      }
    }
  }

  // Applique les effets du bonus au joueur.
  void _applyBonus(Player player, Bonus bonus) {
    if (bonus.type == BonusType.disease) {
      applyDisease(player);
      return;
    }

    // Tout autre bonus soigne la maladie.
    player.diseaseEffect = null;
    switch (bonus.type) {
      case BonusType.explosionRange:
        player.explosionRange++;
        break;

      case BonusType.speed:
        // La vitesse est gérée par PlayerInputSystem.
        player.speedMultiplier += 0.25;
        break;

      case BonusType.bombCapacity:
        player.bombCapacity++;
        break;
      case BonusType.goldenFlame:
        player.explosionRange = GameConstants.goldenFlameRange;
        break;
      case BonusType.vest:
        player.invincibilityTimer = GameConstants.vestDuration;
        break;
      case BonusType.kick:
        player.hasKick = true;
        break;
      case BonusType.extraLife:
        player.health++;
        break;
      case BonusType.disease:
        // La maladie est gérée par applyDisease.
        break;
    }
  }

  // Retourne le centre d'une case.
  Offset _tileCenter(int row, int column) {
    final tileSize = GameConstants.tileSize;

    return Offset((column + 0.5) * tileSize, (row + 0.5) * tileSize);
  }

  void applyDisease(Player player) {
    const effects = DiseaseEffect.values;

    final selectedEffect = effects[_random.nextInt(effects.length)];

    player.diseaseEffect = selectedEffect;
  }

void handleExplosionAt(
  int row,
  int column,
  List<List<TileType>> map,
) {
  final tileSize = GameConstants.tileSize;

  final affectedBonuses = bonuses.where((bonus) {
    final bonusRow = (bonus.position.dy / tileSize).floor();
    final bonusColumn = (bonus.position.dx / tileSize).floor();

    return bonusRow == row && bonusColumn == column;
  }).toList();

  for (final bonus in affectedBonuses) {
    // Le bonus Maladie est téléporté.
    if (bonus.type == BonusType.disease) {
      final freeTiles = <List<int>>[];

      for (int r = 0; r < map.length; r++) {
        for (int c = 0; c < map[r].length; c++) {
          if (map[r][c] != TileType.empty) continue;

          final occupied = bonuses.any((other) {
            if (other.id == bonus.id) return false;

            final otherRow =
                (other.position.dy / tileSize).floor();
            final otherColumn =
                (other.position.dx / tileSize).floor();

            return otherRow == r && otherColumn == c;
          });

          if (!occupied && (r != row || c != column)) {
            freeTiles.add([r, c]);
          }
        }
      }

      // S'il n'y a aucune case libre, le bonus reste sur place.
      if (freeTiles.isEmpty) continue;

      final destination =
          freeTiles[_random.nextInt(freeTiles.length)];

      bonus.position = _tileCenter(
        destination[0],
        destination[1],
      );
    } else {
      // Les autres bonus sont détruits par les flammes.
      bonuses.remove(bonus);
    }
  }
}

}
