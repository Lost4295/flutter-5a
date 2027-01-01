/// Point d'entrée du moteur de jeu, tel que l'utilisent la boucle de jeu et
/// la couche réseau.
///
/// Sur l'hôte : la boucle (Ticker) appelle [GameSimulation.step] à pas fixe,
/// la couche réseau appelle [GameSimulation.apply] pour chaque commande reçue.
/// Sur un client : aucune simulation ne tourne, le rendu lit une `GameView`
/// reconstruite à partir des snapshots.
library;

import 'package:flutter/foundation.dart';

import 'game_event.dart';
import 'game_view.dart';
import 'player_command.dart';

export 'game_event.dart';
export 'game_view.dart';
export 'player_command.dart';

final class PlayerSlot {
    const PlayerSlot({required this.playerId, required this.spawnIndex});

    final int playerId;

    final int spawnIndex;
}

final class GameSetup {
    const GameSetup({required this.players, required this.seed});

    final List<PlayerSlot> players;

    final int seed;
}

abstract interface class GameSimulation {
    GameView get view;

    void apply(int playerId, PlayerCommand command);

    List<GameEvent> step(double dt);
}

typedef GameSimulationFactory = GameSimulation Function(GameSetup setup);

typedef GameSimulationLoader = Future<GameSimulation> Function(GameSetup setup);

GameSimulationLoader loadImmediately(GameSimulationFactory factory) {
    return (setup) => SynchronousFuture(factory(setup));
}
