import 'package:bomberman_multiplayer/network/connection/server_connection.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../connection/fake_transport.dart';

const testClientId = 'abcd1234-0000-4000-8000-000000000000';

Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(Duration.zero);
    }
}

final class NetworkTestHarness {
    NetworkTestHarness({Map<String, String>? storedValues, List<Override> overrides = const []})
        : store = InMemorySettingsStore({
              NetworkSettings.clientIdKey: testClientId,
              NetworkSettings.playerNameKey: 'Brice',
              NetworkSettings.serverUrlKey: 'ws://test:8080',
              ...?storedValues,
          }) {
        container = ProviderContainer.test(
            overrides: [
                settingsStoreProvider.overrideWithValue(store),
                transportFactoryProvider.overrideWithValue(transports.call),
                ...overrides,
            ],
        );
    }

    final InMemorySettingsStore store;
    final transports = FakeTransportFactory();
    late final ProviderContainer container;

    ServerConnection get connection => container.read(serverConnectionProvider)!;

    FakeTransport get transport => transports.last;

    Future<void> loadConfig() => container.read(networkConfigProvider.future);

    Future<void> connect({Map<String, Object?>? room}) async {
        await loadConfig();
        connection.connect();
        await settle();
        transport.open();
        await settle();
        transport.receive({'t': 'welcome', 'clientId': testClientId, 'room': room});
        await settle();
    }

    Future<void> receive(Map<String, Object?> message) async {
        transport.receive(message);
        await settle();
    }
}

Map<String, Object?> roomJson({
    String code = 'ABCD',
    int hostSlot = 0,
    String status = 'lobby',
    int yourSlot = 0,
    List<Map<String, Object?>>? players,
}) {
    return {
        'code': code,
        'hostSlot': hostSlot,
        'status': status,
        'yourSlot': yourSlot,
        'players': players ??
            [
                {'slot': 0, 'name': 'Brice', 'ready': false, 'connected': true},
            ],
    };
}

Map<String, Object?> playerJson(int slot, String name, {bool ready = false}) {
    return {'slot': slot, 'name': name, 'ready': ready, 'connected': true};
}
