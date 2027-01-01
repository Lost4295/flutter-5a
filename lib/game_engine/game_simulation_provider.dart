import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'contracts/game_simulation.dart';
import 'engine_game_simulation.dart';

final gameSimulationLoaderProvider = Provider<GameSimulationLoader>((ref) => EngineGameSimulation.load);
