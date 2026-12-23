import 'package:bomberman_multiplayer/app/bomberman_app.dart';
import 'package:bomberman_multiplayer/app/preferences/app_preferences.dart';
import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/settings/network_settings.dart';
import 'package:bomberman_multiplayer/network/settings/settings_store.dart';
import 'package:bomberman_multiplayer/network/state/network_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'network/connection/fake_transport.dart';
import 'support/l10n.dart';

void main() {
    testWidgets('opens on the home screen and starts connecting to the server', (tester) async {
        final transports = FakeTransportFactory();
        await tester.pumpWidget(
            ProviderScope(
                overrides: [
                    settingsStoreProvider.overrideWithValue(
                        InMemorySettingsStore({
                            NetworkSettings.playerNameKey: 'Brice',
                            AppPreferences.languageKey: AppLanguage.french.name,
                        }),
                    ),
                    transportFactoryProvider.overrideWithValue(transports.call),
                ],
                child: const BombermanApp(),
            ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text(fr.createGame), findsOneWidget);
        expect(find.text('Brice'), findsOneWidget);
        expect(find.text(fr.connectionStatus(const Connecting(1))), findsOneWidget);
        expect(MaterialLocalizations.of(tester.element(find.text(fr.createGame))), isA<MaterialLocalizationFr>());
        expect(transports.created, hasLength(1));

        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('follows the language of the system until one is chosen', (tester) async {
        tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        await tester.pumpWidget(
            ProviderScope(
                overrides: [
                    settingsStoreProvider.overrideWithValue(InMemorySettingsStore()),
                    transportFactoryProvider.overrideWithValue(FakeTransportFactory().call),
                ],
                child: const BombermanApp(),
            ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text(lookupAppLocalizations(const Locale('en')).createGame), findsOneWidget);
        expect(
            MaterialLocalizations.of(tester.element(find.text(lookupAppLocalizations(const Locale('en')).createGame))),
            isA<MaterialLocalizationEn>(),
        );
        await tester.pumpWidget(const SizedBox());
    });

    testWidgets('uses French when the system language is not supported', (tester) async {
        tester.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        await tester.pumpWidget(
            ProviderScope(
                overrides: [
                    settingsStoreProvider.overrideWithValue(InMemorySettingsStore()),
                    transportFactoryProvider.overrideWithValue(FakeTransportFactory().call),
                ],
                child: const BombermanApp(),
            ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text(fr.createGame), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
    });
}
