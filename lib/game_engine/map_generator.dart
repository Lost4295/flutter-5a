import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/constants/game_constants.dart';
import 'models/tile_type.dart';

typedef MapRequest = ({int seed, double crateDensity});

typedef TileMap = List<List<TileType>>;

const spawnTiles = [
    (1, 1),
    (1, GameConstants.mapColumns - 2),
    (GameConstants.mapRows - 2, 1),
    (GameConstants.mapRows - 2, GameConstants.mapColumns - 2),
];

TileMap generateMatchMap(MapRequest request) {
    final random = Random(request.seed);
    return List.generate(
        GameConstants.mapRows,
        (row) => List.generate(GameConstants.mapColumns, (column) {
            final isBorder =
                row == 0 ||
                column == 0 ||
                row == GameConstants.mapRows - 1 ||
                column == GameConstants.mapColumns - 1;
            if (isBorder || (row.isEven && column.isEven)) {
                return TileType.indestructibleWall;
            }
            final isNearSpawn = spawnTiles.any(
                (spawn) => (row - spawn.$1).abs() + (column - spawn.$2).abs() <= 1,
            );
            if (!isNearSpawn && random.nextDouble() < request.crateDensity) {
                return TileType.destructibleWall;
            }
            return TileType.empty;
        }),
    );
}

Future<TileMap> generateMatchMapInBackground(MapRequest request) {
    return compute(generateMatchMap, request, debugLabel: 'map generation');
}
