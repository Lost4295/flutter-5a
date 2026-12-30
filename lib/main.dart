import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/bomberman_app.dart';
import 'app/launch_options.dart';
import 'features/network_game/audio/sound_player.dart';
import 'network/settings/prefixed_settings_store.dart';
import 'network/settings/shared_preferences_store.dart';
import 'network/state/network_providers.dart';

void main(List<String> arguments) {
    final profile = profileFromArguments(arguments) ?? profileFromUrl(Uri.base);

    WidgetsFlutterBinding.ensureInitialized();
    final sounds = PreloadedSoundPlayer();
    unawaited(sounds.preload());

    runApp(
        ProviderScope(
            overrides: [
                soundPlayerProvider.overrideWithValue(sounds),
                if (profile != null)
                    settingsStoreProvider.overrideWithValue(PrefixedSettingsStore(SharedPreferencesStore(), profile)),
            ],
            child: BombermanApp(profile: profile),
        ),
    );
}