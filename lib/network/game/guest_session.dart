import 'dart:async';
import 'dart:math';

import '../../core/constants/game_constants.dart';
import '../../game_engine/contracts/game_simulation.dart';
import '../connection/server_connection.dart';
import '../protocol/protocol.dart';
import 'game_session.dart';
import 'interpolated_view.dart';
import 'snapshot_codec.dart';
import 'snapshot_view.dart';

const double defaultInterpolationDelay = 0.1;
const double maxPlaybackDrift = 0.25;
const double _catchUpRate = 2;
const double _minTimeScale = 0.9;
const double _maxTimeScale = 1.1;

final class _BufferedSnapshot {
    _BufferedSnapshot(this.view, this.events, this.time);

    final SnapshotView view;
    final List<GameEvent> events;
    final double time;
    bool eventsEmitted = false;
}

final class GuestSession implements GameSession {
    GuestSession({
        required this.connection,
        required this.localPlayerId,
        this.interpolationDelay = defaultInterpolationDelay,
        this.stepDuration = GameConstants.fixedDeltaTime,
    }) {
        _subscription = connection.messages.listen(_onMessage);
    }

    final ServerConnection connection;

    @override
    final int localPlayerId;

    final double interpolationDelay;
    final double stepDuration;

    final _eventController = StreamController<GameEvent>.broadcast();
    final List<_BufferedSnapshot> _buffer = [];
    late final StreamSubscription<ServerMessage> _subscription;
    InterpolatedView? _view;
    double _playbackTime = 0;
    double _sinceLastSnapshot = 0;
    bool _paused = false;
    int _sequence = 0;
    MoveCommand? _lastMove;
    bool _disposed = false;

    @override
    bool get isReady => _view != null;

    @override
    GameView get view {
        final view = _view;
        if (view == null) {
            throw StateError('No snapshot received yet: check isReady first');
        }
        return view;
    }

    @override
    bool get isHost => false;

    @override
    bool get isOver => _buffer.isNotEmpty && _buffer.last.view.isOver;

    @override
    Stream<GameEvent> get events => _eventController.stream;

    double get playbackTime => _playbackTime;

    double get secondsSinceLastSnapshot => _sinceLastSnapshot;

    @override
    bool get isWaiting => !isOver && _sinceLastSnapshot > stallThreshold;

    @override
    bool get isPaused => _paused && !isOver;

    @override
    bool get canPause => false;

    @override
    void setPaused(bool paused) {}

    @override
    void sendCommand(PlayerCommand command) {
        if (_disposed) {
            return;
        }
        if (command is MoveCommand) {
            final lastMove = _lastMove;
            if (lastMove != null && lastMove.direction == command.direction) {
                return;
            }
            _lastMove = command;
        }
        connection.send(SendInput(sequence: _sequence++, command: command));
    }

    @override
    void advance(double elapsedSeconds) {
        _sinceLastSnapshot += elapsedSeconds;
        if (_buffer.isEmpty || _paused) {
            return;
        }
        final target = _buffer.last.time - interpolationDelay;
        final error = target - _playbackTime;
        if (_view == null || error.abs() > maxPlaybackDrift) {
            _playbackTime = target;
            while (_buffer.length > 1 && _buffer.first.time < target - maxPlaybackDrift) {
                _buffer.removeAt(0);
            }
        } else {
            final scale = (1 + error * _catchUpRate).clamp(_minTimeScale, _maxTimeScale);
            _playbackTime += min(elapsedSeconds, maxFrameTime) * scale;
        }
        _updateView();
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

    void _onMessage(ServerMessage message) {
        switch (message) {
            case SnapshotReceived(:final data):
                _receive(data);
            case Welcome() when _lastMove != null:
                connection.send(SendInput(sequence: _sequence++, command: _lastMove!));
            default:
                break;
        }
    }

    void _receive(Map<String, Object?> data) {
        final decoded = decodeSnapshot(data);
        if (decoded == null) {
            return;
        }
        _paused = decoded.paused;
        _sinceLastSnapshot = 0;
        if (_buffer.isNotEmpty && decoded.view.tick <= _buffer.last.view.tick) {
            return;
        }
        _buffer.add(_BufferedSnapshot(decoded.view, decoded.events, decoded.view.tick * stepDuration));
        if (_view == null) {
            _playbackTime = _buffer.last.time - interpolationDelay;
            _updateView();
        }
    }

    void _updateView() {
        var fromIndex = 0;
        while (fromIndex + 1 < _buffer.length && _buffer[fromIndex + 1].time <= _playbackTime) {
            fromIndex++;
        }
        final from = _buffer[fromIndex];
        final to = fromIndex + 1 < _buffer.length ? _buffer[fromIndex + 1] : from;
        final span = to.time - from.time;
        final alpha = span <= 0 ? 0.0 : ((_playbackTime - from.time) / span).clamp(0.0, 1.0);

        final view = _view;
        if (view == null) {
            _view = InterpolatedView(from.view)..update(from.view, to.view, alpha);
        } else {
            view.update(from.view, to.view, alpha);
        }

        for (var i = 0; i <= fromIndex; i++) {
            final snapshot = _buffer[i];
            if (!snapshot.eventsEmitted && snapshot.time <= _playbackTime) {
                snapshot.eventsEmitted = true;
                if (!_disposed) {
                    snapshot.events.forEach(_eventController.add);
                }
            }
        }
        _buffer.removeWhere((snapshot) => snapshot.eventsEmitted && snapshot != from && snapshot.time < from.time);
    }
}
