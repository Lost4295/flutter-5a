import 'dart:math';
import 'dart:ui' show Offset;

import '../../core/constants/game_constants.dart';
import '../contracts/game_simulation.dart';
import '../models/tile_type.dart';

const double fakeFlameDuration = 0.5;
const double defaultCrateDensity = 0.6;

final class FakePlayer implements PlayerView {
    FakePlayer({required this.id, required this.row, required this.column})
        : position = _center(row, column);

    @override
    final int id;

    int row;
    int column;
    int? targetRow;
    int? targetColumn;
    double progress = 0;
    Direction? heldDirection;
    bool wantsBomb = false;

    @override
    Offset position;

    @override
    Direction facing = Direction.down;

    @override
    bool isAlive = true;

    @override
    int health = GameConstants.defaultPlayerHealth;

    @override
    int bombCapacity = 1;

    @override
    int explosionRange = GameConstants.defaultExplosionRange;

    @override
    double speed = GameConstants.defaultPlayerSpeed;

    @override
    double get shieldTime => 0;

    @override
    bool get canKick => false;

    @override
    bool get isSick => false;

    @override
    bool get isRecovering => false;

    bool get isMoving => targetRow != null;

    int get occupiedRow => progress < 0.5 || targetRow == null ? row : targetRow!;

    int get occupiedColumn => progress < 0.5 || targetColumn == null ? column : targetColumn!;

    void updatePosition() {
        final toRow = targetRow;
        final toColumn = targetColumn;
        position = toRow == null || toColumn == null
            ? _center(row, column)
            : Offset(
                  column + 0.5 + (toColumn - column) * progress,
                  row + 0.5 + (toRow - row) * progress,
              );
    }
}

final class FakeBomb implements BombView {
    FakeBomb({required this.id, required this.ownerId, required this.row, required this.column})
        : position = _center(row, column);

    @override
    final int id;

    @override
    final int ownerId;

    final int row;
    final int column;

    @override
    final Offset position;

    @override
    double remainingTime = GameConstants.bombExplosionDelay;
}

final class FakeFlame implements FlameView {
    FakeFlame({required this.row, required this.column});

    @override
    final int row;

    @override
    final int column;

    @override
    double remainingTime = fakeFlameDuration;
}

final class FakeGameSimulation implements GameSimulation, GameView {
    FakeGameSimulation(GameSetup setup, {double crateDensity = defaultCrateDensity})
        : _grid = List.filled(GameConstants.mapRows * GameConstants.mapColumns, TileType.empty) {
        _buildMap(Random(setup.seed), crateDensity);
        for (final slot in setup.players) {
            final (row, column) = spawnTile(slot.spawnIndex);
            _players.add(FakePlayer(id: slot.playerId, row: row, column: column));
        }
    }

    static (int, int) spawnTile(int spawnIndex) {
        const last = (GameConstants.mapRows - 2, GameConstants.mapColumns - 2);
        return switch (spawnIndex) {
            0 => (1, 1),
            1 => (1, last.$2),
            2 => (last.$1, 1),
            _ => last,
        };
    }

    final List<TileType> _grid;
    final List<FakePlayer> _players = [];
    final List<FakeBomb> _bombs = [];
    final List<FakeFlame> _flames = [];
    final List<GameEvent> _events = [];
    int _tick = 0;
    int _nextBombId = 0;
    bool _isOver = false;
    int? _winnerId;

    @override
    GameView get view => this;

    @override
    int get tick => _tick;

    @override
    int get rows => GameConstants.mapRows;

    @override
    int get columns => GameConstants.mapColumns;

    @override
    TileType tileAt(int row, int column) => _grid[row * columns + column];

    @override
    List<PlayerView> get players => _players;

    @override
    List<BombView> get bombs => _bombs;

    @override
    List<FlameView> get flames => _flames;

    @override
    List<BonusView> get bonuses => const [];

    @override
    List<FallingBlockView> get fallingBlocks => const [];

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

        for (final player in _players) {
            if (player.isAlive) {
                _placeBombIfWanted(player);
                _move(player, dt);
            }
        }
        _updateBombs(dt);
        _hitPlayersInFlames();
        _updateFlames(dt);
        _checkEnd();
        return _events;
    }

    void _buildMap(Random random, double crateDensity) {
        for (var row = 0; row < rows; row++) {
            for (var column = 0; column < columns; column++) {
                final border = row == 0 || column == 0 || row == rows - 1 || column == columns - 1;
                final pillar = row.isEven && column.isEven;
                final TileType tile;
                if (border || pillar) {
                    tile = TileType.indestructibleWall;
                } else if (!_isSpawnArea(row, column) && random.nextDouble() < crateDensity) {
                    tile = TileType.destructibleWall;
                } else {
                    tile = TileType.empty;
                }
                _grid[row * columns + column] = tile;
            }
        }
    }

    bool _isSpawnArea(int row, int column) {
        for (var spawn = 0; spawn < 4; spawn++) {
            final (spawnRow, spawnColumn) = spawnTile(spawn);
            if ((row - spawnRow).abs() + (column - spawnColumn).abs() <= 1) {
                return true;
            }
        }
        return false;
    }

    void _placeBombIfWanted(FakePlayer player) {
        if (!player.wantsBomb) {
            return;
        }
        player.wantsBomb = false;

        final row = player.occupiedRow;
        final column = player.occupiedColumn;
        final owned = _bombs.where((bomb) => bomb.ownerId == player.id).length;
        if (owned >= player.bombCapacity || _bombAt(row, column) != null) {
            return;
        }

        final bomb = FakeBomb(id: _nextBombId++, ownerId: player.id, row: row, column: column);
        _bombs.add(bomb);
        _events.add(BombPlaced(playerId: player.id, bombId: bomb.id));
    }

    void _move(FakePlayer player, double dt) {
        final held = player.heldDirection;
        if (held != null) {
            player.facing = held;
        }

        if (player.isMoving && held != null && _isOpposite(held, player)) {
            final fromRow = player.row;
            final fromColumn = player.column;
            player
                ..row = player.targetRow!
                ..column = player.targetColumn!
                ..targetRow = fromRow
                ..targetColumn = fromColumn
                ..progress = 1 - player.progress;
        }

        if (!player.isMoving) {
            _startMove(player, 0);
        }

        if (player.isMoving) {
            player.progress += player.speed * dt;
            if (player.progress >= 1) {
                final leftover = player.progress - 1;
                player
                    ..row = player.targetRow!
                    ..column = player.targetColumn!
                    ..targetRow = null
                    ..targetColumn = null
                    ..progress = 0;
                _startMove(player, leftover);
            }
        }
        player.updatePosition();
    }

    void _startMove(FakePlayer player, double progress) {
        final direction = player.heldDirection;
        if (direction == null) {
            return;
        }
        final (dRow, dColumn) = _delta(direction);
        final row = player.row + dRow;
        final column = player.column + dColumn;
        if (_isWalkable(row, column)) {
            player
                ..targetRow = row
                ..targetColumn = column
                ..progress = progress;
        }
    }

    bool _isOpposite(Direction direction, FakePlayer player) {
        final (dRow, dColumn) = _delta(direction);
        return player.targetRow == player.row - dRow && player.targetColumn == player.column - dColumn;
    }

    bool _isWalkable(int row, int column) {
        return row >= 0 &&
            column >= 0 &&
            row < rows &&
            column < columns &&
            tileAt(row, column) == TileType.empty &&
            _bombAt(row, column) == null;
    }

    void _updateBombs(double dt) {
        for (final bomb in _bombs) {
            bomb.remainingTime -= dt;
        }
        var index = _bombs.indexWhere((bomb) => bomb.remainingTime <= 0);
        while (index != -1) {
            _explode(_bombs.removeAt(index));
            index = _bombs.indexWhere((bomb) => bomb.remainingTime <= 0);
        }
    }

    void _explode(FakeBomb bomb) {
        _events.add(BombExploded(bombId: bomb.id));
        final range = _playerById(bomb.ownerId)?.explosionRange ?? GameConstants.defaultExplosionRange;
        _ignite(bomb.row, bomb.column);

        for (final direction in Direction.values) {
            final (dRow, dColumn) = _delta(direction);
            for (var distance = 1; distance <= range; distance++) {
                final row = bomb.row + dRow * distance;
                final column = bomb.column + dColumn * distance;
                final tile = tileAt(row, column);
                if (tile == TileType.indestructibleWall) {
                    break;
                }
                _ignite(row, column);
                if (tile == TileType.destructibleWall) {
                    _grid[row * columns + column] = TileType.empty;
                    break;
                }
                final other = _bombAt(row, column);
                if (other != null) {
                    other.remainingTime = 0;
                }
            }
        }
    }

    void _ignite(int row, int column) {
        for (final flame in _flames) {
            if (flame.row == row && flame.column == column) {
                flame.remainingTime = fakeFlameDuration;
                return;
            }
        }
        _flames.add(FakeFlame(row: row, column: column));
    }

    void _hitPlayersInFlames() {
        for (final player in _players) {
            if (!player.isAlive || !_hasFlame(player.occupiedRow, player.occupiedColumn)) {
                continue;
            }
            player.health--;
            if (player.health > 0) {
                _events.add(PlayerHit(playerId: player.id, remainingHealth: player.health));
            } else {
                player
                    ..isAlive = false
                    ..heldDirection = null;
                _events.add(PlayerEliminated(playerId: player.id));
            }
        }
    }

    void _updateFlames(double dt) {
        for (final flame in _flames) {
            flame.remainingTime -= dt;
        }
        _flames.removeWhere((flame) => flame.remainingTime <= 0);
    }

    void _checkEnd() {
        if (_players.length < 2) {
            return;
        }
        var aliveCount = 0;
        int? lastAliveId;
        for (final player in _players) {
            if (player.isAlive) {
                aliveCount++;
                lastAliveId = player.id;
            }
        }
        if (aliveCount > 1) {
            return;
        }
        _isOver = true;
        _winnerId = lastAliveId;
        _events.add(MatchEnded(winnerId: _winnerId));
    }

    bool _hasFlame(int row, int column) {
        return _flames.any((flame) => flame.row == row && flame.column == column);
    }

    FakeBomb? _bombAt(int row, int column) {
        for (final bomb in _bombs) {
            if (bomb.row == row && bomb.column == column) {
                return bomb;
            }
        }
        return null;
    }

    FakePlayer? _playerById(int id) {
        for (final player in _players) {
            if (player.id == id) {
                return player;
            }
        }
        return null;
    }

    static (int, int) _delta(Direction direction) {
        return switch (direction) {
            Direction.up => (-1, 0),
            Direction.down => (1, 0),
            Direction.left => (0, -1),
            Direction.right => (0, 1),
        };
    }
}

Offset _center(int row, int column) => Offset(column + 0.5, row + 0.5);
