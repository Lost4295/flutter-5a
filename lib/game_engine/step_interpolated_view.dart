import 'dart:ui' show Offset;

import 'contracts/game_view.dart';
import 'contracts/player_command.dart';
import 'models/tile_type.dart';

/// Vue de rendu d'une simulation locale : les positions sont interpolées entre
/// les deux derniers pas, le reste est lu directement dans la simulation.
///
/// Les objets sont réutilisés d'une image à l'autre.
final class StepInterpolatedView implements GameView {
    StepInterpolatedView(this._source) {
        update(1);
    }

    /// Au-delà d'une case en un seul pas, c'est une téléportation.
    static const double _maxStepDistance = 1;

    final GameView _source;
    final Map<int, Offset> _previousPlayers = {};
    final Map<int, Offset> _previousBombs = {};
    final Map<int, _StepPlayer> _playerPool = {};
    final Map<int, _StepBomb> _bombPool = {};
    final List<_StepPlayer> _players = [];
    final List<_StepBomb> _bombs = [];

    /// À appeler juste avant chaque pas de simulation.
    void capture() {
        _previousPlayers.clear();
        for (final player in _source.players) {
            _previousPlayers[player.id] = player.position;
        }
        _previousBombs.clear();
        for (final bomb in _source.bombs) {
            _previousBombs[bomb.id] = bomb.position;
        }
    }

    /// Place les entités entre le pas précédent (0) et le pas courant (1).
    void update(double alpha) {
        _players.clear();
        for (final player in _source.players) {
            final view = _playerPool[player.id] ??= _StepPlayer(player);
            view
                ..source = player
                ..position = _between(_previousPlayers[player.id], player.position, alpha);
            _players.add(view);
        }

        _bombs.clear();
        for (final bomb in _source.bombs) {
            final view = _bombPool[bomb.id] ??= _StepBomb(bomb);
            view
                ..source = bomb
                ..position = _between(_previousBombs[bomb.id], bomb.position, alpha);
            _bombs.add(view);
        }
        if (_bombPool.length > _bombs.length) {
            _bombPool.removeWhere((_, bomb) => !_bombs.contains(bomb));
        }
    }

    static Offset _between(Offset? from, Offset to, double alpha) {
        if (from == null || from == to || (to - from).distanceSquared > _maxStepDistance * _maxStepDistance) {
            return to;
        }
        return Offset.lerp(from, to, alpha)!;
    }

    @override
    int get tick => _source.tick;

    @override
    int get rows => _source.rows;

    @override
    int get columns => _source.columns;

    @override
    TileType tileAt(int row, int column) => _source.tileAt(row, column);

    @override
    List<PlayerView> get players => _players;

    @override
    List<BombView> get bombs => _bombs;

    @override
    List<FlameView> get flames => _source.flames;

    @override
    List<BonusView> get bonuses => _source.bonuses;

    @override
    List<FallingBlockView> get fallingBlocks => _source.fallingBlocks;

    @override
    bool get isOver => _source.isOver;

    @override
    int? get winnerId => _source.winnerId;
}

final class _StepPlayer implements PlayerView {
    _StepPlayer(this.source) : position = source.position;

    PlayerView source;

    @override
    Offset position;

    @override
    int get id => source.id;

    @override
    Direction get facing => source.facing;

    @override
    bool get isAlive => source.isAlive;

    @override
    int get health => source.health;

    @override
    int get bombCapacity => source.bombCapacity;

    @override
    int get explosionRange => source.explosionRange;

    @override
    double get speed => source.speed;

    @override
    double get shieldTime => source.shieldTime;

    @override
    bool get canKick => source.canKick;

    @override
    bool get isSick => source.isSick;

    @override
    bool get isRecovering => source.isRecovering;
}

final class _StepBomb implements BombView {
    _StepBomb(this.source) : position = source.position;

    BombView source;

    @override
    Offset position;

    @override
    int get id => source.id;

    @override
    int get ownerId => source.ownerId;

    @override
    double get remainingTime => source.remainingTime;
}
