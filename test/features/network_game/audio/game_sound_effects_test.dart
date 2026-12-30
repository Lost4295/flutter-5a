import 'dart:io';

import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/features/network_game/audio/game_sound.dart';
import 'package:bomberman_multiplayer/features/network_game/audio/game_sound_effects.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/engine_game_simulation.dart';
import 'package:flutter_test/flutter_test.dart';

const dt = GameConstants.fixedDeltaTime;

void main() {
    late List<GameSound> played;
    late GameSoundEffects effects;

    setUp(() {
        played = [];
        effects = GameSoundEffects(localPlayerId: 0, play: played.add);
    });

    EngineGameSimulation newGame({double zoneStartTime = GameConstants.zoneStartTime}) {
        return EngineGameSimulation(
            const GameSetup(
                seed: 1,
                players: [PlayerSlot(playerId: 0, spawnIndex: 0), PlayerSlot(playerId: 1, spawnIndex: 1)],
            ),
            crateDensity: 0,
            zoneStartTime: zoneStartTime,
        );
    }

    void run(EngineGameSimulation game, double seconds) {
        for (var i = 0; i < (seconds / dt).round(); i++) {
            game.step(dt).forEach(effects.onEvent);
            effects.onFrame(game);
        }
    }

    test('every sound has its file', () {
        for (final sound in GameSound.values) {
            expect(File('assets/${sound.assetPath}').existsSync(), isTrue, reason: sound.name);
        }
    });

    test('plays the bomb, the explosion and the elimination once', () {
        final game = newGame()..apply(0, const PlaceBombCommand());

        run(game, GameConstants.bombExplosionDelay + 0.2);

        expect(played, [GameSound.bombPlaced, GameSound.eliminated, GameSound.explosion]);
    });

    test('plays bonuses and hits for the local player only', () {
        effects
            ..onEvent(const BonusCollected(playerId: 1, kind: BonusKind.vest))
            ..onEvent(const PlayerHit(playerId: 1, remainingHealth: 1));
        expect(played, isEmpty);

        effects
            ..onEvent(const BonusCollected(playerId: 0, kind: BonusKind.vest))
            ..onEvent(const BonusCollected(playerId: 0, kind: BonusKind.disease))
            ..onEvent(const PlayerHit(playerId: 0, remainingHealth: 1));
        expect(played, [GameSound.bonus, GameSound.malus, GameSound.hit]);
    });

    test('announces the shrinking zone once', () {
        run(newGame(zoneStartTime: 0), 0.9);

        expect(played, [GameSound.zoneWarning]);
    });
}
