import 'package:bomberman_multiplayer/features/network_game/gamepad_controls.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/player_command.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';

import '../../support/gamepad.dart';

void main() {
    late List<PlayerCommand> commands;
    late GamepadControls controls;

    setUp(() {
        commands = [];
        controls = GamepadControls(commands.add);
    });

    List<Direction?> moves() => [for (final command in commands.whereType<MoveCommand>()) command.direction];

    void press(GamepadButton button) => controls.handle(buttonEvent(button, pressed: true));

    void release(GamepadButton button) => controls.handle(buttonEvent(button, pressed: false));

    void stick({double? x, double? y}) {
        if (x != null) {
            controls.handle(axisEvent(GamepadAxis.leftStickX, x));
        }
        if (y != null) {
            controls.handle(axisEvent(GamepadAxis.leftStickY, y));
        }
    }

    test('moves with the directional pad and stops when it is released', () {
        press(GamepadButton.dpadLeft);
        release(GamepadButton.dpadLeft);

        expect(moves(), [Direction.left, null]);
    });

    test('goes back to the arrow still held', () {
        press(GamepadButton.dpadLeft);
        press(GamepadButton.dpadUp);
        release(GamepadButton.dpadUp);

        expect(moves(), [Direction.left, Direction.up, Direction.left]);
    });

    test('moves with the left stick in the four directions', () {
        for (final (x, y, direction) in [
            (0.0, 1.0, Direction.up),
            (0.0, -1.0, Direction.down),
            (-1.0, 0.0, Direction.left),
            (1.0, 0.0, Direction.right),
        ]) {
            expect(GamepadControls.stickDirection(x, y, current: null), direction);
        }
    });

    test('ignores a stick that is not perfectly centred', () {
        stick(x: 0.1, y: -0.2);

        expect(commands, isEmpty);
    });

    test('sends one command while the stick keeps the same direction', () {
        stick(x: 0.6);
        stick(x: 0.8);
        stick(x: 1);
        stick(x: 0.4);
        stick(x: 0.1);

        expect(moves(), [Direction.right, null]);
    });

    test('keeps the current axis near the diagonals', () {
        expect(GamepadControls.stickDirection(0.65, 0.7, current: null), Direction.up);
        expect(GamepadControls.stickDirection(0.65, 0.7, current: Direction.right), Direction.right);
    });

    test('places a single bomb while the button is held', () {
        press(GamepadButton.a);
        press(GamepadButton.a);
        release(GamepadButton.a);
        press(GamepadButton.a);

        expect(commands.whereType<PlaceBombCommand>(), hasLength(2));
        expect(moves(), isEmpty);
    });

    test('stops the player when the gamepad is released', () {
        press(GamepadButton.dpadDown);
        stick(x: 1);
        controls.releaseAll();
        controls.releaseAll();

        expect(moves(), [Direction.down, null]);
    });

    test('ignores the other buttons', () {
        press(GamepadButton.b);
        press(GamepadButton.start);

        expect(commands, isEmpty);
    });
}
