library;

import 'dart:ui' show Offset;

import '../models/tile_type.dart';
import 'player_command.dart';

abstract interface class GameView {
    int get tick;

    int get rows;
    int get columns;

    TileType tileAt(int row, int column);

    List<PlayerView> get players;
    List<BombView> get bombs;
    List<FlameView> get flames;
    List<BonusView> get bonuses;

    /// Blocs incassables sur le point de tomber, quand la zone se réduit.
    List<FallingBlockView> get fallingBlocks;

    bool get isOver;

    int? get winnerId;
}

abstract interface class PlayerView {
    int get id;

    Offset get position;

    Direction get facing;

    bool get isAlive;
    int get health;
    int get bombCapacity;
    int get explosionRange;

    double get speed;

    /// Durée d'invincibilité restante, en secondes ; 0 sans gilet.
    double get shieldTime;

    bool get canKick;

    bool get isSick;

    /// Vrai pendant l'invincibilité qui suit la perte d'une vie.
    bool get isRecovering;
}

abstract interface class FallingBlockView {
    int get row;
    int get column;

    double get remainingTime;
}

abstract interface class BombView {
    int get id;
    int get ownerId;

    Offset get position;

    double get remainingTime;
}

abstract interface class FlameView {
    int get row;
    int get column;

    double get remainingTime;
}

enum BonusKind { extraBomb, flameUp, speedUp, goldenFlame, vest, kick, disease, extraLife }

abstract interface class BonusView {
    int get id;
    int get row;
    int get column;
    BonusKind get kind;
}
