import 'package:material_ui/material_ui.dart';

import '../features/dev_lobby/dev_lobby_screen.dart';

final class BombermanApp extends StatelessWidget {
    const BombermanApp({super.key, this.profile});

    final String? profile;

    @override
    Widget build(BuildContext context) {
        return MaterialApp(
            title: profile == null ? 'Bomberman' : 'Bomberman ($profile)',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(colorSchemeSeed: Colors.deepOrange, brightness: Brightness.light),
            darkTheme: ThemeData(colorSchemeSeed: Colors.deepOrange, brightness: Brightness.dark),
            home: const DevLobbyScreen(),
        );
    }
}
