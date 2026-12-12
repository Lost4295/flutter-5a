import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/game_simulation_provider.dart';
import 'package:bomberman_multiplayer/game_engine/models/tile_type.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const dt = GameConstants.fixedDeltaTime;

GameSetup setupFor(int playerCount, {int seed = 1}) {
    return GameSetup(
        seed: seed,
        players: [for (var slot = 0; slot < playerCount; slot++) PlayerSlot(playerId: slot, spawnIndex: slot)],
    );
}

FakeGameSimulation emptyArena(int playerCount) {
    return FakeGameSimulation(setupFor(playerCount), crateDensity: 0);
}

List<GameEvent> run(GameSimulation simulation, double seconds) {
    final events = <GameEvent>[];
    final steps = (seconds / dt).round();
    for (var i = 0; i < steps; i++) {
        events.addAll(simulation.step(dt));
    }
    return events;
}

PlayerView playerOf(GameSimulation simulation, int id) {
    return simulation.view.players.firstWhere((player) => player.id == id);
}

String mapOf(GameView view) {
    final buffer = StringBuffer();
    for (var row = 0; row < view.rows; row++) {
        for (var column = 0; column < view.columns; column++) {
            buffer.write(switch (view.tileAt(row, column)) {
                TileType.indestructibleWall => '#',
                TileType.destructibleWall => 'x',
                _ => '.',
            });
        }
        buffer.writeln();
    }
    return buffer.toString();
}

void main() {
    group('map', () {
        test('has the size of the game constants', () {
            final view = emptyArena(2).view;

            expect(view.rows, GameConstants.mapRows);
            expect(view.columns, GameConstants.mapColumns);
        });

        test('has walls on the border and pillars on even tiles', () {
            final view = emptyArena(2).view;

            expect(view.tileAt(0, 5), TileType.indestructibleWall);
            expect(view.tileAt(6, 0), TileType.indestructibleWall);
            expect(view.tileAt(2, 2), TileType.indestructibleWall);
            expect(view.tileAt(1, 1), TileType.empty);
        });

        test('keeps the spawn corners free of crates', () {
            final view = FakeGameSimulation(setupFor(4), crateDensity: 1).view;

            for (var spawn = 0; spawn < 4; spawn++) {
                final (row, column) = FakeGameSimulation.spawnTile(spawn);
                expect(view.tileAt(row, column), TileType.empty);
            }
            expect(view.tileAt(1, 2), TileType.empty);
            expect(view.tileAt(1, 3), TileType.destructibleWall);
        });

        test('is the same for the same seed and different for another seed', () {
            final first = mapOf(FakeGameSimulation(setupFor(2, seed: 7)).view);
            final same = mapOf(FakeGameSimulation(setupFor(2, seed: 7)).view);
            final other = mapOf(FakeGameSimulation(setupFor(2, seed: 8)).view);

            expect(same, first);
            expect(other, isNot(first));
        });
    });

    group('players', () {
        test('start in their corner, in tile units', () {
            final view = emptyArena(4).view;

            expect(view.players.map((player) => player.position), const [
                Offset(1.5, 1.5),
                Offset(13.5, 1.5),
                Offset(1.5, 11.5),
                Offset(13.5, 11.5),
            ]);
        });

        test('move at their speed and stop on a tile center when released', () {
            final simulation = emptyArena(2);

            simulation.apply(0, const MoveCommand(Direction.right));
            run(simulation, 0.5);
            expect(playerOf(simulation, 0).position.dx, closeTo(1.5 + 1.5, 0.06));

            simulation.apply(0, const MoveCommand(null));
            run(simulation, 1);
            expect(playerOf(simulation, 0).position, const Offset(3.5, 1.5));
        });

        test('face the direction they were asked to go', () {
            final simulation = emptyArena(2);

            simulation.apply(0, const MoveCommand(Direction.right));
            run(simulation, 0.1);

            expect(playerOf(simulation, 0).facing, Direction.right);
        });

        test('are blocked by walls', () {
            final simulation = emptyArena(2);

            simulation.apply(0, const MoveCommand(Direction.up));
            run(simulation, 1);

            expect(playerOf(simulation, 0).position, const Offset(1.5, 1.5));
            expect(playerOf(simulation, 0).facing, Direction.up);
        });

        test('can turn back in the middle of a tile', () {
            final simulation = emptyArena(2);
            simulation.apply(0, const MoveCommand(Direction.right));
            run(simulation, 0.2);

            simulation.apply(0, const MoveCommand(Direction.left));
            run(simulation, 1);

            expect(playerOf(simulation, 0).position, const Offset(1.5, 1.5));
        });

        test('ignore commands for an unknown player', () {
            final simulation = emptyArena(2);

            simulation.apply(9, const MoveCommand(Direction.right));
            run(simulation, 1);

            expect(playerOf(simulation, 0).position, const Offset(1.5, 1.5));
        });
    });

    group('bombs', () {
        test('are placed on the player tile with an event', () {
            final simulation = emptyArena(2);

            simulation.apply(0, const PlaceBombCommand());
            final events = simulation.step(dt);

            expect(events.single, isA<BombPlaced>().having((e) => e.playerId, 'playerId', 0));
            expect(simulation.view.bombs.single.position, const Offset(1.5, 1.5));
            expect(simulation.view.bombs.single.ownerId, 0);
        });

        test('are limited by the bomb capacity', () {
            final simulation = emptyArena(2);

            simulation.apply(0, const PlaceBombCommand());
            simulation.step(dt);
            simulation.apply(0, const MoveCommand(Direction.right));
            run(simulation, 0.4);
            simulation.apply(0, const PlaceBombCommand());
            simulation.step(dt);

            expect(simulation.view.bombs, hasLength(1));
        });

        test('block the way of players', () {
            final simulation = emptyArena(2);
            simulation.apply(0, const MoveCommand(Direction.right));
            run(simulation, 0.4);
            simulation.apply(0, const PlaceBombCommand());
            simulation.apply(0, const MoveCommand(Direction.left));
            run(simulation, 0.4);

            simulation.apply(0, const MoveCommand(Direction.right));
            run(simulation, 0.5);

            expect(playerOf(simulation, 0).position.dx, lessThan(2.5));
        });

        test('explode after the delay in a cross stopped by walls', () {
            final simulation = emptyArena(2);
            simulation.apply(0, const MoveCommand(Direction.right));
            run(simulation, 1 / 3);
            simulation.apply(0, const MoveCommand(null));
            run(simulation, 0.1);
            simulation.apply(0, const PlaceBombCommand());
            simulation.step(dt);
            simulation.apply(0, const MoveCommand(Direction.left));

            final events = run(simulation, GameConstants.bombExplosionDelay);

            expect(events.whereType<BombExploded>(), hasLength(1));
            final flames = {for (final flame in simulation.view.flames) (flame.row, flame.column)};
            expect(flames, containsAll(const [(1, 2), (1, 3), (1, 4), (1, 1)]));
            expect(flames, isNot(contains((0, 2))));
            expect(flames, isNot(contains((2, 2))));
        });

        test('destroy the first crate in each direction', () {
            final simulation = FakeGameSimulation(setupFor(2), crateDensity: 1);

            simulation.apply(0, const PlaceBombCommand());
            simulation.step(dt);
            simulation.apply(0, const MoveCommand(Direction.down));
            run(simulation, 0.4);
            simulation.apply(0, const MoveCommand(null));
            run(simulation, GameConstants.bombExplosionDelay);

            expect(simulation.view.tileAt(1, 3), TileType.empty);
            expect(simulation.view.tileAt(1, 4), TileType.destructibleWall);
        });

        test('leave flames that disappear after half a second', () {
            final simulation = emptyArena(2);
            simulation.apply(0, const PlaceBombCommand());
            simulation.step(dt);
            simulation.apply(0, const MoveCommand(Direction.down));
            run(simulation, GameConstants.bombExplosionDelay);
            expect(simulation.view.flames, isNotEmpty);

            run(simulation, 0.5 + dt);

            expect(simulation.view.flames, isEmpty);
        });

        test('set off other bombs in their blast', () {
            final simulation = emptyArena(2);
            simulation.apply(0, const PlaceBombCommand());
            simulation.step(dt);
            simulation.apply(0, const MoveCommand(Direction.right));
            run(simulation, 1 / 3 + dt);
            simulation.apply(0, const MoveCommand(null));
            (simulation.view.players.first as FakePlayer).bombCapacity = 2;
            run(simulation, 0.4);
            simulation.apply(0, const PlaceBombCommand());
            simulation.step(dt);

            final events = run(simulation, GameConstants.bombExplosionDelay - 0.4);

            expect(events.whereType<BombExploded>(), hasLength(2));
        });
    });

    group('end of the match', () {
        test('eliminates a player caught in a blast and names the winner', () {
            final simulation = emptyArena(2);

            simulation.apply(0, const PlaceBombCommand());
            final events = run(simulation, GameConstants.bombExplosionDelay + dt);

            expect(events.whereType<PlayerEliminated>().single.playerId, 0);
            expect(events.whereType<MatchEnded>().single.winnerId, 1);
            expect(simulation.view.isOver, isTrue);
            expect(simulation.view.winnerId, 1);
            expect(playerOf(simulation, 0).isAlive, isFalse);
        });

        test('is a draw when the last players die together', () {
            final simulation = emptyArena(2);
            final both = simulation.view.players.cast<FakePlayer>();
            both.last
                ..row = 1
                ..column = 3
                ..updatePosition();

            simulation.apply(0, const PlaceBombCommand());
            final events = run(simulation, GameConstants.bombExplosionDelay + dt);

            expect(events.whereType<PlayerEliminated>(), hasLength(2));
            expect(events.whereType<MatchEnded>().single.winnerId, isNull);
            expect(simulation.view.winnerId, isNull);
        });

        test('ignores commands from an eliminated player and stops once over', () {
            final simulation = emptyArena(2);
            simulation.apply(0, const PlaceBombCommand());
            run(simulation, GameConstants.bombExplosionDelay + dt);
            final tick = simulation.view.tick;

            simulation.apply(0, const MoveCommand(Direction.down));
            final events = run(simulation, 1);

            expect(events, isEmpty);
            expect(simulation.view.tick, tick);
            expect(playerOf(simulation, 0).position, const Offset(1.5, 1.5));
        });
    });

    group('determinism and performance', () {
        test('replays the same game from the same seed and commands', () {
            String play() {
                final simulation = FakeGameSimulation(setupFor(2, seed: 3));
                simulation.apply(0, const MoveCommand(Direction.down));
                simulation.apply(1, const MoveCommand(Direction.left));
                run(simulation, 0.7);
                simulation.apply(0, const PlaceBombCommand());
                run(simulation, 1);
                return '${mapOf(simulation.view)}${simulation.view.players.map((p) => p.position)}';
            }

            expect(play(), play());
        });

        test('reuses the same event list on every step', () {
            final simulation = emptyArena(2);

            final first = simulation.step(dt);
            final second = simulation.step(dt);

            expect(second, same(first));
        });

        test('exposes the same view and player objects on every step', () {
            final simulation = emptyArena(2);
            final view = simulation.view;
            final player = view.players.first;

            run(simulation, 0.5);

            expect(simulation.view, same(view));
            expect(simulation.view.players.first, same(player));
        });
    });

    test('the provider gives the fake engine until the real one is plugged in', () {
        final container = ProviderContainer.test();

        final factory = container.read(gameSimulationFactoryProvider);

        expect(factory(setupFor(2)), isA<FakeGameSimulation>());
    });
}
