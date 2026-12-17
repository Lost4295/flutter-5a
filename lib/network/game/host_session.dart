import 'dart:async';
import 'dart:math';

import '../../core/constants/game_constants.dart';
import '../../game_engine/contracts/game_simulation.dart';
import '../connection/server_connection.dart';
import '../protocol/protocol.dart';
import 'game_session.dart';
import 'snapshot_codec.dart';

const int defaultStepsPerSnapshot = 3;

final class HostSession implements GameSession {
    HostSession({
        required this.connection,
        required this.simulation,
        required this.localPlayerId,
        this.stepsPerSnapshot = defaultStepsPerSnapshot,
        this.stepDuration = GameConstants.fixedDeltaTime,
    }) {
        _subscription = connection.messages.listen(_onMessage);
    }

    @override
    final int localPlayerId;

    final ServerConnection connection;
    final GameSimulation simulation;
    final int stepsPerSnapshot;
    final double stepDuration;

    final _eventController = StreamController<GameEvent>.broadcast();
    final List<GameEvent> _pendingEvents = [];
    final Set<int> _stoppedPlayers = {};
    late final StreamSubscription<ServerMessage> _subscription;
    double _accumulator = 0;
    int _stepsSinceSnapshot = 0;
    bool _finished = false;
    bool _disposed = false;

    @override
    bool get isReady => true;

    @override
    GameView get view => simulation.view;

    @override
    bool get isHost => true;

    @override
    bool get isOver => _finished;

    @override
    bool get isWaiting => !_finished && !connection.isConnected;

    @override
    Stream<GameEvent> get events => _eventController.stream;

    @override
    void sendCommand(PlayerCommand command) {
        if (!_finished && !_disposed) {
            simulation.apply(localPlayerId, command);
        }
    }

    @override
    void advance(double elapsedSeconds) {
        if (_finished || _disposed || !connection.isConnected) {
            return;
        }
        _accumulator += min(elapsedSeconds, maxFrameTime);

        while (_accumulator >= stepDuration && !_finished) {
            _accumulator -= stepDuration;
            _step();
        }
    }

    @override
    Future<void> dispose() async {
        if (_disposed) {
            return;
        }
        _disposed = true;
        await _subscription.cancel();
        await _eventController.close();
    }

    void _step() {
        final events = simulation.step(stepDuration);
        for (final event in events) {
            _pendingEvents.add(event);
            _eventController.add(event);
        }

        _stepsSinceSnapshot++;
        if (simulation.view.isOver) {
            _finish();
        } else if (_stepsSinceSnapshot >= stepsPerSnapshot) {
            _sendSnapshot();
        }
    }

    void _sendSnapshot() {
        connection.sendRaw(encodeSnapshot(simulation.view, _pendingEvents));
        _pendingEvents.clear();
        _stepsSinceSnapshot = 0;
    }

    void _finish() {
        _finished = true;
        _sendSnapshot();
        connection.send(EndGame(simulation.view.winnerId));
    }

    void _onMessage(ServerMessage message) {
        switch (message) {
            case RemoteInput(:final slot, :final command) when !_finished:
                _stoppedPlayers.remove(slot);
                simulation.apply(slot, command);
            case RoomUpdate(:final room):
                _stopAbsentPlayers(room);
            case Welcome(room: RoomState(status: RoomStatus.playing)) when _finished:
                connection.send(EndGame(simulation.view.winnerId));
            default:
                break;
        }
    }

    void _stopAbsentPlayers(RoomState room) {
        for (final player in simulation.view.players) {
            if (player.id == localPlayerId || _stoppedPlayers.contains(player.id)) {
                continue;
            }
            final info = room.playerAt(player.id);
            if (info == null || !info.connected) {
                _stoppedPlayers.add(player.id);
                simulation.apply(player.id, const MoveCommand(null));
            }
        }
    }
}
