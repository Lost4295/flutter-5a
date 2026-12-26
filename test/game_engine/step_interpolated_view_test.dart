import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/step_interpolated_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
    late FakeGameSimulation simulation;
    late StepInterpolatedView view;

    setUp(() {
        simulation = FakeGameSimulation(
            const GameSetup(seed: 1, players: [PlayerSlot(playerId: 0, spawnIndex: 0), PlayerSlot(playerId: 1, spawnIndex: 1)]),
            crateDensity: 0,
        );
        view = StepInterpolatedView(simulation);
    });

    void step() {
        view.capture();
        simulation.step(GameConstants.fixedDeltaTime);
    }

    test('places the players between the last two steps', () {
        final before = simulation.players.first.position;
        simulation.apply(0, const MoveCommand(Direction.down));
        step();
        final after = simulation.players.first.position;
        expect(after.dy, greaterThan(before.dy));

        view.update(0);
        expect(view.players.first.position, before);
        view.update(0.5);
        expect(view.players.first.position.dy, closeTo((before.dy + after.dy) / 2, 1e-9));
        view.update(1);
        expect(view.players.first.position, after);
    });

    test('never changes the simulation', () {
        simulation.apply(0, const MoveCommand(Direction.down));
        step();
        final position = simulation.players.first.position;

        view.update(0);

        expect(simulation.players.first.position, position);
    });

    test('follows bombs as they appear and explode', () {
        simulation.apply(0, const PlaceBombCommand());
        step();
        view.update(0.5);
        expect(view.bombs.single.position, simulation.bombs.single.position);

        while (simulation.bombs.isNotEmpty) {
            step();
        }
        view.update(0.5);
        expect(view.bombs, isEmpty);
    });
}
