import 'dart:convert';

import '../../game_engine/contracts/player_command.dart';
import 'command_json.dart';
import 'room_state.dart';

enum ServerErrorCode {
    protocolMismatch('PROTOCOL_MISMATCH'),
    roomNotFound('ROOM_NOT_FOUND'),
    roomFull('ROOM_FULL'),
    gameInProgress('GAME_IN_PROGRESS'),
    notHost('NOT_HOST'),
    notEnoughPlayers('NOT_ENOUGH_PLAYERS'),
    notReady('NOT_READY'),
    roomClosed('ROOM_CLOSED'),
    unknown('UNKNOWN');

    const ServerErrorCode(this.wireName);

    final String wireName;

    static ServerErrorCode fromWireName(String wireName) {
        for (final code in values) {
            if (code.wireName == wireName) {
                return code;
            }
        }
        return unknown;
    }
}

sealed class ServerMessage {
    const ServerMessage();

    static ServerMessage? decode(String raw) {
        final Object? data;
        try {
            data = jsonDecode(raw);
        } on FormatException {
            return null;
        }

        return switch (data) {
            {'t': 'welcome', 'clientId': final String clientId, 'room': null} =>
                Welcome(clientId: clientId, room: null),
            {'t': 'welcome', 'clientId': final String clientId, 'room': final Object room} =>
                switch (RoomState.fromJson(room)) {
                    final RoomState state => Welcome(clientId: clientId, room: state),
                    null => null,
                },
            {'t': 'pong', 'ts': final int timestamp} => Pong(timestamp),
            {'t': 'room_state'} => switch (RoomState.fromJson(data)) {
                final RoomState state => RoomUpdate(state),
                null => null,
            },
            {'t': 'game_started', 'seed': final int seed, 'slots': final List<Object?> slots}
                when slots.every((slot) => slot is int) =>
                GameStarted(seed: seed, slots: List.unmodifiable(slots.cast<int>())),
            {
                't': 'input',
                'slot': final int slot,
                'seq': final int sequence,
                'cmd': final Object command,
            } =>
                switch (decodeCommand(command)) {
                    final PlayerCommand decoded =>
                        RemoteInput(slot: slot, sequence: sequence, command: decoded),
                    null => null,
                },
            {'t': 'snapshot'} => SnapshotReceived(data as Map<String, Object?>),
            {'t': 'game_over', 'winnerSlot': final int? winnerSlot} => GameEnded(winnerSlot),
            {'t': 'error', 'code': final String code, 'message': final String message} =>
                ServerError(code: ServerErrorCode.fromWireName(code), message: message),
            _ => null,
        };
    }
}

final class Welcome extends ServerMessage {
    const Welcome({required this.clientId, required this.room});

    final String clientId;
    final RoomState? room;
}

final class Pong extends ServerMessage {
    const Pong(this.timestamp);

    final int timestamp;
}

final class RoomUpdate extends ServerMessage {
    const RoomUpdate(this.room);

    final RoomState room;
}

final class GameStarted extends ServerMessage {
    const GameStarted({required this.seed, required this.slots});

    final int seed;
    final List<int> slots;
}

final class RemoteInput extends ServerMessage {
    const RemoteInput({required this.slot, required this.sequence, required this.command});

    final int slot;
    final int sequence;
    final PlayerCommand command;
}

final class SnapshotReceived extends ServerMessage {
    const SnapshotReceived(this.data);

    final Map<String, Object?> data;
}

final class GameEnded extends ServerMessage {
    const GameEnded(this.winnerSlot);

    final int? winnerSlot;
}

final class ServerError extends ServerMessage {
    const ServerError({required this.code, required this.message});

    final ServerErrorCode code;
    final String message;
}
