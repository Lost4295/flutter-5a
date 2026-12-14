import 'package:bomberman_multiplayer/features/network_game/keyboard_controls.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/player_command.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

KeyDownEvent down(LogicalKeyboardKey logical, [PhysicalKeyboardKey physical = PhysicalKeyboardKey.f24]) {
    return KeyDownEvent(physicalKey: physical, logicalKey: logical, timeStamp: Duration.zero);
}

KeyUpEvent up(LogicalKeyboardKey logical, [PhysicalKeyboardKey physical = PhysicalKeyboardKey.f24]) {
    return KeyUpEvent(physicalKey: physical, logicalKey: logical, timeStamp: Duration.zero);
}

String describe(PlayerCommand command) {
    return switch (command) {
        MoveCommand(:final direction) => 'move ${direction?.name ?? 'stop'}',
        PlaceBombCommand() => 'bomb',
    };
}

void main() {
    late List<String> commands;
    late KeyboardControls controls;

    setUp(() {
        commands = [];
        controls = KeyboardControls((command) => commands.add(describe(command)));
    });

    test('moves while an arrow is held and stops when it is released', () {
        controls.handle(down(LogicalKeyboardKey.arrowRight));
        controls.handle(up(LogicalKeyboardKey.arrowRight));

        expect(commands, ['move right', 'move stop']);
    });

    test('follows the last key pressed and goes back to the previous one', () {
        controls.handle(down(LogicalKeyboardKey.arrowUp));
        controls.handle(down(LogicalKeyboardKey.arrowLeft));
        controls.handle(up(LogicalKeyboardKey.arrowLeft));
        controls.handle(up(LogicalKeyboardKey.arrowUp));

        expect(commands, ['move up', 'move left', 'move up', 'move stop']);
    });

    test('ignores the key repeat of a held key', () {
        controls.handle(down(LogicalKeyboardKey.arrowDown));
        controls.handle(
            const KeyRepeatEvent(
                physicalKey: PhysicalKeyboardKey.f24,
                logicalKey: LogicalKeyboardKey.arrowDown,
                timeStamp: Duration.zero,
            ),
        );

        expect(commands, ['move down']);
    });

    test('uses the WASD positions, which are ZQSD on an AZERTY keyboard', () {
        controls.handle(down(LogicalKeyboardKey.keyZ, PhysicalKeyboardKey.keyW));
        controls.handle(down(LogicalKeyboardKey.keyQ, PhysicalKeyboardKey.keyA));

        expect(commands, ['move up', 'move left']);
    });

    test('places a bomb with the space bar', () {
        expect(controls.handle(down(LogicalKeyboardKey.space)), isTrue);

        expect(commands, ['bomb']);
    });

    test('lets other keys through', () {
        expect(controls.handle(down(LogicalKeyboardKey.enter)), isFalse);
        expect(commands, isEmpty);
    });

    test('stops the player when every key is released at once', () {
        controls.handle(down(LogicalKeyboardKey.arrowUp));
        controls.releaseAll();
        controls.releaseAll();

        expect(commands, ['move up', 'move stop']);
    });
}
