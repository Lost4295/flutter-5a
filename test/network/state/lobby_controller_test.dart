import 'dart:math';

import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/connection/server_connection.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:bomberman_multiplayer/network/state/lobby_controller.dart';
import 'package:bomberman_multiplayer/network/state/lobby_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'network_test_harness.dart';

Future<NetworkTestHarness> connectedHarness({Map<String, Object?>? room}) async {
    final harness = NetworkTestHarness();
    harness.container.listen(lobbyProvider, (_, _) {});
    await harness.connect(room: room);
    return harness;
}

LobbyState lobbyOf(NetworkTestHarness harness) => harness.container.read(lobbyProvider);

LobbyController controllerOf(NetworkTestHarness harness) => harness.container.read(lobbyProvider.notifier);

void main() {
    group('normalizeRoomCode', () {
        test('accepts 4 letters in any case', () {
            expect(normalizeRoomCode(' abcd '), 'ABCD');
        });

        test('rejects anything else', () {
            expect(normalizeRoomCode('ABC'), isNull);
            expect(normalizeRoomCode('AB1D'), isNull);
            expect(normalizeRoomCode('ABCDE'), isNull);
        });
    });

    group('actions', () {
        test('create sends create_room', () async {
            final harness = await connectedHarness();

            expect(controllerOf(harness).createRoom(), isTrue);

            expect(harness.transport.sentTypes.last, 'create_room');
        });

        test('join sends a normalized code', () async {
            final harness = await connectedHarness();

            expect(controllerOf(harness).joinRoom(' abcd'), isTrue);

            expect(harness.transport.sentMessages.last, {'t': 'join_room', 'code': 'ABCD'});
        });

        test('join refuses an invalid code without sending anything', () async {
            final harness = await connectedHarness();
            final sentBefore = harness.transport.sent.length;

            expect(controllerOf(harness).joinRoom('AB'), isFalse);

            expect(harness.transport.sent, hasLength(sentBefore));
        });

        test('start sends the given seed', () async {
            final harness = await connectedHarness();

            expect(controllerOf(harness).startGame(123), isTrue);

            expect(harness.transport.sentMessages.last, {'t': 'start_game', 'seed': 123});
        });

        test('start draws a seed from the random provider', () async {
            final harness = NetworkTestHarness(overrides: [randomProvider.overrideWithValue(Random(7))]);
            harness.container.listen(lobbyProvider, (_, _) {});
            await harness.connect();

            controllerOf(harness).startGame();

            expect(harness.transport.sentMessages.last['seed'], Random(7).nextInt(0x7fffffff));
        });

        test('actions are refused while disconnected', () async {
            final harness = NetworkTestHarness();
            await harness.loadConfig();
            harness.container.read(lobbyProvider);

            expect(controllerOf(harness).createRoom(), isFalse);
        });

        test('leave forgets the room at once', () async {
            final harness = await connectedHarness();
            await harness.receive({'t': 'room_state', ...roomJson()});

            controllerOf(harness).leaveRoom();

            expect(lobbyOf(harness).room, isNull);
            expect(harness.transport.sentTypes.last, 'leave_room');
        });
    });

    group('room updates', () {
        test('shows the room sent by the server', () async {
            final harness = await connectedHarness();

            await harness.receive({'t': 'room_state', ...roomJson()});

            expect(lobbyOf(harness).room?.code, 'ABCD');
            expect(lobbyOf(harness).isHost, isTrue);
        });

        test('can start only as host with every guest ready', () async {
            final harness = await connectedHarness();

            await harness.receive({
                't': 'room_state',
                ...roomJson(players: [playerJson(0, 'Brice'), playerJson(1, 'Bob')]),
            });
            expect(lobbyOf(harness).canStart, isFalse);

            await harness.receive({
                't': 'room_state',
                ...roomJson(players: [playerJson(0, 'Brice'), playerJson(1, 'Bob', ready: true)]),
            });
            expect(lobbyOf(harness).canStart, isTrue);
        });

        test('a guest can never start', () async {
            final harness = await connectedHarness();

            await harness.receive({
                't': 'room_state',
                ...roomJson(yourSlot: 1, players: [playerJson(0, 'Alice'), playerJson(1, 'Brice', ready: true)]),
            });

            expect(lobbyOf(harness).isHost, isFalse);
            expect(lobbyOf(harness).canStart, isFalse);
        });

        test('gets the room back from the welcome after a reconnection', () async {
            final harness = await connectedHarness(room: roomJson(yourSlot: 0));

            expect(lobbyOf(harness).room?.code, 'ABCD');
        });

        test('reports a lost room when the welcome comes back without it', () async {
            final harness = await connectedHarness();
            await harness.receive({'t': 'room_state', ...roomJson()});

            await harness.receive({'t': 'welcome', 'clientId': testClientId, 'room': null});

            expect(lobbyOf(harness).room, isNull);
            expect(lobbyOf(harness).notice, isA<RoomLost>());
        });
    });

    group('game lifecycle', () {
        Future<NetworkTestHarness> inGame({int yourSlot = 0}) async {
            final harness = await connectedHarness();
            await harness.receive({
                't': 'room_state',
                ...roomJson(
                    yourSlot: yourSlot,
                    players: [playerJson(0, 'Brice'), playerJson(1, 'Bob', ready: true)],
                ),
            });
            await harness.receive({'t': 'game_started', 'seed': 42, 'slots': [0, 1]});
            await harness.receive({
                't': 'room_state',
                ...roomJson(
                    yourSlot: yourSlot,
                    status: 'playing',
                    players: [playerJson(0, 'Brice'), playerJson(1, 'Bob', ready: true)],
                ),
            });
            return harness;
        }

        test('keeps the game started by the server', () async {
            final harness = await inGame();

            final game = lobbyOf(harness).game;
            expect(game?.seed, 42);
            expect(game?.slots, [0, 1]);
            expect(game?.mySlot, 0);
            expect(game?.isHost, isTrue);
        });

        test('knows when this client is a guest', () async {
            final harness = await inGame(yourSlot: 1);

            expect(lobbyOf(harness).game?.isHost, isFalse);
            expect(lobbyOf(harness).game?.mySlot, 1);
        });

        test('ends the game and reports the result, kept after the next room update', () async {
            final harness = await inGame(yourSlot: 1);

            await harness.receive({'t': 'game_over', 'winnerSlot': 1});
            await harness.receive({'t': 'room_state', ...roomJson(yourSlot: 1)});

            final state = lobbyOf(harness);
            expect(state.game, isNull);
            expect(state.room?.status, RoomStatus.lobby);
            expect(
                state.notice,
                isA<GameFinished>().having((n) => n.youWon, 'youWon', isTrue),
            );
        });

        test('clears a notice once shown', () async {
            final harness = await inGame();
            await harness.receive({'t': 'game_over', 'winnerSlot': null});

            controllerOf(harness).clearNotice();

            expect(lobbyOf(harness).notice, isNull);
            expect(lobbyOf(harness).room, isNotNull);
        });
    });

    group('errors and disconnections', () {
        test('reports a refusal and keeps the room', () async {
            final harness = await connectedHarness();
            await harness.receive({'t': 'room_state', ...roomJson()});

            await harness.receive({'t': 'error', 'code': 'NOT_READY', 'message': 'Every player must be ready'});

            expect(
                lobbyOf(harness).notice,
                isA<ServerRefused>().having((n) => n.code, 'code', ServerErrorCode.notReady),
            );
            expect(lobbyOf(harness).room, isNotNull);
        });

        test('forgets the room when the server closes it', () async {
            final harness = await connectedHarness();
            await harness.receive({'t': 'room_state', ...roomJson(yourSlot: 1)});

            await harness.receive({'t': 'error', 'code': 'ROOM_CLOSED', 'message': 'The room has been closed'});

            expect(lobbyOf(harness).room, isNull);
            expect(lobbyOf(harness).notice, isA<ServerRefused>());
        });

        test('keeps the room while reconnecting', () async {
            final harness = await connectedHarness();
            await harness.receive({'t': 'room_state', ...roomJson()});

            harness.transport.closeFromServer(1006);
            await settle();

            expect(harness.connection.status, isA<WaitingToReconnect>());
            expect(lobbyOf(harness).room, isNotNull);
        });

        test('forgets the room when the connection stops', () async {
            final harness = await connectedHarness();
            await harness.receive({'t': 'room_state', ...roomJson()});

            harness.transport.closeFromServer(closeCodeReplaced);
            await settle();

            expect(lobbyOf(harness).room, isNull);
            expect(
                lobbyOf(harness).notice,
                isA<ConnectionLost>().having((n) => n.reason, 'reason', StopReason.replaced),
            );
        });
    });

    group('coming back after a disconnection', () {
        final players = [playerJson(0, 'Alice'), playerJson(1, 'Brice', ready: true)];

        test('rejoins a running game as a guest after a restart', () async {
            final harness = await connectedHarness(room: roomJson(yourSlot: 1, status: 'playing', players: players));

            final game = lobbyOf(harness).game;
            expect(game, isNotNull);
            expect(game!.rejoined, isTrue);
            expect(game.isHost, isFalse);
            expect(game.mySlot, 1);
            expect(game.slots, [0, 1]);
        });

        test('leaves a running game it can no longer host after a restart', () async {
            final harness = await connectedHarness(room: roomJson(status: 'playing', players: players));

            expect(harness.transport.sentTypes.last, 'leave_room');
            expect(lobbyOf(harness).room, isNull);
            expect(lobbyOf(harness).game, isNull);
            expect(lobbyOf(harness).notice, isA<GameNotResumed>());
        });

        test('keeps its own game when the welcome says it is still running', () async {
            final harness = await connectedHarness();
            await harness.receive({'t': 'room_state', ...roomJson(players: players)});
            await harness.receive({'t': 'game_started', 'seed': 42, 'slots': [0, 1]});
            final game = lobbyOf(harness).game;

            await harness.receive({
                't': 'welcome',
                'clientId': testClientId,
                'room': roomJson(status: 'playing', players: players),
            });

            expect(lobbyOf(harness).game, same(game));
            expect(harness.transport.sentTypes, isNot(contains('leave_room')));
        });

        test('reports a game that ended while away', () async {
            final harness = await connectedHarness();
            await harness.receive({'t': 'room_state', ...roomJson(yourSlot: 1, players: players)});
            await harness.receive({'t': 'game_started', 'seed': 42, 'slots': [0, 1]});

            await harness.receive({'t': 'welcome', 'clientId': testClientId, 'room': roomJson(yourSlot: 1, players: players)});

            expect(lobbyOf(harness).game, isNull);
            expect(lobbyOf(harness).room, isNotNull);
            expect(lobbyOf(harness).notice, isA<GameEndedWhileAway>());
        });

        test('retries at once when the app comes back while waiting to reconnect', () async {
            final harness = await connectedHarness();
            harness.transport.closeFromServer(1006);
            await settle();
            expect(harness.connection.status, isA<WaitingToReconnect>());

            controllerOf(harness).resume();

            expect(harness.transports.created, hasLength(2));
            expect(harness.connection.status, isA<Connecting>());
        });

        test('does not take the place back from another device', () async {
            final harness = await connectedHarness();
            harness.transport.closeFromServer(closeCodeReplaced);
            await settle();

            controllerOf(harness).resume();

            expect(harness.transports.created, hasLength(1));
        });

        test('does nothing when the connection is fine', () async {
            final harness = await connectedHarness();

            controllerOf(harness).resume();

            expect(harness.transports.created, hasLength(1));
            expect(harness.connection.isConnected, isTrue);
        });
    });
}
