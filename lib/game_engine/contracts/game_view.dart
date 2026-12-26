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
