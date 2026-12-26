import 'dart:ui' show Offset;

import '../../game_engine/contracts/game_simulation.dart';
import '../../game_engine/models/tile_type.dart';

final class SnapshotPlayer implements PlayerView {
    const SnapshotPlayer({
        required this.id,
        required this.position,
        required this.facing,
        required this.isAlive,
        required this.health,
        required this.bombCapacity,
        required this.explosionRange,
        required this.speed,
        this.shieldTime = 0,
        this.canKick = false,
        this.isSick = false,
        this.isRecovering = false,
    });

    @override
    final int id;

    @override
    final Offset position;

    @override
    final Direction facing;

    @override
    final bool isAlive;

    @override
    final int health;

    @override
    final int bombCapacity;

    @override
    final int explosionRange;

    @override
    final double speed;

    @override
    final double shieldTime;

    @override
    final bool canKick;

    @override
    final bool isSick;

    @override
    final bool isRecovering;
}

final class SnapshotBomb implements BombView {
    const SnapshotBomb({
        required this.id,
        required this.ownerId,
        required this.position,
        required this.remainingTime,
    });

    @override
    final int id;

    @override
    final int ownerId;

    @override
    final Offset position;

    @override
    final double remainingTime;
}

final class SnapshotFlame implements FlameView {
    const SnapshotFlame({required this.row, required this.column, required this.remainingTime});

    @override
    final int row;

    @override
    final int column;

    @override
    final double remainingTime;
}

final class SnapshotBonus implements BonusView {
    const SnapshotBonus({required this.id, required this.row, required this.column, required this.kind});

    @override
    final int id;

    @override
    final int row;

    @override
    final int column;

    @override
    final BonusKind kind;
}

final class SnapshotFallingBlock implements FallingBlockView {
    const SnapshotFallingBlock({required this.row, required this.column, required this.remainingTime});

    @override
    final int row;

    @override
    final int column;

    @override
    final double remainingTime;
}

final class SnapshotView implements GameView {
    SnapshotView({
        required this.tick,
        required this.rows,
        required this.columns,
        required this.tiles,
        required this.players,
        required this.bombs,
        required this.flames,
        required this.bonuses,
        this.fallingBlocks = const [],
        required this.isOver,
        required this.winnerId,
    });

    final List<TileType> tiles;

    @override
    final int tick;

    @override
    final int rows;

    @override
    final int columns;

    @override
    final List<SnapshotPlayer> players;

    @override
    final List<SnapshotBomb> bombs;

    @override
    final List<SnapshotFlame> flames;

    @override
    final List<SnapshotBonus> bonuses;

    @override
    final List<SnapshotFallingBlock> fallingBlocks;

    @override
    final bool isOver;

    @override
    final int? winnerId;

    @override
    TileType tileAt(int row, int column) => tiles[row * columns + column];
}
