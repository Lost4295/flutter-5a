import 'dart:convert';

import '../../game_engine/contracts/player_command.dart';
import 'command_json.dart';

const int protocolVersion = 1;

sealed class ClientMessage {
    const ClientMessage();

    Map<String, Object?> toJson();

    String encode() => jsonEncode(toJson());
}

final class Hello extends ClientMessage {
    const Hello({required this.clientId, required this.name, this.version = protocolVersion});

    final String clientId;
    final String name;
    final int version;

    @override
    Map<String, Object?> toJson() => {'t': 'hello', 'v': version, 'clientId': clientId, 'name': name};
}

final class Ping extends ClientMessage {
    const Ping(this.timestamp);

    final int timestamp;

    @override
    Map<String, Object?> toJson() => {'t': 'ping', 'ts': timestamp};
}

final class CreateRoom extends ClientMessage {
    const CreateRoom();

    @override
    Map<String, Object?> toJson() => {'t': 'create_room'};
}

final class JoinRoom extends ClientMessage {
    const JoinRoom(this.code);

    final String code;

    @override
    Map<String, Object?> toJson() => {'t': 'join_room', 'code': code};
}

final class LeaveRoom extends ClientMessage {
    const LeaveRoom();

    @override
    Map<String, Object?> toJson() => {'t': 'leave_room'};
}

final class SetReady extends ClientMessage {
    const SetReady(this.ready);

    final bool ready;

    @override
    Map<String, Object?> toJson() => {'t': 'set_ready', 'ready': ready};
}

final class StartGame extends ClientMessage {
    const StartGame(this.seed);

    final int seed;

    @override
    Map<String, Object?> toJson() => {'t': 'start_game', 'seed': seed};
}

final class SendInput extends ClientMessage {
    const SendInput({required this.sequence, required this.command});

    final int sequence;
    final PlayerCommand command;

    @override
    Map<String, Object?> toJson() => {'t': 'input', 'seq': sequence, 'cmd': encodeCommand(command)};
}

final class EndGame extends ClientMessage {
    const EndGame(this.winnerSlot);

    final int? winnerSlot;

    @override
    Map<String, Object?> toJson() => {'t': 'game_over', 'winnerSlot': winnerSlot};
}
