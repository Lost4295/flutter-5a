import 'package:flutter/rendering.dart';

import '../../game_engine/contracts/game_view.dart';
import '../../game_engine/rendering/board_renderer.dart';
import '../../network/game/game_session.dart';
import '../../network/game/host_session.dart';

/// L'hôte simule à pas fixe et affiche des positions lissées entre deux pas ;
/// la vue d'un invité est déjà interpolée entre deux snapshots.
GameView renderViewOf(GameSession session) => session is HostSession ? session.renderView : session.view;

final class BoardPainter extends CustomPainter {
    BoardPainter({required this.session, required this.renderer, required super.repaint});

    final GameSession session;
    final BoardRenderer renderer;

    @override
    void paint(Canvas canvas, Size size) {
        if (session.isReady) {
            renderer.render(canvas, size, renderViewOf(session), localPlayerId: session.localPlayerId);
        }
    }

    @override
    bool shouldRepaint(BoardPainter oldDelegate) {
        return oldDelegate.session != session || oldDelegate.renderer != renderer;
    }
}
