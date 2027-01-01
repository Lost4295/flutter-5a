import 'dart:convert';

import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/models/tile_type.dart';
import 'package:bomberman_multiplayer/network/game/snapshot_codec.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

const dt = GameConstants.fixedDeltaTime;

FakeGameSimulation runningGame() {
    final simulation = FakeGameSimulation(
        GameSetup(
            seed: 5,
            players: [for (var slot = 0; slot < 4; slot++) PlayerSlot(playerId: slot, spawnIndex: slot)],
        ),
    );
    simulation.apply(0, const PlaceBombCommand());
    simulation.apply(0, const MoveCommand(Direction.right));
    simulation.apply(3, const MoveCommand(Direction.up));
    for (var i = 0; i < 20; i++) {
        simulation.step(dt);
    }
    return simulation;
}

Map<String, Object?> asReceived(String encoded) => jsonDecode(encoded) as Map<String, Object?>;

void main() {
    group('encodeSnapshot', () {
        test('writes a snapshot message the client decoder recognizes', () {
            final encoded = encodeSnapshot(runningGame().view, const []);

            expect(ServerMessage.decode(encoded), isA<SnapshotReceived>());
        });

        test('stays small enough for 20 snapshots per second', () {
            final encoded = encodeSnapshot(runningGame().view, const [BombExploded(bombId: 1)]);

            expect(utf8.encode(encoded).length, lessThan(1024));
        });

        test('rounds positions to 3 decimals', () {
            final data = asReceived(encodeSnapshot(runningGame().view, const []));
            final firstPlayer = (data['p']! as List).first as List;
            final x = firstPlayer[1] as num;

            expect((x * 1000).roundToDouble(), x * 1000);
        });

        test('draws the grid with one line per row', () {
            final data = asReceived(encodeSnapshot(runningGame().view, const []));
            final lines = (data['grid']! as String).split('\n');

            expect(lines, hasLength(GameConstants.mapRows));
            expect(lines.first, '#' * GameConstants.mapColumns);
        });
    });

    group('decodeSnapshot', () {
        test('rebuilds the same view as the engine', () {
            final engine = runningGame().view;

            final decoded = decodeSnapshot(asReceived(encodeSnapshot(engine, const [])))!.view;

            expect(decoded.tick, engine.tick);
            expect(decoded.rows, engine.rows);
            expect(decoded.columns, engine.columns);
            for (var row = 0; row < engine.rows; row++) {
                for (var column = 0; column < engine.columns; column++) {
                    expect(decoded.tileAt(row, column), engine.tileAt(row, column), reason: '($row, $column)');
                }
            }
            expect(decoded.players, hasLength(engine.players.length));
            for (var i = 0; i < engine.players.length; i++) {
                final expected = engine.players[i];
                final actual = decoded.players[i];
                expect(actual.id, expected.id);
                expect(actual.position.dx, closeTo(expected.position.dx, 0.001));
                expect(actual.position.dy, closeTo(expected.position.dy, 0.001));
                expect(actual.facing, expected.facing);
                expect(actual.isAlive, expected.isAlive);
                expect(actual.health, expected.health);
                expect(actual.bombCapacity, expected.bombCapacity);
                expect(actual.explosionRange, expected.explosionRange);
                expect(actual.speed, expected.speed);
            }
            expect(decoded.bombs.single.ownerId, 0);
            expect(decoded.bombs.single.remainingTime, closeTo(engine.bombs.single.remainingTime, 0.001));
            expect(decoded.isOver, isFalse);
            expect(decoded.winnerId, isNull);
        });

        test('keeps flames and the end of the match', () {
            final simulation = FakeGameSimulation(
                const GameSetup(
                    seed: 1,
                    players: [PlayerSlot(playerId: 0, spawnIndex: 0), PlayerSlot(playerId: 1, spawnIndex: 1)],
                ),
                crateDensity: 0,
            );
            simulation.apply(0, const PlaceBombCommand());
            final steps = (GameConstants.bombExplosionDelay / dt).round() + 1;
            for (var i = 0; i < steps; i++) {
                simulation.step(dt);
            }

            final decoded = decodeSnapshot(asReceived(encodeSnapshot(simulation.view, const [])))!.view;

            expect(decoded.flames, hasLength(simulation.view.flames.length));
            expect(decoded.flames, isNotEmpty);
            expect(decoded.isOver, isTrue);
            expect(decoded.winnerId, 1);
        });

        test('brings back every kind of event', () {
            const events = <GameEvent>[
                BombPlaced(playerId: 1, bombId: 4),
                BombExploded(bombId: 4),
                PlayerHit(playerId: 2, remainingHealth: 1),
                PlayerEliminated(playerId: 2),
                BonusCollected(playerId: 1, kind: BonusKind.speedUp),
                MatchEnded(winnerId: null),
            ];

            final decoded = decodeSnapshot(asReceived(encodeSnapshot(runningGame().view, events)))!.events;

            expect(decoded, [
                isA<BombPlaced>().having((e) => e.playerId, 'playerId', 1).having((e) => e.bombId, 'bombId', 4),
                isA<BombExploded>().having((e) => e.bombId, 'bombId', 4),
                isA<PlayerHit>().having((e) => e.remainingHealth, 'remainingHealth', 1),
                isA<PlayerEliminated>().having((e) => e.playerId, 'playerId', 2),
                isA<BonusCollected>().having((e) => e.kind, 'kind', BonusKind.speedUp),
                isA<MatchEnded>().having((e) => e.winnerId, 'winnerId', isNull),
            ]);
        });

        test('reads bonuses', () {
            final data = asReceived(encodeSnapshot(runningGame().view, const []))
                ..['o'] = [
                    [9, 3, 5, 'flameUp'],
                ];

            final bonus = decodeSnapshot(data)!.view.bonuses.single;

            expect((bonus.id, bonus.row, bonus.column, bonus.kind), (9, 3, 5, BonusKind.flameUp));
        });

        test('reads the effects of the bonuses, absent from older snapshots', () {
            final data = asReceived(encodeSnapshot(runningGame().view, const []))
                ..['p'] = [
                    [0, 1.5, 1.5, 'down', true, 1, 1, 2, 3, 4.5, true, true, true],
                    [1, 1.5, 1.5, 'down', true, 1, 1, 2, 3],
                ];

            final [first, second] = decodeSnapshot(data)!.view.players;

            expect((first.shieldTime, first.canKick, first.isSick, first.isRecovering), (4.5, true, true, true));
            expect((second.shieldTime, second.canKick, second.isSick, second.isRecovering), (0.0, false, false, false));
        });

        test('reads falling blocks, absent from older snapshots', () {
            Map<String, Object?> valid() => asReceived(encodeSnapshot(runningGame().view, const []));

            final block = decodeSnapshot(valid()..['z'] = [[1, 2, 0.5]])!.view.fallingBlocks.single;
            expect((block.row, block.column, block.remainingTime), (1, 2, 0.5));
            expect(decodeSnapshot(valid()..remove('z'))!.view.fallingBlocks, isEmpty);
        });

        test('accepts whole numbers where decimals are expected', () {
            final data = asReceived(encodeSnapshot(runningGame().view, const []))
                ..['p'] = [
                    [0, 2, 1, 'down', true, 1, 1, 2, 3],
                ];

            final player = decodeSnapshot(data)!.view.players.single;

            expect(player.position.dx, 2.0);
            expect(player.speed, 3.0);
        });

        test('ignores unknown fields and unknown events', () {
            final data = asReceived(encodeSnapshot(runningGame().view, const []))
                ..['futureField'] = {'anything': true}
                ..['e'] = [
                    ['teleported', 1],
                    ['exploded', 2],
                ];

            final decoded = decodeSnapshot(data)!;

            expect(decoded.events.single, isA<BombExploded>());
        });

        test('returns null for a missing field or a malformed entry', () {
            Map<String, Object?> valid() => asReceived(encodeSnapshot(runningGame().view, const []));

            expect(decodeSnapshot(valid()..remove('grid')), isNull);
            expect(decodeSnapshot(valid()..['tick'] = 'soon'), isNull);
            expect(decodeSnapshot(valid()..['grid'] = '###\n##'), isNull);
            expect(
                decodeSnapshot(valid()..['p'] = [
                    [0, 1.5, 1.5, 'diagonal', true, 1, 1, 2, 3],
                ]),
                isNull,
            );
            expect(
                decodeSnapshot(valid()..['b'] = [
                    [1, 0, 1.5],
                ]),
                isNull,
            );
        });

        test('reads an empty tile for any unknown grid character', () {
            final data = asReceived(encodeSnapshot(runningGame().view, const []));
            final lines = (data['grid']! as String).split('\n');
            lines[1] = '#?${lines[1].substring(2)}';
            data['grid'] = lines.join('\n');

            expect(decodeSnapshot(data)!.view.tileAt(1, 1), TileType.empty);
        });
    });

    group('pause', () {
        test('says when the game is paused', () {
            final json = jsonDecode(encodeSnapshot(runningGame().view, const [], paused: true)) as Map<String, Object?>;

            expect(decodeSnapshot(json)!.paused, isTrue);
        });

        test('leaves the pause out of a running game', () {
            final json = jsonDecode(encodeSnapshot(runningGame().view, const [])) as Map<String, Object?>;

            expect(json.containsKey('pause'), isFalse);
            expect(decodeSnapshot(json)!.paused, isFalse);
        });
    });
}
