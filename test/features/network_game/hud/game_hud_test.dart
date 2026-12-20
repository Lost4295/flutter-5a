import 'package:bomberman_multiplayer/app/preferences/app_preferences.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_server_app.dart';
import '../../../support/l10n.dart';

Future<FakeServerApp> gameAsHost(WidgetTester tester, {Map<String, String> preferences = const {}}) async {
    final app = FakeServerApp(tester);
    app.store.values.addAll(preferences);
    await app.start();
    final players = [player(0, 'Brice'), player(1, 'Bob', ready: true)];
    await app.receive(room(players: players));
    await app.receive({'t': 'game_started', 'seed': 4, 'slots': [0, 1]});
    await app.receive(room(status: 'playing', players: players));
    await app.settle();
    return app;
}

Finder inPanel(int id, Finder finder) => find.descendant(of: find.byKey(Key('hud-player-$id')), matching: finder);

String statOf(WidgetTester tester, int id, String stat) {
    final texts = tester.widgetList<Text>(inPanel(id, find.descendant(of: find.byKey(Key('stat-$stat')), matching: find.byType(Text))));
    return texts.single.data!;
}

Future<void> play(WidgetTester tester, Duration duration) async {
    const frame = Duration(milliseconds: 50);
    for (var spent = Duration.zero; spent < duration; spent += frame) {
        await tester.pump(frame);
    }
}

void main() {
    testWidgets('shows a panel for each player with the name and the stats', (tester) async {
        final app = await gameAsHost(tester);

        expect(inPanel(0, find.text('Brice (${fr.you})')), findsOneWidget);
        expect(inPanel(1, find.text('Bob')), findsOneWidget);
        expect(statOf(tester, 0, 'bombs'), '1/1');
        expect(statOf(tester, 0, 'range'), '2');
        expect(statOf(tester, 0, 'speed'), '3,0');
        expect(statOf(tester, 0, 'health'), '1');
        await app.stop();
    });

    testWidgets('counts down the bombs of the local player', (tester) async {
        final app = await gameAsHost(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await play(tester, const Duration(milliseconds: 200));

        expect(statOf(tester, 0, 'bombs'), '0/1');
        expect(statOf(tester, 1, 'bombs'), '1/1');
        await app.stop();
    });

    testWidgets('crosses out a player who is out', (tester) async {
        final app = await gameAsHost(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await play(tester, const Duration(milliseconds: 3600));

        expect(inPanel(0, find.text(fr.eliminated)), findsOneWidget);
        expect(inPanel(1, find.text(fr.eliminated)), findsNothing);
        await app.stop();
    });

    testWidgets('shows the time spent in the game', (tester) async {
        final app = await gameAsHost(tester);
        final elapsed = find.descendant(of: find.byKey(const Key('hud-elapsed')), matching: find.byType(Text));
        expect(tester.widget<Text>(elapsed).data, '00:00');

        await play(tester, const Duration(milliseconds: 2100));

        expect(tester.widget<Text>(elapsed).data, '00:02');
        await app.stop();
    });

    testWidgets('shows the ping but not the frame rate by default', (tester) async {
        final app = await gameAsHost(tester);

        expect(find.byKey(const Key('hud-ping')), findsOneWidget);
        expect(find.byKey(const Key('hud-fps')), findsNothing);
        await app.stop();
    });

    testWidgets('follows the in-game display settings', (tester) async {
        final app = await gameAsHost(
            tester,
            preferences: {AppPreferences.showPingKey: 'false', AppPreferences.showFpsKey: 'true'},
        );

        await play(tester, const Duration(milliseconds: 1200));

        expect(find.byKey(const Key('hud-ping')), findsNothing);
        final fps = find.descendant(of: find.byKey(const Key('hud-fps')), matching: find.byType(Text));
        expect(tester.widget<Text>(fps).data, matches(RegExp(r'^\d+ i/s$')));
        await app.stop();
    });

    testWidgets('puts the panels above the board on a narrow screen', (tester) async {
        final app = await gameAsHost(tester);

        final panel = tester.getRect(find.byKey(const Key('hud-player-1')));
        final first = tester.getRect(find.byKey(const Key('hud-player-0')));

        expect(panel.top, first.top);
        expect(panel.left, greaterThan(first.right - 1));
        expect(panel.bottom, lessThan(300));
        await app.stop();
    });

    testWidgets('puts the panels beside the board on a wide screen', (tester) async {
        final app = await gameAsHost(tester);
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        await tester.pump();

        final first = tester.getRect(find.byKey(const Key('hud-player-0')));
        final second = tester.getRect(find.byKey(const Key('hud-player-1')));

        expect(second.top, greaterThan(first.bottom - 1));
        expect(first.left, lessThan(10));
        expect(first.right, lessThan(260));
        await app.stop();
    });

    testWidgets('makes the HUD bigger when asked', (tester) async {
        final small = await gameAsHost(tester, preferences: {AppPreferences.hudSizeKey: HudSize.small.name});
        final smallHeight = tester.getSize(inPanel(1, find.text('Bob'))).height;
        await small.stop();

        final large = await gameAsHost(tester, preferences: {AppPreferences.hudSizeKey: HudSize.large.name});
        final largeHeight = tester.getSize(inPanel(1, find.text('Bob'))).height;
        await large.stop();

        expect(largeHeight, greaterThan(smallHeight * 1.2));
    });

    testWidgets('speaks English when asked', (tester) async {
        final app = await gameAsHost(tester, preferences: {AppPreferences.languageKey: AppLanguage.english.name});

        expect(statOf(tester, 0, 'speed'), '3.0');
        expect(inPanel(0, find.text('Brice (you)')), findsOneWidget);
        expect(find.text('Quit'), findsOneWidget);
        await app.stop();
    });
}
