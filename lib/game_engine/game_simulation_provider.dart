import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'contracts/game_simulation.dart';
import 'fake/fake_game_simulation.dart';

final gameSimulationFactoryProvider = Provider<GameSimulationFactory>((ref) => FakeGameSimulation.new);
