import 'package:shared_preferences/shared_preferences.dart';

import 'settings_store.dart';

final class SharedPreferencesStore implements SettingsStore {
    SharedPreferencesStore([SharedPreferencesAsync? preferences])
        : _preferences = preferences ?? SharedPreferencesAsync();

    final SharedPreferencesAsync _preferences;

    @override
    Future<String?> read(String key) => _preferences.getString(key);

    @override
    Future<void> write(String key, String value) => _preferences.setString(key, value);

    @override
    Future<void> remove(String key) => _preferences.remove(key);
}
