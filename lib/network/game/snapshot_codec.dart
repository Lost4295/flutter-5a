import 'dart:convert';
import 'dart:ui' show Offset;

import '../../game_engine/contracts/game_simulation.dart';
import '../../game_engine/models/tile_type.dart';
import 'snapshot_view.dart';

final class DecodedSnapshot {
    const DecodedSnapshot({required this.view, required this.events, this.paused = false});

    final SnapshotView view;
    final List<GameEvent> events;
    final bool paused;
}

String encodeSnapshot(GameView view, Iterable<GameEvent> events, {bool paused = false}) {
    return jsonEncode({
        't': 'snapshot',
        'tick': view.tick,
        'grid': _encodeGrid(view),
        'p': [
            for (final player in view.players)
                [
                    player.id,
                    _round(player.position.dx),
                    _round(player.position.dy),
                    player.facing.name,
                    player.isAlive,
                    player.health,
                    player.bombCapacity,
                    player.explosionRange,
                    _round(player.speed),
                    _round(player.shieldTime),
                    player.canKick,
                    player.isSick,
                    player.isRecovering,
                ],
        ],
        'b': [
            for (final bomb in view.bombs)
                [bomb.id, bomb.ownerId, _round(bomb.position.dx), _round(bomb.position.dy), _round(bomb.remainingTime)],
        ],
        'f': [
            for (final flame in view.flames) [flame.row, flame.column, _round(flame.remainingTime)],
        ],
        'o': [
            for (final bonus in view.bonuses) [bonus.id, bonus.row, bonus.column, bonus.kind.name],
        ],
        'z': [
            for (final block in view.fallingBlocks) [block.row, block.column, _round(block.remainingTime)],
        ],
        'e': [for (final event in events) _encodeEvent(event)],
        'over': view.isOver,
        'winner': view.winnerId,
        if (paused) 'pause': true,
    });
}

DecodedSnapshot? decodeSnapshot(Map<String, Object?> data) {
    if (data case {
        'tick': final int tick,
        'grid': final String grid,
        'p': final List<Object?> rawPlayers,
        'b': final List<Object?> rawBombs,
        'f': final List<Object?> rawFlames,
        'o': final List<Object?> rawBonuses,
        'e': final List<Object?> rawEvents,
        'over': final bool isOver,
        'winner': final int? winnerId,
    }) {
        final lines = grid.split('\n');
        final columns = lines.first.length;
        if (columns == 0 || lines.any((line) => line.length != columns)) {
            return null;
        }
        final tiles = [for (final line in lines) ...line.split('').map(_decodeTile)];

        final players = _decodeAll(rawPlayers, _decodePlayer);
        final bombs = _decodeAll(rawBombs, _decodeBomb);
        final flames = _decodeAll(rawFlames, _decodeFlame);
        final bonuses = _decodeAll(rawBonuses, _decodeBonus);
        // Absent des snapshots d'une ancienne version : la zone ne bouge pas.
        final fallingBlocks = switch (data['z']) {
            final List<Object?> blocks => _decodeAll(blocks, _decodeFallingBlock),
            _ => const <SnapshotFallingBlock>[],
        };
        if (players == null || bombs == null || flames == null || bonuses == null || fallingBlocks == null) {
            return null;
        }

        return DecodedSnapshot(
            view: SnapshotView(
                tick: tick,
                rows: lines.length,
                columns: columns,
                tiles: List.unmodifiable(tiles),
                players: players,
                bombs: bombs,
                flames: flames,
                bonuses: bonuses,
                fallingBlocks: fallingBlocks,
                isOver: isOver,
                winnerId: winnerId,
            ),
            events: List.unmodifiable(rawEvents.map(_decodeEvent).nonNulls),
            paused: data['pause'] == true,
        );
    }
    return null;
}

double _round(double value) => (value * 1000).roundToDouble() / 1000;

String _encodeGrid(GameView view) {
    final buffer = StringBuffer();
    for (var row = 0; row < view.rows; row++) {
        if (row > 0) {
            buffer.write('\n');
        }
        for (var column = 0; column < view.columns; column++) {
            buffer.write(switch (view.tileAt(row, column)) {
                TileType.indestructibleWall => '#',
                TileType.destructibleWall => 'x',
                _ => '.',
            });
        }
    }
    return buffer.toString();
}

TileType _decodeTile(String character) {
    return switch (character) {
        '#' => TileType.indestructibleWall,
        'x' => TileType.destructibleWall,
        _ => TileType.empty,
    };
}

List<Object?> _encodeEvent(GameEvent event) {
    return switch (event) {
        BombPlaced(:final playerId, :final bombId) => ['placed', playerId, bombId],
        BombExploded(:final bombId) => ['exploded', bombId],
        PlayerHit(:final playerId, :final remainingHealth) => ['hit', playerId, remainingHealth],
        PlayerEliminated(:final playerId) => ['eliminated', playerId],
        BonusCollected(:final playerId, :final kind) => ['bonus', playerId, kind.name],
        MatchEnded(:final winnerId) => ['ended', winnerId],
    };
}

GameEvent? _decodeEvent(Object? json) {
    return switch (json) {
        ['placed', final int playerId, final int bombId] => BombPlaced(playerId: playerId, bombId: bombId),
        ['exploded', final int bombId] => BombExploded(bombId: bombId),
        ['hit', final int playerId, final int health] => PlayerHit(playerId: playerId, remainingHealth: health),
        ['eliminated', final int playerId] => PlayerEliminated(playerId: playerId),
        ['bonus', final int playerId, final String kind] => switch (BonusKind.values.asNameMap()[kind]) {
            final BonusKind bonusKind => BonusCollected(playerId: playerId, kind: bonusKind),
            null => null,
        },
        ['ended', final int? winnerId] => MatchEnded(winnerId: winnerId),
        _ => null,
    };
}

List<T>? _decodeAll<T>(List<Object?> items, T? Function(Object?) decode) {
    final decoded = <T>[];
    for (final item in items) {
        final value = decode(item);
        if (value == null) {
            return null;
        }
        decoded.add(value);
    }
    return List.unmodifiable(decoded);
}

SnapshotPlayer? _decodePlayer(Object? json) {
    if (json case [
        final int id,
        final num x,
        final num y,
        final String facingName,
        final bool isAlive,
        final int health,
        final int bombCapacity,
        final int explosionRange,
        final num speed,
        ...final effects,
    ]) {
        final facing = Direction.values.asNameMap()[facingName];
        if (facing == null) {
            return null;
        }
        // Absents des snapshots d'une ancienne version : aucun effet.
        final (shieldTime, canKick, isSick, isRecovering) = switch (effects) {
            [final num shieldTime, final bool canKick, final bool isSick, final bool isRecovering, ...] => (
                shieldTime.toDouble(),
                canKick,
                isSick,
                isRecovering,
            ),
            _ => (0.0, false, false, false),
        };
        return SnapshotPlayer(
            id: id,
            position: Offset(x.toDouble(), y.toDouble()),
            facing: facing,
            isAlive: isAlive,
            health: health,
            bombCapacity: bombCapacity,
            explosionRange: explosionRange,
            speed: speed.toDouble(),
            shieldTime: shieldTime,
            canKick: canKick,
            isSick: isSick,
            isRecovering: isRecovering,
        );
    }
    return null;
}

SnapshotBomb? _decodeBomb(Object? json) {
    return switch (json) {
        [final int id, final int ownerId, final num x, final num y, final num remainingTime] => SnapshotBomb(
            id: id,
            ownerId: ownerId,
            position: Offset(x.toDouble(), y.toDouble()),
            remainingTime: remainingTime.toDouble(),
        ),
        _ => null,
    };
}

SnapshotFlame? _decodeFlame(Object? json) {
    return switch (json) {
        [final int row, final int column, final num remainingTime] =>
            SnapshotFlame(row: row, column: column, remainingTime: remainingTime.toDouble()),
        _ => null,
    };
}

SnapshotFallingBlock? _decodeFallingBlock(Object? json) {
    return switch (json) {
        [final int row, final int column, final num remainingTime] =>
            SnapshotFallingBlock(row: row, column: column, remainingTime: remainingTime.toDouble()),
        _ => null,
    };
}

SnapshotBonus? _decodeBonus(Object? json) {
    return switch (json) {
        [final int id, final int row, final int column, final String kindName] =>
            switch (BonusKind.values.asNameMap()[kindName]) {
                final BonusKind kind => SnapshotBonus(id: id, row: row, column: column, kind: kind),
                null => null,
            },
        _ => null,
    };
}
