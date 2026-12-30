import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/network_game/audio/sound_player.dart';
import '../network/state/displayed_game_provider.dart';
import '../network/state/game_session_provider.dart';
import '../network/state/lobby_controller.dart';
import '../network/state/lobby_state.dart';
import 'preferences/app_preferences.dart';
import 'preferences/preferences_provider.dart';

/// Musique qui convient à l'écran affiché, ou `null` pour le silence.
final wantedMusicProvider = Provider<MusicTrack?>((ref) {
    final enabled = ref.watch(appPreferencesProvider.select((preferences) => preferences.value?.musicEnabled ?? false));
    if (!enabled) {
        return null;
    }
    final game = ref.watch(displayedGameProvider);
    if (game == null) {
        return MusicTrack.menu;
    }
    // Le résultat s'affiche sans musique, pour laisser entendre victoire ou défaite.
    final running = identical(ref.watch(gameSessionProvider), game);
    final finished = ref.watch(lobbyProvider.select((state) => state.notice is GameFinished));
    return running && !finished ? MusicTrack.game : null;
});

/// Joue la musique de l'écran affiché et la coupe quand l'application est cachée.
final class BackgroundMusic extends ConsumerStatefulWidget {
    const BackgroundMusic({super.key, required this.child});

    final Widget child;

    @override
    ConsumerState<BackgroundMusic> createState() => _BackgroundMusicState();
}

final class _BackgroundMusicState extends ConsumerState<BackgroundMusic> {
    late final SoundPlayer _player;
    late final AppLifecycleListener _lifecycle;
    bool _hidden = false;

    @override
    void initState() {
        super.initState();
        _player = ref.read(soundPlayerProvider);
        _lifecycle = AppLifecycleListener(onHide: () => _setHidden(true), onShow: () => _setHidden(false));
        HardwareKeyboard.instance.addHandler(_onKey);
        ref.listenManual(
            currentPreferencesProvider.select((preferences) => preferences.musicVolume),
            (_, volume) => _player.setMusicVolume(volume / AppPreferences.maxVolume),
            fireImmediately: true,
        );
        ref.listenManual(wantedMusicProvider, (_, _) => _apply(), fireImmediately: true);
    }

    @override
    void dispose() {
        HardwareKeyboard.instance.removeHandler(_onKey);
        _lifecycle.dispose();
        _player.playMusic(null);
        super.dispose();
    }

    void _setHidden(bool hidden) {
        _hidden = hidden;
        _apply();
    }

    void _apply() => _player.playMusic(_hidden ? null : ref.read(wantedMusicProvider));

    bool _onKey(KeyEvent event) {
        _player.allowMusic();
        return false;
    }

    @override
    Widget build(BuildContext context) {
        return Listener(onPointerDown: (_) => _player.allowMusic(), child: widget.child);
    }
}
