import 'package:bomberman_multiplayer/app/gamepad_keyboard.dart';
import 'package:bomberman_multiplayer/features/home/home_screen.dart';
import 'package:bomberman_multiplayer/features/network_game/network_game_screen.dart';
import 'package:bomberman_multiplayer/features/room/room_screen.dart';
import 'package:bomberman_multiplayer/features/settings/settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_server_app.dart';
import '../support/gamepad.dart';
import '../support/l10n.dart';

void main() {
    final readyRoom = room(players: [player(0, 'Brice'), player(1, 'Bob', ready: true)]);

    testWidgets('creates a game, starts it and leaves the room with the gamepad only', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        await app.press(GamepadButton.a);
        expect(app.sent.where((message) => message['t'] == 'create_room'), isEmpty);
        await app.press(GamepadButton.a);
        expect(app.sent.last, {'t': 'create_room'});

        await app.receive(readyRoom);
        await app.settle();
        await app.press(GamepadButton.dpadDown);
        await app.press(GamepadButton.dpadDown);
        await app.press(GamepadButton.a);
        expect(app.sent.last['t'], 'start_game');

        await app.press(GamepadButton.b);
        await app.settle();
        expect(find.byType(RoomScreen), findsNothing);
        expect(app.sent.last, {'t': 'leave_room'});
        await app.stop();
    });

    testWidgets('joins a game by typing its code with the gamepad', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        await app.press(GamepadButton.dpadDown);
        await app.press(GamepadButton.dpadDown);
        await app.press(GamepadButton.a);
        await app.settle();
        expect(find.byType(GamepadKeyboard), findsOneWidget);

        await app.press(GamepadButton.a);
        await app.press(GamepadButton.dpadRight);
        await app.press(GamepadButton.a);
        await app.press(GamepadButton.dpadLeft);
        await app.press(GamepadButton.a);
        await app.press(GamepadButton.a);
        // Le code est complet : la touche de validation est déjà sélectionnée.
        await app.press(GamepadButton.a);
        await app.settle();

        expect(find.byType(GamepadKeyboard), findsNothing);
        expect(app.sent.last, {'t': 'join_room', 'code': 'AZAA'});
        await app.stop();
    });

    testWidgets('moves across the keyboard while the direction is held', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await app.press(GamepadButton.dpadDown);
        await app.press(GamepadButton.dpadDown);
        await app.press(GamepadButton.a);
        await app.settle();

        app.gamepad.add(axisEvent(GamepadAxis.leftStickX, 1));
        await tester.pump();
        for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 100));
        }
        app.gamepad.add(axisEvent(GamepadAxis.leftStickX, 0));
        await tester.pump();
        await app.press(GamepadButton.a);

        expect(tester.widget<Text>(find.byKey(const Key('typed-text'))).data, 'P_');
        await app.stop();
    });

    testWidgets('cancels the code and closes the settings with the back button', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await app.press(GamepadButton.dpadDown);
        await app.press(GamepadButton.dpadDown);
        await app.press(GamepadButton.a);
        await app.settle();
        await app.press(GamepadButton.b);
        await app.settle();
        expect(find.byType(GamepadKeyboard), findsNothing);
        expect(app.sent.where((message) => message['t'] == 'join_room'), isEmpty);

        await app.press(GamepadButton.dpadUp);
        await app.press(GamepadButton.dpadUp);
        await app.press(GamepadButton.a);
        await app.settle();
        expect(find.byType(SettingsScreen), findsOneWidget);

        await app.press(GamepadButton.b);
        await app.settle();
        expect(find.byType(SettingsScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        await app.stop();
    });

    testWidgets('gives the text field back when the screen is touched', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        expect(find.byType(TextFormField), findsOneWidget);

        await app.press(GamepadButton.dpadDown);
        expect(find.byType(TextFormField), findsNothing);

        await tester.tapAt(const Offset(5, 500));
        await tester.pump();
        expect(find.byType(TextFormField), findsOneWidget);
        await app.stop();
    });

    testWidgets('never presses a button during the game, except to quit it', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await app.receive(readyRoom);
        await app.receive({'t': 'game_started', 'seed': 4, 'slots': [0, 1]});
        await app.settle();

        await app.press(GamepadButton.dpadUp);
        await app.press(GamepadButton.a);
        await app.press(GamepadButton.b);
        await app.settle();
        expect(find.text(fr.quitGameTitle), findsNothing);

        await app.press(GamepadButton.start);
        await app.settle();
        expect(find.text(fr.quitGameTitle), findsOneWidget);
        await app.press(GamepadButton.b);
        await app.settle();
        expect(find.text(fr.quitGameTitle), findsNothing);
        expect(find.byType(NetworkGameScreen), findsOneWidget);

        await app.press(GamepadButton.start);
        await app.settle();
        await app.press(GamepadButton.dpadRight);
        await app.press(GamepadButton.dpadRight);
        await app.press(GamepadButton.a);
        await app.settle();
        expect(find.byType(NetworkGameScreen), findsNothing);
        expect(app.sent.last, {'t': 'leave_room'});
        await app.stop();
    });

    testWidgets('goes back to the room at the end of the game', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await app.receive(readyRoom);
        await app.receive({'t': 'game_started', 'seed': 4, 'slots': [0, 1]});
        await app.settle();
        await app.receive({'t': 'game_over', 'winnerSlot': 1});
        await app.receive(room(players: [player(0, 'Brice'), player(1, 'Bob')]));
        await app.settle();

        await app.press(GamepadButton.a);
        expect(find.byType(NetworkGameScreen), findsOneWidget);
        await app.press(GamepadButton.a);
        await app.settle();

        expect(find.byType(NetworkGameScreen), findsNothing);
        expect(find.byType(RoomScreen), findsOneWidget);
        await app.stop();
    });
}
