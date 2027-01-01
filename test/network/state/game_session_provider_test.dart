import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/game_simulation_provider.dart';
import 'package:bomberman_multiplayer/network/game/guest_session.dart';
import 'package:bomberman_multiplayer/network/game/host_session.dart';
import 'package:bomberman_multiplayer/network/state/game_session_provider.dart';
import 'package:bomberman_multiplayer/network/state/lobby_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'network_test_harness.dart';

Future<NetworkTestHarness> inGame({required int yourSlot, List<GameSetup>? setups}) async {
    final harness = NetworkTestHarness(
        overrides: [
            if (setups != null)
                gameSimulationLoaderProvider.overrideWithValue(
                    loadImmediately((setup) {
                        setups.add(setup);
                        return FakeGameSimulation(setup, crateDensity: 0);
                    }),
                ),
        ],
    );
    harness.container.listen(lobbyProvider, (_, _) {});
    harness.container.listen(gameSessionProvider, (_, _) {});
    await harness.connect();
    final players = [playerJson(0, 'Host'), playerJson(1, 'Guest', ready: true)];
    await harness.receive({'t': 'room_state', ...roomJson(yourSlot: yourSlot, players: players)});
    await harness.receive({'t': 'game_started', 'seed': 42, 'slots': [0, 1]});
    await harness.receive({'t': 'room_state', ...roomJson(yourSlot: yourSlot, status: 'playing', players: players)});
    return harness;
}

void main() {
    test('is null outside of a game', () async {
        final harness = NetworkTestHarness();
        harness.container.listen(gameSessionProvider, (_, _) {});
        await harness.connect();

        expect(harness.container.read(gameSessionProvider), isNull);
    });

    test('runs the engine on the host with the seed and slots of the game', () async {
        final setups = <GameSetup>[];
        final harness = await inGame(yourSlot: 0, setups: setups);

        final session = harness.container.read(gameSessionProvider);

        expect(session, isA<HostSession>());
        expect(session!.localPlayerId, 0);
        expect(setups.single.seed, 42);
        expect(setups.single.players.map((slot) => (slot.playerId, slot.spawnIndex)), [(0, 0), (1, 1)]);
    });

    test('follows the host from a guest', () async {
        final harness = await inGame(yourSlot: 1);

        final session = harness.container.read(gameSessionProvider);

        expect(session, isA<GuestSession>());
        expect(session!.localPlayerId, 1);
    });

    test('follows the host again after the guest app was restarted during a game', () async {
        final harness = NetworkTestHarness();
        harness.container.listen(lobbyProvider, (_, _) {});
        harness.container.listen(gameSessionProvider, (_, _) {});
        final players = [playerJson(0, 'Host'), playerJson(1, 'Guest')];

        await harness.connect(room: roomJson(yourSlot: 1, status: 'playing', players: players));

        final session = harness.container.read(gameSessionProvider);
        expect(session, isA<GuestSession>());
        expect(session!.localPlayerId, 1);
        expect(session.isReady, isFalse);
    });

    test('keeps the same session while the room changes during the game', () async {
        final harness = await inGame(yourSlot: 0);
        final session = harness.container.read(gameSessionProvider);

        await harness.receive({
            't': 'room_state',
            ...roomJson(status: 'playing', players: [playerJson(0, 'Host'), playerJson(1, 'Guest')]),
        });

        expect(harness.container.read(gameSessionProvider), same(session));
    });

    test('ends the session when the game is over', () async {
        final harness = await inGame(yourSlot: 1);

        await harness.receive({'t': 'game_over', 'winnerSlot': 0});

        expect(harness.container.read(gameSessionProvider), isNull);
    });

    test('ends the session when the server closes the room', () async {
        final harness = await inGame(yourSlot: 1);

        await harness.receive({'t': 'error', 'code': 'ROOM_CLOSED', 'message': 'The room has been closed'});

        expect(harness.container.read(gameSessionProvider), isNull);
    });

    group('after the game', () {
        test('a host session kept by the screen stops quietly', () async {
            final harness = await inGame(yourSlot: 0);
            final session = harness.container.read(gameSessionProvider)!;
            final tick = session.view.tick;
            await harness.receive({'t': 'game_over', 'winnerSlot': null});
            await settle();

            session.sendCommand(const PlaceBombCommand());
            session.advance(0.1);

            expect(session.view.tick, tick);
        });

        test('a guest session kept by the screen can still show its last frames', () async {
            final harness = await inGame(yourSlot: 1);
            final session = harness.container.read(gameSessionProvider)!;
            await harness.receive({
                't': 'snapshot',
                'tick': 3,
                'grid': '###\n#.#\n###',
                'p': const [],
                'b': const [],
                'f': const [],
                'o': const [],
                'e': [
                    ['exploded', 1],
                ],
                'over': true,
                'winner': null,
            });
            await harness.receive({'t': 'game_over', 'winnerSlot': null});
            await settle();

            expect(() => session.advance(1), returnsNormally);
            expect(session.view.isOver, isTrue);
        });
    });
}
