import 'dart:async';

import 'package:bomberman_multiplayer/app/bomberman_app.dart';
import 'package:bomberman_multiplayer/app/preferences/app_preferences.dart';
import 'package:bomberman_multiplayer/features/network_game/audio/sound_player.dart';
import 'package:bomberman_multiplayer/features/network_game/gamepad_controls.dart';
import 'package:bomberman_multiplayer/game_engine/fake/fake_game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/contracts/game_simulation.dart';
import 'package:bomberman_multiplayer/game_engine/game_simulation_provider.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';
import 'package:material_ui/material_ui.dart';

import '../network/connection/fake_transport.dart';
import 'gamepad.dart';
import 'recording_sound_player.dart';

const testClientId = 'abcd1234-0000-4000-8000-000000000000';

final class FakeServerApp {
    FakeServerApp(this.tester);

    final WidgetTester tester;
    final transports = FakeTransportFactory();
    final sounds = RecordingSoundPlayer();
    final gamepad = StreamController<NormalizedGamepadEvent>.broadcast();
    final store = InMemorySettingsStore({
        NetworkSettings.clientIdKey: testClientId,
        NetworkSettings.playerNameKey: 'Brice',
        NetworkSettings.serverUrlKey: 'ws://test:8080',
        AppPreferences.languageKey: AppLanguage.french.name,
    });

    FakeTransport get transport => transports.last;

    List<Map<String, Object?>> get sent => transport.sentMessages.where((message) => message['t'] != 'ping').toList();

    Future<void> start({bool connect = true}) async {
        await tester.binding.setSurfaceSize(const Size(800, 900));
        await tester.pumpWidget(
            ProviderScope(
                overrides: [
                    settingsStoreProvider.overrideWithValue(store),
                    transportFactoryProvider.overrideWithValue(transports.call),
                    soundPlayerProvider.overrideWithValue(sounds),
                    gamepadEventsProvider.overrideWithValue(gamepad.stream),
                    gamepadDisconnectionsProvider.overrideWithValue(const Stream.empty()),
                    gameSimulationLoaderProvider.overrideWithValue(
                        loadImmediately((setup) => FakeGameSimulation(setup, crateDensity: 0)),
                    ),
                ],
                child: const BombermanApp(),
            ),
        );
        await tester.pump();
        await tester.pump();
        if (connect) {
            await welcome();
        }
    }

    Future<void> welcome({Map<String, Object?>? room}) async {
        transport.open();
        await tester.pump();
        transport.receive({'t': 'welcome', 'clientId': testClientId, 'room': room});
        await tester.pump();
        await tester.pump();
    }

    Future<void> dropConnection() async {
        transport.closeFromServer(1006);
        await tester.pump();
        await tester.pump();
    }

    Future<void> reconnect({Map<String, Object?>? room}) async {
        await tester.pump(const Duration(milliseconds: 500));
        await welcome(room: room == null ? null : ({...room}..remove('t')));
    }

    Future<void> receive(Map<String, Object?> message) async {
        transport.receive(message);
        await tester.pump();
        await tester.pump();
    }

    Future<void> press(GamepadButton button) async {
        gamepad.add(buttonEvent(button, pressed: true));
        await tester.pump();
        await tester.pump();
        gamepad.add(buttonEvent(button, pressed: false));
        await tester.pump();
    }

    Future<void> settle() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> stop() async {
        await tester.pumpWidget(const SizedBox());
        await tester.binding.setSurfaceSize(null);
    }
}

Map<String, Object?> room({
    String code = 'ABCD',
    int hostSlot = 0,
    String status = 'lobby',
    int yourSlot = 0,
    required List<Map<String, Object?>> players,
}) {
    return {
        't': 'room_state',
        'code': code,
        'hostSlot': hostSlot,
        'status': status,
        'yourSlot': yourSlot,
        'players': players,
    };
}

Map<String, Object?> player(int slot, String name, {bool ready = false, bool connected = true}) {
    return {'slot': slot, 'name': name, 'ready': ready, 'connected': connected};
}
