import 'dart:async';

import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/network/game/host_session.dart';
import 'package:bomberman_multiplayer/network/game/snapshot_codec.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:bomberman_multiplayer/network/state/lobby_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e2e_client.dart';
import 'server_process.dart';

HostSession startHostSession(E2eClient host) {
    final game = host.lobby.game!;
    final simulation = FakeGameSimulation(
        GameSetup(
            seed: game.seed,
            players: [for (final slot in game.slots) PlayerSlot(playerId: slot, spawnIndex: slot)],
        ),
        crateDensity: 0,
    );
    final session = HostSession(connection: host.connection, simulation: simulation, localPlayerId: game.mySlot);

    final clock = Stopwatch()..start();
    var last = clock.elapsedMicroseconds;
    final timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
        final now = clock.elapsedMicroseconds;
        session.advance((now - last) / Duration.microsecondsPerSecond);
        last = now;
    });
    addTearDown(timer.cancel);
    addTearDown(session.dispose);
    return session;
}

void main() {
    group('Host session through the Node server', skip: missingServerReason(), () {
        late ServerProcess server;

        setUpAll(() async {
            server = await ServerProcess.start();
        });

        tearDownAll(() async {
            await server.stop();
        });

        test('streams about 20 snapshots per second to the guest and applies its inputs', () async {
            final (host, guest) = await hostAndGuestInGame(server.url);
            final session = startHostSession(host);

            guest.connection.send(const SendInput(sequence: 0, command: MoveCommand(Direction.left)));
            await Future<void>.delayed(const Duration(seconds: 1));

            final snapshots = guest.messages.whereType<SnapshotReceived>().toList();
            expect(snapshots.length, inInclusiveRange(15, 25));
            final latest = decodeSnapshot(snapshots.last.data)!.view;
            final guestPlayer = latest.players.firstWhere((player) => player.id == 1);
            expect(guestPlayer.position.dx, lessThan(13.5));
            expect(guestPlayer.facing, Direction.left);
            expect(session.view.tick - latest.tick, lessThanOrEqualTo(6));
        });

        test('ends the game for everyone when the engine announces it', () async {
            final (host, guest) = await hostAndGuestInGame(server.url);
            final session = startHostSession(host);

            session.sendCommand(const PlaceBombCommand());

            await waitUntil(
                () => guest.lobby.notice is GameFinished,
                'game over received by the guest',
                timeout: const Duration(seconds: 8),
            );
            expect((guest.lobby.notice! as GameFinished).youWon, isTrue);
            expect((host.lobby.notice! as GameFinished).youWon, isFalse);
            final lastSnapshot = decodeSnapshot(guest.messages.whereType<SnapshotReceived>().last.data)!.view;
            expect(lastSnapshot.isOver, isTrue);
            expect(lastSnapshot.winnerId, 1);
            await waitUntil(() => guest.lobby.room?.status == RoomStatus.lobby, 'back to the lobby');
        });
    });
}
