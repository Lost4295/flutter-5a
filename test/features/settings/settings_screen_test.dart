import 'package:bomberman_multiplayer/app/preferences/app_preferences.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/player_identity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_server_app.dart';
import '../../support/l10n.dart';

const nameField = Key('name-field');
const serverField = Key('server-field');

Future<FakeServerApp> openSettings(WidgetTester tester) async {
    final app = FakeServerApp(tester);
    await app.start();
    await tester.tap(find.byTooltip(fr.settings));
    await app.settle();
    return app;
}

Future<void> save(WidgetTester tester, int index) async {
    await tester.tap(find.text(fr.save).at(index));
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

        expect(find.text(fr.nameSaved), findsOneWidget);
        expect(app.store.values[NetworkSettings.playerNameKey], 'Alice');

        await tester.tap(find.byType(BackButton));
        await app.settle();
        expect(find.text('Alice'), findsOneWidget);
        await app.stop();
    });

    testWidgets('refuses an empty name', (tester) async {
        final app = await openSettings(tester);

        await tester.enterText(find.byKey(nameField), '   ');
        await save(tester, 0);

        expect(find.text(fr.playerNameError(PlayerNameError.empty)), findsOneWidget);
        expect(app.store.values[NetworkSettings.playerNameKey], 'Brice');
        await app.stop();
    });

    testWidgets('reconnects to a new server address', (tester) async {
        final app = await openSettings(tester);

        await tester.enterText(find.byKey(serverField), '192.168.1.20:8080');
        await save(tester, 1);
        await tester.pump();

        expect(find.text(fr.serverSaved), findsOneWidget);
        expect(app.transports.urls.last, Uri.parse('ws://192.168.1.20:8080'));
        await app.stop();
    });

    testWidgets('refuses an invalid server address', (tester) async {
        final app = await openSettings(tester);

        await tester.enterText(find.byKey(serverField), 'ftp://nope');
        await save(tester, 1);

        expect(find.text(fr.serverInvalid), findsOneWidget);
        expect(app.transports.created, hasLength(1));
        await app.stop();
    });

    testWidgets('goes back to the default server address', (tester) async {
        final app = await openSettings(tester);

        await tester.tap(find.text(fr.resetServer));
        await tester.pump();
        await tester.pump();

        expect(app.store.values.containsKey(NetworkSettings.serverUrlKey), isFalse);
        expect(fieldText(tester, serverField), isNot('ws://test:8080'));
        expect(find.text(fr.serverSaved), findsOneWidget);
        await app.stop();
    });

    testWidgets('switches the whole app to the dark theme', (tester) async {
        final app = await openSettings(tester);

        await tester.tap(find.text(fr.themeDark));
        await tester.pump();

        expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.dark);
        expect(app.store.values[AppPreferences.themeModeKey], 'dark');
        await app.stop();
    });

    testWidgets('switches the whole app to English', (tester) async {
        final app = await openSettings(tester);

        await tester.tap(find.text(fr.languageEnglish));
        await app.settle();

        final en = lookupAppLocalizations(const Locale('en'));
        expect(find.text(en.settings), findsOneWidget);
        expect(find.text(en.sectionAppearance), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await app.settle();
        expect(find.text(en.createGame), findsOneWidget);
        await app.stop();
    });

    testWidgets('remembers the in-game display choices', (tester) async {
        final app = await openSettings(tester);

        await tester.ensureVisible(find.byKey(const Key('hud-size-choice')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('show-ping')));
        await tester.tap(find.byKey(const Key('show-fps')));
        await tester.tap(find.text(fr.hudLarge));
        await tester.pump();

        expect(app.store.values[AppPreferences.showPingKey], 'false');
        expect(app.store.values[AppPreferences.showFpsKey], 'true');
        expect(app.store.values[AppPreferences.hudSizeKey], 'large');
        expect(tester.widget<SwitchListTile>(find.byKey(const Key('show-fps'))).value, isTrue);
        await app.stop();
    });
}
