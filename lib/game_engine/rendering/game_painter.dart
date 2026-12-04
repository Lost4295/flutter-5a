import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants/game_constants.dart';
import '../game_loop.dart';
import '../models/bonus.dart';
import '../models/tile_type.dart';

class GamePainter extends CustomPainter {
  final GameLoop gameLoop;

  final Paint _backgroundPaint = Paint()..color = const Color(0xFF17212B);

  final Paint _emptyPaint = Paint()..color = const Color(0xFF34495E);

  final Paint _wallPaint = Paint()..color = const Color(0xFF687C8F);

  final Paint _blockPaint = Paint()..color = const Color(0xFFB97745);

  final Paint _playerPaint = Paint()..color = const Color(0xFF3498DB);

  final Paint _playerBorderPaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  final Paint _gridPaint = Paint()
    ..color = const Color(0xFF263746)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;

  final Paint _bombPaint = Paint()..color = const Color(0xFF202020);

  final Paint _bombHighlightPaint = Paint()..color = const Color(0xFF626262);

  final Paint _fusePaint = Paint()
    ..color = const Color(0xFFFFD166)
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;

  final Paint _fireOuterPaint = Paint()..color = const Color(0xFFFF6B00);

  final Paint _fireInnerPaint = Paint()..color = const Color(0xFFFFD43B);

  final Paint _rangeBonusPaint = Paint()..color = const Color(0xFFFF6B00);

  final Paint _speedBonusPaint = Paint()..color = const Color(0xFF27AE60);

  final Paint _capacityBonusPaint = Paint()..color = const Color(0xFF3498DB);

  final Paint _goldenFlameBonusPaint = Paint()
    ..color = const Color.fromARGB(255, 255, 98, 0);

  final Paint _vestBonusPaint = Paint()..color = const Color(0xFF8E44AD);

  final Paint _diseaseBonusPaint = Paint()..color = const Color(0xFF4A412A);

  final Paint _extraLifeBonusPaint = Paint()
    ..color = const Color.fromARGB(255, 237, 172, 165);

  final Paint _bonusBorderPaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  GamePainter(this.gameLoop) : super(repaint: gameLoop);

  @override
  void paint(Canvas canvas, Size size) {
    final map = gameLoop.state.map;

    final rows = GameConstants.mapRows;
    final columns = GameConstants.mapColumns;

    final tileSize = math.min(size.width / columns, size.height / rows);

    final boardWidth = tileSize * columns;
    final boardHeight = tileSize * rows;

    final offsetX = (size.width - boardWidth) / 2;
    final offsetY = (size.height - boardHeight) / 2;

    canvas.drawRect(Offset.zero & size, _backgroundPaint);

    canvas.save();
    canvas.translate(offsetX, offsetY);

    // 1. Dessin de la carte.
    for (int row = 0; row < rows; row++) {
      for (int column = 0; column < columns; column++) {
        final tile = map[row][column];

        final rect = Rect.fromLTWH(
          column * tileSize,
          row * tileSize,
          tileSize,
          tileSize,
        );

        switch (tile) {
          case TileType.empty:
            canvas.drawRect(rect, _emptyPaint);
            break;
          case TileType.indestructibleWall:
            canvas.drawRect(rect, _wallPaint);
            break;
          case TileType.destructibleWall:
            canvas.drawRect(rect, _blockPaint);
            break;
          default:
            canvas.drawRect(rect, _emptyPaint);
            break;
        }

        canvas.drawRect(rect, _gridPaint);
      }
    }

    final scale = tileSize / GameConstants.tileSize;

    // 2. Dessin des explosions.
    for (final explosion in gameLoop.state.explosionSystem.explosions) {
      final center = Offset(
        explosion.position.dx * scale,
        explosion.position.dy * scale,
      );

      final outerRect = Rect.fromCenter(
        center: center,
        width: tileSize * 0.85,
        height: tileSize * 0.85,
      );

      final innerRect = Rect.fromCenter(
        center: center,
        width: tileSize * 0.48,
        height: tileSize * 0.48,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(outerRect, Radius.circular(tileSize * 0.2)),
        _fireOuterPaint,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(innerRect, Radius.circular(tileSize * 0.2)),
        _fireInnerPaint,
      );
    }

    // 3. Dessin des bonus.
    for (final bonus in gameLoop.state.bonusSystem.bonuses) {
      final center = Offset(
        bonus.position.dx * scale,
        bonus.position.dy * scale,
      );

      final radius = tileSize * 0.3;

      Paint bonusPaint;
      String symbol;

      switch (bonus.type) {
        case BonusType.explosionRange:
          bonusPaint = _rangeBonusPaint;
          symbol = '🔥';
          break;

        case BonusType.speed:
          bonusPaint = _speedBonusPaint;
          symbol = '⚡';
          break;

        case BonusType.bombCapacity:
          bonusPaint = _capacityBonusPaint;
          symbol = '💣';
          break;

        case BonusType.goldenFlame:
          bonusPaint = _goldenFlameBonusPaint;
          symbol = '🌟';
          break;
        case BonusType.vest:
          bonusPaint = _vestBonusPaint;
          symbol = '🧥';
          break;
        case BonusType.kick:
          bonusPaint = _speedBonusPaint;
          symbol = '👟';
          break;
        case BonusType.disease:
          bonusPaint = _diseaseBonusPaint;
          symbol = '🦠';
          break;
        case BonusType.extraLife:
          bonusPaint = _extraLifeBonusPaint;
          symbol = '❤️';
          break;
      }

      canvas.drawCircle(center, radius, bonusPaint);
      canvas.drawCircle(center, radius, _bonusBorderPaint);

      final textPainter = TextPainter(
        text: TextSpan(
          text: symbol,
          style: TextStyle(fontSize: tileSize * 0.38),
        ),
        textDirection: TextDirection.ltr,
      );

      textPainter.layout();

      textPainter.paint(
        canvas,
        Offset(
          center.dx - textPainter.width / 2,
          center.dy - textPainter.height / 2,
        ),
      );
    }

    // 4. Dessin des bombes.
    for (final bomb in gameLoop.state.bombSystem.bombs) {
      if (bomb.hasExploded) continue;

      final center = Offset(bomb.position.dx * scale, bomb.position.dy * scale);

      final radius = 13.0 * scale;

      canvas.drawCircle(center, radius, _bombPaint);

      canvas.drawCircle(
        Offset(center.dx - radius * 0.3, center.dy - radius * 0.3),
        radius * 0.3,
        _bombHighlightPaint,
      );

      final fuseStart = Offset(
        center.dx + radius * 0.5,
        center.dy - radius * 0.7,
      );

      final fuseEnd = Offset(
        center.dx + radius * 0.9,
        center.dy - radius * 1.2,
      );

      canvas.drawLine(fuseStart, fuseEnd, _fusePaint);
    }

    // 5. Dessin des joueurs.
    for (final player in gameLoop.state.players) {
      if (!player.isAlive) continue;
      if (player.isInvincible) {
        final auraPaint = Paint()
          ..color = const Color(0x99FF69B4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5;

        canvas.drawCircle(player.position, 23, auraPaint);
      }

      final playerCenter = Offset(
        player.position.dx * scale,
        player.position.dy * scale,
      );

      final radius = 14.0 * scale;

      canvas.drawCircle(playerCenter, radius, _playerPaint);
      canvas.drawCircle(playerCenter, radius, _playerBorderPaint);
      // Affichage des vies au-dessus du joueur.
      if (player.health > 0) {
        final heartsPainter = TextPainter(
          text: TextSpan(
            text: '❤️' * player.health,
            style: TextStyle(fontSize: tileSize * 0.30),
          ),
          textDirection: TextDirection.ltr,
        );

        heartsPainter.layout();

        heartsPainter.paint(
          canvas,
          Offset(
            playerCenter.dx - heartsPainter.width / 2,
            playerCenter.dy - radius - heartsPainter.height - 4,
          ),
        );
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) {
    return oldDelegate.gameLoop != gameLoop;
  }
}
