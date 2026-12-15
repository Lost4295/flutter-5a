import 'package:bomberman_multiplayer/app/bomberman_app.dart';
import 'package:bomberman_multiplayer/app/strings.dart';
import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'network/connection/fake_transport.dart';

void main() {
    testWidgets('opens on the home screen and starts connecting to the server', (tester) async {
        final transports = FakeTransportFactory();
        await tester.pumpWidget(
            ProviderScope(
                overrides: [
                    settingsStoreProvider.overrideWithValue(
                        InMemorySettingsStore({NetworkSettings.playerNameKey: 'Brice'}),
                    ),
                    transportFactoryProvider.overrideWithValue(transports.call),
                ],
                child: const BombermanApp(),
            ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text(Strings.createGame), findsOneWidget);
        expect(find.text('Brice'), findsOneWidget);
        expect(find.text(Strings.connectionStatus(const Connecting(1))), findsOneWidget);
        expect(transports.created, hasLength(1));

        await tester.pumpWidget(const SizedBox());
    });
}
