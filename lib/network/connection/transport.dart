import 'package:web_socket_channel/web_socket_channel.dart';

abstract interface class Transport {
    Future<void> get ready;

    Stream<String> get messages;

    int? get closeCode;

    void send(String data);

    Future<void> close([int? code, String? reason]);
}

typedef TransportFactory = Transport Function(Uri url);

final class WebSocketTransport implements Transport {
    WebSocketTransport(Uri url) : _channel = WebSocketChannel.connect(url);

    final WebSocketChannel _channel;

    @override
    Future<void> get ready => _channel.ready;

    @override
    Stream<String> get messages => _channel.stream.where((data) => data is String).cast<String>();

    @override
    int? get closeCode => _channel.closeCode;

    @override
    void send(String data) => _channel.sink.add(data);

    @override
    Future<void> close([int? code, String? reason]) => _channel.sink.close(code, reason);
}
