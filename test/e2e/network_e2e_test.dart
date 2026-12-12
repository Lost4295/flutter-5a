import 'package:bomberman_multiplayer/game_engine/contracts/player_command.dart';
import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/connection/server_connection.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/lobby_controller.dart';
import 'package:bomberman_multiplayer/network/state/lobby_state.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'server_process.dart';

var _clientCounter = 0;

final class E2eClient {
    E2eClient(Uri url, {required this.name, String? clientId})
        : clientId = clientId ?? 'e2e-${DateTime.now().microsecondsSinceEpoch}-${_clientCounter++}' {
        container = ProviderContainer.test(
            overrides: [
                settingsStoreProvider.overrideWithValue(
                    InMemorySettingsStore({
                        NetworkSettings.clientIdKey: this.clientId,
                        NetworkSettings.playerNameKey: name,
                        NetworkSettings.serverUrlKey: url.toString(),
                    }),
                ),
            ],
        );
        container.listen(lobbyProvider, (_, _) {});
        container.listen(connectionStatusProvider, (_, _) {});
    }

    final String name;
    final String clientId;
    late final ProviderContainer container;
    final List<ServerMessage> messages = [];

    ServerConnection get connection => container.read(serverConnectionProvider)!;

    LobbyState get lobby => container.read(lobbyProvider);

    LobbyController get lobbyController => container.read(lobbyProvider.notifier);

    ConnectionStatus get status => container.read(connectionStatusProvider);

    Future<void> start() async {
        await container.read(networkConfigProvider.future);
        connection.messages.listen(messages.add);
        lobbyController.connect();
        await waitUntil(() => status is Connected, '$name connected');
    }
}

Future<void> waitUntil(
    bool Function() condition,
    String what, {
    Duration timeout = const Duration(seconds: 10),
}) async {
    final deadline = DateTime.now().add(timeout);
    while (!condition()) {
        if (DateTime.now().isAfter(deadline)) {
            fail('timed out waiting for: $what');
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
    }
}

Future<(E2eClient, E2eClient)> hostAndGuestInRoom(Uri url) async {
    final host = E2eClient(url, name: 'Host');
    final guest = E2eClient(url, name: 'Guest');
    await host.start();
    await guest.start();

    host.lobbyController.createRoom();
    await waitUntil(() => host.lobby.room != null, 'room created');
    guest.lobbyController.joinRoom(host.lobby.room!.code.toLowerCase());
    await waitUntil(() => host.lobby.room?.players.length == 2, 'guest seen by the host');
    await waitUntil(() => guest.lobby.room != null, 'room seen by the guest');
    return (host, guest);
}

void main() {
    final skipReason = missingServerReason();

    group('Dart client against the Node server', skip: skipReason, () {
        late ServerProcess server;

        setUpAll(() async {
            server = await ServerProcess.start();
        });

        tearDownAll(() async {
            await server.stop();
        });

        test('connects and identifies itself', () async {
            final client = E2eClient(server.url, name: 'Solo');

            await client.start();

            expect(client.messages.first, isA<Welcome>().having((m) => m.clientId, 'clientId', client.clientId));
            expect(client.lobby.isInRoom, isFalse);
        });

        test('plays a whole lobby and game between a host and a guest', () async {
            final (host, guest) = await hostAndGuestInRoom(server.url);

            expect(host.lobby.isHost, isTrue);
            expect(host.lobby.room!.yourSlot, 0);
            expect(guest.lobby.isHost, isFalse);
            expect(guest.lobby.room!.yourSlot, 1);
            expect(host.lobby.canStart, isFalse);

            guest.lobbyController.setReady(true);
            await waitUntil(() => host.lobby.canStart, 'guest ready');

            host.lobbyController.startGame(42);
            await waitUntil(() => host.lobby.isPlaying && guest.lobby.isPlaying, 'game started');
            expect(host.lobby.game!.seed, 42);
            expect(guest.lobby.game!.seed, 42);
            expect(host.lobby.game!.isHost, isTrue);
            expect(guest.lobby.game!.mySlot, 1);

            guest.connection.send(const SendInput(sequence: 1, command: MoveCommand(Direction.up)));
            guest.connection.send(const SendInput(sequence: 2, command: PlaceBombCommand()));
            await waitUntil(() => host.messages.whereType<RemoteInput>().length == 2, 'inputs relayed');
            final inputs = host.messages.whereType<RemoteInput>().toList();
            expect(inputs.map((input) => input.slot), [1, 1]);
            expect(inputs.first.command, isA<MoveCommand>().having((c) => c.direction, 'direction', Direction.up));
            expect(inputs.last.command, isA<PlaceBombCommand>());

            host.connection.sendRaw('{"t":"snapshot","tick":7,"p":[]}');
            await waitUntil(() => guest.messages.whereType<SnapshotReceived>().isNotEmpty, 'snapshot relayed');
            expect(guest.messages.whereType<SnapshotReceived>().single.data['tick'], 7);
            expect(host.messages.whereType<SnapshotReceived>(), isEmpty);

            host.connection.send(const EndGame(1));
            await waitUntil(() => guest.lobby.notice is GameFinished && !guest.lobby.isPlaying, 'game over');
            expect((guest.lobby.notice! as GameFinished).youWon, isTrue);
            expect((host.lobby.notice! as GameFinished).youWon, isFalse);
            await waitUntil(() => host.lobby.room?.status == RoomStatus.lobby, 'back to the lobby');
        });

        test('shows the refusals of the server', () async {
            final (host, guest) = await hostAndGuestInRoom(server.url);

            guest.lobbyController.startGame(1);
            await waitUntil(() => guest.lobby.notice != null, 'refusal received');
            expect(guest.lobby.notice, isA<ServerRefused>().having((n) => n.code, 'code', ServerErrorCode.notHost));

            host.lobbyController.startGame(1);
            await waitUntil(() => host.lobby.notice != null, 'refusal received');
            expect(host.lobby.notice, isA<ServerRefused>().having((n) => n.code, 'code', ServerErrorCode.notReady));

            final stranger = E2eClient(server.url, name: 'Stranger');
            await stranger.start();
            stranger.lobbyController.joinRoom('QQQQ');
            await waitUntil(() => stranger.lobby.notice != null, 'refusal received');
            expect(
                stranger.lobby.notice,
                isA<ServerRefused>().having((n) => n.code, 'code', ServerErrorCode.roomNotFound),
            );
        });

        test('closes the room for the guest when the host leaves during a game', () async {
            final (host, guest) = await hostAndGuestInRoom(server.url);
            guest.lobbyController.setReady(true);
            await waitUntil(() => host.lobby.canStart, 'guest ready');
            host.lobbyController.startGame(3);
            await waitUntil(() => guest.lobby.isPlaying, 'game started');

            await host.connection.close();

            await waitUntil(() => guest.lobby.notice != null, 'room closed');
            expect(guest.lobby.notice, isA<ServerRefused>().having((n) => n.code, 'code', ServerErrorCode.roomClosed));
            expect(guest.lobby.room, isNull);
        });

        test('lets another device take the place of the same player', () async {
            final (host, guest) = await hostAndGuestInRoom(server.url);

            final otherDevice = E2eClient(server.url, name: 'Guest', clientId: guest.clientId);
            await otherDevice.start();

            await waitUntil(() => guest.status is ConnectionStopped, 'first device replaced');
            expect(guest.lobby.notice, isA<ConnectionLost>().having((n) => n.reason, 'reason', StopReason.replaced));
            await waitUntil(() => otherDevice.lobby.room != null, 'room given back');
            expect(otherDevice.lobby.room!.yourSlot, 1);
            expect(otherDevice.lobby.room!.code, host.lobby.room!.code);
        });
    });

    group('Dart client and a restarting server', skip: skipReason, () {
        test('reconnects by itself and reports the lost room', () async {
            var server = await ServerProcess.start();
            final port = server.port;
            addTearDown(() => server.stop());
            final client = E2eClient(server.url, name: 'Survivor');
            await client.start();
            client.lobbyController.createRoom();
            await waitUntil(() => client.lobby.room != null, 'room created');

            await server.stop();
            await waitUntil(() => client.status is WaitingToReconnect, 'connection lost');
            expect(client.lobby.room, isNotNull);

            server = await ServerProcess.start(port: port);
            await waitUntil(
                () => client.status is Connected,
                'reconnected',
                timeout: const Duration(seconds: 25),
            );
            await waitUntil(() => client.lobby.notice is RoomLost, 'room lost reported');
            expect(client.lobby.room, isNull);
        }, timeout: const Timeout(Duration(seconds: 60)));
    });
}
