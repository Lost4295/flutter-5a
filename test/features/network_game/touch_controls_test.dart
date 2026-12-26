import 'package:bomberman_multiplayer/features/network_game/game_haptics.dart';
import 'package:bomberman_multiplayer/features/network_game/touch_controls.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_event.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/player_command.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
    late List<PlayerCommand> commands;

    setUp(() => commands = []);

    Future<void> showControls(WidgetTester tester) {
        return tester.pumpWidget(
            MaterialApp(home: Scaffold(body: TouchControls(onCommand: commands.add))),
        );
    }

    List<Direction?> moves() => [for (final command in commands.whereType<MoveCommand>()) command.direction];

    Offset padCenter(WidgetTester tester) => tester.getCenter(find.byKey(const Key('touch-pad')));

    testWidgets('moves while the finger is down and stops when it is lifted', (tester) async {
        await showControls(tester);

        final finger = await tester.startGesture(padCenter(tester) + const Offset(0, -50));
        expect(moves(), [Direction.up]);

        await finger.up();
        expect(moves(), [Direction.up, null]);
    });

    testWidgets('changes direction when the finger slides', (tester) async {
        await showControls(tester);
        final center = padCenter(tester);

        final finger = await tester.startGesture(center + const Offset(-50, 0));
        await finger.moveTo(center + const Offset(-45, 5));
        await finger.moveTo(center + const Offset(0, 50));
        await finger.up();

        expect(moves(), [Direction.left, Direction.down, null]);
    });

    testWidgets('places a bomb without stopping the player', (tester) async {
        await showControls(tester);

        final finger = await tester.startGesture(padCenter(tester) + const Offset(50, 0));
        await tester.tap(find.byKey(const Key('touch-bomb')));

        expect(commands.whereType<PlaceBombCommand>(), hasLength(1));
        expect(moves(), [Direction.right]);
        await finger.up();
    });

    testWidgets('stops the player when the controls disappear', (tester) async {
        await showControls(tester);

        final finger = await tester.startGesture(padCenter(tester) + const Offset(50, 0));
        await tester.pumpWidget(const SizedBox());

        expect(moves(), [Direction.right, null]);
        await finger.up();
    });

    test('keeps the current axis near the diagonals', () {
        const nearDiagonal = Offset(74 + 40, 74 + 44);

        expect(directionFrom(nearDiagonal, current: null), Direction.down);
        expect(directionFrom(nearDiagonal, current: Direction.right), Direction.right);
        expect(directionFrom(const Offset(74, 74), current: Direction.right), isNull);
    });

    testWidgets('vibrates only for the local player', (tester) async {
        final calls = <Object?>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
                calls.add(call.arguments);
            }
            return null;
        });
        addTearDown(
            () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );

        playHaptics(const BombPlaced(playerId: 1, bombId: 0), localPlayerId: 0);
        playHaptics(const PlayerEliminated(playerId: 1), localPlayerId: 0);
        expect(calls, isEmpty);

        playHaptics(const BombPlaced(playerId: 0, bombId: 1), localPlayerId: 0);
        playHaptics(const PlayerHit(playerId: 0, remainingHealth: 1), localPlayerId: 0);
        playHaptics(const PlayerEliminated(playerId: 0), localPlayerId: 0);
        expect(calls, hasLength(3));
    });
}
