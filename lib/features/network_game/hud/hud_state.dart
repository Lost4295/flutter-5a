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
        final bombsInPlay = <int, int>{};
        for (final bomb in view.bombs) {
            bombsInPlay.update(bomb.ownerId, (count) => count + 1, ifAbsent: () => 1);
        }
        final players = [
            for (final player in view.players)
                HudPlayer(
                    id: player.id,
                    name: room?.playerAt(player.id)?.name,
                    isLocal: player.id == localPlayerId,
                    isAlive: player.isAlive,
                    isOnline: room?.playerAt(player.id)?.connected ?? true,
                    health: player.health,
                    bombsLeft: (player.bombCapacity - (bombsInPlay[player.id] ?? 0)).clamp(0, player.bombCapacity),
                    bombCapacity: player.bombCapacity,
                    explosionRange: player.explosionRange,
                    speedTenths: (player.speed * 10).round(),
                ),
        ]..sort((a, b) => a.id.compareTo(b.id));
        return HudState(elapsedSeconds: (view.tick * GameConstants.fixedDeltaTime).floor(), players: players);
    }

    static const empty = HudState(elapsedSeconds: 0, players: []);

    final int elapsedSeconds;
    final List<HudPlayer> players;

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
