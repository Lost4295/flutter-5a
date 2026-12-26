import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/player_identity.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'network_test_harness.dart';

void main() {
    group('networkConfigProvider', () {
        test('loads the identity and the server address', () async {
            final harness = NetworkTestHarness();

            final config = await harness.container.read(networkConfigProvider.future);

            expect(config.identity, const PlayerIdentity(clientId: testClientId, name: 'Brice'));
            expect(config.serverUrl, Uri.parse('ws://test:8080'));
        });

        test('saves a new name', () async {
            final harness = NetworkTestHarness();
            await harness.loadConfig();
            final controller = harness.container.read(networkConfigProvider.notifier);

            expect(await controller.setPlayerName(' Alice '), isNull);

            expect(harness.container.read(networkConfigProvider).value?.identity.name, 'Alice');
            expect(harness.store.values[NetworkSettings.playerNameKey], 'Alice');
        });

        test('refuses an invalid name', () async {
            final harness = NetworkTestHarness();
            await harness.loadConfig();
            final controller = harness.container.read(networkConfigProvider.notifier);

            expect(await controller.setPlayerName(''), PlayerNameError.empty);
            expect(harness.container.read(networkConfigProvider).value?.identity.name, 'Brice');
        });

        test('saves a new server address and refuses an invalid one', () async {
            final harness = NetworkTestHarness();
            await harness.loadConfig();
            final controller = harness.container.read(networkConfigProvider.notifier);

            expect(await controller.setServerAddress('ftp://nope'), isFalse);
            expect(await controller.setServerAddress('192.168.1.20:9000'), isTrue);

            expect(
                harness.container.read(networkConfigProvider).value?.serverUrl,
                Uri.parse('ws://192.168.1.20:9000'),
            );
        });
    });

    group('serverConnectionProvider', () {
        test('is null until the settings are loaded', () {
            final harness = NetworkTestHarness();

            expect(harness.container.read(serverConnectionProvider), isNull);
        });

        test('uses the saved server address', () async {
            final harness = NetworkTestHarness();
            await harness.loadConfig();

            expect(harness.connection.url, Uri.parse('ws://test:8080'));
        });

        test('is replaced when the server address changes', () async {
            final harness = NetworkTestHarness();
            await harness.connect();
            final first = harness.connection;

            await harness.container.read(networkConfigProvider.notifier).setServerAddress('ws://other:9000');
            await settle();

            expect(harness.connection, isNot(same(first)));
            expect(harness.connection.url, Uri.parse('ws://other:9000'));
            expect(first.status, isA<Disconnected>());
        });

        test('is kept when only the name changes', () async {
            final harness = NetworkTestHarness();
            await harness.connect();
            final first = harness.connection;

            await harness.container.read(networkConfigProvider.notifier).setPlayerName('Alice');
            await settle();

            expect(harness.connection, same(first));
        });

        test('tells the server about a new name at once', () async {
            final harness = NetworkTestHarness();
            await harness.connect();
            harness.container.listen(serverConnectionProvider, (_, _) {});

            await harness.container.read(networkConfigProvider.notifier).setPlayerName('Alice');
            await settle();

            final hellos = harness.transport.sentMessages.where((message) => message['t'] == 'hello');
            expect(hellos.map((message) => message['name']), ['Brice', 'Alice']);
        });

        test('says hello with the current name after a reconnection', () async {
            final harness = NetworkTestHarness();
            await harness.connect();
            await harness.container.read(networkConfigProvider.notifier).setPlayerName('Alice');

            harness.connection.close();
            await settle();
            harness.connection.connect();
            await settle();
            harness.transport.open();
            await settle();

            expect(harness.transport.sentMessages.first, {
                't': 'hello',
                'v': 1,
                'clientId': testClientId,
                'name': 'Alice',
            });
        });
    });

    group('connectionStatusProvider', () {
        test('follows the connection status', () async {
            final harness = NetworkTestHarness();
            await harness.loadConfig();
            final statuses = <ConnectionStatus>[];
            harness.container.listen(connectionStatusProvider, (_, next) => statuses.add(next));

            harness.connection.connect();
            await settle();
            harness.transport.open();
            await settle();
            harness.transport.welcome(testClientId);
            await settle();

            expect(statuses, [isA<Connecting>(), isA<Connected>()]);
            expect(harness.container.read(connectionStatusProvider), isA<Connected>());
        });
    });

    group('latencyProvider', () {
        test('is null until a pong arrives', () async {
            final harness = NetworkTestHarness();
            await harness.connect();

            expect(harness.container.read(latencyProvider), isNull);
        });
    });
}
