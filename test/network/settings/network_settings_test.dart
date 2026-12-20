import 'dart:math';

import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/player_identity.dart';
import 'package:bomberman_multiplayer/network/settings/server_address.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:flutter_test/flutter_test.dart';

final uuidPattern = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

void main() {
    group('generateClientId', () {
        test('produces a version 4 UUID', () {
            expect(generateClientId(Random(1)), matches(uuidPattern));
        });

        test('produces different ids', () {
            final random = Random.secure();
            final ids = {for (var i = 0; i < 100; i++) generateClientId(random)};

            expect(ids, hasLength(100));
        });
    });

    group('validatePlayerName', () {
        test('accepts a name of 1 to 16 characters once trimmed', () {
            expect(validatePlayerName('B'), isNull);
            expect(validatePlayerName('  Brice  '), isNull);
            expect(validatePlayerName('x' * 16), isNull);
        });

        test('rejects an empty name', () {
            expect(validatePlayerName(''), PlayerNameError.empty);
            expect(validatePlayerName('   '), PlayerNameError.empty);
        });

        test('rejects a name longer than 16 characters', () {
            expect(validatePlayerName('x' * 17), PlayerNameError.tooLong);
        });
    });

    group('parseServerAddress', () {
        test('keeps a ws or wss address', () {
            expect(parseServerAddress('ws://localhost:8080'), Uri.parse('ws://localhost:8080'));
            expect(parseServerAddress('wss://bomberman.example.com'), Uri.parse('wss://bomberman.example.com'));
        });

        test('adds ws:// when the scheme is missing', () {
            expect(parseServerAddress('192.168.1.20:8080'), Uri.parse('ws://192.168.1.20:8080'));
            expect(parseServerAddress('  localhost:8080  '), Uri.parse('ws://localhost:8080'));
        });

        test('turns http into ws and https into wss', () {
            expect(parseServerAddress('http://192.168.1.20:8080'), Uri.parse('ws://192.168.1.20:8080'));
            expect(parseServerAddress('https://bomberman.example.com'), Uri.parse('wss://bomberman.example.com'));
        });

        test('rejects an empty address, another scheme or a missing host', () {
            expect(parseServerAddress(''), isNull);
            expect(parseServerAddress('ftp://server'), isNull);
            expect(parseServerAddress('ws://'), isNull);
        });

        test('reads the compile-time default', () {
            expect(parseServerAddress(serverUrlFromEnvironment), isNotNull);
        });
    });

    group('NetworkSettings', () {
        late InMemorySettingsStore store;
        late NetworkSettings settings;

        setUp(() {
            store = InMemorySettingsStore();
            settings = NetworkSettings(store, defaultServerUrl: Uri.parse('ws://default:8080'));
        });

        group('identity', () {
            test('creates and stores a client id on first launch', () async {
                final identity = await settings.loadIdentity();

                expect(identity.clientId, matches(uuidPattern));
                expect(store.values[NetworkSettings.clientIdKey], identity.clientId);
            });

            test('keeps the same client id across launches', () async {
                final first = await settings.loadIdentity();
                final second = await NetworkSettings(store).loadIdentity();

                expect(second.clientId, first.clientId);
            });

            test('replaces a stored client id the server would refuse', () async {
                store.values[NetworkSettings.clientIdKey] = 'x' * 65;

                final identity = await settings.loadIdentity();

                expect(identity.clientId, matches(uuidPattern));
            });

            test('uses a default name based on the client id', () async {
                store.values[NetworkSettings.clientIdKey] = 'abcd1234-0000-4000-8000-000000000000';

                final identity = await settings.loadIdentity();

                expect(identity.name, 'Player-ABCD');
            });

            test('saves a trimmed name and uses it afterwards', () async {
                expect(await settings.savePlayerName('  Brice '), isNull);

                final identity = await settings.loadIdentity();

                expect(identity.name, 'Brice');
            });

            test('refuses an invalid name and keeps the previous one', () async {
                await settings.savePlayerName('Brice');

                expect(await settings.savePlayerName('   '), PlayerNameError.empty);
                expect((await settings.loadIdentity()).name, 'Brice');
            });

            test('falls back to the default name when the stored one is invalid', () async {
                store.values[NetworkSettings.clientIdKey] = 'abcd1234-0000-4000-8000-000000000000';
                store.values[NetworkSettings.playerNameKey] = 'x' * 40;

                expect((await settings.loadIdentity()).name, 'Player-ABCD');
            });
        });

        group('server url', () {
            test('uses the default until another one is saved', () async {
                expect(await settings.loadServerUrl(), Uri.parse('ws://default:8080'));
            });

            test('saves a normalized address', () async {
                final saved = await settings.saveServerUrl('192.168.1.20:8080');

                expect(saved, Uri.parse('ws://192.168.1.20:8080'));
                expect(await settings.loadServerUrl(), Uri.parse('ws://192.168.1.20:8080'));
            });

            test('refuses an invalid address and keeps the previous one', () async {
                await settings.saveServerUrl('wss://cloud.example.com');

                expect(await settings.saveServerUrl('ftp://nope'), isNull);
                expect(await settings.loadServerUrl(), Uri.parse('wss://cloud.example.com'));
            });

            test('goes back to the default after a reset', () async {
                await settings.saveServerUrl('wss://cloud.example.com');

                await settings.resetServerUrl();

                expect(await settings.loadServerUrl(), Uri.parse('ws://default:8080'));
            });
        });
    });
}
