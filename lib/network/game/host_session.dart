import 'dart:async';
import 'dart:math';

import '../../core/constants/game_constants.dart';
import '../../game_engine/contracts/game_simulation.dart';
import '../../game_engine/fixed_step_clock.dart';
import '../../game_engine/step_interpolated_view.dart';
import '../connection/server_connection.dart';
import '../protocol/protocol.dart';
import 'game_session.dart';
import 'snapshot_codec.dart';

const int defaultStepsPerSnapshot = 3;

const double _timeTolerance = 1e-9;

final class HostSession implements GameSession {
    HostSession({
        required this.connection,
        required GameSimulation simulation,
        required this.localPlayerId,
        this.stepsPerSnapshot = defaultStepsPerSnapshot,
        this.stepDuration = GameConstants.fixedDeltaTime,
    }) {
        _subscription = connection.messages.listen(_onMessage);
        _start(simulation);
    }

    HostSession.loading({
        required this.connection,
        required Future<GameSimulation> simulation,
        required this.localPlayerId,
        this.stepsPerSnapshot = defaultStepsPerSnapshot,
        this.stepDuration = GameConstants.fixedDeltaTime,
    }) {
        _subscription = connection.messages.listen(_onMessage);
        unawaited(simulation.then(_start));
    }

    @override
    final int localPlayerId;

    final ServerConnection connection;
    final int stepsPerSnapshot;
    final double stepDuration;

    final _eventController = StreamController<GameEvent>.broadcast();
    final List<GameEvent> _pendingEvents = [];
    final Set<int> _stoppedPlayers = {};
    late final StreamSubscription<ServerMessage> _subscription;
    late final FixedStepClock _clock = FixedStepClock(stepDuration: stepDuration, maxFrameTime: maxFrameTime);
    final List<(int, PlayerCommand)> _commandsWhileLoading = [];
    GameSimulation? _simulation;
    StepInterpolatedView? _renderView;
    RoomState? _room;
    int _stepsSinceSnapshot = 0;
    bool _paused = false;
    double _sincePausedSnapshot = 0;
    bool _finished = false;
    bool _disposed = false;

    GameSimulation get simulation => _simulation ?? (throw StateError('The simulation is still loading'));

    @override
    bool get isReady => _simulation != null;

    @override
    GameView get view => simulation.view;

    /// Même partie que [view], avec des positions lissées entre deux pas.
    GameView get renderView => _renderView ?? view;

    @override
    bool get isHost => true;

    @override
    bool get isOver => _finished;

    @override
    bool get isWaiting => !_finished && !connection.isConnected;

    @override
    bool get isPaused => _paused && !_finished;

    @override
    bool get canPause => !_finished && isReady;

    @override
    void setPaused(bool paused) {
        if (paused == _paused || !canPause || _disposed) {
            return;
        }
        _paused = paused;
        _sincePausedSnapshot = 0;
        _sendSnapshot();
    }

    @override
    Stream<GameEvent> get events => _eventController.stream;

    @override
    void sendCommand(PlayerCommand command) {
        if (!_finished && !_disposed) {
            _apply(localPlayerId, command);
        }
    }

    void _advancePaused(double elapsedSeconds) {
        _sincePausedSnapshot += min(elapsedSeconds, maxFrameTime);
        if (_sincePausedSnapshot >= pausedSnapshotInterval - _timeTolerance) {
            _sincePausedSnapshot = max(_sincePausedSnapshot - pausedSnapshotInterval, 0);
            _sendSnapshot();
        }
    }

    @override
    void advance(double elapsedSeconds) {
        final renderView = _renderView;
        if (renderView == null || _finished || _disposed || !connection.isConnected) {
            return;
        }
        if (_paused) {
            _advancePaused(elapsedSeconds);
            return;
        }
        _clock.add(elapsedSeconds);

        while (!_finished && _clock.consumeStep()) {
            renderView.capture();
            _step();
        }
        renderView.update(_finished ? 1 : _clock.alpha);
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

    void _start(GameSimulation simulation) {
        if (_disposed) {
            return;
        }
        _simulation = simulation;
        _renderView = StepInterpolatedView(simulation.view);
        for (final (playerId, command) in _commandsWhileLoading) {
            simulation.apply(playerId, command);
        }
        _commandsWhileLoading.clear();
        final room = _room;
        if (room != null) {
            _stopAbsentPlayers(room);
        }
    }

    void _apply(int playerId, PlayerCommand command) {
        if (_paused && command is PlaceBombCommand) {
            return;
        }
        final simulation = _simulation;
        if (simulation == null) {
            _commandsWhileLoading.add((playerId, command));
        } else {
            simulation.apply(playerId, command);
        }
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
        connection.sendRaw(encodeSnapshot(simulation.view, _pendingEvents, paused: _paused));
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
                _apply(slot, command);
            case RoomUpdate(:final room):
                _room = room;
                if (isReady) {
                    _stopAbsentPlayers(room);
                }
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
