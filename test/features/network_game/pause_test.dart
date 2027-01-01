import 'dart:convert';

import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/network/game/snapshot_codec.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';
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

Map<String, Object?> snapshotFromHost({required int steps, bool paused = false}) {
    final simulation = FakeGameSimulation(
        const GameSetup(seed: 4, players: [PlayerSlot(playerId: 0, spawnIndex: 0), PlayerSlot(playerId: 1, spawnIndex: 1)]),
        crateDensity: 0,
    );
    for (var step = 0; step < steps; step++) {
        simulation.step(1 / 60);
    }
    return jsonDecode(encodeSnapshot(simulation.view, const [], paused: paused)) as Map<String, Object?>;
}

String elapsed(WidgetTester tester) {
    return tester.widget<Text>(find.descendant(of: find.byKey(const Key('hud-elapsed')), matching: find.byType(Text))).data!;
}

Future<void> play(WidgetTester tester, Duration duration) async {
    const frame = Duration(milliseconds: 50);
    for (var spent = Duration.zero; spent < duration; spent += frame) {
        await tester.pump(frame);
    }
}

void main() {
    testWidgets('lets the host pause the game for everyone and resume it', (tester) async {
        final app = await gameAsHost(tester);
        await play(tester, const Duration(milliseconds: 1100));

        await tester.tap(find.byKey(const Key('hud-pause')));
        await play(tester, const Duration(milliseconds: 2100));

        expect(find.byKey(const Key('paused')), findsOneWidget);
        expect(find.text(fr.gamePaused), findsOneWidget);
        expect(elapsed(tester), '00:01');
        expect(app.sent.last['pause'], isTrue);

        await tester.tap(find.byKey(const Key('resume')));
        await play(tester, const Duration(milliseconds: 1100));

        expect(find.byKey(const Key('paused')), findsNothing);
        expect(elapsed(tester), '00:02');
        await app.stop();
    });

    testWidgets('pauses and resumes with the P key', (tester) async {
        final app = await gameAsHost(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        await tester.pump();
        expect(find.byKey(const Key('paused')), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        await tester.pump();
        expect(find.byKey(const Key('paused')), findsNothing);
        await app.stop();
    });

    testWidgets('pauses with the Y button of a gamepad', (tester) async {
        final app = await gameAsHost(tester);

        await app.press(GamepadButton.y);

        expect(find.byKey(const Key('paused')), findsOneWidget);
        await app.stop();
    });

    testWidgets('tells a guest that the host paused the game', (tester) async {
        final app = await gameAsGuest(tester);
        await app.receive(snapshotFromHost(steps: 30));
        expect(find.byKey(const Key('hud-pause')), findsNothing);

        await app.receive(snapshotFromHost(steps: 33, paused: true));

        expect(find.byKey(const Key('paused')), findsOneWidget);
        expect(find.text(fr.hostWillResume), findsOneWidget);
        expect(find.byKey(const Key('resume')), findsNothing);

        await app.receive(snapshotFromHost(steps: 36));
        expect(find.byKey(const Key('paused')), findsNothing);
        await app.stop();
    });

    testWidgets('does not let a guest pause with the P key', (tester) async {
        final app = await gameAsGuest(tester);
        await app.receive(snapshotFromHost(steps: 30));

        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        await tester.pump();

        expect(find.byKey(const Key('paused')), findsNothing);
        await app.stop();
    });
}
