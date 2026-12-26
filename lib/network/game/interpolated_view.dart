import 'dart:ui' show Offset;

import '../../game_engine/contracts/game_simulation.dart';
import '../../game_engine/models/tile_type.dart';
import 'snapshot_view.dart';

final class InterpolatedPlayer implements PlayerView {
    InterpolatedPlayer(this.id);

    @override
    final int id;

    @override
    Offset position = Offset.zero;

    @override
    Direction facing = Direction.down;

    @override
    bool isAlive = true;

    @override
    int health = 0;

    @override
    int bombCapacity = 0;

    @override
    int explosionRange = 0;

    @override
    double speed = 0;

    @override
    double shieldTime = 0;

    @override
    bool canKick = false;

    @override
    bool isSick = false;

    @override
    bool isRecovering = false;
}

final class InterpolatedBomb implements BombView {
    InterpolatedBomb(this.id);

    @override
    final int id;

    @override
    int ownerId = 0;

    @override
    Offset position = Offset.zero;

    @override
    double remainingTime = 0;
}

final class InterpolatedView implements GameView {
    InterpolatedView(SnapshotView initial) : _from = initial {
        update(initial, initial, 0);
    }

    SnapshotView _from;
    final List<InterpolatedPlayer> _players = [];
    final List<InterpolatedBomb> _bombs = [];
    final Map<int, InterpolatedPlayer> _playerPool = {};
    final Map<int, InterpolatedBomb> _bombPool = {};

    @override
    int get tick => _from.tick;

    @override
    int get rows => _from.rows;

    @override
    int get columns => _from.columns;

    @override
    TileType tileAt(int row, int column) => _from.tileAt(row, column);

    @override
    List<PlayerView> get players => _players;

    @override
    List<BombView> get bombs => _bombs;

    @override
    List<FlameView> get flames => _from.flames;

    @override
    List<BonusView> get bonuses => _from.bonuses;

    @override
    List<FallingBlockView> get fallingBlocks => _from.fallingBlocks;

    @override
    bool get isOver => _from.isOver;

    @override
    int? get winnerId => _from.winnerId;

    void update(SnapshotView from, SnapshotView to, double alpha) {
        _from = from;

        _players.clear();
        for (final source in from.players) {
            final target = _findPlayer(to, source.id) ?? source;
            final player = _playerPool.putIfAbsent(source.id, () => InterpolatedPlayer(source.id))
                ..position = Offset.lerp(source.position, target.position, alpha)!
                ..facing = source.facing
                ..isAlive = source.isAlive
                ..health = source.health
                ..bombCapacity = source.bombCapacity
                ..explosionRange = source.explosionRange
                ..speed = source.speed
                ..shieldTime = source.shieldTime
                ..canKick = source.canKick
                ..isSick = source.isSick
                ..isRecovering = source.isRecovering;
            _players.add(player);
        }

        _bombs.clear();
        for (final source in from.bombs) {
            final target = _findBomb(to, source.id) ?? source;
            final bomb = _bombPool.putIfAbsent(source.id, () => InterpolatedBomb(source.id))
                ..ownerId = source.ownerId
                ..position = Offset.lerp(source.position, target.position, alpha)!
                ..remainingTime = source.remainingTime + (target.remainingTime - source.remainingTime) * alpha;
            _bombs.add(bomb);
        }
        _bombPool.removeWhere((id, _) => _findBomb(from, id) == null);
    }

    static SnapshotPlayer? _findPlayer(SnapshotView view, int id) {
        for (final player in view.players) {
            if (player.id == id) {
                return player;
            }
        }
        return null;
    }

    static SnapshotBomb? _findBomb(SnapshotView view, int id) {
        for (final bomb in view.bombs) {
            if (bomb.id == id) {
                return bomb;
            }
        }
        return null;
    }
}
