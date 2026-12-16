import 'dart:async';

import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/connection/server_connection.dart';
import 'package:bomberman_multiplayer/network/connection/transport.dart';
import 'package:bomberman_multiplayer/network/game/game_session.dart';
import 'package:bomberman_multiplayer/network/game/host_session.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/lobby_controller.dart';
import 'package:bomberman_multiplayer/network/state/lobby_state.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

var _clientCounter = 0;

final class E2eClient {
    E2eClient(Uri url, {required this.name, String? clientId, List<Override> overrides = const []})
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
                transportFactoryProvider.overrideWithValue((url) {
                    final transport = WebSocketTransport(url);
                    transports.add(transport);
                    return transport;
                }),
                ...overrides,
            ],
        );
        container.listen(lobbyProvider, (_, _) {});
        container.listen(connectionStatusProvider, (_, _) {});
    }

    final String name;
    final String clientId;
    late final ProviderContainer container;
    final List<ServerMessage> messages = [];
    final List<Transport> transports = [];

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

    Future<void> dropNetwork() => transports.last.close();

    void shutDown() => container.dispose();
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

Future<(E2eClient, E2eClient)> hostAndGuestInRoom(Uri url, {List<Override> overrides = const []}) async {
    final host = E2eClient(url, name: 'Host', overrides: overrides);
    final guest = E2eClient(url, name: 'Guest', overrides: overrides);
    await host.start();
    await guest.start();

    host.lobbyController.createRoom();
    await waitUntil(() => host.lobby.room != null, 'room created');
    guest.lobbyController.joinRoom(host.lobby.room!.code.toLowerCase());
    await waitUntil(() => host.lobby.room?.players.length == 2, 'guest seen by the host');
    await waitUntil(() => guest.lobby.room != null, 'room seen by the guest');
    return (host, guest);
}

Future<(E2eClient, E2eClient)> hostAndGuestInGame(Uri url, {int seed = 42}) async {
    final (host, guest) = await hostAndGuestInRoom(url);
    guest.lobbyController.setReady(true);
    await waitUntil(() => host.lobby.canStart, 'guest ready');
    host.lobbyController.startGame(seed);
    await waitUntil(() => host.lobby.isPlaying && guest.lobby.isPlaying, 'game started');
    return (host, guest);
}

void runEveryFrame(GameSession session) {
    final clock = Stopwatch()..start();
    var last = clock.elapsedMicroseconds;
    final timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
        final now = clock.elapsedMicroseconds;
        session.advance((now - last) / Duration.microsecondsPerSecond);
        last = now;
    });
    addTearDown(timer.cancel);
}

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

    addTearDown(session.dispose);
    runEveryFrame(session);
    return session;
}
