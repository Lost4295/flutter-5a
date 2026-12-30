import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'app_flow.dart';
import 'background_music.dart';
import 'gamepad_menus.dart';
import 'preferences/app_preferences.dart';
import 'preferences/preferences_provider.dart';

final class BombermanApp extends ConsumerWidget {
    const BombermanApp({super.key, this.profile});

    final String? profile;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final preferences = ref.watch(currentPreferencesProvider);

        return MaterialApp(
            onGenerateTitle: (context) => profile == null ? context.l10n.appTitle : '${context.l10n.appTitle} ($profile)',
            debugShowCheckedModeBanner: false,
            theme: withFocusRing(ThemeData(colorSchemeSeed: Colors.deepOrange, brightness: Brightness.light)),
            darkTheme: withFocusRing(ThemeData(colorSchemeSeed: Colors.deepOrange, brightness: Brightness.dark)),
            themeMode: preferences.themeMode,
            locale: preferences.language.locale,
            supportedLocales: supportedLocales,
            localizationsDelegates: const [
                ...GlobalMaterialLocalizations.delegates,
                ...AppLocalizations.localizationsDelegates,
            ],
            builder: (_, child) => BackgroundMusic(child: GamepadMenus(child: child!)),
            home: const AppFlow(),
        );
    }
}
