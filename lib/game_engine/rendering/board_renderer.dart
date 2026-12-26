import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import '../contracts/game_view.dart';
import '../models/tile_type.dart';
import 'board_camera.dart';
import 'sprite_atlas.dart';
import 'sprite_batch.dart';
import 'tile_layer.dart';

/// Dessine une [GameView], sans jamais la modifier.
///
/// [update] fait avancer les animations et la caméra, [render] ne fait que
/// dessiner : le jeu, l'animation et l'affichage restent indépendants.
final class BoardRenderer {
    BoardRenderer({BoardCamera? camera}) : camera = camera ?? BoardCamera();

    static const double _deathDuration = 0.6;
    static const double _flameFadeDuration = 0.2;
    static const double _hotBombTime = 1;
    static const double _shieldWarningTime = 1.5;
    static const double _pickupDuration = 0.9;
    static const double _blockFallDuration = 0.3;
    static const double _blockFallHeight = 2.5;
    static const double _recoveryBlinksPerSecond = 8;

    final BoardCamera camera;
    final TileLayer tiles = TileLayer();
    final SpriteBatch _sprites = SpriteBatch();
    final Map<int, _PlayerAnimation> _animations = {};
    final List<PlayerView> _drawOrder = [];
    final List<_Pickup> _pickups = [];
    Uint8List _flameGrid = Uint8List(0);
    double _time = 0;

    /// Disponible une fois la texture chargée ; avant, seul le décor s'affiche.
    SpriteAtlas? atlas;

    int get spriteCount => _sprites.count;

    /// Fait s'envoler l'icône du bonus au-dessus du joueur qui vient de le prendre.
    void showPickup(int playerId, BonusKind kind) => _pickups.add(_Pickup(playerId, kind));

    void update(GameView view, {required int localPlayerId, required double dt}) {
        _time += dt;
        for (final pickup in _pickups) {
            pickup.age += dt;
        }
        _pickups.removeWhere((pickup) => pickup.age >= _pickupDuration);
        for (final player in view.players) {
            (_animations[player.id] ??= _PlayerAnimation(player)).update(player, dt);
            if (player.id == localPlayerId && player.isAlive) {
                camera.follow(player.position, dt);
            }
        }
    }

    void render(Canvas canvas, Size size, GameView view, {required int localPlayerId}) {
        if (size.isEmpty) {
            return;
        }
        camera.layout(size, view.rows, view.columns);
        canvas
            ..save()
            ..clipRect(Offset.zero & size)
            ..translate(camera.origin.dx, camera.origin.dy)
            ..scale(camera.tileSize);
        tiles.paint(canvas, view);

        final atlas = this.atlas;
        if (atlas != null) {
            _sprites.begin();
            _addBlockWarnings(view);
            _addBonuses(view);
            _addBombs(view);
            _addFlames(view);
            _addPlayers(view, atlas, localPlayerId);
            _addPickups(view);
            _addFallingBlocks(view);
            _sprites.draw(canvas, atlas);
        }
        canvas.restore();
    }

    void dispose() {
        tiles.dispose();
        atlas?.dispose();
        atlas = null;
    }

    void _addBlockWarnings(GameView view) {
        for (final block in view.fallingBlocks) {
            _sprites.add(SpriteAtlas.blockWarning, block.column + 0.5, block.row + 0.5);
        }
    }

    /// Le bloc n'apparaît qu'à la fin de l'avertissement, pour ne pas cacher la case.
    void _addFallingBlocks(GameView view) {
        for (final block in view.fallingBlocks) {
            final progress = block.remainingTime / _blockFallDuration;
            if (progress < 1) {
                final height = max(progress, 0.0) * _blockFallHeight;
                _sprites.add(SpriteAtlas.fallingBlock, block.column + 0.5, block.row + 0.5 - height);
            }
        }
    }

    void _addBonuses(GameView view) {
        for (final bonus in view.bonuses) {
            // Un bonus encore caché dans une caisse ne doit pas être révélé.
            if (view.tileAt(bonus.row, bonus.column) == TileType.destructibleWall) {
                continue;
            }
            final bob = sin(_time * 4 + bonus.id) * 0.04;
            _sprites.add(SpriteAtlas.bonus(bonus.kind), bonus.column + 0.5, bonus.row + 0.5 + bob);
        }
    }

    void _addBombs(GameView view) {
        for (final bomb in view.bombs) {
            final remaining = bomb.remainingTime;
            final hot = remaining < _hotBombTime && (remaining * 8).floor().isEven;
            final pulse = 1 + 0.08 * sin(remaining * 10);
            _sprites
                ..add(SpriteAtlas.shadow, bomb.position.dx, bomb.position.dy)
                ..add(SpriteAtlas.bomb(hot: hot), bomb.position.dx, bomb.position.dy, scale: pulse);
        }
    }

    void _addFlames(GameView view) {
        if (view.flames.isEmpty) {
            return;
        }
        final cells = view.rows * view.columns;
        if (_flameGrid.length != cells) {
            _flameGrid = Uint8List(cells);
        } else {
            _flameGrid.fillRange(0, cells, 0);
        }
        for (final flame in view.flames) {
            _flameGrid[flame.row * view.columns + flame.column] = 1;
        }

        final frame = (_time * 12).floor();
        for (final flame in view.flames) {
            final row = flame.row;
            final column = flame.column;
            final sprite = SpriteAtlas.flame(
                horizontal: _hasFlame(view, row, column - 1) || _hasFlame(view, row, column + 1),
                vertical: _hasFlame(view, row - 1, column) || _hasFlame(view, row + 1, column),
                frame: frame,
            );
            final fade = (flame.remainingTime / _flameFadeDuration).clamp(0.0, 1.0);
            _sprites.add(sprite, column + 0.5, row + 0.5, scale: 0.4 + 0.6 * fade);
        }
    }

    bool _hasFlame(GameView view, int row, int column) {
        return row >= 0 &&
            column >= 0 &&
            row < view.rows &&
            column < view.columns &&
            _flameGrid[row * view.columns + column] != 0;
    }

    void _addPlayers(GameView view, SpriteAtlas atlas, int localPlayerId) {
        _drawOrder
            ..clear()
            ..addAll(view.players)
            ..sort(_fromBackToFront);
        for (final player in _drawOrder) {
            final animation = _animations[player.id];
            final x = player.position.dx;
            final y = player.position.dy;
            if (!player.isAlive) {
                final progress = animation == null ? 1.0 : animation.deadTime / _deathDuration;
                if (progress < 1) {
                    final sprite = atlas.player(player.id, player.facing, 0);
                    _sprites.add(sprite, x, y, scale: 1 - progress, rotation: progress * 2 * pi);
                }
                continue;
            }
            // Clignote après avoir perdu une vie, tant que rien ne peut le toucher.
            if (player.isRecovering && (_time * _recoveryBlinksPerSecond * 2).floor().isOdd) {
                continue;
            }
            if (player.isSick) {
                final pulse = 1 + 0.06 * sin(_time * 5);
                _sprites.add(SpriteAtlas.sickAura, x, y - 0.03, scale: pulse, rotation: _time * 1.5);
            }
            _sprites.add(SpriteAtlas.shadow, x, y);
            if (player.id == localPlayerId) {
                _sprites.add(SpriteAtlas.localMarker, x, y);
            }
            final frame = animation?.walkFrame ?? 0;
            _sprites.add(atlas.player(player.id, player.facing, frame), x, y - 0.05);
            if (player.canKick) {
                _sprites.add(SpriteAtlas.boots(player.facing, frame), x, y - 0.05);
            }
            _addShield(player, x, y);
        }
    }

    void _addShield(PlayerView player, double x, double y) {
        // Le bouclier clignote quand il est sur le point de disparaître.
        final shield = player.shieldTime;
        if (shield > _shieldWarningTime || (shield > 0 && (shield * 8).floor().isEven)) {
            _sprites.add(SpriteAtlas.shield, x, y - 0.03, scale: 1 + 0.04 * sin(_time * 8));
        }
    }

    void _addPickups(GameView view) {
        for (final pickup in _pickups) {
            for (final player in view.players) {
                if (player.id == pickup.playerId) {
                    final progress = pickup.age / _pickupDuration;
                    _sprites.add(
                        SpriteAtlas.bonus(pickup.kind),
                        player.position.dx,
                        player.position.dy - 0.55 - 0.6 * progress,
                        scale: 0.9 - 0.4 * progress,
                    );
                }
            }
        }
    }

    static int _fromBackToFront(PlayerView a, PlayerView b) => a.position.dy.compareTo(b.position.dy);
}

final class _Pickup {
    _Pickup(this.playerId, this.kind);

    final int playerId;
    final BonusKind kind;
    double age = 0;
}

final class _PlayerAnimation {
    _PlayerAnimation(PlayerView player)
        : _lastPosition = player.position,
          deadTime = player.isAlive ? 0 : double.infinity;

    static const double _stepsPerSecond = 8;

    /// Tolère quelques images sans mouvement avant de repasser à l'arrêt.
    static const double _idleDelay = 0.08;

    Offset _lastPosition;
    double _walkTime = 0;
    double _idleTime = double.infinity;
    double deadTime;

    int get walkFrame => _idleTime > _idleDelay ? 0 : 1 + (_walkTime * _stepsPerSecond).floor() % 2;

    void update(PlayerView player, double dt) {
        if (!player.isAlive) {
            deadTime += dt;
            return;
        }
        deadTime = 0;
        if (player.position == _lastPosition) {
            _idleTime += dt;
        } else {
            _idleTime = 0;
            _walkTime += dt;
            _lastPosition = player.position;
        }
    }
}
