import 'package:bomberman_multiplayer/features/network_game/network_game_screen.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/network/connection/server_connection.dart';
import 'package:bomberman_multiplayer/network/game/host_session.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/game_session_provider.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../network/connection/fake_transport.dart';

HostSession offlineHostSession() {
    final transports = FakeTransportFactory();
    final connection = ServerConnection(
        url: Uri.parse('ws://test'),
        hello: () => const Hello(clientId: 'host', name: 'Host'),
        transportFactory: transports.call,
    );
    return HostSession(
        connection: connection,
        simulation: FakeGameSimulation(
            const GameSetup(
                seed: 1,
                players: [PlayerSlot(playerId: 0, spawnIndex: 0), PlayerSlot(playerId: 1, spawnIndex: 1)],
            ),
            crateDensity: 0,
        ),
        localPlayerId: 0,
    );
}

Future<void> showGame(WidgetTester tester, HostSession session, {bool running = true}) async {
    final transports = FakeTransportFactory();
    await tester.pumpWidget(
        ProviderScope(
            overrides: [
                settingsStoreProvider.overrideWithValue(InMemorySettingsStore()),
                transportFactoryProvider.overrideWithValue(transports.call),
                gameSessionProvider.overrideWithValue(running ? session : null),
            ],
            child: MaterialApp(home: NetworkGameScreen(session: session)),
        ),
    );
}

Future<void> playFrames(WidgetTester tester, int frames) async {
    for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 16));
    }
}

Offset hostPosition(HostSession session) => session.view.players.first.position;

void main() {
    testWidgets('draws the game and makes it advance at every frame', (tester) async {
        final session = offlineHostSession();
        await showGame(tester, session);

        await playFrames(tester, 60);

        expect(find.byType(CustomPaint), findsWidgets);
        expect(find.text('Hôte · joueur 1'), findsOneWidget);
        expect(session.view.tick, inInclusiveRange(55, 60));
        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('moves the local player with the arrow keys', (tester) async {
        final session = offlineHostSession();
        await showGame(tester, session);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
        await playFrames(tester, 40);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
        await playFrames(tester, 40);

        expect(hostPosition(session).dy, greaterThan(1.5));
        expect(hostPosition(session).dy % 1, closeTo(0.5, 1e-9));
        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('places a bomb with the space bar', (tester) async {
        final session = offlineHostSession();
        await showGame(tester, session);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await playFrames(tester, 2);

        expect(session.view.bombs, hasLength(1));
        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('offers to go back to the lobby when the game stops', (tester) async {
        final session = offlineHostSession();
        await showGame(tester, session, running: false);

        expect(find.text('Partie interrompue'), findsOneWidget);
        expect(find.text('Retour au lobby'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
    });
}
