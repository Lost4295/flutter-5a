/// Les sons du jeu, avec leur fichier dans `assets/audio/` et leur volume.
enum GameSound {
    bombPlaced('bomb_placed', volume: 0.6),
    explosion('explosion', maxPlayers: 4),
    bonus('bonus', volume: 0.7),
    malus('malus', volume: 0.7),
    hit('hit', volume: 0.8),
    eliminated('eliminated', volume: 0.8),
    zoneWarning('zone_warning', volume: 0.7),
    win('win', volume: 0.8),
    lose('lose', volume: 0.8);

    const GameSound(this.fileName, {this.volume = 1, this.maxPlayers = 2});

    final String fileName;
    final double volume;

    /// Nombre de lectures simultanées gardées en mémoire.
    final int maxPlayers;

    String get assetPath => 'audio/$fileName.wav';
}
