import 'dart:math';
import 'dart:ui' show Offset, Size;

/// Convertit les coordonnées du monde (en cases) en coordonnées de l'écran.
///
/// Le plateau est affiché en entier quand il tient avec des cases lisibles ;
/// sinon la caméra suit le joueur local sans jamais sortir du plateau.
final class BoardCamera {
    BoardCamera({this.minTileSize = 32});

    static const double _followRate = 8;

    final double minTileSize;

    double _tileSize = 1;
    Offset _origin = Offset.zero;
    Offset? _focus;

    /// Taille d'une case à l'écran, en pixels logiques.
    double get tileSize => _tileSize;

    /// Position à l'écran du coin supérieur gauche du plateau.
    Offset get origin => _origin;

    /// Rapproche la caméra de [target], au même rythme quel que soit le framerate.
    void follow(Offset target, double dt) {
        final focus = _focus;
        _focus = focus == null ? target : Offset.lerp(focus, target, 1 - exp(-_followRate * dt));
    }

    void layout(Size viewport, int rows, int columns) {
        final fit = min(viewport.width / columns, viewport.height / rows);
        _tileSize = max(fit, minTileSize);
        final focus = _focus ?? Offset(columns / 2, rows / 2);
        _origin = Offset(
            _axisOrigin(viewport.width, columns * _tileSize, focus.dx * _tileSize),
            _axisOrigin(viewport.height, rows * _tileSize, focus.dy * _tileSize),
        );
    }

    Offset worldToScreen(Offset world) => world * _tileSize + _origin;

    Offset screenToWorld(Offset screen) => (screen - _origin) / _tileSize;

    static double _axisOrigin(double viewport, double board, double focus) {
        if (board <= viewport) {
            return (viewport - board) / 2;
        }
        return (viewport / 2 - focus).clamp(viewport - board, 0.0);
    }
}
