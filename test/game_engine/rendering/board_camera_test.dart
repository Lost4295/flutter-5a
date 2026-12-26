import 'dart:ui';

import 'package:bomberman_multiplayer/game_engine/rendering/board_camera.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
    test('shows and centers the whole board when it fits', () {
        final camera = BoardCamera()..layout(const Size(1600, 650), 13, 15);

        expect(camera.tileSize, 50);
        expect(camera.worldToScreen(Offset.zero), const Offset(425, 0));
        expect(camera.worldToScreen(const Offset(15, 13)), const Offset(1175, 650));
    });

    test('converts screen positions back to the world', () {
        final camera = BoardCamera()..layout(const Size(800, 500), 13, 15);
        const world = Offset(3.25, 7.5);

        final result = camera.screenToWorld(camera.worldToScreen(world));

        expect(result.dx, closeTo(world.dx, 1e-9));
        expect(result.dy, closeTo(world.dy, 1e-9));
    });

    test('follows the player on small screens without leaving the board', () {
        const viewport = Size(320, 320);
        final camera = BoardCamera(minTileSize: 40)
            ..follow(const Offset(7.5, 6.5), 0)
            ..layout(viewport, 13, 15);
        expect(camera.worldToScreen(const Offset(7.5, 6.5)), const Offset(160, 160));

        final corner = BoardCamera(minTileSize: 40)
            ..follow(const Offset(1.5, 1.5), 0)
            ..layout(viewport, 13, 15);
        expect(corner.origin, Offset.zero);
    });

    test('moves at the same pace at 60 and 120 fps', () {
        double originAfterQuarterSecond(int fps) {
            final camera = BoardCamera(minTileSize: 40)..follow(const Offset(5, 6.5), 0);
            for (var i = 0; i < fps ~/ 4; i++) {
                camera.follow(const Offset(9, 6.5), 1 / fps);
            }
            camera.layout(const Size(200, 200), 13, 15);
            return camera.origin.dx;
        }

        expect(originAfterQuarterSecond(60), closeTo(originAfterQuarterSecond(120), 1e-6));
    });
}
