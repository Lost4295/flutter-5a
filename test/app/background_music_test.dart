import 'package:bomberman_multiplayer/app/preferences/app_preferences.dart';
import 'package:bomberman_multiplayer/features/network_game/audio/sound_player.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_server_app.dart';
import '../support/l10n.dart';

void main() {
    Future<void> startGame(FakeServerApp app) async {
        await app.receive(room(players: [player(0, 'Brice'), player(1, 'Bob', ready: true)]));
        await app.receive({'t': 'game_started', 'seed': 4, 'slots': [0, 1]});
        await app.settle();
    }

    testWidgets('changes the music between the menus, the game and the result', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        expect(app.sounds.music, MusicTrack.menu);

        await startGame(app);
        expect(app.sounds.music, MusicTrack.game);

        await app.receive({'t': 'game_over', 'winnerSlot': 1});
        await app.receive(room(players: [player(0, 'Brice'), player(1, 'Bob')]));
        await app.settle();
        expect(app.sounds.music, isNull);
        expect(app.sounds.played.last, 'lose');

        await tester.tap(find.text(fr.backToRoom));
        await app.settle();
        expect(app.sounds.music, MusicTrack.menu);
        await app.stop();
        expect(app.sounds.music, isNull);
    });

    testWidgets('changes the volume and stops the music during the game', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        await startGame(app);
        expect(app.sounds.musicVolume, 0.5);

        await tester.tap(find.byTooltip(fr.volume));
        await app.settle();
        await tester.tap(find.byKey(const Key('music-volume-down')));
        await tester.pump();
        expect(app.sounds.musicVolume, 0.4);

        await tester.tap(find.byKey(const Key('music-enabled')));
        await tester.pump();
        expect(app.sounds.music, isNull);
        await app.stop();
    });

    testWidgets('stays silent when the music is turned off', (tester) async {
        final app = FakeServerApp(tester);
        app.store.values[AppPreferences.musicEnabledKey] = 'false';
        await app.start();
        await app.settle();

        expect(app.sounds.tracks.whereType<MusicTrack>(), isEmpty);
        await app.stop();
    });

    testWidgets('stops while the application is hidden', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();

        for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
            tester.binding.handleAppLifecycleStateChanged(state);
        }
        expect(app.sounds.music, isNull);

        for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
            tester.binding.handleAppLifecycleStateChanged(state);
        }
        expect(app.sounds.music, MusicTrack.menu);
        await app.stop();
    });

    testWidgets('waits for a click or a key, as browsers require', (tester) async {
        final app = FakeServerApp(tester);
        await app.start();
        expect(app.sounds.musicAllowed, isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);

        expect(app.sounds.musicAllowed, isTrue);
        await app.stop();
    });
}
