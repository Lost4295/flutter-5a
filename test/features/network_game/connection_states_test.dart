import 'package:bomberman_multiplayer/features/home/home_screen.dart';
import 'package:bomberman_multiplayer/features/network_game/network_game_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_server_app.dart';
import '../../support/l10n.dart';

final hostAndGuest = [player(0, 'Alice', ready: true), player(1, 'Brice', ready: true)];

Future<FakeServerApp> gameAsHost(WidgetTester tester) async {
    final app = FakeServerApp(tester);
    await app.start();
    final players = [player(0, 'Brice'), player(1, 'Bob', ready: true)];
    await app.receive(room(players: players));
    await app.receive({'t': 'game_started', 'seed': 4, 'slots': [0, 1]});
    await app.receive(room(status: 'playing', players: players));
    await app.settle();
    return app;
}

Future<FakeServerApp> gameAsGuest(WidgetTester tester) async {
    final app = FakeServerApp(tester);
    await app.start();
    await app.receive(room(yourSlot: 1, players: hostAndGuest));
    await app.receive({'t': 'game_started', 'seed': 4, 'slots': [0, 1]});
    await app.receive(room(yourSlot: 1, status: 'playing', players: hostAndGuest));
    await app.settle();
    return app;
}

void main() {
    testWidgets('pauses the game of a host who loses the connection, for everyone', (tester) async {
        final app = await gameAsHost(tester);
        expect(find.byKey(const Key('wait-reconnecting')), findsNothing);

        await app.dropConnection();

        expect(find.text(fr.reconnecting), findsOneWidget);
        expect(find.text(fr.gamePausedForEveryone), findsOneWidget);

        await app.reconnect(room: room(status: 'playing', players: [player(0, 'Brice'), player(1, 'Bob', ready: true)]));
        await app.settle();

        expect(find.text(fr.reconnecting), findsNothing);
        expect(find.byType(NetworkGameScreen), findsOneWidget);
        await app.stop();
    });

    testWidgets('tells a guest that the host is gone, until it comes back', (tester) async {
        final app = await gameAsGuest(tester);

        await app.receive(
            room(yourSlot: 1, status: 'playing', players: [player(0, 'Alice', connected: false), player(1, 'Brice')]),
        );

        expect(find.text(fr.hostAway), findsOneWidget);
        expect(find.text(fr.hostAwayHint), findsOneWidget);

        await app.receive(room(yourSlot: 1, status: 'playing', players: hostAndGuest));

        expect(find.text(fr.hostAway), findsNothing);
        await app.stop();
    });

    testWidgets('shows the guests who are offline in their panel', (tester) async {
        final app = await gameAsHost(tester);

        await app.receive(room(status: 'playing', players: [player(0, 'Brice'), player(1, 'Bob', connected: false)]));

        await tester.pump(const Duration(milliseconds: 50));
        final bobPanel = find.byKey(const Key('hud-player-1'));
        expect(find.descendant(of: bobPanel, matching: find.text(fr.offline)), findsOneWidget);
        expect(find.descendant(of: find.byKey(const Key('hud-player-0')), matching: find.text(fr.offline)), findsNothing);
        expect(find.byKey(const Key('wait-hostAway')), findsNothing);
        await app.stop();
    });

    testWidgets('goes back into a running game after a restart of a guest app', (tester) async {
        final app = FakeServerApp(tester);
        await app.start(connect: false);

        await app.welcome(room: {...room(yourSlot: 1, status: 'playing', players: hostAndGuest)}..remove('t'));
        await app.settle();

        expect(find.byType(NetworkGameScreen), findsOneWidget);
        expect(find.text(fr.waitingForFirstFrame), findsOneWidget);
        await app.stop();
    });

    testWidgets('leaves a game it can no longer host after a restart', (tester) async {
        final app = FakeServerApp(tester);
        await app.start(connect: false);

        await app.welcome(room: {...room(status: 'playing', players: hostAndGuest)}..remove('t'));
        await app.settle();

        expect(app.sent.last, {'t': 'leave_room'});
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(NetworkGameScreen), findsNothing);
        expect(find.text(fr.gameNotResumed), findsOneWidget);
        await app.stop();
    });

    testWidgets('tells a guest that the game ended while it was away', (tester) async {
        final app = await gameAsGuest(tester);

        await app.dropConnection();
        expect(find.text(fr.reconnecting), findsOneWidget);
        await app.reconnect(room: room(yourSlot: 1, players: [player(0, 'Alice'), player(1, 'Brice')]));
        await app.settle();

        expect(find.text(fr.gameEndedWhileAway), findsOneWidget);
        await tester.tap(find.text(fr.backToRoom));
        await app.settle();
        expect(find.byType(NetworkGameScreen), findsNothing);
        expect(find.text(fr.leaveRoom), findsOneWidget);
        await app.stop();
    });
}
