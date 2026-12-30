import 'package:bomberman_multiplayer/features/network_game/audio/game_sound.dart';
import 'package:bomberman_multiplayer/features/network_game/audio/sound_player.dart';

final class RecordingSoundPlayer implements SoundPlayer {
    final played = <String>[];
    final volumes = <double>[];
    double? musicVolume;

    @override
    void play(GameSound sound, {double volume = 1}) {
        played.add(sound.name);
        volumes.add(volume);
    }

    @override
    void startMusic() => played.add('music on');

    @override
    void stopMusic() => played.add('music off');

    @override
    void setMusicVolume(double volume) => musicVolume = volume;
}
