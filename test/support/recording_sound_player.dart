import 'package:bomberman_multiplayer/features/network_game/audio/game_sound.dart';
import 'package:bomberman_multiplayer/features/network_game/audio/sound_player.dart';

final class RecordingSoundPlayer implements SoundPlayer {
    final played = <String>[];
    final volumes = <double>[];
    final tracks = <MusicTrack?>[];
    double? musicVolume;
    bool musicAllowed = false;

    MusicTrack? get music => tracks.lastOrNull;

    @override
    void play(GameSound sound, {double volume = 1}) {
        played.add(sound.name);
        volumes.add(volume);
    }

    @override
    void playMusic(MusicTrack? track) => tracks.add(track);

    @override
    void allowMusic() => musicAllowed = true;

    @override
    void setMusicVolume(double volume) => musicVolume = volume;
}
