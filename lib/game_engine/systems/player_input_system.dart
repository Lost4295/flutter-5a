
import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/player.dart';

class PlayerInputSystem {
  // Chaque joueur possède ses propres touches appuyées.
  final Map<int, Set<String>> _pressedDirections = {};

  double get movementSpeed =>
      GameConstants.defaultPlayerSpeed * GameConstants.tileSize;

  void press(Player player, String direction) {
    _pressedDirections.putIfAbsent(player.id, () => <String>{});
    _pressedDirections[player.id]!.add(direction);
    _updateVelocity(player);
  }

  void release(Player player, String direction) {
    _pressedDirections[player.id]?.remove(direction);
    _updateVelocity(player);
  }

  void stop(Player player) {
    _pressedDirections[player.id]?.clear();
    player.velocity = Offset.zero;
  }

  void _updateVelocity(Player player) {
    if (!player.isAlive) {
      player.velocity = Offset.zero;
      return;
    }

    final directions =
        _pressedDirections[player.id] ?? <String>{};

    double x = 0;
    double y = 0;

    final isInverted =
        player.diseaseEffect == DiseaseEffect.invertedKeys;

    if (directions.contains('left')) {
      x += isInverted ? 1 : -1;
    }
    if (directions.contains('right')) {
      x += isInverted ? -1 : 1;
    }
    if (directions.contains('up')) {
      y += isInverted ? 1 : -1;
    }
    if (directions.contains('down')) {
      y += isInverted ? -1 : 1;
    }

    final direction = Offset(x, y);

    if (direction == Offset.zero) {
      player.velocity = Offset.zero;
    } else {
      final diseaseMultiplier =
          player.diseaseEffect == DiseaseEffect.slow ? 0.5 : 1.0;

      player.velocity = direction / direction.distance *
          movementSpeed *
          player.speedMultiplier *
          diseaseMultiplier;
    }
  }
}
