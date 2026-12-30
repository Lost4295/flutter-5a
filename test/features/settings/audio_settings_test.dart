import 'package:bomberman_multiplayer/app/preferences/app_preferences.dart';
import 'package:bomberman_multiplayer/features/network_game/audio/sound_player.dart';
import 'package:bomberman_multiplayer/features/settings/audio_settings.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/l10n.dart';
import '../../support/recording_sound_player.dart';

void main() {
    late InMemorySettingsStore store;
    late RecordingSoundPlayer sounds;

    Future<void> show(WidgetTester tester, {Map<String, String> preferences = const {}}) async {
        store = InMemorySettingsStore({...preferences});
        sounds = RecordingSoundPlayer();
        await tester.pumpWidget(
            ProviderScope(
                overrides: [
                    settingsStoreProvider.overrideWithValue(store),
                    soundPlayerProvider.overrideWithValue(sounds),
                ],
                child: frenchApp(home: const Scaffold(body: AudioSettings())),
            ),
        );
        await tester.pump();
        await tester.pump();
    }

    Future<void> tap(WidgetTester tester, String key) async {
        await tester.tap(find.byKey(Key(key)));
        await tester.pump();
    }

    testWidgets('turns the sounds down and plays an example at the new volume', (tester) async {
        await show(tester);

        await tap(tester, 'sound-volume-down');
        await tap(tester, 'sound-volume-down');

        expect(find.text('80 %'), findsOneWidget);
        expect(store.values[AppPreferences.soundVolumeKey], '80');
        expect(sounds.volumes, [0.9, 0.8]);
    });

    testWidgets('turns the music up without touching the sounds', (tester) async {
        await show(tester);

        await tap(tester, 'music-volume-up');

        expect(store.values[AppPreferences.musicVolumeKey], '60');
        expect(store.values[AppPreferences.soundVolumeKey], '100');
        expect(sounds.played, isEmpty);
    });

    testWidgets('stays between 0 and 100', (tester) async {
        await show(tester, preferences: {AppPreferences.musicVolumeKey: '0'});

        await tap(tester, 'music-volume-down');
        await tap(tester, 'sound-volume-up');

        expect(find.text('0 %'), findsOneWidget);
        expect(find.text('100 %'), findsOneWidget);
    });

    testWidgets('hides the volume of what is turned off', (tester) async {
        await show(tester);

        await tap(tester, 'music-enabled');

        expect(find.byKey(const Key('music-volume')), findsNothing);
        expect(find.byKey(const Key('sound-volume')), findsOneWidget);
    });
}
