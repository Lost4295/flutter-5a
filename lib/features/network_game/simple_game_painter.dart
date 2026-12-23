import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../game_engine/contracts/game_view.dart';
import '../../game_engine/models/tile_type.dart';
import '../../network/game/game_session.dart';

const playerColors = [Colors.blue, Colors.red, Colors.green, Colors.purple];

final class SimpleGamePainter extends CustomPainter {
    SimpleGamePainter({required this.session, required super.repaint});

    final GameSession session;

    final _floor = Paint()..color = const Color(0xFF7CB342);
    final _wall = Paint()..color = const Color(0xFF455A64);
    final _crate = Paint()..color = const Color(0xFF8D6E63);
    final _flame = Paint()..color = const Color(0xCCFF6F00);
    final _bomb = Paint()..color = const Color(0xFF212121);
    final _outline = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke;
    final _player = Paint();

    @override
    void paint(Canvas canvas, Size size) {
        if (!session.isReady) {
            return;
        }
        final view = session.view;
        final tile = min(size.width / view.columns, size.height / view.rows);
        final origin = Offset((size.width - tile * view.columns) / 2, (size.height - tile * view.rows) / 2);

        canvas
            ..save()
            ..translate(origin.dx, origin.dy)
            ..scale(tile);

        _paintTiles(canvas, view);
        for (final flame in view.flames) {
            canvas.drawRect(Rect.fromLTWH(flame.column.toDouble(), flame.row.toDouble(), 1, 1), _flame);
        }
        for (final bomb in view.bombs) {
            canvas.drawCircle(bomb.position, 0.35, _bomb);
        }
        _outline.strokeWidth = 0.08;
        for (final player in view.players) {
            if (!player.isAlive) {
                continue;
            }
            _player.color = playerColors[player.id % playerColors.length];
            canvas.drawCircle(player.position, 0.4, _player);
            if (player.id == session.localPlayerId) {
                canvas.drawCircle(player.position, 0.4, _outline);
            }
        }
        canvas.restore();
    }

    void _paintTiles(Canvas canvas, GameView view) {
        for (var row = 0; row < view.rows; row++) {
            for (var column = 0; column < view.columns; column++) {
                final paint = switch (view.tileAt(row, column)) {
                    TileType.indestructibleWall => _wall,
                    TileType.destructibleWall => _crate,
                    _ => _floor,
                };
                canvas.drawRect(Rect.fromLTWH(column.toDouble(), row.toDouble(), 1.02, 1.02), paint);
            }
        }
    }

    @override
    bool shouldRepaint(SimpleGamePainter oldDelegate) => oldDelegate.session != session;
}
