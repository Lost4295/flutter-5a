import 'dart:math';

import 'player_identity.dart';
import 'server_address.dart';
import 'settings_store.dart';

const int maxClientIdLength = 64;

final class NetworkSettings {
    NetworkSettings(this._store, {Uri? defaultServerUrl, Random? random})
        : defaultServerUrl =
              defaultServerUrl ?? parseServerAddress(serverUrlFromEnvironment) ?? Uri.parse('ws://localhost:8080'),
          _random = random ?? Random.secure();

    static const clientIdKey = 'network.clientId';
    static const playerNameKey = 'network.playerName';
    static const serverUrlKey = 'network.serverUrl';

    final Uri defaultServerUrl;

    final SettingsStore _store;
    final Random _random;

    Future<PlayerIdentity> loadIdentity() async {
        var clientId = await _store.read(clientIdKey);
        if (clientId == null || clientId.isEmpty || clientId.length > maxClientIdLength) {
            clientId = generateClientId(_random);
            await _store.write(clientIdKey, clientId);
        }

        final storedName = await _store.read(playerNameKey);
        final name = storedName != null && validatePlayerName(storedName) == null
            ? storedName.trim()
            : defaultPlayerName(clientId);
        return PlayerIdentity(clientId: clientId, name: name);
    }

    Future<PlayerNameError?> savePlayerName(String input) async {
        final error = validatePlayerName(input);
        if (error == null) {
            await _store.write(playerNameKey, input.trim());
        }
        return error;
    }

    Future<Uri> loadServerUrl() async {
        final stored = await _store.read(serverUrlKey);
        return (stored == null ? null : parseServerAddress(stored)) ?? defaultServerUrl;
    }

    Future<Uri?> saveServerUrl(String input) async {
        final url = parseServerAddress(input);
        if (url != null) {
            await _store.write(serverUrlKey, url.toString());
        }
        return url;
    }

    Future<void> resetServerUrl() => _store.remove(serverUrlKey);
}
