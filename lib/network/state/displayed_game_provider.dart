import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/game_session.dart';
import 'game_session_provider.dart';

final class DisplayedGameController extends Notifier<GameSession?> {
    @override
    GameSession? build() {
        ref.listen<GameSession?>(gameSessionProvider, (_, session) {
            if (session != null) {
                state = session;
            }
        });
        return ref.read(gameSessionProvider);
    }

    void close() => state = null;
}

final displayedGameProvider = NotifierProvider<DisplayedGameController, GameSession?>(DisplayedGameController.new);
