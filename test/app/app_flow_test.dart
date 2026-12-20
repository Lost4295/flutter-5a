import 'package:bomberman_multiplayer/features/home/home_screen.dart';
import 'package:bomberman_multiplayer/features/network_game/network_game_screen.dart';
import 'package:bomberman_multiplayer/features/room/room_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_server_app.dart';
import '../support/l10n.dart';

void main() {
    testWidgets('goes from the home screen to the room, the game, the result and back', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        expect(find.byType(HomeScreen), findsOneWidget);

        await tester.tap(find.text(fr.createGame));
        await tester.pump();
        expect(app.sent.last, {'t': 'create_room'});

        await app.receive(room(players: [player(0, 'Brice')]));
        await app.settle();
        expect(find.byType(RoomScreen), findsOneWidget);
        expect(find.text('ABCD'), findsOneWidget);
        expect(find.text(fr.freeSlot), findsNWidgets(3));
        expect(find.text(fr.needMorePlayers), findsOneWidget);
        expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, fr.startGame)).onPressed, isNull);

        await app.receive(room(players: [player(0, 'Brice'), player(1, 'Bob', ready: true)]));
        expect(find.text(fr.everyoneReady), findsOneWidget);
        await tester.tap(find.text(fr.startGame));
        await tester.pump();
        expect(app.sent.last['t'], 'start_game');

        await app.receive({'t': 'game_started', 'seed': 4, 'slots': [0, 1]});
        await app.receive(
            room(status: 'playing', players: [player(0, 'Brice'), player(1, 'Bob', ready: true)]),
        );
        await app.settle();
        expect(find.byType(NetworkGameScreen), findsOneWidget);
        expect(find.text(fr.role(isHost: true, slot: 0)), findsOneWidget);

        await app.receive({'t': 'game_over', 'winnerSlot': 1});
        await app.receive(room(players: [player(0, 'Brice'), player(1, 'Bob')]));
        await app.settle();
        expect(find.text(fr.winnerIs('Bob')), findsOneWidget);

        await tester.tap(find.text(fr.backToRoom));
        await app.settle();
        expect(find.byType(NetworkGameScreen), findsNothing);
        expect(find.byType(RoomScreen), findsOneWidget);
        expect(find.text(fr.waitingForReady), findsOneWidget);

        await app.stop();
    });

    testWidgets('leaves the room with the back button', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await app.receive(room(players: [player(0, 'Brice')]));
        await app.settle();

        await tester.tap(find.byType(BackButton));
        await app.settle();

        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(RoomScreen), findsNothing);
        expect(app.sent.last, {'t': 'leave_room'});
        await app.stop();
    });

    testWidgets('asks before quitting a running game', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await app.receive(room(players: [player(0, 'Brice'), player(1, 'Bob', ready: true)]));
        await app.receive({'t': 'game_started', 'seed': 4, 'slots': [0, 1]});
        await app.settle();

        await tester.tap(find.text(fr.quit));
        await app.settle();
        expect(find.text(fr.quitGameTitle), findsOneWidget);
        await tester.tap(find.text(fr.cancel));
        await app.settle();
        expect(find.byType(NetworkGameScreen), findsOneWidget);

        await tester.tap(find.text(fr.quit));
        await app.settle();
        await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text(fr.quit)));
        await app.settle();

        expect(find.byType(NetworkGameScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(app.sent.last, {'t': 'leave_room'});
        await app.stop();
    });

    testWidgets('shows that the game was interrupted when the host leaves', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await app.receive(room(yourSlot: 1, players: [player(0, 'Alice'), player(1, 'Brice', ready: true)]));
        await app.receive({'t': 'game_started', 'seed': 4, 'slots': [0, 1]});
        await app.settle();

        await app.receive({'t': 'error', 'code': 'ROOM_CLOSED', 'message': 'The room has been closed'});
        await app.settle();

        expect(find.text(fr.gameInterrupted), findsOneWidget);
        expect(find.text(fr.serverError(.roomClosed)), findsOneWidget);
        await tester.tap(find.text(fr.backToHome));
        await app.settle();
        expect(find.byType(HomeScreen), findsOneWidget);
        await app.stop();
    });

    testWidgets('shows the refusals of the server', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        await app.receive({'t': 'error', 'code': 'ROOM_NOT_FOUND', 'message': 'No room with this code'});
        await app.settle();

        expect(find.text('Aucune partie avec ce code'), findsOneWidget);
        await app.stop();
    });
}
