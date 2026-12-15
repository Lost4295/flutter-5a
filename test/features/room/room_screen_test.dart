import 'package:bomberman_multiplayer/app/strings.dart';
import 'package:bomberman_multiplayer/features/home/home_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_server_app.dart';

String hint(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('room-hint'))).data!;

Future<FakeServerApp> openRoomAsGuest(WidgetTester tester, {bool ready = false}) async {
    final app = FakeServerApp(tester);
    await app.start();
    await app.receive(
        room(yourSlot: 1, players: [player(0, 'Alice'), player(1, 'Brice', ready: ready)]),
    );
    await app.settle();
    return app;
}

void main() {
    testWidgets('lets a guest say that they are ready', (tester) async {
        final app = await openRoomAsGuest(tester);

        expect(find.text(Strings.startGame), findsNothing);
        expect(hint(tester), Strings.tapWhenReady);

        await tester.tap(find.text(Strings.imReady));
        await tester.pump();
        expect(app.sent.last, {'t': 'set_ready', 'ready': true});

        await app.receive(room(yourSlot: 1, players: [player(0, 'Alice'), player(1, 'Brice', ready: true)]));
        expect(hint(tester), Strings.waitingForHost);
        expect(find.text(Strings.imNotReady), findsOneWidget);

        await tester.tap(find.text(Strings.imNotReady));
        await tester.pump();
        expect(app.sent.last, {'t': 'set_ready', 'ready': false});
        await app.stop();
    });

    testWidgets('shows who is the host, who is you and who is offline', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await app.receive(
            room(
                yourSlot: 1,
                players: [player(0, 'Alice'), player(1, 'Brice', ready: true), player(3, 'Carol', connected: false)],
            ),
        );
        await app.settle();

        expect(find.text('Alice'), findsOneWidget);
        expect(find.text('Carol'), findsOneWidget);
        expect(find.text(Strings.host), findsOneWidget);
        expect(find.text(Strings.you), findsOneWidget);
        expect(find.text(Strings.ready), findsOneWidget);
        expect(find.text(Strings.notReadyYet), findsOneWidget);
        expect(find.text(Strings.offline), findsOneWidget);
        expect(find.text(Strings.freeSlot), findsOneWidget);
        await app.stop();
    });

    testWidgets('lets the host start only when every guest is ready', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await app.receive(room(players: [player(0, 'Brice'), player(1, 'Bob'), player(2, 'Carol', ready: true)]));
        await app.settle();

        Finder start() => find.widgetWithText(FilledButton, Strings.startGame);
        expect(hint(tester), Strings.waitingForReady);
        expect(tester.widget<FilledButton>(start()).onPressed, isNull);

        await app.receive(
            room(players: [player(0, 'Brice'), player(1, 'Bob', ready: true), player(2, 'Carol', ready: true)]),
        );

        expect(hint(tester), Strings.everyoneReady);
        expect(tester.widget<FilledButton>(start()).onPressed, isNotNull);
        await app.stop();
    });

    testWidgets('copies the room code', (tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
                copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
        });
        addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
        final app = await openRoomAsGuest(tester);

        await tester.tap(find.byTooltip(Strings.copyCode));
        await tester.pump();

        expect(copied, 'ABCD');
        expect(find.text(Strings.codeCopied), findsOneWidget);
        await app.stop();
    });

    testWidgets('goes back home when leaving the room', (tester) async {
        final app = await openRoomAsGuest(tester);

        await tester.tap(find.text(Strings.leaveRoom));
        await app.settle();

        expect(app.sent.last, {'t': 'leave_room'});
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text(Strings.leaveRoom), findsNothing);
        await app.stop();
    });

    testWidgets('goes back home when the host closes the room', (tester) async {
        final app = await openRoomAsGuest(tester);

        await app.receive({'t': 'error', 'code': 'ROOM_CLOSED', 'message': 'host left'});
        await app.settle();

        expect(find.text(Strings.leaveRoom), findsNothing);
        expect(find.text(Strings.serverError(.roomClosed)), findsOneWidget);
        await app.stop();
    });
}
