import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/network/game/guest_session.dart';
import 'package:flutter_test/flutter_test.dart';

import './e2e_client.dart';
import './server_process.dart';

PlayerView playerIn(GameView view, int id) => view.players.firstWhere((player) => player.id == id);

void main() {
    group('Guest session through the Node server', skip: missingServerReason(), () {
        late ServerProcess server;

        setUpAll(() async {
            server = await ServerProcess.start();
        });

        tearDownAll(() async {
            await server.stop();
        });

        test('shows the game of the host, a little behind, and moves the guest player', () async {
            final (host, guest) = await hostAndGuestInGame(server.url);
            final hostSession = startHostSession(host);
            final guestSession = GuestSession(connection: guest.connection, localPlayerId: guest.lobby.game!.mySlot);
            addTearDown(guestSession.dispose);
            runEveryFrame(guestSession);

            guestSession.sendCommand(const MoveCommand(Direction.left));
            await Future<void>.delayed(const Duration(milliseconds: 1500));
            guestSession.sendCommand(const MoveCommand(null));
            await Future<void>.delayed(const Duration(milliseconds: 800));

            expect(guestSession.isReady, isTrue);
            final onHost = playerIn(hostSession.view, 1).position;
            final onGuest = playerIn(guestSession.view, 1).position;
            expect(onHost.dx, lessThan(13.5));
            expect(onGuest.dx, closeTo(onHost.dx, 0.01));
            expect(onGuest.dy, closeTo(onHost.dy, 0.01));
            expect(hostSession.view.tick - guestSession.view.tick, inInclusiveRange(0, 20));
        });

        test('plays the host events on the guest', () async {
            final (host, guest) = await hostAndGuestInGame(server.url);
            final hostSession = startHostSession(host);
            final guestSession = GuestSession(connection: guest.connection, localPlayerId: guest.lobby.game!.mySlot);
            addTearDown(guestSession.dispose);
            runEveryFrame(guestSession);
            final events = <GameEvent>[];
            guestSession.events.listen(events.add);
            await waitUntil(() => guestSession.isReady, 'first snapshot');

            hostSession.sendCommand(const PlaceBombCommand());

            await waitUntil(() => events.whereType<BombPlaced>().isNotEmpty, 'bomb seen by the guest');
            expect(guestSession.view.bombs.single.ownerId, 0);
        });
    });
}
