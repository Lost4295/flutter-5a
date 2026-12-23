import 'package:flutter/services.dart';

import '../../game_engine/contracts/player_command.dart';

final class KeyboardControls {
    KeyboardControls(this.onCommand);

    final void Function(PlayerCommand command) onCommand;
    final List<Direction> _held = [];

    Direction? get currentDirection => _held.isEmpty ? null : _held.last;

    bool handle(KeyEvent event) {
        final direction = directionFor(event);
        if (direction != null) {
            switch (event) {
                case KeyDownEvent() when !_held.contains(direction):
                    _held.add(direction);
                    onCommand(MoveCommand(currentDirection));
                case KeyUpEvent() when _held.remove(direction):
                    onCommand(MoveCommand(currentDirection));
                default:
                    break;
            }
            return true;
        }

        if (event.logicalKey == LogicalKeyboardKey.space) {
            if (event is KeyDownEvent) {
                onCommand(const PlaceBombCommand());
            }
            return true;
        }
        return false;
    }

    void releaseAll() {
        if (_held.isNotEmpty) {
            _held.clear();
            onCommand(const MoveCommand(null));
        }
    }

    static Direction? directionFor(KeyEvent event) {
        return switch (event.logicalKey) {
            LogicalKeyboardKey.arrowUp => Direction.up,
            LogicalKeyboardKey.arrowDown => Direction.down,
            LogicalKeyboardKey.arrowLeft => Direction.left,
            LogicalKeyboardKey.arrowRight => Direction.right,
            _ => switch (event.physicalKey) {
                PhysicalKeyboardKey.keyW => Direction.up,
                PhysicalKeyboardKey.keyS => Direction.down,
                PhysicalKeyboardKey.keyA => Direction.left,
                PhysicalKeyboardKey.keyD => Direction.right,
                _ => null,
            },
        };
    }
}
