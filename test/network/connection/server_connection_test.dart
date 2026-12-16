import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/connection/server_connection.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_transport.dart';

final class Harness {
    Harness(this.async) {
        connection = ServerConnection(
            url: Uri.parse('ws://test'),
            hello: () => const Hello(clientId: 'client-1', name: 'Brice'),
            transportFactory: transports.call,
            now: () => async.elapsed.inMilliseconds,
        );
        connection.statusChanges.listen(statuses.add);
        connection.messages.listen(messages.add);
    }

    final FakeAsync async;
    final transports = FakeTransportFactory();
    final statuses = <ConnectionStatus>[];
    final messages = <ServerMessage>[];
    late final ServerConnection connection;

    void connectAndWelcome() {
        connection.connect();
        async.flushMicrotasks();
        transports.last.open();
        async.flushMicrotasks();
        transports.last.welcome();
        async.flushMicrotasks();
    }

    void elapse(Duration duration) {
        async.elapse(duration);
        async.flushMicrotasks();
    }
}

void runWithHarness(void Function(Harness harness) body) {
    fakeAsync((async) {
        final harness = Harness(async);
        body(harness);
        harness.connection.close();
        async.flushMicrotasks();
    });
}

void main() {
    group('connection', () {
        test('sends hello once the socket is open and becomes connected on welcome', () {
            runWithHarness((h) {
                h.connection.connect();
                h.async.flushMicrotasks();
                expect(h.connection.status, isA<Connecting>());

                h.transports.last.open();
                h.async.flushMicrotasks();
                expect(h.transports.last.sentMessages, [
                    {'t': 'hello', 'v': protocolVersion, 'clientId': 'client-1', 'name': 'Brice'},
                ]);
                expect(h.connection.isConnected, isFalse);

                h.transports.last.welcome();
                h.async.flushMicrotasks();
                expect(h.connection.status, isA<Connected>());
                expect(h.messages.single, isA<Welcome>());
            });
        });

        test('ignores a second connect while already connected', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                h.connection.connect();
                h.async.flushMicrotasks();

                expect(h.transports.created, hasLength(1));
            });
        });

        test('ignores messages that are not valid', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                h.transports.last.receiveRaw('not json');
                h.transports.last.receive({'t': 'dance'});
                h.async.flushMicrotasks();

                expect(h.messages, hasLength(1));
            });
        });
    });

    group('send', () {
        test('refuses to send before the welcome', () {
            runWithHarness((h) {
                h.connection.connect();
                h.async.flushMicrotasks();
                h.transports.last.open();
                h.async.flushMicrotasks();

                expect(h.connection.send(const CreateRoom()), isFalse);
                expect(h.transports.last.sentTypes, ['hello']);
            });
        });

        test('sends once connected', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                expect(h.connection.send(const CreateRoom()), isTrue);
                expect(h.connection.sendRaw('{"t":"snapshot"}'), isTrue);
                expect(h.transports.last.sentTypes, ['hello', 'create_room', 'snapshot']);
            });
        });
    });

    group('heartbeat', () {
        test('sends a ping every 2 seconds', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                h.elapse(const Duration(seconds: 6));

                expect(h.transports.last.sentTypes.where((t) => t == 'ping'), hasLength(3));
            });
        });

        test('measures the latency from the pong', () {
            runWithHarness((h) {
                h.connectAndWelcome();
                final latencies = <Duration>[];
                h.connection.latencyChanges.listen(latencies.add);

                h.elapse(const Duration(seconds: 2));
                final pingTime = h.transports.last.sentMessages.last['ts']! as int;
                h.elapse(const Duration(milliseconds: 40));
                h.transports.last.receive({'t': 'pong', 'ts': pingTime});
                h.async.flushMicrotasks();

                expect(latencies, [const Duration(milliseconds: 40)]);
                expect(h.connection.latency, const Duration(milliseconds: 40));
            });
        });

        test('treats 10 seconds of silence as a lost connection', () {
            runWithHarness((h) {
                h.connectAndWelcome();
                final first = h.transports.last;

                h.elapse(const Duration(seconds: 10));

                expect(first.closedByClient, isTrue);
                expect(h.connection.status, isA<WaitingToReconnect>());
            });
        });

        test('keeps the connection while the server answers', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                for (var i = 0; i < 10; i++) {
                    h.elapse(const Duration(seconds: 2));
                    final ping = h.transports.last.sentMessages.last;
                    h.transports.last.receive({'t': 'pong', 'ts': ping['ts']});
                    h.async.flushMicrotasks();
                }

                expect(h.connection.status, isA<Connected>());
                expect(h.transports.created, hasLength(1));
            });
        });

        test('gives up the handshake after 5 seconds without welcome', () {
            runWithHarness((h) {
                h.connection.connect();
                h.async.flushMicrotasks();
                h.transports.last.open();

                h.elapse(const Duration(seconds: 5));

                expect(h.connection.status, isA<WaitingToReconnect>());
            });
        });
    });

    group('reconnection', () {
        test('reconnects after the server drops the connection and says hello again', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                h.transports.last.closeFromServer(1006);
                h.async.flushMicrotasks();
                expect(
                    h.connection.status,
                    isA<WaitingToReconnect>()
                        .having((s) => s.attempt, 'attempt', 1)
                        .having((s) => s.delay, 'delay', const Duration(milliseconds: 500)),
                );

                h.elapse(const Duration(milliseconds: 500));
                expect(h.transports.created, hasLength(2));
                h.transports.last.open();
                h.async.flushMicrotasks();
                expect(h.transports.last.sentTypes, ['hello']);

                h.transports.last.welcome();
                h.async.flushMicrotasks();
                expect(h.connection.status, isA<Connected>());
            });
        });

        test('tries again at once when asked while waiting', () {
            runWithHarness((h) {
                h.connection.connect();
                h.async.flushMicrotasks();
                for (var i = 0; i < 4; i++) {
                    h.transports.last.failToOpen();
                    h.async.flushMicrotasks();
                    h.elapse((h.connection.status as WaitingToReconnect).delay);
                }
                h.transports.last.failToOpen();
                h.async.flushMicrotasks();
                expect(h.transports.created, hasLength(5));

                h.connection.reconnectNow();
                expect(h.transports.created, hasLength(6));
                expect(h.connection.status, isA<Connecting>());

                h.elapse(const Duration(seconds: 4));
                expect(h.transports.created, hasLength(6));
            });
        });

        test('ignores a request to reconnect at once when nothing is lost', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                h.connection.reconnectNow();

                expect(h.transports.created, hasLength(1));
                expect(h.connection.status, isA<Connected>());
            });
        });

        test('waits longer after each failure: 0.5 s, 1 s, 2 s, 4 s, 4 s', () {
            runWithHarness((h) {
                h.connection.connect();
                h.async.flushMicrotasks();
                final delays = <Duration>[];

                for (var i = 0; i < 5; i++) {
                    h.transports.last.failToOpen();
                    h.async.flushMicrotasks();
                    final status = h.connection.status as WaitingToReconnect;
                    delays.add(status.delay);
                    h.elapse(status.delay);
                }

                expect(delays, const [
                    Duration(milliseconds: 500),
                    Duration(seconds: 1),
                    Duration(seconds: 2),
                    Duration(seconds: 4),
                    Duration(seconds: 4),
                ]);
            });
        });

        test('starts the delays again after a successful reconnection', () {
            runWithHarness((h) {
                h.connectAndWelcome();
                h.transports.last.closeFromServer();
                h.async.flushMicrotasks();
                h.elapse(const Duration(milliseconds: 500));
                h.transports.last.failToOpen();
                h.async.flushMicrotasks();
                h.elapse(const Duration(seconds: 1));
                h.transports.last.open();
                h.async.flushMicrotasks();
                h.transports.last.welcome();
                h.async.flushMicrotasks();

                h.transports.last.closeFromServer();
                h.async.flushMicrotasks();

                expect(
                    h.connection.status,
                    isA<WaitingToReconnect>().having(
                        (s) => s.delay,
                        'delay',
                        const Duration(milliseconds: 500),
                    ),
                );
            });
        });

        test('gives up after 30 seconds without success', () {
            runWithHarness((h) {
                h.connection.connect();
                h.async.flushMicrotasks();

                while (h.connection.status is! ConnectionStopped) {
                    h.transports.last.failToOpen();
                    h.async.flushMicrotasks();
                    final status = h.connection.status;
                    if (status is WaitingToReconnect) {
                        h.elapse(status.delay);
                    }
                }

                expect(
                    h.connection.status,
                    isA<ConnectionStopped>().having((s) => s.reason, 'reason', StopReason.unreachable),
                );
                expect(h.async.elapsed, greaterThanOrEqualTo(const Duration(seconds: 30)));
            });
        });

        test('can be started again by hand after giving up', () {
            runWithHarness((h) {
                h.connection.connect();
                h.async.flushMicrotasks();
                while (h.connection.status is! ConnectionStopped) {
                    h.transports.last.failToOpen();
                    h.async.flushMicrotasks();
                    final status = h.connection.status;
                    if (status is WaitingToReconnect) {
                        h.elapse(status.delay);
                    }
                }
                final count = h.transports.created.length;

                h.connection.connect();
                h.async.flushMicrotasks();

                expect(h.transports.created, hasLength(count + 1));
                expect(h.connection.status, isA<Connecting>().having((s) => s.attempt, 'attempt', 0));
            });
        });
    });

    group('stop reasons', () {
        test('stops without retrying when the protocol version is refused', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                h.transports.last.closeFromServer(closeCodeProtocolMismatch);
                h.async.flushMicrotasks();
                h.elapse(const Duration(seconds: 10));

                expect(
                    h.connection.status,
                    isA<ConnectionStopped>().having((s) => s.reason, 'reason', StopReason.protocolMismatch),
                );
                expect(h.transports.created, hasLength(1));
            });
        });

        test('stops without retrying when another connection replaced this one', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                h.transports.last.closeFromServer(closeCodeReplaced);
                h.async.flushMicrotasks();
                h.elapse(const Duration(seconds: 10));

                expect(
                    h.connection.status,
                    isA<ConnectionStopped>().having((s) => s.reason, 'reason', StopReason.replaced),
                );
                expect(h.transports.created, hasLength(1));
            });
        });
    });

    group('close', () {
        test('closes the socket normally and does not reconnect', () {
            runWithHarness((h) {
                h.connectAndWelcome();
                final transport = h.transports.last;

                h.connection.close();
                h.async.flushMicrotasks();
                h.elapse(const Duration(seconds: 10));

                expect(transport.clientCloseCode, closeCodeNormal);
                expect(h.connection.status, isA<Disconnected>());
                expect(h.transports.created, hasLength(1));
            });
        });

        test('reports the disconnection only once when closed twice', () {
            runWithHarness((h) {
                h.connectAndWelcome();

                h.connection.close();
                h.connection.close();
                h.async.flushMicrotasks();

                expect(h.statuses.whereType<Disconnected>(), hasLength(1));
            });
        });

        test('cancels a pending reconnection', () {
            runWithHarness((h) {
                h.connectAndWelcome();
                h.transports.last.closeFromServer();
                h.async.flushMicrotasks();

                h.connection.close();
                h.elapse(const Duration(seconds: 10));

                expect(h.connection.status, isA<Disconnected>());
                expect(h.transports.created, hasLength(1));
            });
        });
    });
}
