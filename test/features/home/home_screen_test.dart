import 'package:bomberman_multiplayer/app/strings.dart';
import 'package:bomberman_multiplayer/features/settings/settings_screen.dart';
import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_server_app.dart';

Finder get createButton => find.widgetWithText(FilledButton, Strings.createGame);
Finder get joinButton => find.widgetWithText(OutlinedButton, Strings.joinGame);
Finder get codeField => find.byType(TextFormField);

bool isEnabled(WidgetTester tester, Finder button) => tester.widget<ButtonStyleButton>(button).onPressed != null;

void main() {
    testWidgets('shows the player name and waits for the server before enabling the buttons', (tester) async {
        final app = FakeServerApp(tester);
        await app.start(connect: false);

        expect(find.text('Brice'), findsOneWidget);
        expect(find.byKey(const Key('connection-status')), findsOneWidget);
        expect(isEnabled(tester, createButton), isFalse);
        expect(isEnabled(tester, joinButton), isFalse);

        await app.welcome();

        expect(find.byKey(const Key('connection-status')), findsNothing);
        expect(isEnabled(tester, createButton), isTrue);
        expect(isEnabled(tester, joinButton), isTrue);
        await app.stop();
    });

    testWidgets('keeps only letters in the room code and writes them in upper case', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        await tester.enterText(codeField, 'a1b-c');
        await tester.pump();

        expect(find.text('ABC'), findsOneWidget);
        await app.stop();
    });

    testWidgets('refuses an incomplete room code', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        await tester.enterText(codeField, 'abc');
        await tester.tap(joinButton);
        await tester.pump();

        expect(find.text(Strings.roomCodeInvalid), findsOneWidget);
        expect(app.sent.where((message) => message['t'] == 'join_room'), isEmpty);
        await app.stop();
    });

    testWidgets('joins a room with a valid code', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        await tester.enterText(codeField, 'wxyz');
        await tester.tap(joinButton);
        await tester.pump();

        expect(app.sent.last, {'t': 'join_room', 'code': 'WXYZ'});
        await app.stop();
    });

    testWidgets('joins a room from the keyboard', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        await tester.enterText(codeField, 'wxyz');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(app.sent.last, {'t': 'join_room', 'code': 'WXYZ'});
        await app.stop();
    });

    testWidgets('offers to reconnect once the connection has stopped', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        app.transport.closeFromServer(4001);
        await app.settle();

        final banner = tester.widget<Text>(find.byKey(const Key('connection-status')));
        expect(banner.data, Strings.connectionStatus(const ConnectionStopped(StopReason.replaced)));
        expect(find.byType(SnackBar), findsOneWidget);
        expect(isEnabled(tester, createButton), isFalse);

        await tester.tap(find.text(Strings.retry));
        await tester.pump();

        expect(app.transports.created, hasLength(2));
        await app.stop();
    });

    testWidgets('opens the settings', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        await tester.tap(find.byTooltip(Strings.settings));
        await app.settle();

        expect(find.byType(SettingsScreen), findsOneWidget);
        await app.stop();
    });
}
