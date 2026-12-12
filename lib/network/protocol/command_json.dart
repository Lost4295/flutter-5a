import '../../game_engine/contracts/player_command.dart';

Map<String, Object?> encodeCommand(PlayerCommand command) {
    return switch (command) {
        MoveCommand(:final direction) => {'k': 'move', 'd': direction?.name},
        PlaceBombCommand() => {'k': 'bomb'},
    };
}

PlayerCommand? decodeCommand(Object? json) {
    return switch (json) {
        {'k': 'bomb'} => const PlaceBombCommand(),
        {'k': 'move', 'd': null} => const MoveCommand(null),
        {'k': 'move', 'd': final String name} => switch (Direction.values.asNameMap()[name]) {
            final Direction direction => MoveCommand(direction),
            null => null,
        },
        _ => null,
    };
}
