import 'package:bomberman_multiplayer/game_engine/fixed_step_clock.dart';
import 'package:flutter_test/flutter_test.dart';

int stepsAt(int framesPerSecond, {required int seconds}) {
    final clock = FixedStepClock(stepDuration: 1 / 60, maxFrameTime: 0.25);
    var steps = 0;
    for (var frame = 0; frame < framesPerSecond * seconds; frame++) {
        clock.add(1 / framesPerSecond);
        while (clock.consumeStep()) {
            steps++;
        }
    }
    return steps;
}

void main() {
    test('runs the same number of steps at 30, 60, 90 and 120 fps', () {
        for (final fps in [30, 60, 90, 120]) {
            expect(stepsAt(fps, seconds: 10), closeTo(600, 1), reason: '$fps fps');
        }
    });

    test('alpha tells how far the frame is between two steps', () {
        final clock = FixedStepClock(stepDuration: 0.1, maxFrameTime: 1)..add(0.125);

        expect(clock.consumeStep(), isTrue);
        expect(clock.consumeStep(), isFalse);
        expect(clock.alpha, closeTo(0.25, 1e-9));
    });

    test('caps long interruptions and ignores negative time', () {
        final clock = FixedStepClock(stepDuration: 0.1, maxFrameTime: 0.25)
            ..add(60)
            ..add(-5);
        var steps = 0;
        while (clock.consumeStep()) {
            steps++;
        }
        expect(steps, 2);
    });
}
