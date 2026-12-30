import 'dart:async';

import 'package:bomberman_multiplayer/app/preferences/app_preferences.dart';
import 'package:bomberman_multiplayer/features/network_game/audio/sound_player.dart';
import 'package:bomberman_multiplayer/features/network_game/gamepad_controls.dart';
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
import 'package:gamepads/gamepads.dart';
import 'package:material_ui/material_ui.dart';

import '../../network/connection/fake_transport.dart';
import '../../support/gamepad.dart';
import '../../support/l10n.dart';
import '../../support/recording_sound_player.dart';

Future<HostSession> connectedHostSession(WidgetTester tester) async {
    final transports = FakeTransportFactory();
    final connection = ServerConnection(
        url: Uri.parse('ws://test'),
        hello: () => const Hello(clientId: 'host', name: 'Host'),
        transportFactory: transports.call,
    )..connect();
    addTearDown(connection.dispose);
    transports.last.open();
    await tester.pump();
    transports.last.welcome('host');
    await tester.pump();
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

Future<void> showGame(
    WidgetTester tester,
    HostSession session, {
    bool running = true,
    SoundPlayer sounds = const SilentSoundPlayer(),
    Map<String, String> preferences = const {},
    Stream<NormalizedGamepadEvent> gamepad = const Stream.empty(),
    Stream<GamepadConnectionEvent> disconnections = const Stream.empty(),
}) async {
    final transports = FakeTransportFactory();
    await tester.pumpWidget(
        ProviderScope(
            overrides: [
                settingsStoreProvider.overrideWithValue(InMemorySettingsStore({...preferences})),
                soundPlayerProvider.overrideWithValue(sounds),
                gamepadEventsProvider.overrideWithValue(gamepad),
                gamepadDisconnectionsProvider.overrideWithValue(disconnections),
                transportFactoryProvider.overrideWithValue(transports.call),
                gameSessionProvider.overrideWithValue(running ? session : null),
            ],
            child: frenchApp(home: NetworkGameScreen(session: session)),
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
        final session = await connectedHostSession(tester);
        await showGame(tester, session);

        await playFrames(tester, 60);

        expect(find.byType(CustomPaint), findsWidgets);
        expect(find.text(fr.role(isHost: true, slot: 0)), findsOneWidget);
        expect(session.view.tick, inInclusiveRange(55, 60));
        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('moves the local player with the arrow keys', (tester) async {
        final session = await connectedHostSession(tester);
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
        final session = await connectedHostSession(tester);
        await showGame(tester, session);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await playFrames(tester, 2);

        expect(session.view.bombs, hasLength(1));
        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('can be played with a gamepad, which stops the player when it disconnects', (tester) async {
        final gamepad = StreamController<NormalizedGamepadEvent>.broadcast();
        final disconnections = StreamController<GamepadConnectionEvent>.broadcast();
        addTearDown(gamepad.close);
        addTearDown(disconnections.close);
        final session = await connectedHostSession(tester);
        await showGame(tester, session, gamepad: gamepad.stream, disconnections: disconnections.stream);

        gamepad
            ..add(buttonEvent(GamepadButton.a, pressed: true))
            ..add(axisEvent(GamepadAxis.leftStickY, -1));
        await playFrames(tester, 40);
        expect(session.view.bombs, hasLength(1));
        expect(hostPosition(session).dy, greaterThan(1.5));

        disconnections.add(
            GamepadConnectionEvent(gamepadId: '1', name: 'Pad', type: GamepadConnectionEventType.disconnected),
        );
        await playFrames(tester, 40);
        final stopped = hostPosition(session);
        await playFrames(tester, 20);
        expect(hostPosition(session), stopped);

        await tester.pumpWidget(const SizedBox());
        expect(gamepad.hasListener, isFalse);
        expect(disconnections.hasListener, isFalse);
    });

    for (final (name, size) in [('portrait', const Size(390, 780)), ('landscape', const Size(780, 390))]) {
        testWidgets('can be played with the touch controls on a phone in $name', (tester) async {
            await tester.binding.setSurfaceSize(size);
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final session = await connectedHostSession(tester);
            await showGame(tester, session);
            await playFrames(tester, 2);

            final pad = tester.getCenter(find.byKey(const Key('touch-pad')));
            final finger = await tester.startGesture(pad + const Offset(0, 50));
            await playFrames(tester, 20);
            await finger.up();
            await tester.tap(find.byKey(const Key('touch-bomb')));
            await playFrames(tester, 2);

            expect(hostPosition(session).dy, greaterThan(1.5));
            expect(session.view.bombs, hasLength(1));
            await tester.pumpWidget(const SizedBox());
        });
    }

    testWidgets('plays the music during the game and the sound of a bomb', (tester) async {
        final sounds = RecordingSoundPlayer();
        final session = await connectedHostSession(tester);
        await showGame(tester, session, sounds: sounds);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await playFrames(tester, 3);
        await tester.pumpWidget(const SizedBox());

        expect(sounds.played, ['music on', 'bombPlaced', 'music off']);
    });

    testWidgets('changes the volume during the game', (tester) async {
        final sounds = RecordingSoundPlayer();
        final session = await connectedHostSession(tester);
        await showGame(tester, session, sounds: sounds, preferences: {AppPreferences.soundVolumeKey: '40'});
        await playFrames(tester, 3);
        expect(sounds.musicVolume, 0.5);

        await tester.tap(find.byTooltip(fr.volume));
        await playFrames(tester, 30);
        await tester.tap(find.byKey(const Key('music-volume-down')));
        await playFrames(tester, 3);
        expect(sounds.musicVolume, 0.4);

        await tester.tap(find.byKey(const Key('music-enabled')));
        await playFrames(tester, 3);
        expect(sounds.played.last, 'music off');

        await tester.tap(find.text(fr.close));
        await playFrames(tester, 30);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await playFrames(tester, 3);
        expect(sounds.played.last, 'bombPlaced');
        expect(sounds.volumes.last, 0.4);
        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('stays silent when the sounds are turned off', (tester) async {
        final sounds = RecordingSoundPlayer();
        final session = await connectedHostSession(tester);
        await showGame(
            tester,
            session,
            sounds: sounds,
            preferences: {AppPreferences.soundEnabledKey: 'false', AppPreferences.musicEnabledKey: 'false'},
        );
        await playFrames(tester, 3);
        sounds.played.clear();

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await playFrames(tester, 3);

        expect(sounds.played, isEmpty);
        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('offers to go back home when the game stops outside of a room', (tester) async {
        final session = await connectedHostSession(tester);
        await showGame(tester, session, running: false);

        expect(find.text(fr.gameInterrupted), findsOneWidget);
        expect(find.text(fr.backToHome), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('keeps the quit button reachable once the first frame is drawn', (tester) async {
        final session = await connectedHostSession(tester);
        await showGame(tester, session);
        await playFrames(tester, 10);

        await tester.tap(find.text(fr.quit));
        await playFrames(tester, 30);

        expect(find.text(fr.quitGameTitle), findsOneWidget);
        await tester.tap(find.text(fr.cancel));
        await playFrames(tester, 30);
        expect(find.text(fr.quitGameTitle), findsNothing);
        await tester.pumpWidget(const SizedBox());
    });
}
