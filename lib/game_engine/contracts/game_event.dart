library;

import 'game_view.dart';

sealed class GameEvent {
    const GameEvent();
}

final class BombPlaced extends GameEvent {
    const BombPlaced({required this.playerId, required this.bombId});

    final int playerId;
    final int bombId;
}

final class BombExploded extends GameEvent {
    const BombExploded({required this.bombId});

    final int bombId;
}

final class PlayerHit extends GameEvent {
    const PlayerHit({required this.playerId, required this.remainingHealth});

    final int playerId;
    final int remainingHealth;
}

final class PlayerEliminated extends GameEvent {
    const PlayerEliminated({required this.playerId});

    final int playerId;
}

final class BonusCollected extends GameEvent {
    const BonusCollected({required this.playerId, required this.kind});

    final int playerId;
    final BonusKind kind;
}

final class MatchEnded extends GameEvent {
    const MatchEnded({required this.winnerId});

    final int? winnerId;
}
