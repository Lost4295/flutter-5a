import 'package:bomberman_multiplayer/features/network_game/game_wait.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

RoomState roomWith({bool hostConnected = true, bool bobConnected = true, int yourSlot = 1}) {
    return RoomState(
        code: 'ABCD',
        hostSlot: 0,
        status: RoomStatus.playing,
        yourSlot: yourSlot,
        players: [
            PlayerInfo(slot: 0, name: 'Alice', ready: true, connected: hostConnected),
            PlayerInfo(slot: 1, name: 'Brice', ready: true, connected: true),
            PlayerInfo(slot: 2, name: 'Bob', ready: true, connected: bobConnected),
        ],
    );
}

GameWait waitFor({
    bool finished = false,
    bool connected = true,
    bool isHost = false,
    bool ready = true,
    bool stalled = false,
    RoomState? room,
}) {
    return gameWaitFor(
        finished: finished,
        connected: connected,
        isHost: isHost,
        ready: ready,
        stalled: stalled,
        room: room ?? roomWith(),
    );
}

void main() {
    group('gameWaitFor', () {
        test('shows nothing while everything is fine', () {
            expect(waitFor(), GameWait.none);
            expect(waitFor(isHost: true), GameWait.none);
        });

        test('shows the reconnection first, for the host and the guests', () {
            expect(waitFor(connected: false), GameWait.reconnecting);
            expect(waitFor(connected: false, isHost: true), GameWait.reconnecting);
            expect(waitFor(connected: false, room: roomWith(hostConnected: false)), GameWait.reconnecting);
        });

        test('tells a guest that the host is gone', () {
            expect(waitFor(room: roomWith(hostConnected: false)), GameWait.hostAway);
            expect(waitFor(room: roomWith(hostConnected: false), stalled: true), GameWait.hostAway);
        });

        test('tells a guest to wait while the host sends nothing', () {
            expect(waitFor(ready: false), GameWait.waitingForHost);
            expect(waitFor(stalled: true), GameWait.waitingForHost);
        });

        test('never shows anything once the game is over', () {
            expect(waitFor(finished: true, connected: false), GameWait.none);
            expect(waitFor(finished: true, room: roomWith(hostConnected: false)), GameWait.none);
        });

        test('does not ask the host to wait for itself', () {
            expect(waitFor(isHost: true, ready: false, stalled: true), GameWait.none);
        });
    });
}
