import 'package:gamepads/gamepads.dart';

NormalizedGamepadEvent buttonEvent(GamepadButton button, {required bool pressed}) {
    final value = pressed ? 1.0 : 0.0;
    return NormalizedGamepadEvent(
        gamepadId: '1',
        timestamp: 0,
        value: value,
        button: button,
        rawEvent: GamepadEvent(gamepadId: '1', timestamp: 0, type: KeyType.button, key: button.name, value: value),
    );
}

NormalizedGamepadEvent axisEvent(GamepadAxis axis, double value) {
    return NormalizedGamepadEvent(
        gamepadId: '1',
        timestamp: 0,
        value: value,
        axis: axis,
        rawEvent: GamepadEvent(gamepadId: '1', timestamp: 0, type: KeyType.analog, key: axis.name, value: value),
    );
}
