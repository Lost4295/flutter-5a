import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/gamepad_menus.dart';
import '../../app/preferences/app_preferences.dart';
import '../../app/preferences/preferences_provider.dart';
import '../../l10n/l10n.dart';
import '../network_game/audio/game_sound.dart';
import '../network_game/audio/sound_player.dart';

/// Réglages du son, partagés entre les paramètres et la partie en cours.
final class AudioSettings extends ConsumerWidget {
    const AudioSettings({super.key});

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final l10n = context.l10n;
        final preferences = ref.watch(currentPreferencesProvider);
        final controller = ref.read(appPreferencesProvider.notifier);

        void changeSoundVolume(int volume) {
            controller.change((current) => current.copyWith(soundVolume: volume));
            // Un exemple, pour entendre le nouveau volume.
            ref.read(soundPlayerProvider).play(GameSound.bonus, volume: volume / 100);
        }

        return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
                SwitchListTile(
                    key: const Key('sound-enabled'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.gameSounds),
                    value: preferences.soundEnabled,
                    onChanged: (value) => controller.change((current) => current.copyWith(soundEnabled: value)),
                ),
                if (preferences.soundEnabled)
                    _VolumeRow(name: 'sound', volume: preferences.soundVolume, onChanged: changeSoundVolume),
                SwitchListTile(
                    key: const Key('music-enabled'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.gameMusic),
                    value: preferences.musicEnabled,
                    onChanged: (value) => controller.change((current) => current.copyWith(musicEnabled: value)),
                ),
                if (preferences.musicEnabled)
                    _VolumeRow(
                        name: 'music',
                        volume: preferences.musicVolume,
                        onChanged: (volume) => controller.change((current) => current.copyWith(musicVolume: volume)),
                    ),
            ],
        );
    }
}

/// Les boutons moins et plus servent surtout à la manette, qui ne peut pas
/// faire glisser le curseur.
final class _VolumeRow extends StatelessWidget {
    const _VolumeRow({required this.name, required this.volume, required this.onChanged});

    static const _step = 10;

    final String name;
    final int volume;
    final ValueChanged<int> onChanged;

    void _change(int next) {
        final allowed = next.clamp(0, AppPreferences.maxVolume);
        if (allowed != volume) {
            onChanged(allowed);
        }
    }

    @override
    Widget build(BuildContext context) {
        return Row(
            children: [
                IconButton(
                    key: Key('$name-volume-down'),
                    onPressed: () => _change(volume - _step),
                    tooltip: context.l10n.volumeDown,
                    icon: const Icon(Icons.volume_down),
                ),
                Expanded(
                    child: SkippedByGamepad(
                        child: Slider(
                            key: Key('$name-volume'),
                            value: volume.toDouble(),
                            max: AppPreferences.maxVolume.toDouble(),
                            divisions: AppPreferences.maxVolume ~/ _step,
                            onChanged: (value) => _change(value.round()),
                        ),
                    ),
                ),
                SizedBox(width: 48, child: Text('$volume %', textAlign: TextAlign.end)),
                IconButton(
                    key: Key('$name-volume-up'),
                    onPressed: () => _change(volume + _step),
                    tooltip: context.l10n.volumeUp,
                    icon: const Icon(Icons.volume_up),
                ),
            ],
        );
    }
}
