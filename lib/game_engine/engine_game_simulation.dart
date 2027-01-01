import 'dart:math';
import 'dart:ui' show Offset;

import '../core/constants/game_constants.dart';
import 'contracts/game_simulation.dart';
import 'game_state.dart';
import 'map_generator.dart';
import 'models/bomb.dart';
import 'models/bonus.dart';
import 'models/player.dart';
import 'models/tile_type.dart';
import 'systems/player_input_system.dart';
import 'systems/zone_system.dart';

const double _tileSize = GameConstants.tileSize;

/// Branche le moteur de jeu ([GameState]) sur le contrat [GameSimulation]
/// qu'utilisent le réseau et le rendu.
///
/// Le moteur compte en pixels et modifie ses objets ; le contrat compte en
/// cases et annonce ce qui s'est passé sous forme d'événements.
final class EngineGameSimulation implements GameSimulation, GameView {
    EngineGameSimulation(
        GameSetup setup, {
        double crateDensity = defaultCrateDensity,
        double zoneStartTime = GameConstants.zoneStartTime,
        TileMap? map,
    }) : state = GameState.forMatch(setup, crateDensity: crateDensity, map: map),
         _random = Random(setup.seed) {
        _zone = ZoneSystem(state.map, startTime: zoneStartTime);
        for (final player in state.players) {
            _players.add(_EnginePlayer(player));
        }
        state.bonusSystem.onCollected = _onBonusCollected;
    }

    static const double defaultCrateDensity = 0.6;

    static Future<GameSimulation> load(GameSetup setup) async {
        final map = await generateMatchMapInBackground((seed: setup.seed, crateDensity: defaultCrateDensity));
        return EngineGameSimulation(setup, map: map);
    }

    /// Bornes du délai entre deux bombes posées malgré soi, en secondes.
    static const double _minAutoBombDelay = 1;
    static const double _maxAutoBombDelay = 16;

    final GameState state;
    late final ZoneSystem _zone;
    final Random _random;
    final PlayerInputSystem _input = PlayerInputSystem();
    final List<_EnginePlayer> _players = [];
    final List<_EngineBomb> _bombs = [];
    final List<_EngineFlame> _flames = [];
    final List<_EngineBonus> _bonuses = [];
    final List<_EngineFallingBlock> _fallingBlocks = [];
    final List<GameEvent> _events = [];
    final List<GameEvent> _collected = [];
    final List<int> _armedBombs = [];
    final Map<int, _EngineBomb> _bombPool = {};
    final Map<int, _EngineBonus> _bonusPool = {};
    final Map<FallingBlock, _EngineFallingBlock> _fallingBlockPool = {};
    final List<_EngineFlame> _flamePool = [];
    int _tick = 0;
    bool _isOver = false;
    int? _winnerId;

    @override
    GameView get view => this;

    @override
    int get tick => _tick;

    @override
    int get rows => state.map.length;

    @override
    int get columns => state.map.first.length;

    @override
    TileType tileAt(int row, int column) => state.map[row][column];

    @override
    List<PlayerView> get players => _players;

    @override
    List<BombView> get bombs => _bombs;

    @override
    List<FlameView> get flames => _flames;

    @override
    List<BonusView> get bonuses => _bonuses;

    @override
    List<FallingBlockView> get fallingBlocks => _fallingBlocks;

    @override
    bool get isOver => _isOver;

    @override
    int? get winnerId => _winnerId;

    @override
    void apply(int playerId, PlayerCommand command) {
        final player = _playerById(playerId);
        if (player == null || !player.isAlive || _isOver) {
            return;
        }
        switch (command) {
            case MoveCommand(:final direction):
                player.heldDirection = direction;
            case PlaceBombCommand():
                player.wantsBomb = true;
        }
    }

    @override
    List<GameEvent> step(double dt) {
        _events.clear();
        if (_isOver) {
            return _events;
        }
        _tick++;
        _collected.clear();

        for (final player in _players) {
            player
                ..healthBefore = player.health
                ..extraLives = 0;
            if (player.isAlive) {
                _steer(player, dt);
                _placeBombs(player, dt);
            }
        }
        _zone.update(dt, state.map, state.players, state.bombSystem, state.bonusSystem);
        _armedBombs.clear();
        for (final bomb in state.bombSystem.bombs) {
            _armedBombs.add(bomb.id);
        }

        state.update(dt);

        _refreshViews();
        for (final id in _armedBombs) {
            if (!_bombPool.containsKey(id)) {
                _events.add(BombExploded(bombId: id));
            }
        }
        _reportDamage();
        _events.addAll(_collected);
        _checkEnd();
        return _events;
    }

    /// Recalcule la vitesse à chaque pas : un bonus ou une maladie prend effet
    /// tout de suite, sans attendre que le joueur relâche sa touche.
    void _steer(_EnginePlayer player, double dt) {
        final source = player.source;
        _input.stop(source);
        final held = player.heldDirection;
        if (held == null) {
            return;
        }
        _input.press(source, held.name);
        player.facing = source.diseaseEffect == DiseaseEffect.invertedKeys ? _opposite(held) : held;
        source.velocity = _alignedWithCorridor(source, dt);
    }

    /// Ramène le joueur vers le milieu du couloir pendant qu'il avance. Sans
    /// cela, il faudrait viser au pixel près pour tourner entre deux murs.
    static Offset _alignedWithCorridor(Player player, double dt) {
        final velocity = player.velocity;
        final speed = velocity.distance;
        return velocity.dx != 0
            ? Offset(velocity.dx, _pullToCenter(player.position.dy, speed, dt))
            : Offset(_pullToCenter(player.position.dx, speed, dt), velocity.dy);
    }

    static double _pullToCenter(double position, double speed, double dt) {
        final center = (_tileIndex(position) + 0.5) * _tileSize;
        return ((center - position) / dt).clamp(-speed, speed);
    }

    void _placeBombs(_EnginePlayer player, double dt) {
        if (player.wantsBomb) {
            player.wantsBomb = false;
            _placeBomb(player);
        }

        if (player.source.diseaseEffect != DiseaseEffect.autoBombs) {
            player.autoBombDelay = null;
            return;
        }
        if (player.heldDirection == null) {
            return;
        }
        final delay = (player.autoBombDelay ?? _nextAutoBombDelay()) - dt;
        if (delay > 0) {
            player.autoBombDelay = delay;
        } else {
            player.autoBombDelay = _nextAutoBombDelay();
            _placeBomb(player);
        }
    }

    double _nextAutoBombDelay() {
        return _minAutoBombDelay + _random.nextDouble() * (_maxAutoBombDelay - _minAutoBombDelay);
    }

    void _placeBomb(_EnginePlayer player) {
        if (state.bombSystem.placeBomb(player.source)) {
            _events.add(BombPlaced(playerId: player.id, bombId: state.bombSystem.bombs.last.id));
        }
    }

    void _onBonusCollected(Player player, Bonus bonus) {
        if (bonus.type == BonusType.extraLife) {
            _playerById(player.id)?.extraLives++;
        }
        _collected.add(BonusCollected(playerId: player.id, kind: bonusKindOf(bonus.type)));
    }

    void _refreshViews() {
        _bombs.clear();
        for (final bomb in state.bombSystem.bombs) {
            final view = _bombPool[bomb.id];
            _bombs.add(view != null && identical(view._source, bomb) ? view : _bombPool[bomb.id] = _EngineBomb(bomb));
        }
        if (_bombPool.length > _bombs.length) {
            _bombPool.removeWhere((_, view) => !_bombs.contains(view));
        }

        _bonuses.clear();
        for (final bonus in state.bonusSystem.bonuses) {
            final view = _bonusPool[bonus.id];
            _bonuses.add(view != null && identical(view._source, bonus) ? view : _bonusPool[bonus.id] = _EngineBonus(bonus));
        }
        if (_bonusPool.length > _bonuses.length) {
            _bonusPool.removeWhere((_, view) => !_bonuses.contains(view));
        }

        _fallingBlocks.clear();
        for (final block in _zone.falling) {
            _fallingBlocks.add(_fallingBlockPool[block] ??= _EngineFallingBlock(block));
        }
        if (_fallingBlockPool.length > _fallingBlocks.length) {
            _fallingBlockPool.removeWhere((_, view) => !_fallingBlocks.contains(view));
        }

        _flames.clear();
        for (final explosion in state.explosionSystem.explosions) {
            final row = _tileIndex(explosion.position.dy);
            final column = _tileIndex(explosion.position.dx);
            final existing = _flameAt(row, column);
            if (existing != null) {
                existing.remainingTime = max(existing.remainingTime, explosion.remainingTime);
                continue;
            }
            if (_flames.length == _flamePool.length) {
                _flamePool.add(_EngineFlame());
            }
            _flames.add(
                _flamePool[_flames.length]
                    ..row = row
                    ..column = column
                    ..remainingTime = explosion.remainingTime,
            );
        }
    }

    _EngineFlame? _flameAt(int row, int column) {
        for (final flame in _flames) {
            if (flame.row == row && flame.column == column) {
                return flame;
            }
        }
        return null;
    }

    void _reportDamage() {
        for (final player in _players) {
            if (player.health >= player.healthBefore + player.extraLives) {
                continue;
            }
            if (player.isAlive) {
                _events.add(PlayerHit(playerId: player.id, remainingHealth: player.health));
            } else {
                player.heldDirection = null;
                _events.add(PlayerEliminated(playerId: player.id));
            }
        }
    }

    void _checkEnd() {
        if (_players.length < 2) {
            return;
        }
        _EnginePlayer? survivor;
        var alive = 0;
        for (final player in _players) {
            if (player.isAlive) {
                alive++;
                survivor = player;
            }
        }
        if (alive > 1) {
            return;
        }
        _isOver = true;
        _winnerId = survivor?.id;
        _events.add(MatchEnded(winnerId: _winnerId));
    }

    _EnginePlayer? _playerById(int id) {
        for (final player in _players) {
            if (player.id == id) {
                return player;
            }
        }
        return null;
    }
}

BonusKind bonusKindOf(BonusType type) {
    return switch (type) {
        BonusType.bombCapacity => BonusKind.extraBomb,
        BonusType.explosionRange => BonusKind.flameUp,
        BonusType.speed => BonusKind.speedUp,
        BonusType.goldenFlame => BonusKind.goldenFlame,
        BonusType.vest => BonusKind.vest,
        BonusType.kick => BonusKind.kick,
        BonusType.disease => BonusKind.disease,
        BonusType.extraLife => BonusKind.extraLife,
    };
}

int _tileIndex(double position) => (position / _tileSize).floor();

Direction _opposite(Direction direction) {
    return switch (direction) {
        Direction.up => Direction.down,
        Direction.down => Direction.up,
        Direction.left => Direction.right,
        Direction.right => Direction.left,
    };
}

final class _EnginePlayer implements PlayerView {
    _EnginePlayer(this.source);

    final Player source;
    Direction? heldDirection;
    bool wantsBomb = false;
    double? autoBombDelay;
    int healthBefore = 0;
    int extraLives = 0;

    @override
    Direction facing = Direction.down;

    Offset? _sourcePosition;
    Offset _position = Offset.zero;

    @override
    int get id => source.id;

    @override
    Offset get position {
        if (!identical(source.position, _sourcePosition)) {
            _sourcePosition = source.position;
            _position = source.position / _tileSize;
        }
        return _position;
    }

    @override
    bool get isAlive => source.isAlive;

    @override
    int get health => source.health;

    @override
    int get bombCapacity => source.bombCapacity;

    @override
    int get explosionRange => source.diseaseEffect == DiseaseEffect.tinyFlames ? 1 : source.explosionRange;

    @override
    double get speed {
        final slowdown = source.diseaseEffect == DiseaseEffect.slow ? 0.5 : 1.0;
        return GameConstants.defaultPlayerSpeed * source.speedMultiplier * slowdown;
    }

    @override
    double get shieldTime => source.invincibilityTimer;

    @override
    bool get canKick => source.hasKick;

    @override
    bool get isSick => source.hasDisease;

    @override
    bool get isRecovering => source.recoveryTimer > 0;
}

final class _EngineBomb implements BombView {
    _EngineBomb(this._source);

    final Bomb _source;
    Offset? _sourcePosition;
    Offset _position = Offset.zero;

    @override
    int get id => _source.id;

    @override
    int get ownerId => _source.ownerId;

    @override
    Offset get position {
        if (!identical(_source.position, _sourcePosition)) {
            _sourcePosition = _source.position;
            _position = _source.position / _tileSize;
        }
        return _position;
    }

    @override
    double get remainingTime => _source.remainingTime;
}

final class _EngineFlame implements FlameView {
    @override
    int row = 0;

    @override
    int column = 0;

    @override
    double remainingTime = 0;
}

final class _EngineFallingBlock implements FallingBlockView {
    _EngineFallingBlock(this._source);

    final FallingBlock _source;

    @override
    int get row => _source.row;

    @override
    int get column => _source.column;

    @override
    double get remainingTime => _source.remainingTime;
}

final class _EngineBonus implements BonusView {
    _EngineBonus(this._source);

    final Bonus _source;

    @override
    int get id => _source.id;

    @override
    int get row => _tileIndex(_source.position.dy);

    @override
    int get column => _tileIndex(_source.position.dx);

    @override
    BonusKind get kind => bonusKindOf(_source.type);
}
