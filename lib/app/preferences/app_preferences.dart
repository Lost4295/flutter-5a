import 'package:material_ui/material_ui.dart';

import '../../network/settings/settings_store.dart';

enum AppLanguage {
    system(null),
    french(Locale('fr')),
    english(Locale('en'));

    const AppLanguage(this.locale);

    final Locale? locale;
}

enum HudSize {
    small(0.85),
    medium(1),
    large(1.2);

    const HudSize(this.scale);

    final double scale;
}

const supportedLocales = [Locale('fr'), Locale('en')];

@immutable
final class AppPreferences {
    const AppPreferences({
        this.themeMode = ThemeMode.system,
        this.language = AppLanguage.system,
        this.showPing = true,
        this.showFps = false,
        this.hudSize = HudSize.medium,
        this.soundEnabled = true,
        this.musicEnabled = true,
        this.soundVolume = maxVolume,
        this.musicVolume = 50,
    });

    static const int maxVolume = 100;

    static const themeModeKey = 'app.themeMode';
    static const languageKey = 'app.language';
    static const showPingKey = 'app.showPing';
    static const showFpsKey = 'app.showFps';
    static const hudSizeKey = 'app.hudSize';
    static const soundEnabledKey = 'app.soundEnabled';
    static const musicEnabledKey = 'app.musicEnabled';
    static const soundVolumeKey = 'app.soundVolume';
    static const musicVolumeKey = 'app.musicVolume';

    final ThemeMode themeMode;
    final AppLanguage language;
    final bool showPing;
    final bool showFps;
    final HudSize hudSize;
    final bool soundEnabled;
    final bool musicEnabled;

    /// En pourcentage, de 0 à [maxVolume].
    final int soundVolume;
    final int musicVolume;

    AppPreferences copyWith({
        ThemeMode? themeMode,
        AppLanguage? language,
        bool? showPing,
        bool? showFps,
        HudSize? hudSize,
        bool? soundEnabled,
        bool? musicEnabled,
        int? soundVolume,
        int? musicVolume,
    }) {
        return AppPreferences(
            themeMode: themeMode ?? this.themeMode,
            language: language ?? this.language,
            showPing: showPing ?? this.showPing,
            showFps: showFps ?? this.showFps,
            hudSize: hudSize ?? this.hudSize,
            soundEnabled: soundEnabled ?? this.soundEnabled,
            musicEnabled: musicEnabled ?? this.musicEnabled,
            soundVolume: soundVolume ?? this.soundVolume,
            musicVolume: musicVolume ?? this.musicVolume,
        );
    }

    static Future<AppPreferences> load(SettingsStore store) async {
        const defaults = AppPreferences();
        return AppPreferences(
            themeMode: _enumByName(ThemeMode.values, await store.read(themeModeKey)) ?? defaults.themeMode,
            language: _enumByName(AppLanguage.values, await store.read(languageKey)) ?? defaults.language,
            showPing: _bool(await store.read(showPingKey)) ?? defaults.showPing,
            showFps: _bool(await store.read(showFpsKey)) ?? defaults.showFps,
            hudSize: _enumByName(HudSize.values, await store.read(hudSizeKey)) ?? defaults.hudSize,
            soundEnabled: _bool(await store.read(soundEnabledKey)) ?? defaults.soundEnabled,
            musicEnabled: _bool(await store.read(musicEnabledKey)) ?? defaults.musicEnabled,
            soundVolume: _volume(await store.read(soundVolumeKey)) ?? defaults.soundVolume,
            musicVolume: _volume(await store.read(musicVolumeKey)) ?? defaults.musicVolume,
        );
    }

    Future<void> save(SettingsStore store) async {
        await store.write(themeModeKey, themeMode.name);
        await store.write(languageKey, language.name);
        await store.write(showPingKey, '$showPing');
        await store.write(showFpsKey, '$showFps');
        await store.write(hudSizeKey, hudSize.name);
        await store.write(soundEnabledKey, '$soundEnabled');
        await store.write(musicEnabledKey, '$musicEnabled');
        await store.write(soundVolumeKey, '$soundVolume');
        await store.write(musicVolumeKey, '$musicVolume');
    }

    @override
    bool operator ==(Object other) {
        return other is AppPreferences &&
            other.themeMode == themeMode &&
            other.language == language &&
            other.showPing == showPing &&
            other.showFps == showFps &&
            other.hudSize == hudSize &&
            other.soundEnabled == soundEnabled &&
            other.musicEnabled == musicEnabled &&
            other.soundVolume == soundVolume &&
            other.musicVolume == musicVolume;
    }

    @override
    int get hashCode => Object.hash(
        themeMode,
        language,
        showPing,
        showFps,
        hudSize,
        soundEnabled,
        musicEnabled,
        soundVolume,
        musicVolume,
    );

    static T? _enumByName<T extends Enum>(List<T> values, String? name) {
        for (final value in values) {
            if (value.name == name) {
                return value;
            }
        }
        return null;
    }

    static int? _volume(String? value) {
        final volume = int.tryParse(value ?? '');
        return volume == null || volume < 0 || volume > maxVolume ? null : volume;
    }

    static bool? _bool(String? value) => switch (value) {
        'true' => true,
        'false' => false,
        _ => null,
    };
}
