import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gamepads/gamepads.dart';

import '../../game_engine/contracts/player_command.dart';

/// Boutons et sticks, avec les mêmes noms quelle que soit la plateforme.
final gamepadEventsProvider = Provider<Stream<NormalizedGamepadEvent>>((ref) => Gamepads.normalizedEvents);

final gamepadDisconnectionsProvider = Provider<Stream<GamepadConnectionEvent>>((ref) => Gamepads.onDisconnected);

/// Croix directionnelle ou stick gauche pour avancer, bouton A (croix sur
/// PlayStation) pour poser une bombe.
///
/// La manette signale chaque variation du stick : seul un changement de
/// direction devient une commande, pour ne pas saturer le réseau.
final class GamepadControls {
    GamepadControls(this.onCommand);

    /// Le stick doit dépasser ce seuil pour faire partir le joueur.
    static const double _startThreshold = 0.5;

    /// Plus bas que le seuil de départ, pour éviter les à-coups autour de lui.
    static const double _stopThreshold = 0.35;

    /// Près des diagonales, l'axe courant est conservé.
    static const double _axisSwitchRatio = 1.25;

    final void Function(PlayerCommand command) onCommand;
    final List<Direction> _heldArrows = [];
    double _stickX = 0;
    double _stickY = 0;
    Direction? _stickDirection;
    Direction? _direction;
    bool _bombHeld = false;

    void handle(NormalizedGamepadEvent event) {
        final pressed = event.value > 0.5;
        switch (event) {
            case NormalizedGamepadEvent(button: GamepadButton.a):
                // Android répète l'appui tant que le bouton reste enfoncé.
                if (pressed && !_bombHeld) {
                    onCommand(const PlaceBombCommand());
                }
                _bombHeld = pressed;
            case NormalizedGamepadEvent(button: GamepadButton.dpadUp):
                _holdArrow(Direction.up, pressed);
            case NormalizedGamepadEvent(button: GamepadButton.dpadDown):
                _holdArrow(Direction.down, pressed);
            case NormalizedGamepadEvent(button: GamepadButton.dpadLeft):
                _holdArrow(Direction.left, pressed);
            case NormalizedGamepadEvent(button: GamepadButton.dpadRight):
                _holdArrow(Direction.right, pressed);
            case NormalizedGamepadEvent(axis: GamepadAxis.leftStickX):
                _stickX = event.value;
                _moveStick();
            case NormalizedGamepadEvent(axis: GamepadAxis.leftStickY):
                _stickY = event.value;
                _moveStick();
            default:
                break;
        }
    }

    /// Une manette débranchée ne doit pas laisser le joueur avancer seul.
    void releaseAll() {
        _heldArrows.clear();
        _stickX = 0;
        _stickY = 0;
        _stickDirection = null;
        _bombHeld = false;
        _update();
    }

    void _holdArrow(Direction direction, bool pressed) {
        if (!pressed) {
            _heldArrows.remove(direction);
        } else if (!_heldArrows.contains(direction)) {
            _heldArrows.add(direction);
        }
        _update();
    }

    void _moveStick() {
        _stickDirection = stickDirection(_stickX, _stickY, current: _stickDirection);
        _update();
    }

    /// La croix passe avant le stick, qui n'est jamais parfaitement au repos.
    void _update() {
        final direction = _heldArrows.isEmpty ? _stickDirection : _heldArrows.last;
        if (direction != _direction) {
            _direction = direction;
            onCommand(MoveCommand(direction));
        }
    }

    /// Direction visée par le stick, ou `null` au repos ; [y] vaut 1 vers le haut.
    static Direction? stickDirection(double x, double y, {required Direction? current}) {
        var horizontal = x.abs();
        var vertical = y.abs();
        if (max(horizontal, vertical) < (current == null ? _startThreshold : _stopThreshold)) {
            return null;
        }
        switch (current) {
            case Direction.left || Direction.right:
                horizontal *= _axisSwitchRatio;
            case Direction.up || Direction.down:
                vertical *= _axisSwitchRatio;
            case null:
                break;
        }
        if (horizontal > vertical) {
            return x < 0 ? Direction.left : Direction.right;
        }
        return y < 0 ? Direction.down : Direction.up;
    }
}
