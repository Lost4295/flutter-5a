import 'dart:ui';

import 'package:bomberman_multiplayer/core/constants/game_constants.dart';



enum DiseaseEffect {
  slow,          // Ralentissement
  tinyFlames,    // Portée des flammes minimale
  invertedKeys,  // Touches inversées
  autoBombs,     // Bombes automatiques
}

class Player {
  final int id;
  Offset position;
  Offset velocity;
  double speedMultiplier = 1.0;

  int health;
  int bombCapacity;
  int explosionRange;

  bool isAlive;

  double invincibilityTimer = 0.0;

  // Temps pendant lequel le joueur clignote après avoir perdu une vie.
  double recoveryTimer = 0.0;

  bool get isInvincible => invincibilityTimer > 0 || recoveryTimer > 0;

  bool hasKick = false;


  DiseaseEffect? diseaseEffect;

  bool get hasDisease => diseaseEffect != null;


  Player({
    required this.id,
    required this.position,
    this.velocity = Offset.zero,
    this.health = GameConstants.defaultPlayerHealth,
    this.bombCapacity = 1,
    this.explosionRange = GameConstants.defaultExplosionRange,
    this.isAlive = true,
  });
  // Déplacer le joueur vers une case spécifique sur la carte
  void moveToTile(int newRow, int newColumn) {
    position = Offset(
      newColumn * GameConstants.tileSize + GameConstants.tileSize / 2,
      newRow * GameConstants.tileSize + GameConstants.tileSize / 2,
    );
  }

  // Mise à jour de la position selon la vitesse
  void updatePosition(double dt) {
    if (!isAlive) return;

    position += velocity * dt;
  }

  // Éliminer le joueur
  void eliminate() {
    isAlive = false;
  }
}
