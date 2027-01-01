import 'package:flutter/foundation.dart';

import '../../../core/constants/game_constants.dart';
import '../../../game_engine/contracts/game_view.dart';
import '../../../network/protocol/protocol.dart';

@immutable
final class HudPlayer {
    const HudPlayer({
        required this.id,
        required this.name,
        required this.isLocal,
        required this.isAlive,
        required this.isOnline,
        required this.health,
        required this.bombsLeft,
        required this.bombCapacity,
        required this.explosionRange,
        required this.speedTenths,
    });

    final int id;
    final String? name;
    final bool isLocal;
    final bool isAlive;
    final bool isOnline;
    final int health;
    final int bombsLeft;
    final int bombCapacity;
    final int explosionRange;
    final int speedTenths;

    double get speed => speedTenths / 10;

    @override
    bool operator ==(Object other) {
        return other is HudPlayer &&
            other.id == id &&
            other.name == name &&
            other.isLocal == isLocal &&
            other.isAlive == isAlive &&
            other.isOnline == isOnline &&
            other.health == health &&
            other.bombsLeft == bombsLeft &&
            other.bombCapacity == bombCapacity &&
            other.explosionRange == explosionRange &&
            other.speedTenths == speedTenths;
    }

    @override
    int get hashCode => Object.hash(
        id,
        name,
        isLocal,
        isAlive,
        isOnline,
        health,
        bombsLeft,
        bombCapacity,
        explosionRange,
        speedTenths,
    );
}

@immutable
final class HudState {
    const HudState({required this.elapsedSeconds, required this.players});

    factory HudState.from(GameView view, {required int localPlayerId, RoomState? room}) {
        final players = [
            for (final player in view.players) _playerFrom(player, view, localPlayerId: localPlayerId, room: room),
        ]..sort((a, b) => a.id.compareTo(b.id));
        return HudState(elapsedSeconds: _elapsedSecondsOf(view), players: players);
    }

    static const empty = HudState(elapsedSeconds: 0, players: []);

    final int elapsedSeconds;
    final List<HudPlayer> players;

    bool matches(GameView view, {required int localPlayerId, RoomState? room}) {
        if (elapsedSeconds != _elapsedSecondsOf(view) || players.length != view.players.length) {
            return false;
        }
        for (final player in view.players) {
            final shown = _shownPlayer(player.id);
            if (shown == null ||
                shown.name != room?.playerAt(player.id)?.name ||
                shown.isLocal != (player.id == localPlayerId) ||
                shown.isAlive != player.isAlive ||
                shown.isOnline != (room?.playerAt(player.id)?.connected ?? true) ||
                shown.health != player.health ||
                shown.bombsLeft != _bombsLeft(player, view) ||
                shown.bombCapacity != player.bombCapacity ||
                shown.explosionRange != player.explosionRange ||
                shown.speedTenths != _speedTenths(player)) {
                return false;
            }
        }
        return true;
    }

    HudPlayer? _shownPlayer(int id) {
        for (final player in players) {
            if (player.id == id) {
                return player;
            }
        }
        return null;
    }

    static HudPlayer _playerFrom(PlayerView player, GameView view, {required int localPlayerId, RoomState? room}) {
        return HudPlayer(
            id: player.id,
            name: room?.playerAt(player.id)?.name,
            isLocal: player.id == localPlayerId,
            isAlive: player.isAlive,
            isOnline: room?.playerAt(player.id)?.connected ?? true,
            health: player.health,
            bombsLeft: _bombsLeft(player, view),
            bombCapacity: player.bombCapacity,
            explosionRange: player.explosionRange,
            speedTenths: _speedTenths(player),
        );
    }

    static int _elapsedSecondsOf(GameView view) => (view.tick * GameConstants.fixedDeltaTime).floor();

    static int _speedTenths(PlayerView player) => (player.speed * 10).round();

    static int _bombsLeft(PlayerView player, GameView view) {
        var inPlay = 0;
        for (final bomb in view.bombs) {
            if (bomb.ownerId == player.id) {
                inPlay++;
            }
        }
        return (player.bombCapacity - inPlay).clamp(0, player.bombCapacity);
    }
    @override
    bool operator ==(Object other) {
        return other is HudState && other.elapsedSeconds == elapsedSeconds && listEquals(other.players, players);
    }

    @override
    int get hashCode => Object.hash(elapsedSeconds, Object.hashAll(players));
}

String formatElapsed(int seconds) {
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${rest.toString().padLeft(2, '0')}';
}

final class FrameRateCounter {
    FrameRateCounter({this.window = const Duration(seconds: 1)});

    final Duration window;
    Duration? _windowStart;
    int _frames = 0;

    int? addFrame(Duration timestamp) {
        final start = _windowStart;
        if (start == null) {
            _windowStart = timestamp;
            return null;
        }
        _frames++;
        final spent = timestamp - start;
        if (spent < window) {
            return null;
        }
        final rate = (_frames * Duration.microsecondsPerSecond / spent.inMicroseconds).round();
        _windowStart = timestamp;
        _frames = 0;
        return rate;
    }
}
