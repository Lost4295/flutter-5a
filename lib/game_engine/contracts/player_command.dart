enum Direction { up, down, left, right }

sealed class PlayerCommand {
    const PlayerCommand();
}

final class MoveCommand extends PlayerCommand {
    const MoveCommand(this.direction);

    final Direction? direction;
}

final class PlaceBombCommand extends PlayerCommand {
    const PlaceBombCommand();
}
