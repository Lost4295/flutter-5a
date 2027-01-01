import 'package:bomberman_multiplayer/features/network_game/game_phase.dart';
import 'package:bomberman_multiplayer/features/network_game/game_wait.dart';
import 'package:bomberman_multiplayer/network/state/lobby_state.dart';
import 'package:flutter_test/flutter_test.dart';

GamePhase phaseFor({
    bool finished = false,
    LobbyNotice? notice,
    GameWait wait = GameWait.none,
    bool paused = false,
    bool isHost = true,
}) {
    return gamePhaseFor(finished: finished, notice: notice, wait: wait, paused: paused, isHost: isHost);
}

void main() {
    test('is playing when nothing stops the game', () {
        expect(phaseFor(), isA<GamePlaying>());
    });

    test('is over as soon as the game is finished, whatever else happens', () {
        const notice = GameFinished(winnerSlot: 1, youWon: false);

        final phase = phaseFor(finished: true, notice: notice, wait: GameWait.reconnecting, paused: true);

        expect(phase, isA<GameOver>().having((phase) => phase.notice, 'notice', notice));
    });

    test('lets only the host resume a paused game', () {
        expect(phaseFor(paused: true), isA<GamePaused>().having((phase) => phase.canResume, 'canResume', isTrue));
        expect(
            phaseFor(paused: true, isHost: false),
            isA<GamePaused>().having((phase) => phase.canResume, 'canResume', isFalse),
        );
    });

    test('shows a lost connection or a missing host before the pause', () {
        expect(
            phaseFor(paused: true, wait: GameWait.reconnecting),
            isA<GameWaiting>().having((phase) => phase.reason, 'reason', GameWait.reconnecting),
        );
        expect(
            phaseFor(paused: true, wait: GameWait.hostAway, isHost: false),
            isA<GameWaiting>().having((phase) => phase.reason, 'reason', GameWait.hostAway),
        );
    });

    test('shows the pause rather than a slow host', () {
        expect(phaseFor(paused: true, wait: GameWait.waitingForHost, isHost: false), isA<GamePaused>());
    });

    test('waits for the first frame of the host', () {
        expect(
            phaseFor(wait: GameWait.waitingForHost, isHost: false),
            isA<GameWaiting>().having((phase) => phase.reason, 'reason', GameWait.waitingForHost),
        );
    });
}
