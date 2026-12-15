import 'package:material_ui/material_ui.dart';

import 'app_flow.dart';
import 'strings.dart';

final class BombermanApp extends StatelessWidget {
    const BombermanApp({super.key, this.profile});

    final String? profile;

    @override
    Widget build(BuildContext context) {
        return MaterialApp(
            title: profile == null ? Strings.appTitle : '${Strings.appTitle} ($profile)',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(colorSchemeSeed: Colors.deepOrange, brightness: Brightness.light),
            darkTheme: ThemeData(colorSchemeSeed: Colors.deepOrange, brightness: Brightness.dark),
            home: const AppFlow(),
        );
    }
}
