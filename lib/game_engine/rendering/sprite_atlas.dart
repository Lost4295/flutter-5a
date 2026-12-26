import 'dart:math';
import 'dart:ui';

import '../contracts/game_view.dart';
import '../contracts/player_command.dart';

/// Texture unique qui contient tous les sprites animés du jeu.
///
/// Elle est dessinée une seule fois, au chargement de l'écran de jeu, puis
/// chaque image de jeu ne fait qu'en recopier des morceaux.
final class SpriteAtlas {
    SpriteAtlas._(this.image, this._playerColorCount);

    static const int _columns = 8;
    static const int _rows = 9;
    static const double cellSize = 96;

    /// Pixels de l'atlas par case ; la cellule déborde de la case de 20 %.
    static const double pixelsPerTile = 80;

    static const int maxPlayerColors = 4;
    static const int walkFrames = 3;

    static const int shadow = 0;
    static const int localMarker = 1;
    static const int _bomb = 2;
    static const int _flameCenter = 4;
    static const int _flameHorizontal = 6;
    static const int _flameVertical = 8;
    static const int _bonus = 10;
    static const int _players = 24;

    final Image image;
    final int _playerColorCount;

    static int bomb({required bool hot}) => hot ? _bomb + 1 : _bomb;

    static int flame({required bool horizontal, required bool vertical, required int frame}) {
        final base = horizontal == vertical ? _flameCenter : (horizontal ? _flameHorizontal : _flameVertical);
        return base + frame % 2;
    }

    static int bonus(BonusKind kind) => _bonus + kind.index;

    int player(int id, Direction facing, int frame) => _playerCell(id % _playerColorCount, facing, frame);

    static double cellLeft(int sprite) => (sprite % _columns) * cellSize;

    static double cellTop(int sprite) => (sprite ~/ _columns) * cellSize;

    static int _playerCell(int color, Direction facing, int frame) {
        return _players + (color * Direction.values.length + facing.index) * walkFrames + frame;
    }

    static Future<SpriteAtlas> load(List<Color> playerColors) async {
        assert(playerColors.isNotEmpty && playerColors.length <= maxPlayerColors);
        final recorder = PictureRecorder();
        _paintAll(Canvas(recorder), playerColors);
        final picture = recorder.endRecording();
        final width = (_columns * cellSize).toInt();
        final height = (_rows * cellSize).toInt();
        try {
            return SpriteAtlas._(await picture.toImage(width, height), playerColors.length);
        } finally {
            picture.dispose();
        }
    }

    void dispose() => image.dispose();

    static void _paintAll(Canvas canvas, List<Color> playerColors) {
        _cell(canvas, shadow, _paintShadow);
        _cell(canvas, localMarker, _paintLocalMarker);
        for (final hot in const [false, true]) {
            _cell(canvas, bomb(hot: hot), (canvas) => _paintBomb(canvas, hot: hot));
        }
        for (var frame = 0; frame < 2; frame++) {
            _cell(canvas, _flameCenter + frame, (canvas) => _paintFlame(canvas, frame, horizontal: true, vertical: true));
            _cell(canvas, _flameHorizontal + frame, (canvas) => _paintFlame(canvas, frame, horizontal: true));
            _cell(canvas, _flameVertical + frame, (canvas) => _paintFlame(canvas, frame, vertical: true));
        }
        for (final kind in BonusKind.values) {
            _cell(canvas, bonus(kind), (canvas) => _paintBonus(canvas, kind));
        }
        for (var color = 0; color < playerColors.length; color++) {
            for (final facing in Direction.values) {
                for (var frame = 0; frame < walkFrames; frame++) {
                    _cell(
                        canvas,
                        _playerCell(color, facing, frame),
                        (canvas) => _paintPlayer(canvas, playerColors[color], facing, frame),
                    );
                }
            }
        }
    }

    /// Place l'origine au centre de la cellule, avec la case comme unité.
    static void _cell(Canvas canvas, int sprite, void Function(Canvas canvas) paint) {
        canvas
            ..save()
            ..clipRect(Rect.fromLTWH(cellLeft(sprite), cellTop(sprite), cellSize, cellSize))
            ..translate(cellLeft(sprite) + cellSize / 2, cellTop(sprite) + cellSize / 2)
            ..scale(pixelsPerTile);
        paint(canvas);
        canvas.restore();
    }

    static Paint _fill(Color color) => Paint()..color = color;

    static Paint _stroke(Color color, double width) {
        return Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round;
    }

    static RRect _box(double x, double y, double width, double height, double radius) {
        return RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, y), width: width, height: height),
            Radius.circular(radius),
        );
    }

    static void _paintShadow(Canvas canvas) {
        canvas.drawOval(
            Rect.fromCenter(center: const Offset(0, 0.36), width: 0.66, height: 0.22),
            _fill(const Color(0x55000000)),
        );
    }

    static void _paintLocalMarker(Canvas canvas) {
        canvas.drawOval(
            Rect.fromCenter(center: const Offset(0, 0.36), width: 0.86, height: 0.34),
            _stroke(const Color(0xFFFFFFFF), 0.06),
        );
    }

    static void _paintBomb(Canvas canvas, {required bool hot}) {
        final body = hot ? const Color(0xFFC62828) : const Color(0xFF263238);
        final fuse = Path()
            ..moveTo(0.16, -0.24)
            ..quadraticBezierTo(0.22, -0.42, 0.36, -0.38);
        canvas
            ..drawPath(fuse, _stroke(const Color(0xFFBCAAA4), 0.06))
            ..drawCircle(const Offset(0.37, -0.38), 0.09, _fill(const Color(0xFFFF9800)))
            ..drawCircle(const Offset(0.37, -0.38), 0.045, _fill(const Color(0xFFFFF59D)))
            ..drawCircle(const Offset(0, 0.05), 0.35, _fill(body))
            ..drawCircle(const Offset(-0.12, -0.08), 0.09, _fill(const Color(0x88FFFFFF)));
    }

    static void _paintFlame(Canvas canvas, int frame, {bool horizontal = false, bool vertical = false}) {
        const layers = [(Color(0xFFE64A19), 0.84), (Color(0xFFFF9800), 0.62), (Color(0xFFFFF176), 0.34)];
        final flicker = frame == 0 ? 1.0 : 0.86;
        for (final (color, thickness) in layers) {
            final paint = _fill(color);
            final width = thickness * flicker;
            if (horizontal) {
                canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 1, height: width), paint);
            }
            if (vertical) {
                canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: width, height: 1), paint);
            }
        }
    }

    static void _paintBonus(Canvas canvas, BonusKind kind) {
        const white = Color(0xFFFFFFFF);
        final color = switch (kind) {
            BonusKind.extraBomb => const Color(0xFF1976D2),
            BonusKind.flameUp => const Color(0xFFE64A19),
            BonusKind.speedUp => const Color(0xFF388E3C),
            BonusKind.goldenFlame => const Color(0xFFF9A825),
            BonusKind.vest => const Color(0xFF7B1FA2),
            BonusKind.kick => const Color(0xFF00838F),
            BonusKind.disease => const Color(0xFF37474F),
            BonusKind.extraLife => const Color(0xFFD81B60),
        };
        canvas
            ..drawRRect(_box(0, 0, 0.76, 0.76, 0.16), _fill(white))
            ..drawRRect(_box(0, 0, 0.66, 0.66, 0.12), _fill(color));

        switch (kind) {
            case BonusKind.extraBomb:
                canvas
                    ..drawCircle(const Offset(-0.03, 0.05), 0.18, _fill(white))
                    ..drawLine(const Offset(0.08, -0.1), const Offset(0.18, -0.2), _stroke(white, 0.06));
            case BonusKind.flameUp || BonusKind.goldenFlame:
                final flame = Path()
                    ..moveTo(0.02, -0.26)
                    ..quadraticBezierTo(0.24, 0, 0.18, 0.12)
                    ..quadraticBezierTo(0.12, 0.26, 0, 0.26)
                    ..quadraticBezierTo(-0.2, 0.24, -0.18, 0.06)
                    ..quadraticBezierTo(-0.08, 0, 0.02, -0.26)
                    ..close();
                canvas.drawPath(flame, _fill(white));
            case BonusKind.speedUp:
                final bolt = Path()
                    ..moveTo(0.08, -0.26)
                    ..lineTo(-0.17, 0.05)
                    ..lineTo(-0.01, 0.05)
                    ..lineTo(-0.08, 0.26)
                    ..lineTo(0.17, -0.06)
                    ..lineTo(0.01, -0.06)
                    ..close();
                canvas.drawPath(bolt, _fill(white));
            case BonusKind.vest:
                final shield = Path()
                    ..moveTo(0, -0.25)
                    ..lineTo(0.2, -0.17)
                    ..quadraticBezierTo(0.2, 0.14, 0, 0.26)
                    ..quadraticBezierTo(-0.2, 0.14, -0.2, -0.17)
                    ..close();
                canvas.drawPath(shield, _fill(white));
            case BonusKind.kick:
                final boot = Path()
                    ..moveTo(-0.16, -0.24)
                    ..lineTo(0.03, -0.24)
                    ..lineTo(0.03, 0.02)
                    ..quadraticBezierTo(0.22, 0.04, 0.22, 0.2)
                    ..lineTo(-0.16, 0.2)
                    ..close();
                canvas.drawPath(boot, _fill(white));
            case BonusKind.disease:
                for (var i = 0; i < 8; i++) {
                    final spike = Offset.fromDirection(i * pi / 4, 0.24);
                    canvas
                        ..drawLine(Offset.zero, spike, _stroke(const Color(0xFF9CCC65), 0.04))
                        ..drawCircle(spike, 0.035, _fill(const Color(0xFF9CCC65)));
                }
                canvas
                    ..drawCircle(Offset.zero, 0.16, _fill(const Color(0xFF9CCC65)))
                    ..drawCircle(const Offset(-0.05, -0.04), 0.035, _fill(color))
                    ..drawCircle(const Offset(0.06, 0.05), 0.03, _fill(color));
            case BonusKind.extraLife:
                final heart = Path()
                    ..moveTo(0, 0.24)
                    ..cubicTo(-0.36, -0.02, -0.2, -0.3, 0, -0.1)
                    ..cubicTo(0.2, -0.3, 0.36, -0.02, 0, 0.24)
                    ..close();
                canvas.drawPath(heart, _fill(white));
        }
    }

    /// Petit robot : deux pieds, un corps à la couleur du joueur et une visière
    /// qui se décale dans la direction du regard.
    static void _paintPlayer(Canvas canvas, Color color, Direction facing, int frame) {
        const white = Color(0xFFFFFFFF);
        final dark = Color.lerp(color, const Color(0xFF000000), 0.45)!;
        final light = Color.lerp(color, white, 0.35)!;
        final side = switch (facing) {
            Direction.left => -1.0,
            Direction.right => 1.0,
            _ => 0.0,
        };
        final step = switch (frame) {
            1 => 0.07,
            2 => -0.07,
            _ => 0.0,
        };

        final Offset leftFoot;
        final Offset rightFoot;
        if (side == 0) {
            leftFoot = Offset(-0.14, 0.33 - max(step, 0.0));
            rightFoot = Offset(0.14, 0.33 + min(step, 0.0));
        } else {
            leftFoot = Offset(-0.08 + step * 1.5, 0.33);
            rightFoot = Offset(0.08 - step * 1.5, 0.33);
        }
        canvas
            ..drawRRect(_box(leftFoot.dx, leftFoot.dy, 0.2, 0.15, 0.06), _fill(dark))
            ..drawRRect(_box(rightFoot.dx, rightFoot.dy, 0.2, 0.15, 0.06), _fill(dark))
            ..drawRRect(_box(0, -0.03, 0.68, 0.68, 0.24), _fill(dark))
            ..drawRRect(_box(0, -0.05, 0.6, 0.6, 0.2), _fill(color))
            ..drawRRect(_box(-0.02, -0.28, 0.34, 0.07, 0.035), _fill(light));

        if (facing == Direction.up) {
            canvas.drawRRect(_box(0, 0, 0.3, 0.26, 0.06), _fill(dark));
            return;
        }
        final eyeGap = side == 0 ? 0.1 : 0.07;
        final faceX = side * 0.12;
        canvas
            ..drawRRect(_box(faceX, -0.07, side == 0 ? 0.46 : 0.36, 0.24, 0.1), _fill(const Color(0xFF1C262B)))
            ..drawOval(Rect.fromCenter(center: Offset(faceX - eyeGap, -0.07), width: 0.08, height: 0.13), _fill(white))
            ..drawOval(Rect.fromCenter(center: Offset(faceX + eyeGap, -0.07), width: 0.08, height: 0.13), _fill(white));
    }
}
