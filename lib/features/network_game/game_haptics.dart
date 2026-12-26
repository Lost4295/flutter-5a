import 'package:flutter/services.dart';

import '../../game_engine/contracts/game_event.dart';

/// Vibre pour les événements qui touchent le joueur local, de plus en plus
/// fort : bombe posée, coup reçu, élimination. Sans effet hors mobile.
void playHaptics(GameEvent event, {required int localPlayerId}) {
    switch (event) {
        case BombPlaced(:final playerId) when playerId == localPlayerId:
            HapticFeedback.lightImpact();
        case PlayerHit(:final playerId) when playerId == localPlayerId:
            HapticFeedback.heavyImpact();
        case PlayerEliminated(:final playerId) when playerId == localPlayerId:
            HapticFeedback.vibrate();
        default:
            break;
    }
}
