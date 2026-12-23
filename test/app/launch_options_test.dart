import 'package:bomberman_multiplayer/app/launch_options.dart';
import 'package:bomberman_multiplayer/network/settings/prefixed_settings_store.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
    group('profileFromArguments', () {
        test('reads --profile=name', () {
            expect(profileFromArguments(['--verbose', '--profile=alice']), 'alice');
        });

        test('returns null without a profile or with an invalid one', () {
            expect(profileFromArguments([]), isNull);
            expect(profileFromArguments(['--profile=']), isNull);
            expect(profileFromArguments(['--profile=a b']), isNull);
            expect(profileFromArguments(['--profile=${'x' * 21}']), isNull);
        });
    });

    group('profileFromUrl', () {
        test('reads the profile query parameter of a web page', () {
            expect(profileFromUrl(Uri.parse('http://localhost:5050/?profile=bob')), 'bob');
            expect(profileFromUrl(Uri.parse('http://localhost:5050/')), isNull);
        });
    });

    group('PrefixedSettingsStore', () {
        test('keeps the values of each profile apart', () async {
            final shared = InMemorySettingsStore();
            final alice = PrefixedSettingsStore(shared, 'alice');
            final bob = PrefixedSettingsStore(shared, 'bob');

            await alice.write('network.playerName', 'Alice');
            await bob.write('network.playerName', 'Bob');

            expect(await alice.read('network.playerName'), 'Alice');
            expect(await bob.read('network.playerName'), 'Bob');
            expect(shared.values.keys, containsAll(['profile.alice.network.playerName', 'profile.bob.network.playerName']));

            await alice.remove('network.playerName');
            expect(await alice.read('network.playerName'), isNull);
            expect(await bob.read('network.playerName'), 'Bob');
        });
    });
}
