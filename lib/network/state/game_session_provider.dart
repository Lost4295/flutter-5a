import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game_engine/contracts/game_simulation.dart';
import '../../game_engine/game_simulation_provider.dart';
import '../game/game_session.dart';
import '../game/guest_session.dart';
import '../game/host_session.dart';
import 'lobby_controller.dart';
import 'lobby_state.dart';
import 'network_providers.dart';

GameSetup gameSetupFor(ActiveGame game) {
    return GameSetup(
        seed: game.seed,
        players: [for (final slot in game.slots) PlayerSlot(playerId: slot, spawnIndex: slot)],
    );
}

final gameSessionProvider = Provider<GameSession?>((ref) {
    final game = ref.watch(lobbyProvider.select((state) => state.game));
    final connection = ref.watch(serverConnectionProvider);
    if (game == null || connection == null) {
        return null;
    }

    final GameSession session = game.isHost
        ? HostSession.loading(
              connection: connection,
              simulation: ref.read(gameSimulationLoaderProvider)(gameSetupFor(game)),
              localPlayerId: game.mySlot,
          )
        : GuestSession(connection: connection, localPlayerId: game.mySlot);
    ref.onDispose(session.dispose);
    return session;
});
