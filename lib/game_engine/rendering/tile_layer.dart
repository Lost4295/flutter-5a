import 'dart:ui';

import '../contracts/game_view.dart';
import '../models/tile_type.dart';

/// Sol, murs et caisses, enregistrés une fois dans une [Picture] et rejoués
/// tels quels tant que la grille ne change pas.
final class TileLayer {
    final Paint _floor = Paint()..color = const Color(0xFF6FA84B);
    final Paint _floorAlternate = Paint()..color = const Color(0xFF78B354);
    final Paint _wallSide = Paint()..color = const Color(0xFF37474F);
    final Paint _wallTop = Paint()..color = const Color(0xFF78909C);
    final Paint _wallShine = Paint()..color = const Color(0xFF90A4AE);
    final Paint _crateSide = Paint()..color = const Color(0xFF5D4037);
    final Paint _crateTop = Paint()..color = const Color(0xFFA9744F);
    final Paint _cratePlank = Paint()
        ..color = const Color(0xFF7B5239)
        ..strokeWidth = 0.05;

    final List<TileType> _tiles = [];
    int _columns = 0;
    Picture? _picture;
    int _recordCount = 0;

    /// Nombre d'enregistrements effectués depuis la création.
    int get recordCount => _recordCount;

    void paint(Canvas canvas, GameView view) {
        var picture = _picture;
        if (picture == null || _hasChanged(view)) {
            picture?.dispose();
            picture = _record(view);
            _picture = picture;
        }
        canvas.drawPicture(picture);
    }

    void dispose() {
        _picture?.dispose();
        _picture = null;
    }

    bool _hasChanged(GameView view) {
        if (_columns != view.columns || _tiles.length != view.rows * view.columns) {
            return true;
        }
        var index = 0;
        for (var row = 0; row < view.rows; row++) {
            for (var column = 0; column < view.columns; column++) {
                if (_tiles[index++] != view.tileAt(row, column)) {
                    return true;
                }
            }
        }
        return false;
    }

    Picture _record(GameView view) {
        _recordCount++;
        _columns = view.columns;
        _tiles.clear();

        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(Rect.fromLTWH(0, 0, view.columns.toDouble(), view.rows.toDouble()), _floor);
        for (var row = 0; row < view.rows; row++) {
            for (var column = 0; column < view.columns; column++) {
                final tile = view.tileAt(row, column);
                _tiles.add(tile);
                final x = column.toDouble();
                final y = row.toDouble();
                switch (tile) {
                    case TileType.indestructibleWall:
                        _paintWall(canvas, x, y);
                    case TileType.destructibleWall:
                        _paintCrate(canvas, x, y);
                    default:
                        if ((row + column).isEven) {
                            canvas.drawRect(Rect.fromLTWH(x, y, 1, 1), _floorAlternate);
                        }
                }
            }
        }
        return recorder.endRecording();
    }

    void _paintWall(Canvas canvas, double x, double y) {
        canvas
            ..drawRect(Rect.fromLTWH(x, y, 1, 1), _wallSide)
            ..drawRRect(
                RRect.fromRectAndRadius(Rect.fromLTWH(x + 0.03, y + 0.03, 0.94, 0.8), const Radius.circular(0.1)),
                _wallTop,
            )
            ..drawRRect(
                RRect.fromRectAndRadius(Rect.fromLTWH(x + 0.12, y + 0.1, 0.76, 0.12), const Radius.circular(0.06)),
                _wallShine,
            );
    }

    void _paintCrate(Canvas canvas, double x, double y) {
        canvas
            ..drawRRect(
                RRect.fromRectAndRadius(Rect.fromLTWH(x + 0.03, y + 0.03, 0.94, 0.94), const Radius.circular(0.08)),
                _crateSide,
            )
            ..drawRRect(
                RRect.fromRectAndRadius(Rect.fromLTWH(x + 0.08, y + 0.06, 0.84, 0.8), const Radius.circular(0.05)),
                _crateTop,
            )
            ..drawLine(Offset(x + 0.08, y + 0.33), Offset(x + 0.92, y + 0.33), _cratePlank)
            ..drawLine(Offset(x + 0.08, y + 0.6), Offset(x + 0.92, y + 0.6), _cratePlank);
    }
}
