import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../network/state/network_providers.dart';
import 'app_preferences.dart';

final class AppPreferencesController extends AsyncNotifier<AppPreferences> {
    @override
    Future<AppPreferences> build() => AppPreferences.load(ref.watch(settingsStoreProvider));

    Future<void> change(AppPreferences Function(AppPreferences current) update) async {
        final next = update(state.value ?? const AppPreferences());
        state = AsyncData(next);
        await next.save(ref.read(settingsStoreProvider));
    }
}

final appPreferencesProvider = AsyncNotifierProvider<AppPreferencesController, AppPreferences>(
    AppPreferencesController.new,
);

final currentPreferencesProvider = Provider<AppPreferences>((ref) {
    return ref.watch(appPreferencesProvider).value ?? const AppPreferences();
});
