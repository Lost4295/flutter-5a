import 'package:bomberman_multiplayer/core/constants/game_constants.dart';
import 'package:bomberman_multiplayer/game_engine/models/player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'dart:math';

import '../../game_engine/game_loop.dart';
import '../../game_engine/game_state.dart';
import '../../game_engine/rendering/game_painter.dart';
import '../../game_engine/systems/player_input_system.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final GameLoop _gameLoop;
  late final PlayerInputSystem _inputSystem;

  final FocusNode _focusNode = FocusNode();

  Duration _lastElapsed = Duration.zero;
  final Random _random = Random();
  double _nextAutomaticBombTime = 0.0;

  void _handleAutomaticBombPlacement() {
    final players = _gameLoop.state.players;

    if (players.isEmpty) return;

    final player = players.first;

    if (!player.isAlive) return;

    final hasAutomaticBombs = player.diseaseEffect == DiseaseEffect.autoBombs;

    if (hasAutomaticBombs) {
      if (player.velocity == Offset.zero) return;

      if (_nextAutomaticBombTime <= 0) {
        _nextAutomaticBombTime = 1.0 + _random.nextDouble() * 15.0;
      }

      _nextAutomaticBombTime -= GameConstants.fixedDeltaTime;

      if (_nextAutomaticBombTime <= 0) {
        _gameLoop.state.bombSystem.placeBomb(player);

        // Prochain délai aléatoire entre 1 et 4 secondes.
        _nextAutomaticBombTime = 1.0 + _random.nextDouble() * 15.0;
      }
      if (!hasAutomaticBombs) {
        _nextAutomaticBombTime = 0.0;
      }

      return;
    }
  }

  @override
  void initState() {
    super.initState();

    _gameLoop = GameLoop(GameState());
    _inputSystem = PlayerInputSystem();

    _focusNode.addListener(_handleFocusChange);

    _ticker = createTicker(_onTick);
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final frameDelta = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;

    _lastElapsed = elapsed;

    _gameLoop.advance(frameDelta);
    _handleAutomaticBombPlacement();
  }

  void _handleFocusChange() {
    if (!_focusNode.hasFocus && _gameLoop.state.players.isNotEmpty) {
      _inputSystem.stop(_gameLoop.state.players.first);
    }
  }



void _handleKeyEvent(KeyEvent event) {
  final players = _gameLoop.state.players;

  if (players.length < 2) return;

  final player1 = players[0];
  final player2 = players[1];

  final key = event.logicalKey;

  // JOUEUR 1 : ZQSD + ESPACE

  if (key == LogicalKeyboardKey.space) {
    if (event is KeyDownEvent) {
      _gameLoop.state.bombSystem.placeBomb(player1);
    }
    return;
  }

  String? direction1;

  if (key == LogicalKeyboardKey.keyZ) direction1 = 'up';
  if (key == LogicalKeyboardKey.keyS) direction1 = 'down';
  if (key == LogicalKeyboardKey.keyQ) direction1 = 'left';
  if (key == LogicalKeyboardKey.keyD) direction1 = 'right';

  if (direction1 != null) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      _inputSystem.press(player1, direction1);
    } else if (event is KeyUpEvent) {
      _inputSystem.release(player1, direction1);
    }
    return;
  }

  // JOUEUR 2 : FLÈCHES + ENTRÉE

  if (key == LogicalKeyboardKey.enter) {
    if (event is KeyDownEvent) {
      _gameLoop.state.bombSystem.placeBomb(player2);
    }
    return;
  }

  String? direction2;

  if (key == LogicalKeyboardKey.arrowUp) direction2 = 'up';
  if (key == LogicalKeyboardKey.arrowDown) direction2 = 'down';
  if (key == LogicalKeyboardKey.arrowLeft) direction2 = 'left';
  if (key == LogicalKeyboardKey.arrowRight) direction2 = 'right';

  if (direction2 != null) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      _inputSystem.press(player2, direction2);
    } else if (event is KeyUpEvent) {
      _inputSystem.release(player2, direction2);
    }
  }
}

  @override
  void dispose() {
    _ticker.dispose();
    _gameLoop.dispose();

    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF17212B),
      appBar: AppBar(
        title: const Text('Bomberman Multiplayer'),
        backgroundColor: const Color(0xFF263746),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: KeyboardListener(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: _handleKeyEvent,
          child: CustomPaint(
            painter: GamePainter(_gameLoop),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
