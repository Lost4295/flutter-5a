
class GameConstants {
  GameConstants._();

  // Configuration de la partie
  static const int maxPlayers = 8;

  // Dimensions de la carte
  static const int mapRows = 13;
  static const int mapColumns = 15;

  // Dimensions graphiques
  static const double tileSize = 48.0;
  static const int goldenFlameRange = 15;

  // Simulation
  static const double targetUpdateRate = 60.0;
  static const double fixedDeltaTime = 1.0 / targetUpdateRate;

  // Bombes
  static const double bombExplosionDelay = 3.0;
  static const int defaultExplosionRange = 2;

  // Joueurs
  static const double defaultPlayerSpeed = 3.0;
  static const int defaultPlayerHealth = 1;
  static const double playerRadius = 16.0;

  // Invincibilité après avoir perdu une vie, le temps de se mettre à l'abri
  static const double recoveryDuration = 2.0;

  // Réduction de la zone de jeu (en secondes)
  static const double zoneStartTime = 120.0;
  static const double zoneBlockInterval = 0.4;
  static const double zoneWarningTime = 1.0;

  // Bonus
  static const double bonusSpawnChance = 0.3;
  static const double flameDropChance = 0.02;
  static const double vestDuration = 5.0;
}
