import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'game_sound.dart';

enum MusicTrack {
    menu('menu_music'),
    game('music');

    const MusicTrack(this.fileName);

    final String fileName;

    String get assetPath => 'audio/$fileName.wav';
}

abstract interface class SoundPlayer {
    /// [volume] va de 0 à 1 et multiplie le volume propre à chaque son.
    void play(GameSound sound, {double volume = 1});

    /// Joue [track] en boucle à la place de la musique en cours ; `null` la coupe.
    void playMusic(MusicTrack? track);

    /// À appeler au premier clic ou à la première touche : les navigateurs
    /// refusent tout son avant.
    void allowMusic();

    /// De 0 à 1, avec effet immédiat si la musique joue.
    void setMusicVolume(double volume);
}

/// Utilisé par défaut, notamment dans les tests ; `main` fournit le vrai.
final class SilentSoundPlayer implements SoundPlayer {
    const SilentSoundPlayer();

    @override
    void play(GameSound sound, {double volume = 1}) {}

    @override
    void playMusic(MusicTrack? track) {}

    @override
    void allowMusic() {}

    @override
    void setMusicVolume(double volume) {}
}

final soundPlayerProvider = Provider<SoundPlayer>((ref) => const SilentSoundPlayer());

/// Charge tous les sons au démarrage, puis les rejoue sans accès au disque.
///
/// Un appareil sans sortie audio ne doit jamais bloquer la partie : les erreurs
/// de lecture rendent simplement le jeu muet.
final class PreloadedSoundPlayer implements SoundPlayer {
    /// Volume réel au maximum, pour que la musique ne couvre jamais les effets.
    static const double _loudestMusic = 0.7;

    final Map<GameSound, AudioPool> _pools = {};
    final Map<MusicTrack, AudioPlayer> _music = {};
    MusicTrack? _track;
    bool _musicAllowed = !kIsWeb;
    double _musicVolume = 0.5;

    Future<void> preload() async {
        // Les sons se superposent, et la musique du joueur n'est pas coupée.
        final context = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();
        // La musique du menu d'abord : c'est la première entendue.
        for (final track in MusicTrack.values) {
            await _loadMusic(track, context);
        }
        for (final sound in GameSound.values) {
            try {
                _pools[sound] = await AudioPool.create(
                    source: AssetSource(sound.assetPath),
                    maxPlayers: sound.maxPlayers,
                    audioContext: context,
                );
            } on Object {
                continue;
            }
        }
    }

    Future<void> _loadMusic(MusicTrack track, AudioContext context) async {
        try {
            final music = AudioPlayer();
            await music.setAudioContext(context);
            await music.setReleaseMode(ReleaseMode.loop);
            await music.setSource(AssetSource(track.assetPath));
            _music[track] = music;
            await music.setVolume(_musicVolume * _loudestMusic);
            if (track == _track && _musicAllowed) {
                await music.resume();
            }
        } on Object {
            return;
        }
    }

    @override
    void playMusic(MusicTrack? track) {
        if (track == _track) {
            return;
        }
        final previous = _music[_track];
        _track = track;
        if (previous != null) {
            unawaited(_ignoreErrors(previous.stop));
        }
        _resumeMusic();
    }

    @override
    void allowMusic() {
        if (!_musicAllowed) {
            _musicAllowed = true;
            _resumeMusic();
        }
    }

    /// Sans effet tant que la musique charge ; [_loadMusic] la lance ensuite.
    void _resumeMusic() {
        final music = _music[_track];
        if (music != null && _musicAllowed) {
            unawaited(_ignoreErrors(music.resume));
        }
    }

    @override
    void setMusicVolume(double volume) {
        _musicVolume = volume;
        for (final music in _music.values) {
            unawaited(_ignoreErrors(() => music.setVolume(volume * _loudestMusic)));
        }
    }

    @override
    void play(GameSound sound, {double volume = 1}) {
        final pool = _pools[sound];
        if (pool != null && volume > 0) {
            unawaited(_ignoreErrors(() => pool.start(volume: sound.volume * volume)));
        }
    }

    static Future<void> _ignoreErrors(Future<void> Function() action) async {
        try {
            await action();
        } on Object {
            return;
        }
    }
}
