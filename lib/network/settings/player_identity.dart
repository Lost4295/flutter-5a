import 'dart:math';

import 'package:meta/meta.dart';

const int maxPlayerNameLength = 16;

enum PlayerNameError { empty, tooLong }

@immutable
final class PlayerIdentity {
    const PlayerIdentity({required this.clientId, required this.name});

    final String clientId;
    final String name;

    PlayerIdentity withName(String name) => PlayerIdentity(clientId: clientId, name: name);

    @override
    bool operator ==(Object other) {
        return other is PlayerIdentity && other.clientId == clientId && other.name == name;
    }

    @override
    int get hashCode => Object.hash(clientId, name);

    @override
    String toString() => 'PlayerIdentity(clientId: $clientId, name: $name)';
}

PlayerNameError? validatePlayerName(String input) {
    final name = input.trim();
    if (name.isEmpty) {
        return PlayerNameError.empty;
    }
    if (name.length > maxPlayerNameLength) {
        return PlayerNameError.tooLong;
    }
    return null;
}

String defaultPlayerName(String clientId) {
    return 'Player-${clientId.substring(0, 4).toUpperCase()}';
}

String generateClientId(Random random) {
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
}
