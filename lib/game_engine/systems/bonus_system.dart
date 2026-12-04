import 'dart:math';
import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/bonus.dart';
import '../models/player.dart';
import '../models/tile_type.dart';

class BonusSystem {
  final List<Bonus> bonuses = [];

  final Random _random = Random();
  int _nextBonusId = 1;

  // Probabilité d'apparition d'un bonus après destruction d'un mur.
  static const double bonusDropChance = 0.30;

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

      final collected = bonuses.where((bonus) {
        final bonusRow = (bonus.position.dy / GameConstants.tileSize).floor();
        final bonusColumn = (bonus.position.dx / GameConstants.tileSize)
            .floor();

        return playerRow == bonusRow && playerColumn == bonusColumn;
      }).toList();

      for (final bonus in collected) {
        _applyBonus(player, bonus);
        bonuses.remove(bonus);
      }
    }
  }

  // Applique les effets du bonus au joueur.
  void _applyBonus(Player player, Bonus bonus) {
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
    }
  }

  // Retourne le centre d'une case.
  Offset _tileCenter(int row, int column) {
    final tileSize = GameConstants.tileSize;

    return Offset((column + 0.5) * tileSize, (row + 0.5) * tileSize);
  }
}
