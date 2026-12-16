import '../../network/protocol/protocol.dart';

enum GameWait { none, reconnecting, hostAway, waitingForHost }

GameWait gameWaitFor({
    required bool finished,
    required bool connected,
    required bool isHost,
    required bool ready,
    required bool stalled,
    required RoomState? room,
}) {
    if (finished) {
        return GameWait.none;
    }
    if (!connected) {
        return GameWait.reconnecting;
    }
    if (isHost) {
        return GameWait.none;
    }
    if (room != null && room.playerAt(room.hostSlot)?.connected == false) {
        return GameWait.hostAway;
    }
    if (!ready || stalled) {
        return GameWait.waitingForHost;
    }
    return GameWait.none;
}

List<PlayerInfo> offlinePlayers(RoomState? room) {
    if (room == null) {
        return const [];
    }
    return [
        for (final player in room.players)
            if (!player.connected && player.slot != room.yourSlot) player,
    ];
}
