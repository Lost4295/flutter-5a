import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../connection/connection_status.dart';
import '../connection/server_connection.dart';
import '../connection/transport.dart';
import '../protocol/protocol.dart';
import '../settings/network_settings.dart';
import '../settings/player_identity.dart';
import '../settings/settings_store.dart';
import '../settings/shared_preferences_store.dart';

final settingsStoreProvider = Provider<SettingsStore>((ref) => SharedPreferencesStore());

final networkSettingsProvider = Provider<NetworkSettings>((ref) {
    return NetworkSettings(ref.watch(settingsStoreProvider));
});

final transportFactoryProvider = Provider<TransportFactory>((ref) => WebSocketTransport.new);

@immutable
final class NetworkConfig {
    const NetworkConfig({required this.identity, required this.serverUrl});

    final PlayerIdentity identity;
    final Uri serverUrl;

    @override
    bool operator ==(Object other) {
        return other is NetworkConfig && other.identity == identity && other.serverUrl == serverUrl;
    }

    @override
    int get hashCode => Object.hash(identity, serverUrl);
}

final class NetworkConfigController extends AsyncNotifier<NetworkConfig> {
    @override
    Future<NetworkConfig> build() => _load(ref.watch(networkSettingsProvider));

    Future<PlayerNameError?> setPlayerName(String input) async {
        final error = await _settings.savePlayerName(input);
        if (error == null) {
            await _reload();
        }
        return error;
    }

    Future<bool> setServerAddress(String input) async {
        final url = await _settings.saveServerUrl(input);
        if (url == null) {
            return false;
        }
        await _reload();
        return true;
    }

    Future<void> resetServerAddress() async {
        await _settings.resetServerUrl();
        await _reload();
    }

    NetworkSettings get _settings => ref.read(networkSettingsProvider);

    Future<void> _reload() async {
        final config = await _load(_settings);
        if (ref.mounted) {
            state = AsyncData(config);
        }
    }

    static Future<NetworkConfig> _load(NetworkSettings settings) async {
        return NetworkConfig(
            identity: await settings.loadIdentity(),
            serverUrl: await settings.loadServerUrl(),
        );
    }
}

final networkConfigProvider = AsyncNotifierProvider<NetworkConfigController, NetworkConfig>(
    NetworkConfigController.new,
);

final serverConnectionProvider = Provider<ServerConnection?>((ref) {
    final serverUrl = ref.watch(networkConfigProvider.select((config) => config.value?.serverUrl));
    if (serverUrl == null) {
        return null;
    }

    Hello hello() {
        final identity = ref.read(networkConfigProvider).requireValue.identity;
        return Hello(clientId: identity.clientId, name: identity.name);
    }

    final connection = ServerConnection(
        url: serverUrl,
        hello: hello,
        transportFactory: ref.watch(transportFactoryProvider),
    );
    // Un nouveau pseudo est annoncé tout de suite, sans attendre une reconnexion.
    ref.listen(networkConfigProvider.select((config) => config.value?.identity.name), (previous, name) {
        if (previous != null && name != null && name != previous) {
            connection.send(hello());
        }
    });
    ref.onDispose(connection.dispose);
    return connection;
});

final class ConnectionStatusController extends Notifier<ConnectionStatus> {
    @override
    ConnectionStatus build() {
        final connection = ref.watch(serverConnectionProvider);
        if (connection == null) {
            return const Disconnected();
        }
        final subscription = connection.statusChanges.listen((status) => state = status);
        ref.onDispose(subscription.cancel);
        return connection.status;
    }
}

final connectionStatusProvider = NotifierProvider<ConnectionStatusController, ConnectionStatus>(
    ConnectionStatusController.new,
);

final class LatencyController extends Notifier<Duration?> {
    @override
    Duration? build() {
        final connection = ref.watch(serverConnectionProvider);
        if (connection == null) {
            return null;
        }
        final subscription = connection.latencyChanges.listen((latency) => state = latency);
        ref.onDispose(subscription.cancel);
        return connection.latency;
    }
}

final latencyProvider = NotifierProvider<LatencyController, Duration?>(LatencyController.new);
