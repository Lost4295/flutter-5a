import 'dart:convert';

import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/engine_game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/game_simulation_provider.dart';
import 'package:bomberman_multiplayer/game_engine/models/bonus.dart';
import 'package:bomberman_multiplayer/game_engine/models/player.dart';
import 'package:bomberman_multiplayer/game_engine/models/tile_type.dart';
import 'package:bomberman_multiplayer/network/game/snapshot_codec.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const dt = GameConstants.fixedDeltaTime;

EngineGameSimulation newGame({int players = 2, int seed = 1, double crateDensity = 0}) {
    return EngineGameSimulation(
        GameSetup(seed: seed, players: [for (var i = 0; i < players; i++) PlayerSlot(playerId: i, spawnIndex: i)]),
        crateDensity: crateDensity,
    );
}

List<GameEvent> run(EngineGameSimulation game, double seconds) {
    return [for (var i = 0; i < (seconds / dt).round(); i++) ...game.step(dt)];
}

String gridOf(GameView view) {
    return [
        for (var row = 0; row < view.rows; row++)
            for (var column = 0; column < view.columns; column++) view.tileAt(row, column).index,
    ].join();
}

void dropBonus(EngineGameSimulation game, BonusType type, {required int row, required int column}) {
    const tile = GameConstants.tileSize;
    game.state.bonusSystem.bonuses.add(
        Bonus(id: 100 + type.index, type: type, position: Offset((column + 0.5) * tile, (row + 0.5) * tile)),
    );
}

void main() {
    test('is the engine used by online games', () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final factory = container.read(gameSimulationFactoryProvider);

        expect(factory(const GameSetup(seed: 1, players: [])), isA<EngineGameSimulation>());
    });

    group('start', () {
        test('places up to four players in the corners, in tiles', () {
            final game = newGame(players: 4, crateDensity: 1);

            expect(
                game.players.map((player) => player.position),
                const [Offset(1.5, 1.5), Offset(13.5, 1.5), Offset(1.5, 11.5), Offset(13.5, 11.5)],
            );
            expect([game.tileAt(1, 1), game.tileAt(1, 2), game.tileAt(2, 1)], everyElement(TileType.empty));
        });

        test('builds the same map from the same seed only', () {
            final map = gridOf(newGame(seed: 5, crateDensity: 0.6));

            expect(gridOf(newGame(seed: 5, crateDensity: 0.6)), map);
            expect(gridOf(newGame(seed: 6, crateDensity: 0.6)), isNot(map));
        });
    });

    group('movement', () {
        test('moves at the announced speed and stops when released', () {
            final game = newGame();
            game.apply(0, const MoveCommand(Direction.right));
            run(game, 1);
            expect(game.players.first.position.dx, closeTo(1.5 + game.players.first.speed, 0.06));

            game.apply(0, const MoveCommand(null));
            final stopped = game.players.first.position;
            run(game, 0.5);
            expect(game.players.first.position, stopped);
        });

        test('turns into a corridor even when slightly off its center', () {
            final game = newGame();
            game.apply(0, const MoveCommand(Direction.right));
            while (game.players.first.position.dx < 3.2) {
                game.step(dt);
            }
            game.apply(0, const MoveCommand(Direction.down));
            run(game, 0.6);

            expect(game.players.first.position.dx, closeTo(3.5, 0.01));
            expect(game.players.first.position.dy, greaterThan(2));
        });
    });

    group('bombs', () {
        test('announces the bomb, its explosion, the elimination and the winner', () {
            final game = newGame()..apply(0, const PlaceBombCommand());

            final events = run(game, GameConstants.bombExplosionDelay + 0.1);

            expect(events.map((event) => event.runtimeType), [BombPlaced, BombExploded, PlayerEliminated, MatchEnded]);
            expect((events.last as MatchEnded).winnerId, 1);
            expect(game.isOver, isTrue);
            expect(game.winnerId, 1);
            expect(game.flames, isNotEmpty);
            expect(game.step(dt), isEmpty);
        });

        test('is a draw when everyone is eliminated at once', () {
            final game = newGame()
                ..apply(0, const PlaceBombCommand())
                ..apply(1, const PlaceBombCommand());

            run(game, GameConstants.bombExplosionDelay + 0.1);

            expect(game.isOver, isTrue);
            expect(game.winnerId, isNull);
        });

        test('never reports two flames on the same tile', () {
            final game = newGame(players: 1)..apply(0, const PlaceBombCommand());
            game.step(dt);
            game.state.players.first
                ..bombCapacity = 2
                ..health = 9;
            game.apply(0, const MoveCommand(Direction.right));
            run(game, 0.4);
            game.apply(0, const PlaceBombCommand());
            run(game, GameConstants.bombExplosionDelay - 0.3);

            final tiles = [for (final flame in game.flames) (flame.row, flame.column)];
            expect(tiles, isNotEmpty);
            expect(tiles.toSet(), hasLength(tiles.length));
        });
    });

    group('bonuses', () {
        test('appear where a crate was destroyed', () {
            final game = newGame();
            while (game.state.bonusSystem.bonuses.isEmpty) {
                game.state.bonusSystem.trySpawnBonus(5, 7);
            }
            game.step(dt);

            expect((game.bonuses.first.row, game.bonuses.first.column), (5, 7));
        });

        test('are announced and removed once collected', () {
            final game = newGame();
            dropBonus(game, BonusType.speed, row: 1, column: 2);
            final speed = game.players.first.speed;
            game.step(dt);
            expect(game.bonuses.single.kind, BonusKind.speedUp);

            game.apply(0, const MoveCommand(Direction.right));
            final collected = run(game, 0.5).whereType<BonusCollected>().single;

            expect((collected.playerId, collected.kind), (0, BonusKind.speedUp));
            expect(game.bonuses, isEmpty);
            expect(game.players.first.speed, greaterThan(speed));
        });

        test('an extra life turns an elimination into a hit', () {
            final game = newGame();
            dropBonus(game, BonusType.extraLife, row: 1, column: 1);
            game.step(dt);
            expect(game.players.first.health, 2);

            game.apply(0, const PlaceBombCommand());
            final events = run(game, GameConstants.bombExplosionDelay + 0.1);

            expect(events.whereType<PlayerHit>().single.remainingHealth, 1);
            expect(events.whereType<PlayerEliminated>(), isEmpty);
            expect(game.isOver, isFalse);
        });

        test('all reach the guests through a snapshot', () {
            final game = newGame();
            for (final type in BonusType.values) {
                dropBonus(game, type, row: 5, column: 3 + type.index);
            }
            game.step(dt);

            final json = jsonDecode(encodeSnapshot(game, const [])) as Map<String, Object?>;
            final received = decodeSnapshot(json)!.view.bonuses;

            expect(
                [for (final bonus in received) (bonus.row, bonus.column, bonus.kind)],
                [for (final type in BonusType.values) (5, 3 + type.index, bonusKindOf(type))],
            );
        });

        test('every engine bonus has its own kind', () {
            expect(BonusType.values.map(bonusKindOf).toSet(), hasLength(BonusKind.values.length));
        });
    });

    group('diseases', () {
        test('inverted keys send the player the other way, at once', () {
            final game = newGame()..apply(0, const MoveCommand(Direction.right));
            run(game, 1);
            final before = game.players.first.position.dx;
            game.state.players.first.diseaseEffect = DiseaseEffect.invertedKeys;
            run(game, 0.3);

            expect(game.players.first.position.dx, lessThan(before));
            expect(game.players.first.facing, Direction.left);
        });

        test('automatic bombs are placed while the player moves', () {
            final game = newGame();
            game.state.players.first
                ..diseaseEffect = DiseaseEffect.autoBombs
                ..health = 99;
            game.apply(0, const MoveCommand(Direction.right));

            expect(run(game, 17).whereType<BombPlaced>(), isNotEmpty);
        });
    });
}
