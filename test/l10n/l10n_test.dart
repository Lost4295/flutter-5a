import 'dart:convert';
import 'dart:io';

import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:bomberman_multiplayer/network/settings/player_identity.dart';
import 'package:bomberman_multiplayer/network/state/lobby_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n.dart';

Set<String> keysOf(String path) {
    final json = jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
    return json.keys.where((key) => !key.startsWith('@')).toSet();
}

void main() {
    final en = lookupAppLocalizations(const Locale('en'));

    test('has the same texts in French and in English', () {
        expect(keysOf('lib/l10n/app_en.arb'), keysOf('lib/l10n/app_fr.arb'));
    });

    test('supports French and English', () {
        expect(AppLocalizations.supportedLocales.map((locale) => locale.languageCode), containsAll(['fr', 'en']));
    });

    for (final (name, l10n) in [('French', fr), ('English', en)]) {
        group('$name texts', () {
            test('describe every connection status', () {
                final statuses = <ConnectionStatus>[
                    const Disconnected(),
                    const Connecting(1),
                    const Connected(),
                    const WaitingToReconnect(attempt: 1, delay: Duration(milliseconds: 500)),
                    for (final reason in StopReason.values) ConnectionStopped(reason),
                ];
                for (final status in statuses) {
                    expect(l10n.connectionStatus(status), isNotEmpty, reason: '$status');
                }
            });

            test('describe every server error', () {
                for (final code in ServerErrorCode.values) {
                    expect(l10n.serverError(code), isNotEmpty, reason: '$code');
                }
            });

            test('describe every name error', () {
                for (final error in PlayerNameError.values) {
                    expect(l10n.playerNameError(error), isNotEmpty, reason: '$error');
                }
            });

            test('leave the end of game notices to the game screen', () {
                expect(l10n.notice(const GameFinished(winnerSlot: 1, youWon: false)), isNull);
                expect(l10n.notice(const GameEndedWhileAway()), isNull);
                expect(l10n.notice(const RoomLost()), isNotNull);
            });
        });
    }

    test('counts players from 1', () {
        expect(fr.playerLabel(0), 'Joueur 1');
        expect(en.playerLabel(3), 'Player 4');
        expect(fr.role(isHost: true, slot: 0), 'Hôte · Joueur 1');
        expect(en.role(isHost: false, slot: 1), 'Guest · Player 2');
    });

    test('writes numbers the way each language does', () {
        const waiting = WaitingToReconnect(attempt: 1, delay: Duration(milliseconds: 500));

        expect(fr.connectionStatus(waiting), 'Connexion perdue, nouvel essai dans 0,5 s');
        expect(en.connectionStatus(waiting), 'Connection lost, trying again in 0.5 s');
    });

    test('shows the ping only when it is known', () {
        expect(fr.pingLabel(null), 'Ping -');
        expect(fr.pingLabel(const Duration(milliseconds: 42)), 'Ping 42 ms');
    });
}
