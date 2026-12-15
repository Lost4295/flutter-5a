import 'package:bomberman_multiplayer/app/strings.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/player_identity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_server_app.dart';

const nameField = Key('name-field');
const serverField = Key('server-field');

Future<FakeServerApp> openSettings(WidgetTester tester) async {
    final app = FakeServerApp(tester);
    await app.start();
    await tester.tap(find.byTooltip(Strings.settings));
    await app.settle();
    return app;
}

Future<void> save(WidgetTester tester, int index) async {
    await tester.tap(find.text(Strings.save).at(index));
    await tester.pump();
    await tester.pump();
}

String fieldText(WidgetTester tester, Key key) => tester.widget<TextField>(find.byKey(key)).controller!.text;

void main() {
    testWidgets('starts with the current name and server address', (tester) async {
        final app = await openSettings(tester);

        expect(fieldText(tester, nameField), 'Brice');
        expect(fieldText(tester, serverField), 'ws://test:8080');
        await app.stop();
    });

    testWidgets('saves a new name and shows it on the home screen', (tester) async {
        final app = await openSettings(tester);

        await tester.enterText(find.byKey(nameField), '  Alice ');
        await save(tester, 0);

        expect(find.text(Strings.nameSaved), findsOneWidget);
        expect(app.store.values[NetworkSettings.playerNameKey], 'Alice');

        await tester.pageBack();
        await app.settle();
        expect(find.text('Alice'), findsOneWidget);
        await app.stop();
    });

    testWidgets('refuses an empty name', (tester) async {
        final app = await openSettings(tester);

        await tester.enterText(find.byKey(nameField), '   ');
        await save(tester, 0);

        expect(find.text(Strings.playerNameError(PlayerNameError.empty)), findsOneWidget);
        expect(app.store.values[NetworkSettings.playerNameKey], 'Brice');
        await app.stop();
    });

    testWidgets('reconnects to a new server address', (tester) async {
        final app = await openSettings(tester);

        await tester.enterText(find.byKey(serverField), '192.168.1.20:8080');
        await save(tester, 1);
        await tester.pump();

        expect(find.text(Strings.serverSaved), findsOneWidget);
        expect(app.transports.urls.last, Uri.parse('ws://192.168.1.20:8080'));
        await app.stop();
    });

    testWidgets('refuses an invalid server address', (tester) async {
        final app = await openSettings(tester);

        await tester.enterText(find.byKey(serverField), 'ftp://nope');
        await save(tester, 1);

        expect(find.text(Strings.serverInvalid), findsOneWidget);
        expect(app.transports.created, hasLength(1));
        await app.stop();
    });

    testWidgets('goes back to the default server address', (tester) async {
        final app = await openSettings(tester);

        await tester.tap(find.text(Strings.resetServer));
        await tester.pump();
        await tester.pump();

        expect(app.store.values.containsKey(NetworkSettings.serverUrlKey), isFalse);
        expect(fieldText(tester, serverField), isNot('ws://test:8080'));
        expect(find.text(Strings.serverSaved), findsOneWidget);
        await app.stop();
    });
}
