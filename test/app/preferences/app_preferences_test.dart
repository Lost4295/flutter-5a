import 'package:bomberman_multiplayer/app/preferences/app_preferences.dart';
import 'package:bomberman_multiplayer/app/preferences/preferences_provider.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
    group('AppPreferences', () {
        test('follows the system and shows the ping by default', () async {
            final preferences = await AppPreferences.load(InMemorySettingsStore());

            expect(preferences, const AppPreferences());
            expect(preferences.themeMode, ThemeMode.system);
            expect(preferences.language.locale, isNull);
            expect(preferences.showPing, isTrue);
            expect(preferences.showFps, isFalse);
            expect(preferences.hudSize, HudSize.medium);
            expect(preferences.soundEnabled, isTrue);
            expect(preferences.musicEnabled, isTrue);
        });

        test('comes back as it was saved', () async {
            final store = InMemorySettingsStore();
            const saved = AppPreferences(
                themeMode: ThemeMode.dark,
                language: AppLanguage.english,
                showPing: false,
                showFps: true,
                hudSize: HudSize.large,
                soundEnabled: false,
                musicEnabled: false,
                soundVolume: 30,
                musicVolume: 0,
            );

            await saved.save(store);

            expect(await AppPreferences.load(store), saved);
        });

        test('ignores values it does not understand', () async {
            final store = InMemorySettingsStore({
                AppPreferences.themeModeKey: 'purple',
                AppPreferences.languageKey: 'klingon',
                AppPreferences.showPingKey: 'maybe',
                AppPreferences.hudSizeKey: '',
                AppPreferences.soundVolumeKey: '250',
                AppPreferences.musicVolumeKey: 'loud',
            });

            expect(await AppPreferences.load(store), const AppPreferences());
        });

        test('changes one value at a time', () {
            const preferences = AppPreferences();

            final changed = preferences.copyWith(showFps: true);

            expect(changed.showFps, isTrue);
            expect(changed.copyWith(showFps: false), preferences);
        });

        test('gives a bigger scale to a bigger HUD', () {
            expect(HudSize.small.scale, lessThan(HudSize.medium.scale));
            expect(HudSize.large.scale, greaterThan(HudSize.medium.scale));
        });
    });

    group('appPreferencesProvider', () {
        test('saves every change', () async {
            final store = InMemorySettingsStore();
            final container = ProviderContainer.test(overrides: [settingsStoreProvider.overrideWithValue(store)]);
            await container.read(appPreferencesProvider.future);

            await container
                .read(appPreferencesProvider.notifier)
                .change((current) => current.copyWith(themeMode: ThemeMode.light));

            expect(container.read(currentPreferencesProvider).themeMode, ThemeMode.light);
            expect(store.values[AppPreferences.themeModeKey], 'light');
        });

        test('gives the defaults while loading', () {
            final container = ProviderContainer.test(
                overrides: [settingsStoreProvider.overrideWithValue(InMemorySettingsStore())],
            );

            expect(container.read(currentPreferencesProvider), const AppPreferences());
        });
    });
}
