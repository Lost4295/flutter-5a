sealed class ConnectionStatus {
    const ConnectionStatus();
}

final class Disconnected extends ConnectionStatus {
    const Disconnected();

    @override
    String toString() => 'Disconnected';
}

final class Connecting extends ConnectionStatus {
    const Connecting(this.attempt);

    final int attempt;

    @override
    String toString() => 'Connecting(attempt: $attempt)';
}

final class Connected extends ConnectionStatus {
    const Connected();

    @override
    String toString() => 'Connected';
}

final class WaitingToReconnect extends ConnectionStatus {
    const WaitingToReconnect({required this.attempt, required this.delay});

    final int attempt;
    final Duration delay;

    @override
    String toString() => 'WaitingToReconnect(attempt: $attempt, delay: ${delay.inMilliseconds} ms)';
}

enum StopReason { protocolMismatch, replaced, unreachable }

final class ConnectionStopped extends ConnectionStatus {
    const ConnectionStopped(this.reason);

    final StopReason reason;

    @override
    String toString() => 'ConnectionStopped(${reason.name})';
}

final class ConnectionTimings {
    const ConnectionTimings({
        this.pingInterval = const Duration(seconds: 2),
        this.silenceTimeout = const Duration(seconds: 10),
        this.handshakeTimeout = const Duration(seconds: 5),
        this.retryDelays = const [
            Duration(milliseconds: 500),
            Duration(seconds: 1),
            Duration(seconds: 2),
            Duration(seconds: 4),
        ],
        this.giveUpAfter = const Duration(seconds: 30),
    });

    final Duration pingInterval;
    final Duration silenceTimeout;
    final Duration handshakeTimeout;
    final List<Duration> retryDelays;
    final Duration giveUpAfter;

    Duration retryDelay(int attempt) {
        return attempt < retryDelays.length ? retryDelays[attempt] : retryDelays.last;
    }
}
