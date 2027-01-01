import 'dart:async';
import 'dart:convert';

import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/network/connection/server_connection.dart';
import 'package:bomberman_multiplayer/network/game/host_session.dart';
import 'package:bomberman_multiplayer/network/game/snapshot_codec.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../connection/fake_transport.dart';

const dt = GameConstants.fixedDeltaTime;

final class HostHarness {
    HostHarness(this.async, {bool loading = false}) : loading = loading ? Completer<GameSimulation>() : null {
        connection = ServerConnection(
            url: Uri.parse('ws://test'),
            hello: () => const Hello(clientId: 'host', name: 'Host'),
            transportFactory: transports.call,
            now: () => async.elapsed.inMilliseconds,
        );
        connection.connect();
        async.flushMicrotasks();
        transports.last.open();
        async.flushMicrotasks();
        transports.last.welcome('host');
        async.flushMicrotasks();

        simulation = FakeGameSimulation(
            const GameSetup(
                seed: 1,
                players: [PlayerSlot(playerId: 0, spawnIndex: 0), PlayerSlot(playerId: 1, spawnIndex: 1)],
            ),
            crateDensity: 0,
        );
        final loading = this.loading;
        session = loading == null
            ? HostSession(connection: connection, simulation: simulation, localPlayerId: 0)
            : HostSession.loading(connection: connection, simulation: loading.future, localPlayerId: 0);
        session.events.listen(localEvents.add);
    }

    final FakeAsync async;
    final Completer<GameSimulation>? loading;
    final transports = FakeTransportFactory();
    late final ServerConnection connection;
    late final FakeGameSimulation simulation;
    late final HostSession session;
    final localEvents = <GameEvent>[];

    FakeTransport get transport => transports.last;

    List<Map<String, Object?>> get snapshots {
        return transport.sentMessages.where((message) => message['t'] == 'snapshot').toList();
    }

    List<Map<String, Object?>> get gameOvers {
        return transport.sentMessages.where((message) => message['t'] == 'game_over').toList();
    }

    void advanceSteps(int steps) {
        for (var i = 0; i < steps; i++) {
            session.advance(dt);
        }
        async.flushMicrotasks();
    }

    void receive(Map<String, Object?> message) {
        transport.receive(message);
        async.flushMicrotasks();
    }

    void dropConnection() {
        transport.closeFromServer(1006);
        async.flushMicrotasks();
    }

    void reconnect({String status = 'playing'}) {
        async.elapse(const Duration(milliseconds: 500));
        async.flushMicrotasks();
        transport.open();
        async.flushMicrotasks();
        transport.receive({
            't': 'welcome',
            'clientId': 'host',
            'room': {...room(players: [player(0), player(1)]), 'status': status}..remove('t'),
        });
        async.flushMicrotasks();
    }

    Map<String, Object?> room({required List<Map<String, Object?>> players}) {
        return {
            't': 'room_state',
            'code': 'ABCD',
            'hostSlot': 0,
            'status': 'playing',
            'yourSlot': 0,
            'players': players,
        };
    }
}

void withHost(void Function(HostHarness harness) body, {bool loading = false}) {
    fakeAsync((async) {
        final harness = HostHarness(async, loading: loading);
        body(harness);
        harness.session.dispose();
        harness.connection.close();
        async.flushMicrotasks();
    });
}

Map<String, Object?> player(int slot, {bool connected = true}) {
    return {'slot': slot, 'name': 'P$slot', 'ready': true, 'connected': connected};
}

void main() {
    group('fixed time step', () {
        test('runs one engine step per 1/60 s, whatever the frame rate', () {
            withHost((h) {
                for (var i = 0; i < 10; i++) {
                    h.session.advance(1 / 30);
                }

                expect(h.session.view.tick, 20);
            });
        });

        test('keeps the leftover time for the next frame', () {
            withHost((h) {
                h.session.advance(dt * 0.6);
                expect(h.session.view.tick, 0);

                h.session.advance(dt * 0.6);
                expect(h.session.view.tick, 1);
            });
        });

        test('never runs more than a quarter of a second at once', () {
            withHost((h) {
                h.session.advance(5);

                expect(h.session.view.tick, lessThanOrEqualTo((0.25 / dt).ceil()));
            });
        });
    });

    group('render view', () {
        test('moves the players between two engine steps', () {
            withHost((h) {
                h.session.sendCommand(const MoveCommand(Direction.down));
                h.session.advance(dt * 1.5);
                final rendered = h.session.renderView.players.first.position.dy;
                expect(rendered, greaterThan(1.5));
                expect(rendered, lessThan(h.session.view.players.first.position.dy));

                h.session.advance(dt * 0.25);
                expect(h.session.view.tick, 1);
                expect(h.session.renderView.players.first.position.dy, greaterThan(rendered));
            });
        });
    });

    group('snapshots', () {
        test('sends one snapshot every 3 steps', () {
            withHost((h) {
                h.advanceSteps(9);

                expect(h.snapshots.map((s) => s['tick']), [3, 6, 9]);
            });
        });

        test('sends snapshots the guests can decode', () {
            withHost((h) {
                h.advanceSteps(3);

                final decoded = decodeSnapshot(h.snapshots.single);
                expect(decoded?.view.players, hasLength(2));
            });
        });

        test('carries every event that happened since the previous snapshot', () {
            withHost((h) {
                h.advanceSteps(1);
                h.session.sendCommand(const PlaceBombCommand());
                h.advanceSteps(2);

                expect(h.snapshots.single['e'], [
                    ['placed', 0, 0],
                ]);

                h.advanceSteps(3);
                expect(h.snapshots.last['e'], isEmpty);
            });
        });
    });

    group('commands', () {
        test('applies the host commands directly to the engine', () {
            withHost((h) {
                h.session.sendCommand(const MoveCommand(Direction.down));
                h.advanceSteps(30);

                expect(h.session.view.players.first.position.dy, greaterThan(1.5));
                expect(h.transport.sentTypes, isNot(contains('input')));
            });
        });

        test('applies the inputs relayed by the server to the right player', () {
            withHost((h) {
                h.receive({
                    't': 'input',
                    'slot': 1,
                    'seq': 0,
                    'cmd': {'k': 'move', 'd': 'left'},
                });
                h.advanceSteps(30);

                final guest = h.session.view.players.firstWhere((p) => p.id == 1);
                expect(guest.position.dx, lessThan(13.5));
                expect(guest.facing, Direction.left);
            });
        });

        test('shares the engine events with the local screen', () {
            withHost((h) {
                h.session.sendCommand(const PlaceBombCommand());
                h.advanceSteps(1);

                expect(h.localEvents.single, isA<BombPlaced>());
            });
        });
    });

    group('players leaving', () {
        test('stops a guest who left the room', () {
            withHost((h) {
                h.receive({
                    't': 'input',
                    'slot': 1,
                    'seq': 0,
                    'cmd': {'k': 'move', 'd': 'left'},
                });
                h.advanceSteps(5);

                h.receive(h.room(players: [player(0)]));
                h.advanceSteps(120);

                final guest = h.session.view.players.firstWhere((p) => p.id == 1);
                expect(guest.position, const Offset(12.5, 1.5));
            });
        });

        test('stops a guest marked offline', () {
            withHost((h) {
                h.receive({
                    't': 'input',
                    'slot': 1,
                    'seq': 0,
                    'cmd': {'k': 'move', 'd': 'left'},
                });
                h.advanceSteps(5);

                h.receive(h.room(players: [player(0), player(1, connected: false)]));
                h.advanceSteps(120);

                final guest = h.session.view.players.firstWhere((p) => p.id == 1);
                expect(guest.position, const Offset(12.5, 1.5));
            });
        });
    });

    group('end of the game', () {
        void blowUpHost(HostHarness h) {
            h.session.sendCommand(const PlaceBombCommand());
            h.advanceSteps((GameConstants.bombExplosionDelay / dt).round() + 2);
        }

        test('sends a last snapshot then game_over with the winner', () {
            withHost((h) {
                blowUpHost(h);

                final last = h.snapshots.last;
                expect(last['over'], isTrue);
                expect(last['winner'], 1);
                expect(
                    (last['e']! as List).map((e) => (e as List).first),
                    containsAll(['exploded', 'eliminated', 'ended']),
                );
                expect(h.gameOvers.single, {'t': 'game_over', 'winnerSlot': 1});
                expect(h.transport.sentTypes.last, 'game_over');
                expect(h.session.isOver, isTrue);
            });
        });

        test('stops the engine and the snapshots once the game is over', () {
            withHost((h) {
                blowUpHost(h);
                final sent = h.transport.sent.length;
                final tick = h.session.view.tick;

                h.advanceSteps(60);
                h.session.sendCommand(const MoveCommand(Direction.down));

                expect(h.transport.sent, hasLength(sent));
                expect(h.session.view.tick, tick);
            });
        });
    });

    group('pause', () {
        test('sends a paused snapshot at once', () {
            withHost((h) {
                h.advanceSteps(6);
                final before = h.snapshots.length;

                h.session.setPaused(true);

                expect(h.session.isPaused, isTrue);
                expect(h.snapshots, hasLength(before + 1));
                expect(h.snapshots.last['pause'], isTrue);
            });
        });

        test('stops the game while it is paused', () {
            withHost((h) {
                h.advanceSteps(6);
                h.session.setPaused(true);
                final tick = h.simulation.view.tick;

                h.advanceSteps(120);

                expect(h.simulation.view.tick, tick);
            });
        });

        test('keeps telling the guests the game is paused, four times a second', () {
            withHost((h) {
                h.session.setPaused(true);
                final before = h.snapshots.length;

                h.advanceSteps(60);

                expect(h.snapshots.length - before, 4);
                expect(h.snapshots.skip(before).every((snapshot) => snapshot['pause'] == true), isTrue);
                expect(h.snapshots.skip(before).map((snapshot) => snapshot['tick']).toSet(), hasLength(1));
            });
        });

        test('ignores the bombs placed during the pause', () {
            withHost((h) {
                h.session.setPaused(true);
                h.session.sendCommand(const PlaceBombCommand());
                h.receive({'t': 'input', 'slot': 1, 'seq': 1, 'cmd': {'k': 'bomb'}});

                h.session.setPaused(false);
                h.advanceSteps(3);

                expect(h.simulation.view.bombs, isEmpty);
            });
        });

        test('keeps the direction held during the pause', () {
            withHost((h) {
                h.session.setPaused(true);
                h.session.sendCommand(const MoveCommand(Direction.down));
                final start = h.simulation.view.players.first.position;

                h.session.setPaused(false);
                h.advanceSteps(30);

                expect(h.simulation.view.players.first.position.dy, greaterThan(start.dy));
            });
        });

        test('plays again and drops the pause from the snapshots once resumed', () {
            withHost((h) {
                h.session.setPaused(true);
                final tick = h.simulation.view.tick;

                h.session.setPaused(false);
                h.advanceSteps(3);

                expect(h.session.isPaused, isFalse);
                expect(h.simulation.view.tick, tick + 3);
                expect(h.snapshots.last.containsKey('pause'), isFalse);
            });
        });

        test('cannot pause a game that is still loading', () {
            withHost((h) {
                expect(h.session.canPause, isFalse);

                h.session.setPaused(true);

                expect(h.session.isPaused, isFalse);
            }, loading: true);
        });
    });

    group('while the simulation loads', () {
        void finishLoading(HostHarness h) {
            h.loading!.complete(h.simulation);
            h.async.flushMicrotasks();
        }

        test('is not ready and does not play', () {
            withHost((h) {
                expect(h.session.isReady, isFalse);
                expect(() => h.session.view, throwsStateError);

                h.advanceSteps(30);

                expect(h.snapshots, isEmpty);
                expect(h.simulation.view.tick, 0);
            }, loading: true);
        });

        test('starts as soon as the simulation is ready', () {
            withHost((h) {
                finishLoading(h);

                h.advanceSteps(3);

                expect(h.session.isReady, isTrue);
                expect(h.session.view, same(h.simulation.view));
                expect(h.snapshots, hasLength(1));
            }, loading: true);
        });

        test('keeps the commands sent meanwhile', () {
            withHost((h) {
                h.session.sendCommand(const MoveCommand(Direction.down));
                h.receive({'t': 'input', 'slot': 1, 'seq': 1, 'cmd': {'k': 'move', 'd': 'down'}});
                final start = [for (final player in h.simulation.view.players) player.position];

                finishLoading(h);
                h.advanceSteps(30);

                final now = [for (final player in h.simulation.view.players) player.position];
                expect(now[0].dy, greaterThan(start[0].dy));
                expect(now[1].dy, greaterThan(start[1].dy));
            }, loading: true);
        });

        test('stops a player who left while it was loading', () {
            withHost((h) {
                h.receive({'t': 'input', 'slot': 1, 'seq': 1, 'cmd': {'k': 'move', 'd': 'down'}});
                h.receive(h.room(players: [player(0), player(1, connected: false)]));

                finishLoading(h);
                final start = h.simulation.view.players.last.position;
                h.advanceSteps(30);

                expect(h.simulation.view.players.last.position, start);
            }, loading: true);
        });

        test('ignores a simulation that arrives after it was closed', () {
            withHost((h) {
                h.session.dispose();
                finishLoading(h);

                expect(h.session.isReady, isFalse);
            }, loading: true);
        });
    });

    group('connection lost', () {
        void blowUpHost(HostHarness h) {
            h.session.sendCommand(const PlaceBombCommand());
            h.advanceSteps((GameConstants.bombExplosionDelay / dt).round() + 2);
        }

        test('pauses the game while the host is disconnected', () {
            withHost((h) {
                h.advanceSteps(6);
                final tick = h.session.view.tick;

                h.dropConnection();
                h.advanceSteps(120);

                expect(h.session.view.tick, tick);
                expect(h.session.isWaiting, isTrue);
            });
        });

        test('goes on from the same moment once reconnected', () {
            withHost((h) {
                h.advanceSteps(6);
                final tick = h.session.view.tick;
                h.dropConnection();
                h.advanceSteps(120);

                h.reconnect();
                h.advanceSteps(3);

                expect(h.session.isWaiting, isFalse);
                expect(h.session.view.tick, tick + 3);
                expect(h.snapshots, hasLength(1));
            });
        });

        test('sends game_over again when it was lost with the connection', () {
            withHost((h) {
                blowUpHost(h);
                h.dropConnection();

                h.reconnect();

                expect(h.transport.sentTypes, ['hello', 'game_over']);
                expect(h.gameOvers.single, {'t': 'game_over', 'winnerSlot': 1});
            });
        });

        test('does not send game_over again when the server already ended the game', () {
            withHost((h) {
                blowUpHost(h);
                h.dropConnection();

                h.reconnect(status: 'lobby');

                expect(h.transport.sentTypes, ['hello']);
            });
        });
    });

    test('ignores the server once disposed', () {
        withHost((h) {
            h.session.dispose();
            h.async.flushMicrotasks();

            h.receive({
                't': 'input',
                'slot': 1,
                'seq': 0,
                'cmd': {'k': 'move', 'd': 'left'},
            });
            h.simulation.step(0.5);

            expect(h.session.view.players.firstWhere((p) => p.id == 1).position, const Offset(13.5, 1.5));
        });
    });

    test('the snapshot bytes stay readable as JSON', () {
        withHost((h) {
            h.advanceSteps(3);

            expect(() => jsonDecode(h.transport.sent.last), returnsNormally);
        });
    });
}
