import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../game_engine/contracts/player_command.dart';

/// Vrai sur téléphone et tablette, y compris dans leur navigateur.
bool get usesTouchControls {
    return defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
}

/// Croix directionnelle à gauche, bouton bombe à droite.
final class TouchControls extends StatelessWidget {
    const TouchControls({super.key, required this.onCommand});

    final void Function(PlayerCommand command) onCommand;

    @override
    Widget build(BuildContext context) {
        return Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                    DirectionPad(key: const Key('touch-pad'), onCommand: onCommand),
                    BombButton(key: const Key('touch-bomb'), onPressed: () => onCommand(const PlaceBombCommand())),
                ],
            ),
        );
    }
}

/// Le doigt peut glisser d'une direction à l'autre sans quitter l'écran.
final class DirectionPad extends StatefulWidget {
    const DirectionPad({super.key, required this.onCommand});

    static const double size = 148;

    final void Function(PlayerCommand command) onCommand;

    @override
    State<DirectionPad> createState() => _DirectionPadState();
}

final class _DirectionPadState extends State<DirectionPad> {
    int? _pointer;
    Direction? _direction;

    void _press(PointerDownEvent event) {
        if (_pointer == null) {
            _pointer = event.pointer;
            _change(directionFrom(event.localPosition, current: null));
        }
    }

    void _slide(PointerMoveEvent event) {
        if (event.pointer == _pointer) {
            _change(directionFrom(event.localPosition, current: _direction));
        }
    }

    void _release(PointerEvent event) {
        if (event.pointer == _pointer) {
            _pointer = null;
            _change(null);
        }
    }

    void _change(Direction? direction) {
        if (direction == _direction) {
            return;
        }
        setState(() => _direction = direction);
        widget.onCommand(MoveCommand(direction));
    }

    @override
    void dispose() {
        // Le doigt encore posé ne doit plus rien commander une fois le widget retiré.
        _pointer = null;
        // Une rotation de l'écran ne doit pas laisser le joueur avancer seul.
        if (_direction != null) {
            widget.onCommand(const MoveCommand(null));
        }
        super.dispose();
    }

    @override
    Widget build(BuildContext context) {
        return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _press,
            onPointerMove: _slide,
            onPointerUp: _release,
            onPointerCancel: _release,
            child: Container(
                width: DirectionPad.size,
                height: DirectionPad.size,
                decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
                child: Stack(
                    children: [
                        _arrow(Direction.up, Alignment.topCenter, Icons.keyboard_arrow_up),
                        _arrow(Direction.down, Alignment.bottomCenter, Icons.keyboard_arrow_down),
                        _arrow(Direction.left, Alignment.centerLeft, Icons.keyboard_arrow_left),
                        _arrow(Direction.right, Alignment.centerRight, Icons.keyboard_arrow_right),
                    ],
                ),
            ),
        );
    }

    Widget _arrow(Direction direction, Alignment alignment, IconData icon) {
        return Align(
            alignment: alignment,
            child: Icon(icon, size: 52, color: direction == _direction ? Colors.orange : Colors.white70),
        );
    }
}

/// Direction visée par le doigt, ou `null` au centre de la croix.
///
/// Près des diagonales, l'axe [current] est conservé pour éviter que le joueur
/// hésite entre deux directions.
Direction? directionFrom(Offset touch, {required Direction? current}) {
    const center = Offset(DirectionPad.size / 2, DirectionPad.size / 2);
    const deadZone = DirectionPad.size * 0.12;
    const axisSwitchRatio = 1.25;

    final delta = touch - center;
    var horizontal = delta.dx.abs();
    var vertical = delta.dy.abs();
    if (max(horizontal, vertical) < deadZone) {
        return null;
    }
    switch (current) {
        case Direction.left || Direction.right:
            horizontal *= axisSwitchRatio;
        case Direction.up || Direction.down:
            vertical *= axisSwitchRatio;
        case null:
            break;
    }
    if (horizontal > vertical) {
        return delta.dx < 0 ? Direction.left : Direction.right;
    }
    return delta.dy < 0 ? Direction.up : Direction.down;
}

final class BombButton extends StatelessWidget {
    const BombButton({super.key, required this.onPressed});

    final VoidCallback onPressed;

    @override
    Widget build(BuildContext context) {
        return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => onPressed(),
            child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                    color: const Color(0xAAE64A19),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white70, width: 3),
                ),
                child: const CustomPaint(painter: _BombIconPainter()),
            ),
        );
    }
}

final class _BombIconPainter extends CustomPainter {
    const _BombIconPainter();

    @override
    void paint(Canvas canvas, Size size) {
        final center = size.center(Offset.zero);
        final radius = size.shortestSide * 0.24;
        final fuse = Paint()
            ..color = Colors.white
            ..strokeWidth = radius * 0.25
            ..strokeCap = StrokeCap.round;
        canvas
            ..drawCircle(center + Offset(-radius * 0.2, radius * 0.2), radius, Paint()..color = Colors.white)
            ..drawLine(center + Offset(radius * 0.5, -radius * 0.5), center + Offset(radius * 1.1, -radius * 1.1), fuse);
    }

    @override
    bool shouldRepaint(_BombIconPainter oldDelegate) => false;
}
