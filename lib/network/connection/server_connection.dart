import 'dart:async';

import '../protocol/protocol.dart';
import 'connection_status.dart';
import 'transport.dart';

const int closeCodeNormal = 1000;
const int closeCodeProtocolMismatch = 4000;
const int closeCodeReplaced = 4001;

final class ServerConnection {
    ServerConnection({
        required this.url,
        required this.hello,
        TransportFactory? transportFactory,
        this.timings = const ConnectionTimings(),
        int Function()? now,
    }) : _transportFactory = transportFactory ?? WebSocketTransport.new,
         _now = now ?? _systemNow;

    final Uri url;
    final ConnectionTimings timings;
    final Hello Function() hello;

    final TransportFactory _transportFactory;
    final int Function() _now;

    final _statusController = StreamController<ConnectionStatus>.broadcast();
    final _messageController = StreamController<ServerMessage>.broadcast();
    final _latencyController = StreamController<Duration>.broadcast();

    ConnectionStatus _status = const Disconnected();
    Duration? _latency;
    Transport? _transport;
    StreamSubscription<String>? _subscription;
    Timer? _retryTimer;
    Timer? _handshakeTimer;
    Timer? _pingTimer;
    Timer? _silenceTimer;
    bool _wanted = false;
    int _attempt = 0;
    int? _failingSince;

    ConnectionStatus get status => _status;

    Stream<ConnectionStatus> get statusChanges => _statusController.stream;

    Stream<ServerMessage> get messages => _messageController.stream;

    Duration? get latency => _latency;

    Stream<Duration> get latencyChanges => _latencyController.stream;

    bool get isConnected => _status is Connected;

    void connect() {
        if (_wanted && _status is! ConnectionStopped) {
            return;
        }
        _wanted = true;
        _attempt = 0;
        _failingSince = null;
        _open();
    }

    void reconnectNow() {
        if (!_wanted || _status is! WaitingToReconnect) {
            return;
        }
        _retryTimer?.cancel();
        _open();
    }

    Future<void> close() async {
        _wanted = false;
        _retryTimer?.cancel();
        final transport = _detach();
        if (_status is! Disconnected) {
            _setStatus(const Disconnected());
        }
        await transport?.close(closeCodeNormal, 'client closed');
    }

    bool send(ClientMessage message) => sendRaw(message.encode());

    bool sendRaw(String data) {
        final transport = _transport;
        if (transport == null || !isConnected) {
            return false;
        }
        transport.send(data);
        return true;
    }

    Future<void> dispose() async {
        await close();
        await _statusController.close();
        await _messageController.close();
        await _latencyController.close();
    }

    void _open() {
        _setStatus(Connecting(_attempt));
        final transport = _transportFactory(url);
        _transport = transport;
        _subscription = transport.messages.listen(
            (raw) => _onText(transport, raw),
            onError: (Object _) {},
            onDone: () => _onLost(transport),
        );
        transport.ready.then(
            (_) => _onOpen(transport),
            onError: (Object _) => _onLost(transport),
        );
        _handshakeTimer = Timer(timings.handshakeTimeout, () => _onLost(transport));
    }

    void _onOpen(Transport transport) {
        if (transport != _transport) {
            return;
        }
        transport.send(hello().encode());
    }

    void _onText(Transport transport, String raw) {
        if (transport != _transport) {
            return;
        }
        _restartSilenceTimer(transport);

        final message = ServerMessage.decode(raw);
        if (message == null) {
            return;
        }

        switch (message) {
            case Welcome() when _status is! Connected:
                _onWelcome(transport);
            case Pong(:final timestamp):
                _latency = Duration(milliseconds: _now() - timestamp);
                _latencyController.add(_latency!);
            default:
                break;
        }
        _messageController.add(message);
    }

    void _onWelcome(Transport transport) {
        _handshakeTimer?.cancel();
        _attempt = 0;
        _failingSince = null;
        _setStatus(const Connected());
        _pingTimer = Timer.periodic(timings.pingInterval, (_) => send(Ping(_now())));
    }

    void _onLost(Transport transport) {
        if (transport != _transport) {
            return;
        }
        _detach();
        transport.close();

        if (!_wanted) {
            _setStatus(const Disconnected());
            return;
        }

        switch (transport.closeCode) {
            case closeCodeProtocolMismatch:
                _stop(StopReason.protocolMismatch);
            case closeCodeReplaced:
                _stop(StopReason.replaced);
            default:
                _scheduleRetry();
        }
    }

    void _scheduleRetry() {
        final failingSince = _failingSince ??= _now();
        if (_now() - failingSince >= timings.giveUpAfter.inMilliseconds) {
            _stop(StopReason.unreachable);
            return;
        }

        final delay = timings.retryDelay(_attempt);
        _attempt++;
        _setStatus(WaitingToReconnect(attempt: _attempt, delay: delay));
        _retryTimer = Timer(delay, _open);
    }

    void _stop(StopReason reason) {
        _wanted = false;
        _setStatus(ConnectionStopped(reason));
    }

    void _restartSilenceTimer(Transport transport) {
        _silenceTimer?.cancel();
        _silenceTimer = Timer(timings.silenceTimeout, () => _onLost(transport));
    }

    Transport? _detach() {
        final transport = _transport;
        _transport = null;
        _subscription?.cancel();
        _subscription = null;
        _handshakeTimer?.cancel();
        _pingTimer?.cancel();
        _silenceTimer?.cancel();
        return transport;
    }

    void _setStatus(ConnectionStatus status) {
        _status = status;
        if (!_statusController.isClosed) {
            _statusController.add(status);
        }
    }

    static int _systemNow() => DateTime.now().millisecondsSinceEpoch;
}
