import 'dart:ui';

import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/rendering/board_renderer.dart';
import 'package:bomberman_multiplayer/game_engine/models/tile_type.dart';
import 'package:bomberman_multiplayer/game_engine/rendering/sprite_atlas.dart';
import 'package:bomberman_multiplayer/network/game/snapshot_view.dart';
import 'package:flutter_test/flutter_test.dart';

const boardSize = Size(720, 624);
const colors = [Color(0xFF2196F3), Color(0xFFF44336), Color(0xFF4CAF50), Color(0xFF9C27B0)];
const dt = GameConstants.fixedDeltaTime;

void main() {
    TestWidgetsFlutterBinding.ensureInitialized();

    late FakeGameSimulation simulation;
    late BoardRenderer renderer;

    setUp(() {
        simulation = FakeGameSimulation(
            GameSetup(seed: 1, players: [for (var i = 0; i < 4; i++) PlayerSlot(playerId: i, spawnIndex: i)]),
        );
        renderer = BoardRenderer();
    });

    tearDown(() => renderer.dispose());

    void renderFrame() {
        final recorder = PictureRecorder();
        renderer.render(Canvas(recorder), boardSize, simulation, localPlayerId: 0);
        recorder.endRecording().dispose();
    }

    void advance(int steps) {
        for (var i = 0; i < steps; i++) {
            simulation.step(dt);
            renderer.update(simulation, localPlayerId: 0, dt: dt);
        }
    }

    test('draws the board while the sprites are still loading', () {
        advance(1);
        renderFrame();

        expect(renderer.tiles.recordCount, 1);
        expect(renderer.spriteCount, 0);
    });

    test('records the static board again only when a crate is destroyed', () async {
        renderer.atlas = await SpriteAtlas.load(colors);
        for (var i = 0; i < 60; i++) {
            advance(1);
            renderFrame();
        }
        expect(renderer.tiles.recordCount, 1);

        simulation.apply(0, const PlaceBombCommand());
        advance(200);
        renderFrame();
        renderFrame();
        expect(renderer.tiles.recordCount, 2);
    });

    test('draws one shadow and one body per player, plus the local marker', () async {
        renderer.atlas = await SpriteAtlas.load(colors);
        advance(1);
        renderFrame();
        expect(renderer.spriteCount, 9);

        simulation.apply(0, const PlaceBombCommand());
        advance(1);
        renderFrame();
        expect(renderer.spriteCount, 11);
    });

    test('hides a bonus until its crate is destroyed', () async {
        renderer.atlas = await SpriteAtlas.load(colors);

        int spritesWithBonusOn(TileType tile) {
            final view = SnapshotView(
                tick: 1,
                rows: 1,
                columns: 1,
                tiles: [tile],
                players: const [],
                bombs: const [],
                flames: const [],
                bonuses: const [SnapshotBonus(id: 1, row: 0, column: 0, kind: BonusKind.flameUp)],
                isOver: false,
                winnerId: null,
            );
            final recorder = PictureRecorder();
            renderer.render(Canvas(recorder), boardSize, view, localPlayerId: 0);
            recorder.endRecording().dispose();
            return renderer.spriteCount;
        }

        expect(spritesWithBonusOn(TileType.destructibleWall), 0);
        expect(spritesWithBonusOn(TileType.empty), 1);
    });

    test('stops drawing an eliminated player after the animation', () async {
        renderer.atlas = await SpriteAtlas.load(colors);
        simulation.apply(0, const PlaceBombCommand());
        while (simulation.players.first.isAlive) {
            advance(1);
        }
        advance(60);
        renderFrame();
        expect(renderer.spriteCount, 6);
    });
}
