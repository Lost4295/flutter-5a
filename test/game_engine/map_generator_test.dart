import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/game_engine/map_generator.dart';
import 'package:bomberman_multiplayer/game_engine/models/tile_type.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
    group('generateMatchMap', () {
        test('has the size of the board', () {
            final map = generateMatchMap((seed: 1, crateDensity: 0.6));

            expect(map, hasLength(GameConstants.mapRows));
            expect(map.every((row) => row.length == GameConstants.mapColumns), isTrue);
        });

        test('closes the board and places a pillar on every other tile', () {
            final map = generateMatchMap((seed: 1, crateDensity: 0.6));

            for (var row = 0; row < GameConstants.mapRows; row++) {
                for (var column = 0; column < GameConstants.mapColumns; column++) {
                    final border =
                        row == 0 || column == 0 || row == GameConstants.mapRows - 1 || column == GameConstants.mapColumns - 1;
                    if (border || (row.isEven && column.isEven)) {
                        expect(map[row][column], TileType.indestructibleWall, reason: '($row, $column)');
                    }
                }
            }
        });

        test('leaves room around every spawn, even full of crates', () {
            final map = generateMatchMap((seed: 1, crateDensity: 1));

            for (final (row, column) in spawnTiles) {
                expect(map[row][column], TileType.empty);
                for (final (dr, dc) in [(0, 1), (0, -1), (1, 0), (-1, 0)]) {
                    expect(map[row + dr][column + dc], isNot(TileType.destructibleWall));
                }
            }
        });

        test('gives the same map for the same seed only', () {
            final first = generateMatchMap((seed: 42, crateDensity: 0.6));

            expect(generateMatchMap((seed: 42, crateDensity: 0.6)), first);
            expect(generateMatchMap((seed: 43, crateDensity: 0.6)), isNot(first));
        });

        test('has no crate when the density is zero', () {
            final map = generateMatchMap((seed: 7, crateDensity: 0));

            expect(map.expand((row) => row), isNot(contains(TileType.destructibleWall)));
        });
    });

    group('generateMatchMapInBackground', () {
        test('gives the same map as on the main thread', () async {
            const request = (seed: 42, crateDensity: 0.6);

            expect(await generateMatchMapInBackground(request), generateMatchMap(request));
        });
    });
}
