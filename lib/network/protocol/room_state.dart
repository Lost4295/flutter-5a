import 'package:meta/meta.dart';

enum RoomStatus { lobby, playing }

@immutable
final class PlayerInfo {
    const PlayerInfo({
        required this.slot,
        required this.name,
        required this.ready,
        required this.connected,
    });

    final int slot;
    final String name;
    final bool ready;
    final bool connected;

    static PlayerInfo? fromJson(Object? json) {
        return switch (json) {
            {
                'slot': final int slot,
                'name': final String name,
                'ready': final bool ready,
                'connected': final bool connected,
            } =>
                PlayerInfo(slot: slot, name: name, ready: ready, connected: connected),
            _ => null,
        };
    }

    @override
    bool operator ==(Object other) {
        return other is PlayerInfo &&
            other.slot == slot &&
            other.name == name &&
            other.ready == ready &&
            other.connected == connected;
    }

    @override
    int get hashCode => Object.hash(slot, name, ready, connected);

    @override
    String toString() => 'PlayerInfo(slot: $slot, name: $name, ready: $ready, connected: $connected)';
}

@immutable
final class RoomState {
    const RoomState({
        required this.code,
        required this.hostSlot,
        required this.status,
        required this.players,
        required this.yourSlot,
    });

    final String code;
    final int hostSlot;
    final RoomStatus status;
    final List<PlayerInfo> players;
    final int yourSlot;

    bool get isHost => yourSlot == hostSlot;

    PlayerInfo? get me => playerAt(yourSlot);

    bool get everyGuestReady {
        return players.every((player) => player.ready || player.slot == hostSlot);
    }

    PlayerInfo? playerAt(int slot) {
        for (final player in players) {
            if (player.slot == slot) {
                return player;
            }
        }
        return null;
    }

    static RoomState? fromJson(Object? json) {
        if (json case {
            'code': final String code,
            'hostSlot': final int hostSlot,
            'status': final String statusName,
            'players': final List<Object?> rawPlayers,
            'yourSlot': final int yourSlot,
        }) {
            final status = RoomStatus.values.asNameMap()[statusName];
            final players = rawPlayers.map(PlayerInfo.fromJson).nonNulls.toList();
            if (status == null || players.length != rawPlayers.length) {
                return null;
            }
            return RoomState(
                code: code,
                hostSlot: hostSlot,
                status: status,
                players: List.unmodifiable(players),
                yourSlot: yourSlot,
            );
        }
        return null;
    }

    @override
    bool operator ==(Object other) {
        return other is RoomState &&
            other.code == code &&
            other.hostSlot == hostSlot &&
            other.status == status &&
            other.yourSlot == yourSlot &&
            _samePlayers(other.players, players);
    }

    @override
    int get hashCode => Object.hash(code, hostSlot, status, yourSlot, Object.hashAll(players));

    static bool _samePlayers(List<PlayerInfo> a, List<PlayerInfo> b) {
        if (a.length != b.length) {
            return false;
        }
        for (var i = 0; i < a.length; i++) {
            if (a[i] != b[i]) {
                return false;
            }
        }
        return true;
    }

    @override
    String toString() => 'RoomState(code: $code, hostSlot: $hostSlot, status: ${status.name}, yourSlot: $yourSlot, players: $players)';
}
