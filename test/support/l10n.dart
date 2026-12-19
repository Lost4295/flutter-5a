import 'package:bomberman_multiplayer/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

export 'package:bomberman_multiplayer/l10n/l10n.dart';

final fr = lookupAppLocalizations(const Locale('fr'));

Widget frenchApp({required Widget home}) {
    return MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: home,
    );
}
