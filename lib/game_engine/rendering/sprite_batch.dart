import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'sprite_atlas.dart';

/// Regroupe tous les sprites d'une image en un seul appel de dessin.
///
/// Les tampons sont conservés d'une image à l'autre et ne grandissent que si
/// le nombre de sprites dépasse leur capacité.
final class SpriteBatch {
    SpriteBatch({int capacity = 128})
        : _transforms = Float32List(capacity * 4),
          _sources = Float32List(capacity * 4);

    final Paint _paint = Paint()..filterQuality = FilterQuality.medium;
    Float32List _transforms;
    Float32List _sources;
    int _count = 0;

    int get count => _count;

    void begin() => _count = 0;

    /// Ajoute un sprite centré sur ([x], [y]), en cases.
    void add(int sprite, double x, double y, {double scale = 1, double rotation = 0}) {
        final index = _count * 4;
        if (index == _transforms.length) {
            _transforms = Float32List(index * 2)..setAll(0, _transforms);
            _sources = Float32List(index * 2)..setAll(0, _sources);
        }
        final size = scale / SpriteAtlas.pixelsPerTile;
        final cosine = rotation == 0 ? size : size * cos(rotation);
        final sine = rotation == 0 ? 0.0 : size * sin(rotation);
        const anchor = SpriteAtlas.cellSize / 2;
        _transforms[index] = cosine;
        _transforms[index + 1] = sine;
        _transforms[index + 2] = x - cosine * anchor + sine * anchor;
        _transforms[index + 3] = y - sine * anchor - cosine * anchor;

        final left = SpriteAtlas.cellLeft(sprite);
        final top = SpriteAtlas.cellTop(sprite);
        _sources[index] = left;
        _sources[index + 1] = top;
        _sources[index + 2] = left + SpriteAtlas.cellSize;
        _sources[index + 3] = top + SpriteAtlas.cellSize;
        _count++;
    }

    void draw(Canvas canvas, SpriteAtlas atlas) {
        if (_count == 0) {
            return;
        }
        canvas.drawRawAtlas(
            atlas.image,
            Float32List.sublistView(_transforms, 0, _count * 4),
            Float32List.sublistView(_sources, 0, _count * 4),
            null,
            null,
            null,
            _paint,
        );
    }
}
