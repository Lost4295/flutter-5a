const String serverUrlFromEnvironment = String.fromEnvironment(
    'SERVER_URL',
    defaultValue: 'ws://localhost:8080',
);

Uri? parseServerAddress(String input) {
    var text = input.trim();
    if (text.isEmpty) {
        return null;
    }
    if (!text.contains('://')) {
        text = 'ws://$text';
    }

    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) {
        return null;
    }

    final scheme = switch (uri.scheme) {
        'ws' || 'http' => 'ws',
        'wss' || 'https' => 'wss',
        _ => null,
    };
    if (scheme == null) {
        return null;
    }
    return uri.replace(scheme: scheme);
}
