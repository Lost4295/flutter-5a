import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'game_sound.dart';

abstract interface class SoundPlayer {
    void play(GameSound sound);

    /// Lance la musique de fond, en boucle, depuis le début.
    void startMusic();

    void stopMusic();
}

/// Utilisé par défaut, notamment dans les tests ; `main` fournit le vrai.
final class SilentSoundPlayer implements SoundPlayer {
    const SilentSoundPlayer();

    @override
    void play(GameSound sound) {}

    @override
    void startMusic() {}

    @override
    void stopMusic() {}
}

final soundPlayerProvider = Provider<SoundPlayer>((ref) => const SilentSoundPlayer());

/// Charge tous les sons au démarrage, puis les rejoue sans accès au disque.
///
/// Un appareil sans sortie audio ne doit jamais bloquer la partie : les erreurs
/// de lecture rendent simplement le jeu muet.
final class PreloadedSoundPlayer implements SoundPlayer {
    static const _musicPath = 'audio/music.wav';
    static const double _musicVolume = 0.35;

    final Map<GameSound, AudioPool> _pools = {};
    AudioPlayer? _music;
    bool _musicWanted = false;

    Future<void> preload() async {
        // Les sons se superposent, et la musique du joueur n'est pas coupée.
        final context = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();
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
        await _loadMusic(context);
    }

    Future<void> _loadMusic(AudioContext context) async {
        try {
            final music = AudioPlayer();
            await music.setAudioContext(context);
            await music.setReleaseMode(ReleaseMode.loop);
            await music.setVolume(_musicVolume);
            await music.setSource(AssetSource(_musicPath));
            _music = music;
            await _applyMusic();
        } on Object {
            return;
        }
    }

    @override
    void startMusic() {
        _musicWanted = true;
        unawaited(_applyMusic());
    }

    @override
    void stopMusic() {
        _musicWanted = false;
        unawaited(_applyMusic());
    }

    /// Sans effet tant que la musique charge ; `_loadMusic` rappelle ensuite.
    Future<void> _applyMusic() async {
        try {
            await (_musicWanted ? _music?.resume() : _music?.stop());
        } on Object {
            return;
        }
    }

    @override
    void play(GameSound sound) {
        final pool = _pools[sound];
        if (pool != null) {
            unawaited(_start(pool, sound.volume));
        }
    }

    static Future<void> _start(AudioPool pool, double volume) async {
        try {
            await pool.start(volume: volume);
        } on Object {
            return;
        }
    }
}
