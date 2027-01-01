import '../../network/state/lobby_state.dart';
import 'game_wait.dart';

sealed class GamePhase {
    const GamePhase();
}

final class GamePlaying extends GamePhase {
    const GamePlaying();
}

final class GamePaused extends GamePhase {
    const GamePaused({required this.canResume});

    final bool canResume;
}

final class GameWaiting extends GamePhase {
    const GameWaiting(this.reason);

    final GameWait reason;
}

final class GameOver extends GamePhase {
    const GameOver(this.notice);

    final LobbyNotice? notice;
}

GamePhase gamePhaseFor({
    required bool finished,
    required LobbyNotice? notice,
    required GameWait wait,
    required bool paused,
    required bool isHost,
}) {
    if (finished) {
        return GameOver(notice);
    }
    if (wait == GameWait.reconnecting || wait == GameWait.hostAway) {
        return GameWaiting(wait);
    }
    if (paused) {
        return GamePaused(canResume: isHost);
    }
    if (wait == GameWait.waitingForHost) {
        return GameWaiting(wait);
    }
    return const GamePlaying();
}
