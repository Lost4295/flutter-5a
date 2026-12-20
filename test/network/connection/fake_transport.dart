import 'dart:async';
import 'dart:convert';

import 'package:bomberman_multiplayer/network/connection/transport.dart';

final class FakeTransport implements Transport {
    final _ready = Completer<void>();
    final _incoming = StreamController<String>();
    final List<String> sent = [];
    bool closedByClient = false;
    int? clientCloseCode;

    @override
    int? closeCode;

    @override
    Future<void> get ready => _ready.future;

    @override
    Stream<String> get messages => _incoming.stream;

    bool get isClosed => _incoming.isClosed;

    List<Map<String, Object?>> get sentMessages {
        return sent.map((raw) => jsonDecode(raw) as Map<String, Object?>).toList();
    }

    List<String> get sentTypes => sentMessages.map((message) => message['t'] as String).toList();

    void open() => _ready.complete();

    void failToOpen() {
        _ready.completeError(StateError('connection refused'));
        _incoming.close();
    }

    void receive(Map<String, Object?> message) => _incoming.add(jsonEncode(message));

    void receiveRaw(String raw) => _incoming.add(raw);

    void welcome([String clientId = 'client-1']) {
        receive({'t': 'welcome', 'clientId': clientId, 'room': null});
    }

    void closeFromServer([int? code]) {
        closeCode = code;
        _incoming.close();
    }

    @override
    void send(String data) => sent.add(data);

    @override
    Future<void> close([int? code, String? reason]) async {
        if (!closedByClient && !_incoming.isClosed) {
            closedByClient = true;
            clientCloseCode = code;
        }
        if (!_incoming.isClosed) {
            await _incoming.close();
        }
    }
}

final class FakeTransportFactory {
    final List<FakeTransport> created = [];
    final List<Uri> urls = [];

    FakeTransport get last => created.last;

    Transport call(Uri url) {
        final transport = FakeTransport();
        created.add(transport);
        urls.add(url);
        return transport;
    }
}
