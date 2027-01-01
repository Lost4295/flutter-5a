import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/network/connection/server_connection.dart';
import 'package:bomberman_multiplayer/network/game/guest_session.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../connection/fake_transport.dart';

const dt = GameConstants.fixedDeltaTime;

final grid = List.filled(13, '#' * 15).join('\n');

Map<String, Object?> snapshot(
    int tick, {
    double hostX = 1.5,
    double guestX = 13.5,
    List<List<Object?>> bombs = const [],
    List<List<Object?>> events = const [],
    bool over = false,
    int? winner,
    bool paused = false,
}) {
    return {
        't': 'snapshot',
        'tick': tick,
        'grid': grid,
        'p': [
            [0, hostX, 1.5, 'right', true, 1, 1, 2, 3.0],
            [1, guestX, 1.5, 'left', true, 1, 1, 2, 3.0],
        ],
        'b': bombs,
        'f': const [],
        'o': const [],
        'e': events,
        'over': over,
        'winner': winner,
        if (paused) 'pause': true,
    };
}

final class GuestHarness {
    GuestHarness(this.async) {
        connection = ServerConnection(
            url: Uri.parse('ws://test'),
            hello: () => const Hello(clientId: 'guest', name: 'Guest'),
            transportFactory: transports.call,
            now: () => async.elapsed.inMilliseconds,
        );
        connection.connect();
        async.flushMicrotasks();
        transports.last.open();
        async.flushMicrotasks();
        transports.last.welcome('guest');
        async.flushMicrotasks();

        session = GuestSession(connection: connection, localPlayerId: 1);
        session.events.listen(events.add);
    }

    final FakeAsync async;
    final transports = FakeTransportFactory();
    late final ServerConnection connection;
    late final GuestSession session;
    final events = <GameEvent>[];

    FakeTransport get transport => transports.last;

    List<Map<String, Object?>> get inputs {
        return transport.sentMessages.where((message) => message['t'] == 'input').toList();
    }

    void receive(Map<String, Object?> message) {
        transport.receive(message);
        async.flushMicrotasks();
    }

    void advance(double seconds) {
        session.advance(seconds);
        async.flushMicrotasks();
    }

    void feed(List<int> ticks, Map<String, Object?> Function(int tick) build) {
        for (final tick in ticks) {
            receive(build(tick));
            for (var frame = 0; frame < 3; frame++) {
                advance(dt);
            }
        }
    }

    double xOf(int playerId) => session.view.players.firstWhere((p) => p.id == playerId).position.dx;
}

void withGuest(void Function(GuestHarness harness) body) {
    fakeAsync((async) {
        final harness = GuestHarness(async);
        body(harness);
        harness.session.dispose();
        harness.connection.close();
        async.flushMicrotasks();
    });
}

void main() {
    group('readiness', () {
        test('is not ready before the first snapshot', () {
            withGuest((h) {
                expect(h.session.isReady, isFalse);
                expect(() => h.session.view, throwsStateError);
            });
        });

        test('shows the first snapshot as soon as it arrives', () {
            withGuest((h) {
                h.receive(snapshot(3, hostX: 2));

                expect(h.session.isReady, isTrue);
                expect(h.xOf(0), 2);
                expect(h.session.view.tick, 3);
            });
        });
    });

    group('interpolation', () {
        test('plays the game 100 ms in the past, between two snapshots', () {
            withGuest((h) {
                h.feed([for (var tick = 3; tick <= 30; tick += 3) tick], (tick) => snapshot(tick, hostX: tick / 10));

                expect(h.session.playbackTime, closeTo(30 * dt - 0.1, 0.05));
                expect(h.xOf(0), closeTo(h.session.playbackTime / dt / 10, 1e-6));
            });
        });

        test('moves smoothly between snapshots instead of jumping', () {
            withGuest((h) {
                h.feed([for (var tick = 3; tick <= 30; tick += 3) tick], (tick) => snapshot(tick, hostX: tick / 10));

                final positions = <double>[];
                for (var tick = 33; tick <= 45; tick += 3) {
                    h.receive(snapshot(tick, hostX: tick / 10));
                    for (var frame = 0; frame < 3; frame++) {
                        h.advance(dt);
                        positions.add(h.xOf(0));
                    }
                }

                for (var i = 1; i < positions.length; i++) {
                    expect(positions[i], greaterThan(positions[i - 1]));
                    expect(positions[i] - positions[i - 1], lessThan(0.15));
                }
            });
        });

        test('holds the latest snapshot when no new one arrives', () {
            withGuest((h) {
                h.feed([3, 6, 9], (tick) => snapshot(tick, hostX: tick / 10));

                for (var frame = 0; frame < 60; frame++) {
                    h.advance(dt);
                }

                expect(h.xOf(0), closeTo(0.9, 1e-9));
            });
        });

        test('jumps ahead after a long gap instead of replaying it slowly', () {
            withGuest((h) {
                h.feed([3, 6, 9, 12], (tick) => snapshot(tick));

                h.receive(snapshot(600, hostX: 5));
                h.receive(snapshot(603, hostX: 5));
                h.advance(dt);

                expect(h.session.playbackTime, closeTo(603 * dt - 0.1, 1e-9));
                expect(h.xOf(0), 5);
            });
        });

        test('keeps up with the snapshots over time', () {
            withGuest((h) {
                final ticks = [for (var tick = 3; tick <= 600; tick += 3) tick];

                h.feed(ticks, (tick) => snapshot(tick));

                expect(h.session.playbackTime, closeTo(600 * dt - 0.1, 0.05));
            });
        });

        test('drops bombs that are gone', () {
            withGuest((h) {
                h.feed([3, 6], (tick) => snapshot(tick, bombs: [
                    [7, 0, 2.5, 1.5, 2.0],
                ]));
                expect(h.session.view.bombs, isNotEmpty);

                h.feed([for (var tick = 9; tick <= 30; tick += 3) tick], (tick) => snapshot(tick));

                expect(h.session.view.bombs, isEmpty);
            });
        });

        test('ignores late, duplicate or broken snapshots', () {
            withGuest((h) {
                h.receive(snapshot(6, hostX: 6));
                h.receive(snapshot(3, hostX: 3));
                h.receive(snapshot(6, hostX: 9));
                h.receive({'t': 'snapshot', 'tick': 9});
                h.advance(dt);

                expect(h.xOf(0), 6);
            });
        });

        test('reuses the same view and player objects frame after frame', () {
            withGuest((h) {
                h.receive(snapshot(3));
                final view = h.session.view;
                final player = view.players.first;

                h.feed([6, 9, 12, 15], (tick) => snapshot(tick));

                expect(h.session.view, same(view));
                expect(h.session.view.players.first, same(player));
            });
        });
    });

    group('events', () {
        test('are played when the playback reaches their snapshot, not on arrival', () {
            withGuest((h) {
                h.receive(snapshot(3));
                h.receive(snapshot(6, events: [
                    ['exploded', 4],
                ]));
                h.advance(0);
                expect(h.events, isEmpty);

                h.feed([for (var tick = 9; tick <= 30; tick += 3) tick], (tick) => snapshot(tick));

                expect(h.events.single, isA<BombExploded>().having((e) => e.bombId, 'bombId', 4));
            });
        });

        test('are played only once', () {
            withGuest((h) {
                h.feed([for (var tick = 3; tick <= 60; tick += 3) tick], (tick) {
                    return snapshot(tick, events: tick == 9 ? [['placed', 1, 0]] : const []);
                });

                expect(h.events, hasLength(1));
            });
        });
    });

    group('commands', () {
        test('are sent to the server with an increasing sequence', () {
            withGuest((h) {
                h.session.sendCommand(const MoveCommand(Direction.up));
                h.session.sendCommand(const PlaceBombCommand());
                h.session.sendCommand(const MoveCommand(null));

                expect(h.inputs.map((input) => input['seq']), [0, 1, 2]);
                expect(h.inputs.map((input) => input['cmd']), [
                    {'k': 'move', 'd': 'up'},
                    {'k': 'bomb'},
                    {'k': 'move', 'd': null},
                ]);
            });
        });

        test('do not repeat the same direction', () {
            withGuest((h) {
                h.session.sendCommand(const MoveCommand(Direction.up));
                h.session.sendCommand(const MoveCommand(Direction.up));
                h.session.sendCommand(const PlaceBombCommand());
                h.session.sendCommand(const PlaceBombCommand());

                expect(h.inputs, hasLength(3));
            });
        });

        test('send the held direction again after a reconnection', () {
            withGuest((h) {
                h.session.sendCommand(const MoveCommand(Direction.left));

                h.transport.closeFromServer(1006);
                h.async.flushMicrotasks();
                h.async.elapse(const Duration(milliseconds: 500));
                h.async.flushMicrotasks();
                h.transport.open();
                h.async.flushMicrotasks();
                h.transport.welcome('guest');
                h.async.flushMicrotasks();

                expect(h.inputs.single['cmd'], {'k': 'move', 'd': 'left'});
            });
        });
    });

    group('pause', () {
        test('knows the host paused the game', () {
            withGuest((h) {
                h.feed([3, 6], (tick) => snapshot(tick));
                expect(h.session.isPaused, isFalse);

                h.receive(snapshot(9, paused: true));

                expect(h.session.isPaused, isTrue);
                expect(h.session.canPause, isFalse);
            });
        });

        test('freezes the game while it is paused', () {
            withGuest((h) {
                h.feed([3, 6, 9, 12], (tick) => snapshot(tick, hostX: tick / 10));
                h.receive(snapshot(15, hostX: 1.5, paused: true));
                final time = h.session.playbackTime;

                for (var i = 0; i < 30; i++) {
                    h.advance(dt);
                }

                expect(h.session.playbackTime, time);
            });
        });

        test('does not take a long pause for a silent host', () {
            withGuest((h) {
                h.feed([3, 6], (tick) => snapshot(tick));
                for (var beat = 0; beat < 12; beat++) {
                    h.receive(snapshot(9, paused: true));
                    for (var frame = 0; frame < 15; frame++) {
                        h.advance(dt);
                    }
                }

                expect(h.session.isWaiting, isFalse);
                expect(h.session.isPaused, isTrue);
            });
        });

        test('plays again once the host resumes', () {
            withGuest((h) {
                h.feed([3, 6, 9], (tick) => snapshot(tick, hostX: tick / 10));
                h.receive(snapshot(12, hostX: 1.2, paused: true));
                final time = h.session.playbackTime;

                h.feed([15, 18, 21], (tick) => snapshot(tick, hostX: tick / 10));

                expect(h.session.isPaused, isFalse);
                expect(h.session.playbackTime, greaterThan(time));
            });
        });
    });

    group('waiting for the host', () {
        void frames(GuestHarness h, double seconds) {
            for (var t = 0.0; t < seconds; t += dt) {
                h.advance(dt);
            }
        }

        test('is not waiting while snapshots keep coming', () {
            withGuest((h) {
                h.feed(List.generate(40, (i) => (i + 1) * 3), (tick) => snapshot(tick));

                expect(h.session.isWaiting, isFalse);
            });
        });

        test('waits once no snapshot came for more than a second', () {
            withGuest((h) {
                h.feed([3, 6, 9], (tick) => snapshot(tick));

                frames(h, 0.9);
                expect(h.session.isWaiting, isFalse);
                frames(h, 0.2);
                expect(h.session.isWaiting, isTrue);
                expect(h.session.secondsSinceLastSnapshot, greaterThan(1));
            });
        });

        test('stops waiting as soon as a snapshot arrives', () {
            withGuest((h) {
                h.feed([3, 6, 9], (tick) => snapshot(tick));
                frames(h, 2);

                h.receive(snapshot(12));

                expect(h.session.isWaiting, isFalse);
                expect(h.session.secondsSinceLastSnapshot, 0);
            });
        });

        test('never waits once the game is over', () {
            withGuest((h) {
                h.receive(snapshot(3, over: true, winner: 1));

                frames(h, 3);

                expect(h.session.isWaiting, isFalse);
            });
        });
    });

    test('knows the game is over from the last snapshot', () {
        withGuest((h) {
            h.receive(snapshot(3));
            expect(h.session.isOver, isFalse);

            h.receive(snapshot(6, over: true, winner: 1));

            expect(h.session.isOver, isTrue);
        });
    });
}
