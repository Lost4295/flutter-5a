import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/features/network_game/hud/hud_state.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

FakeGameSimulation simulationWith(List<int> ids) {
    return FakeGameSimulation(
        GameSetup(seed: 3, players: [for (final id in ids) PlayerSlot(playerId: id, spawnIndex: id)]),
        crateDensity: 0,
    );
}

RoomState roomWith({bool bobConnected = true}) {
    return RoomState(
        code: 'ABCD',
        hostSlot: 0,
        status: RoomStatus.playing,
        yourSlot: 0,
        players: [
            const PlayerInfo(slot: 0, name: 'Alice', ready: true, connected: true),
            PlayerInfo(slot: 2, name: 'Bob', ready: true, connected: bobConnected),
        ],
    );
}

void runFor(FakeGameSimulation simulation, double seconds) {
    const dt = GameConstants.fixedDeltaTime;
    for (var time = 0.0; time < seconds; time += dt) {
        simulation.step(dt);
    }
}

void main() {
    group('HudState.from', () {
        test('lists every player in slot order with the names of the room', () {
            final simulation = simulationWith([2, 0]);

            final hud = HudState.from(simulation.view, localPlayerId: 0, room: roomWith());

            expect(hud.players.map((player) => player.id), [0, 2]);
            expect(hud.players.map((player) => player.name), ['Alice', 'Bob']);
            expect(hud.players.map((player) => player.isLocal), [true, false]);
        });

        test('leaves the name empty when the room does not know the player', () {
            final hud = HudState.from(simulationWith([0, 1]).view, localPlayerId: 0);

            expect(hud.players.map((player) => player.name), [null, null]);
            expect(hud.players.every((player) => player.isOnline), isTrue);
        });

        test('copies the stats of each player', () {
            final hud = HudState.from(simulationWith([0, 1]).view, localPlayerId: 0);
            final alice = hud.players.first;

            expect(alice.isAlive, isTrue);
            expect(alice.health, GameConstants.defaultPlayerHealth);
            expect(alice.bombCapacity, 1);
            expect(alice.bombsLeft, 1);
            expect(alice.explosionRange, GameConstants.defaultExplosionRange);
            expect(alice.speed, GameConstants.defaultPlayerSpeed);
        });

        test('counts the bombs a player still has', () {
            final simulation = simulationWith([0, 1]);
            simulation.apply(0, const PlaceBombCommand());
            simulation.step(GameConstants.fixedDeltaTime);

            final hud = HudState.from(simulation.view, localPlayerId: 0);

            expect(hud.players.first.bombsLeft, 0);
            expect(hud.players.last.bombsLeft, 1);
        });

        test('shows who is out and who is offline', () {
            final simulation = simulationWith([0, 2]);
            simulation.apply(0, const PlaceBombCommand());
            runFor(simulation, GameConstants.bombExplosionDelay + 0.2);

            final hud = HudState.from(simulation.view, localPlayerId: 0, room: roomWith(bobConnected: false));

            expect(hud.players.first.isAlive, isFalse);
            expect(hud.players.last.isAlive, isTrue);
            expect(hud.players.last.isOnline, isFalse);
        });

        test('counts whole seconds of play', () {
            final simulation = simulationWith([0, 1]);
            runFor(simulation, 2.5);

            expect(HudState.from(simulation.view, localPlayerId: 0).elapsedSeconds, 2);
        });

        test('stays equal while nothing visible changes, so the HUD is not rebuilt', () {
            final simulation = simulationWith([0, 1]);
            final before = HudState.from(simulation.view, localPlayerId: 0);
            simulation.apply(0, const MoveCommand(Direction.down));
            runFor(simulation, 0.3);

            final after = HudState.from(simulation.view, localPlayerId: 0);

            expect(after, before);
            expect(after.hashCode, before.hashCode);
        });

        test('changes when a stat changes', () {
            final simulation = simulationWith([0, 1]);
            final before = HudState.from(simulation.view, localPlayerId: 0);
            simulation.apply(0, const PlaceBombCommand());
            simulation.step(GameConstants.fixedDeltaTime);

            expect(HudState.from(simulation.view, localPlayerId: 0), isNot(before));
        });
    });

    group('HudState.matches', () {
        test('matches the view it was built from', () {
            final simulation = simulationWith([0, 2]);
            final room = roomWith();

            final hud = HudState.from(simulation.view, localPlayerId: 0, room: room);

            expect(hud.matches(simulation.view, localPlayerId: 0, room: room), isTrue);
        });

        test('no longer matches once a bomb is placed', () {
            final simulation = simulationWith([0, 1]);
            final hud = HudState.from(simulation.view, localPlayerId: 0);

            simulation.apply(0, const PlaceBombCommand());
            simulation.step(GameConstants.fixedDeltaTime);

            expect(hud.matches(simulation.view, localPlayerId: 0), isFalse);
        });

        test('no longer matches when a player goes offline', () {
            final simulation = simulationWith([0, 2]);
            final hud = HudState.from(simulation.view, localPlayerId: 0, room: roomWith());

            expect(hud.matches(simulation.view, localPlayerId: 0, room: roomWith(bobConnected: false)), isFalse);
        });

        test('always agrees with building a new state, during a whole game', () {
            final simulation = simulationWith([0, 2]);
            final room = roomWith();
            var hud = HudState.from(simulation.view, localPlayerId: 0, room: room);
            var rebuilds = 0;
            const dt = GameConstants.fixedDeltaTime;

            simulation.apply(0, const MoveCommand(Direction.down));
            for (var step = 0; step < 60 * 6; step++) {
                if (step == 30) {
                    simulation.apply(0, const PlaceBombCommand());
                }
                if (step == 60) {
                    simulation.apply(0, const MoveCommand(Direction.up));
                }
                simulation.step(dt);
                final fresh = HudState.from(simulation.view, localPlayerId: 0, room: room);
                expect(hud.matches(simulation.view, localPlayerId: 0, room: room), fresh == hud, reason: 'step $step');
                if (fresh != hud) {
                    hud = fresh;
                    rebuilds++;
                }
            }

            expect(rebuilds, lessThan(20));
        });
    });

    group('formatElapsed', () {
        test('writes minutes and seconds on two digits', () {
            expect(formatElapsed(0), '00:00');
            expect(formatElapsed(9), '00:09');
            expect(formatElapsed(75), '01:15');
            expect(formatElapsed(3600), '60:00');
        });
    });

    group('FrameRateCounter', () {
        test('gives the number of frames of each full second', () {
            final counter = FrameRateCounter();
            final rates = <int>[];
            for (var frame = 0; frame <= 120; frame++) {
                final rate = counter.addFrame(Duration(microseconds: frame * 16667));
                if (rate != null) {
                    rates.add(rate);
                }
            }

            expect(rates, [60, 60]);
        });

        test('follows a slower game', () {
            final counter = FrameRateCounter();
            int? last;
            for (var frame = 0; frame <= 30; frame++) {
                last = counter.addFrame(Duration(milliseconds: frame * 34)) ?? last;
            }

            expect(last, 29);
        });

        test('says nothing before a whole second', () {
            final counter = FrameRateCounter();

            expect(counter.addFrame(Duration.zero), isNull);
            expect(counter.addFrame(const Duration(milliseconds: 500)), isNull);
        });
    });
}
