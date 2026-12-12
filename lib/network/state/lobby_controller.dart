import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../connection/connection_status.dart';
import '../protocol/protocol.dart';
import 'lobby_state.dart';
import 'network_providers.dart';

const int _maxSeed = 0x7fffffff;

final randomProvider = Provider<Random>((ref) => Random());

final class LobbyController extends Notifier<LobbyState> {
    @override
    LobbyState build() {
        final connection = ref.watch(serverConnectionProvider);
        if (connection == null) {
            return const LobbyState();
        }
        final messages = connection.messages.listen(_onMessage);
        final statuses = connection.statusChanges.listen(_onStatus);
        ref.onDispose(() {
            messages.cancel();
            statuses.cancel();
        });
        return const LobbyState();
    }

    void connect() => ref.read(serverConnectionProvider)?.connect();

    bool createRoom() => _send(const CreateRoom());

    bool joinRoom(String input) {
        final code = normalizeRoomCode(input);
        return code != null && _send(JoinRoom(code));
    }

    bool leaveRoom() {
        final sent = _send(const LeaveRoom());
        state = LobbyState(notice: state.notice);
        return sent;
    }

    bool setReady(bool ready) => _send(SetReady(ready));

    bool startGame([int? seed]) {
        return _send(StartGame(seed ?? ref.read(randomProvider).nextInt(_maxSeed)));
    }

    void clearNotice() {
        state = LobbyState(room: state.room, game: state.game);
    }

    bool _send(ClientMessage message) => ref.read(serverConnectionProvider)?.send(message) ?? false;

    void _onMessage(ServerMessage message) {
        switch (message) {
            case Welcome(room: final RoomState room):
                _showRoom(room);
            case Welcome(room: null) when state.room != null:
                state = const LobbyState(notice: RoomLost());
            case RoomUpdate(:final room):
                _showRoom(room);
            case GameStarted(:final seed, :final slots):
                final room = state.room;
                if (room != null) {
                    state = LobbyState(
                        room: room,
                        notice: state.notice,
                        game: ActiveGame(
                            seed: seed,
                            slots: slots,
                            mySlot: room.yourSlot,
                            hostSlot: room.hostSlot,
                        ),
                    );
                }
            case GameEnded(:final winnerSlot):
                state = LobbyState(
                    room: state.room,
                    notice: GameFinished(
                        winnerSlot: winnerSlot,
                        youWon: winnerSlot != null && winnerSlot == state.room?.yourSlot,
                    ),
                );
            case ServerError(code: ServerErrorCode.roomClosed):
                state = const LobbyState(notice: ServerRefused(ServerErrorCode.roomClosed));
            case ServerError(:final code):
                state = LobbyState(room: state.room, game: state.game, notice: ServerRefused(code));
            default:
                break;
        }
    }

    void _showRoom(RoomState room) {
        final game = room.status == RoomStatus.playing ? state.game : null;
        state = LobbyState(room: room, game: game, notice: state.notice);
    }

    void _onStatus(ConnectionStatus status) {
        switch (status) {
            case ConnectionStopped(:final reason):
                state = LobbyState(notice: ConnectionLost(reason));
            case Disconnected():
                state = LobbyState(notice: state.notice);
            default:
                break;
        }
    }
}

final lobbyProvider = NotifierProvider<LobbyController, LobbyState>(LobbyController.new);
