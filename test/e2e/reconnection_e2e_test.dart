import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/game_simulation_provider.dart';
import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/game/game_session.dart';
import 'package:bomberman_multiplayer/network/game/guest_session.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:bomberman_multiplayer/network/state/game_session_provider.dart';
import 'package:bomberman_multiplayer/network/state/lobby_state.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e2e_client.dart';
import 'server_process.dart';

final List<Override> emptyMap = [
    gameSimulationLoaderProvider.overrideWithValue(loadImmediately((setup) => FakeGameSimulation(setup, crateDensity: 0))),
];

GameSession sessionOf(E2eClient client) => client.container.read(gameSessionProvider)!;

Offset positionOf(GameSession session, int id) => session.view.players.firstWhere((player) => player.id == id).position;

bool isOnline(E2eClient observer, int slot) => observer.lobby.room?.playerAt(slot)?.connected ?? false;

E2eClient clientWithSessions(Uri url, {required String name, String? clientId}) {
    final client = E2eClient(url, name: name, clientId: clientId, overrides: emptyMap);
    client.container.listen(gameSessionProvider, (_, _) {});
    return client;
}

Future<(E2eClient, E2eClient)> runningGame(Uri url) async {
    final (host, guest) = await hostAndGuestInRoom(url, overrides: emptyMap);
    for (final client in [host, guest]) {
        client.container.listen(gameSessionProvider, (_, _) {});
    }
    guest.lobbyController.setReady(true);
    await waitUntil(() => host.lobby.canStart, 'guest ready');
    host.lobbyController.startGame(5);
    await waitUntil(
        () => host.container.read(gameSessionProvider) != null && guest.container.read(gameSessionProvider) != null,
        'sessions created',
    );
    runEveryFrame(sessionOf(host));
    runEveryFrame(sessionOf(guest));
    await waitUntil(() => sessionOf(guest).isReady, 'first snapshot on the guest');
    return (host, guest);
}

void main() {
    group('Reconnection through the Node server', skip: missingServerReason(), () {
        late ServerProcess server;

        setUpAll(() async {
            server = await ServerProcess.start(reconnectGrace: const Duration(seconds: 2));
        });

        tearDownAll(() async {
            await server.stop();
        });

        test('a guest who loses the network comes back into the same game and keeps playing', () async {
            final (host, guest) = await runningGame(server.url);
            final guestSession = sessionOf(guest);

            await guest.dropNetwork();

            await waitUntil(() => !isOnline(host, 1), 'guest shown offline to the host');
            await waitUntil(() => guest.status is Connected && isOnline(host, 1), 'guest back');
            expect(sessionOf(guest), same(guestSession));
            expect(guest.lobby.room?.status, RoomStatus.playing);

            final before = positionOf(sessionOf(host), 1);
            guestSession.sendCommand(const MoveCommand(Direction.left));
            await waitUntil(() => positionOf(sessionOf(host), 1).dx < before.dx - 0.5, 'guest moves on the host');
            guestSession.sendCommand(const MoveCommand(null));
            expect(guestSession.isWaiting, isFalse);
        });

        test('the game waits for a host who loses the network, then goes on', () async {
            final (host, guest) = await runningGame(server.url);
            final hostSession = sessionOf(host);

            await host.dropNetwork();

            await waitUntil(() => !isOnline(guest, 0), 'host shown offline to the guest');
            final pausedTick = hostSession.view.tick;
            await waitUntil(() => host.status is Connected, 'host back');
            expect(hostSession.view.tick - pausedTick, lessThan(10));
            expect(sessionOf(host), same(hostSession));

            final tickBack = hostSession.view.tick;
            await waitUntil(() => isOnline(guest, 0), 'host shown online again');
            await waitUntil(
                () => sessionOf(guest).view.tick > tickBack + 10 && !sessionOf(guest).isWaiting,
                'guest follows the game again',
            );
        });

        test('a guest app restarted during a game joins it again', () async {
            final (host, guest) = await runningGame(server.url);

            guest.shutDown();
            await waitUntil(() => !isOnline(host, 1), 'guest shown offline');

            final restarted = clientWithSessions(server.url, name: 'Guest', clientId: guest.clientId);
            await restarted.start();

            await waitUntil(() => restarted.container.read(gameSessionProvider) != null, 'guest session again');
            final session = sessionOf(restarted);
            expect(session, isA<GuestSession>());
            expect(restarted.lobby.game!.rejoined, isTrue);
            runEveryFrame(session);
            await waitUntil(() => session.isReady, 'snapshots on the restarted guest');
            expect(isOnline(host, 1), isTrue);
        });

        test('a host app restarted during a game closes it for everyone', () async {
            final (host, guest) = await runningGame(server.url);

            host.shutDown();
            await waitUntil(() => !isOnline(guest, 0), 'host shown offline');

            final restarted = clientWithSessions(server.url, name: 'Host', clientId: host.clientId);
            await restarted.start();

            await waitUntil(() => restarted.lobby.notice is GameNotResumed, 'host gives up');
            expect(restarted.lobby.room, isNull);
            await waitUntil(() => guest.lobby.notice != null, 'guest told');
            expect(guest.lobby.notice, isA<ServerRefused>().having((n) => n.code, 'code', ServerErrorCode.roomClosed));
        });

        test('a guest who does not come back in time loses the place', () async {
            final (host, guest) = await runningGame(server.url);

            guest.shutDown();

            await waitUntil(() => !isOnline(host, 1), 'guest shown offline');
            await waitUntil(
                () => host.lobby.room?.players.length == 1,
                'place given up after the grace period',
                timeout: const Duration(seconds: 5),
            );
            expect(host.lobby.isPlaying, isTrue);
        });
    });

    group('Pause through the Node server', skip: missingServerReason(), () {
        late ServerProcess server;

        setUpAll(() async {
            server = await ServerProcess.start(reconnectGrace: const Duration(seconds: 2));
        });

        tearDownAll(() async {
            await server.stop();
        });

        test('the host pauses the game for everyone, then resumes it', () async {
            final (host, guest) = await runningGame(server.url);
            final hostSession = sessionOf(host);
            final guestSession = sessionOf(guest);

            hostSession.setPaused(true);

            await waitUntil(() => guestSession.isPaused, 'guest told about the pause');
            final pausedTick = hostSession.view.tick;
            final guestTick = guestSession.view.tick;
            await Future<void>.delayed(const Duration(milliseconds: 1500));
            expect(hostSession.view.tick, pausedTick);
            expect(guestSession.view.tick, guestTick);
            expect(guestSession.isWaiting, isFalse);

            hostSession.setPaused(false);

            await waitUntil(() => !guestSession.isPaused, 'guest told about the resume');
            await waitUntil(() => guestSession.view.tick > pausedTick + 10, 'game goes on for the guest');
        });

        test('a guest who comes back during a pause sees it at once', () async {
            final (host, guest) = await runningGame(server.url);
            sessionOf(host).setPaused(true);
            await waitUntil(() => sessionOf(guest).isPaused, 'guest told about the pause');

            guest.shutDown();
            await waitUntil(() => !isOnline(host, 1), 'guest shown offline');
            final restarted = clientWithSessions(server.url, name: 'Guest', clientId: guest.clientId);
            await restarted.start();
            await waitUntil(() => restarted.container.read(gameSessionProvider) != null, 'guest session again');
            final session = sessionOf(restarted);
            runEveryFrame(session);

            await waitUntil(() => session.isPaused, 'restarted guest sees the pause');
            expect(session.isReady, isTrue);
        });
    });
}
