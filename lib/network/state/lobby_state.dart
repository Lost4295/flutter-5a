import 'package:meta/meta.dart';

import '../connection/connection_status.dart';
import '../protocol/protocol.dart';

final _roomCodePattern = RegExp(r'^[A-Z]{4}$');

String? normalizeRoomCode(String input) {
    final code = input.trim().toUpperCase();
    return _roomCodePattern.hasMatch(code) ? code : null;
}

@immutable
final class ActiveGame {
    const ActiveGame({
        required this.seed,
        required this.slots,
        required this.mySlot,
        required this.hostSlot,
    }) : rejoined = false;

    const ActiveGame.rejoined({required this.slots, required this.mySlot, required this.hostSlot})
        : seed = 0,
          rejoined = true;

    final int seed;
    final List<int> slots;
    final int mySlot;
    final int hostSlot;
    final bool rejoined;

    bool get isHost => mySlot == hostSlot;
}

sealed class LobbyNotice {
    const LobbyNotice();
}

final class ServerRefused extends LobbyNotice {
    const ServerRefused(this.code);

    final ServerErrorCode code;
}

final class RoomLost extends LobbyNotice {
    const RoomLost();
}

final class ConnectionLost extends LobbyNotice {
    const ConnectionLost(this.reason);

    final StopReason reason;
}

final class GameNotResumed extends LobbyNotice {
    const GameNotResumed();
}

final class GameEndedWhileAway extends LobbyNotice {
    const GameEndedWhileAway();
}

final class GameFinished extends LobbyNotice {
    const GameFinished({required this.winnerSlot, required this.youWon});

    final int? winnerSlot;
    final bool youWon;

    bool get isDraw => winnerSlot == null;
}

@immutable
final class LobbyState {
    const LobbyState({this.room, this.game, this.notice});

    final RoomState? room;
    final ActiveGame? game;
    final LobbyNotice? notice;

    bool get isInRoom => room != null;

    bool get isHost => room?.isHost ?? false;

    bool get isPlaying => game != null;

    bool get canStart {
        final room = this.room;
        return room != null &&
            room.isHost &&
            room.status == RoomStatus.lobby &&
            room.players.length >= 2 &&
            room.everyGuestReady;
    }
}
