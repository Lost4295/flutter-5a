import '../../../game_engine/contracts/game_event.dart';
import '../../../game_engine/contracts/game_view.dart';
import 'game_sound.dart';

/// Choisit les sons à jouer d'après ce qui se passe dans la partie.
final class GameSoundEffects {
    GameSoundEffects({required this.localPlayerId, required this.play});

    final int localPlayerId;
    final void Function(GameSound sound) play;

    Set<int> _bombs = {};
    Set<int> _previousBombs = {};
    bool _started = false;
    bool _zoneAnnounced = false;

    void onEvent(GameEvent event) {
        switch (event) {
            case BombPlaced():
                play(GameSound.bombPlaced);
            case BonusCollected(:final playerId, :final kind) when playerId == localPlayerId:
                play(kind == BonusKind.disease ? GameSound.malus : GameSound.bonus);
            case PlayerHit(:final playerId) when playerId == localPlayerId:
                play(GameSound.hit);
            case PlayerEliminated():
                play(GameSound.eliminated);
            default:
                break;
        }
    }

    /// Les explosions se déduisent des bombes disparues, et non des événements :
    /// un invité ne reçoit plus d'événement une fois la partie terminée, alors
    /// que la dernière explosion doit s'entendre.
    void onFrame(GameView view) {
        final gone = _previousBombs;
        _previousBombs = _bombs;
        _bombs = gone..clear();
        for (final bomb in view.bombs) {
            _bombs.add(bomb.id);
        }
        if (_started && !_bombs.containsAll(_previousBombs)) {
            play(GameSound.explosion);
        }
        _started = true;

        if (!_zoneAnnounced && view.fallingBlocks.isNotEmpty) {
            _zoneAnnounced = true;
            play(GameSound.zoneWarning);
        }
    }
}
