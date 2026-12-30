import 'package:bomberman_multiplayer/app/gamepad_keyboard.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_server_app.dart';
import '../support/l10n.dart';

Future<void> pressAll(FakeServerApp app, List<GamepadButton> buttons) async {
    for (final button in buttons) {
        await app.press(button);
    }
}

/// Ouvre les paramètres depuis l'accueil, uniquement à la manette.
Future<FakeServerApp> openSettings(WidgetTester tester) async {
    final app = FakeServerApp(tester);
    await app.start();
    await pressAll(app, [GamepadButton.dpadDown, GamepadButton.dpadUp, GamepadButton.a]);
    await app.settle();
    return app;
}

void main() {
    const down = GamepadButton.dpadDown;
    const right = GamepadButton.dpadRight;
    const a = GamepadButton.a;

    String typedText(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('typed-text'))).data!;

    testWidgets('changes the player name with the gamepad', (tester) async {
        final app = await openSettings(tester);

        await pressAll(app, [a, a]);
        await app.settle();
        expect(find.byType(GamepadKeyboard), findsOneWidget);
        expect(typedText(tester), 'Brice_');

        await app.press(a);
        expect(typedText(tester), 'Bricea_');
        await pressAll(app, [down, down, down, right, right, right, a, a]);
        expect(typedText(tester), 'Bric_');
        await pressAll(app, [right, a]);
        await app.settle();

        expect(find.byType(GamepadKeyboard), findsNothing);
        expect(await app.store.read(NetworkSettings.playerNameKey), 'Bric');
        await app.stop();
    });

    testWidgets('opens the server address and keeps it when cancelled', (tester) async {
        final app = await openSettings(tester);

        await pressAll(app, [down, down, down, a]);
        await app.settle();
        expect(typedText(tester), 'ws://test:8080_');

        await pressAll(app, [a, GamepadButton.b]);
        await app.settle();
        expect(find.byType(GamepadKeyboard), findsNothing);
        expect(await app.store.read(NetworkSettings.serverUrlKey), 'ws://test:8080');
        await app.stop();
    });

    testWidgets('accepts a code only once it is complete', (tester) async {
        await tester.pumpWidget(frenchApp(home: const GamepadKeyboard.code(title: 'Code', length: 4, initialText: 'ABC')));
        TextButton confirm() => tester.widget<TextButton>(find.byKey(const Key('key-confirm')));
        expect(confirm().onPressed, isNull);
        expect(find.byKey(const Key('key-1')), findsNothing);

        await tester.tap(find.byKey(const Key('key-n')));
        await tester.pump();

        expect(typedText(tester), 'ABCN_');
        expect(confirm().onPressed, isNotNull);
    });

    for (final (name, size) in [('portrait', const Size(360, 740)), ('landscape', const Size(740, 360))]) {
        testWidgets('types capitals up to the maximum length on a phone in $name', (tester) async {
            await tester.binding.setSurfaceSize(size);
            addTearDown(() => tester.binding.setSurfaceSize(null));
            await tester.pumpWidget(frenchApp(home: const GamepadKeyboard(title: 'Pseudo', initialText: 'Bo', maxLength: 3)));

            Future<void> tapKey(String key) async {
                await tester.ensureVisible(find.byKey(Key('key-$key')));
                await tester.tap(find.byKey(Key('key-$key')));
                await tester.pump();
            }

            await tapKey('shift');
            await tapKey('b');
            await tapKey('n');

            expect(typedText(tester), 'BoB_');
        });
    }
}
