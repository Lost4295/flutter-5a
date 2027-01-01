import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/game_simulation_provider.dart';
import 'package:bomberman_multiplayer/network/game/game_session.dart';
import 'package:bomberman_multiplayer/network/game/guest_session.dart';
import 'package:bomberman_multiplayer/network/game/host_session.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:bomberman_multiplayer/network/state/game_session_provider.dart';
import 'package:bomberman_multiplayer/network/state/lobby_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e2e_client.dart';
import 'server_process.dart';

GameSession sessionOf(E2eClient client) => client.container.read(gameSessionProvider)!;

PlayerView playerIn(GameView view, int id) => view.players.firstWhere((player) => player.id == id);

void main() {
    group('Synchronized game through the providers and the Node server', skip: missingServerReason(), () {
        late ServerProcess server;

        setUpAll(() async {
            server = await ServerProcess.start();
        });

        tearDownAll(() async {
            await server.stop();
        });

        test('plays a whole game: start, moves on both sides, bomb, winner, back to the lobby', () async {
            final (host, guest) = await hostAndGuestInRoom(
                server.url,
                overrides: [
                    gameSimulationLoaderProvider.overrideWithValue(
                        loadImmediately((setup) => FakeGameSimulation(setup, crateDensity: 0)),
                    ),
                ],
            );
            for (final client in [host, guest]) {
                client.container.listen(gameSessionProvider, (_, _) {});
            }

            guest.lobbyController.setReady(true);
            await waitUntil(() => host.lobby.canStart, 'guest ready');
            host.lobbyController.startGame(7);
            await waitUntil(
                () => host.container.read(gameSessionProvider) != null && guest.container.read(gameSessionProvider) != null,
                'sessions created',
            );

            final hostSession = sessionOf(host);
            final guestSession = sessionOf(guest);
            expect(hostSession, isA<HostSession>());
            expect(guestSession, isA<GuestSession>());
            runEveryFrame(hostSession);
            runEveryFrame(guestSession);
            await waitUntil(() => guestSession.isReady, 'first snapshot on the guest');

            hostSession.sendCommand(const MoveCommand(Direction.down));
            guestSession.sendCommand(const MoveCommand(Direction.left));
            await Future<void>.delayed(const Duration(milliseconds: 700));
            hostSession.sendCommand(const MoveCommand(null));
            guestSession.sendCommand(const MoveCommand(null));

            bool sameOnBothSides(int id) {
                final onHost = playerIn(hostSession.view, id).position;
                final onGuest = playerIn(guestSession.view, id).position;
                return (onGuest - onHost).distance < 0.01;
            }

            await waitUntil(
                () => sameOnBothSides(0) && sameOnBothSides(1),
                'both players at the same place on both sides',
                timeout: const Duration(seconds: 3),
            );
            expect(playerIn(hostSession.view, 0).position.dy, greaterThan(1.5));
            expect(playerIn(hostSession.view, 1).position.dx, lessThan(13.5));

            final guestEvents = <GameEvent>[];
            guestSession.events.listen(guestEvents.add);
            hostSession.sendCommand(const PlaceBombCommand());

            await waitUntil(
                () => guest.lobby.notice is GameFinished,
                'game over on the guest',
                timeout: const Duration(seconds: 8),
            );
            expect((guest.lobby.notice! as GameFinished).youWon, isTrue);
            expect((host.lobby.notice! as GameFinished).youWon, isFalse);
            expect(guestEvents.whereType<BombPlaced>(), isNotEmpty);

            await waitUntil(
                () => host.container.read(gameSessionProvider) == null && guest.container.read(gameSessionProvider) == null,
                'sessions released',
            );
            await waitUntil(() => guestSession.view.isOver, 'last frame played on the guest');
            expect(guestSession.view.winnerId, 1);
            await waitUntil(() => guest.lobby.room?.status == RoomStatus.lobby, 'back to the lobby');
        });
    });
}
