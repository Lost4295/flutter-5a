import 'dart:ui';

import '../../core/constants/game_constants.dart';
import '../models/player.dart';

class PlayerInputSystem {
  final Set<String> _pressedDirections = {};

  double get movementSpeed =>
      GameConstants.defaultPlayerSpeed * GameConstants.tileSize;

  void press(Player player, String direction) {
    _pressedDirections.add(direction);
    _updateVelocity(player);
  }

  void release(Player player, String direction) {
    _pressedDirections.remove(direction);
    _updateVelocity(player);
  }

  void stop(Player player) {
    _pressedDirections.clear();
    player.velocity = Offset.zero;
  }

  void _updateVelocity(Player player) {
    if (!player.isAlive) {
      player.velocity = Offset.zero;
      return;
    }

    double x = 0;
    double y = 0;

    final isInverted = player.diseaseEffect == DiseaseEffect.invertedKeys;

    if (_pressedDirections.contains('left')) {
      x += isInverted ? 1 : -1;
    }
    if (_pressedDirections.contains('right')) {
      x += isInverted ? -1 : 1;
    }
    if (_pressedDirections.contains('up')) {
      y += isInverted ? 1 : -1;
    }
    if (_pressedDirections.contains('down')) {
      y += isInverted ? -1 : 1;
    }

    final direction = Offset(x, y);

    if (direction == Offset.zero) {
      player.velocity = Offset.zero;
    } else {
      final diseaseMultiplier = player.diseaseEffect == DiseaseEffect.slow
          ? 0.5
          : 1.0;

      player.velocity =
          direction /
          direction.distance *
          movementSpeed *
          player.speedMultiplier *
          diseaseMultiplier;
    }
  }
}
