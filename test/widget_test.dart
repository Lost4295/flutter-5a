import 'package:bomberman_multiplayer/app/bomberman_app.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'network/connection/fake_transport.dart';

void main() {
    testWidgets('opens on the lobby and starts connecting to the server', (tester) async {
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

        expect(find.text('Créer un salon'), findsOneWidget);
        expect(find.textContaining('Je suis Brice'), findsOneWidget);
        expect(find.text('Connexion…'), findsOneWidget);
        expect(transports.created, hasLength(1));

        await tester.pumpWidget(const SizedBox());
    });
}
