import 'settings_store.dart';

final class PrefixedSettingsStore implements SettingsStore {
    PrefixedSettingsStore(this.inner, String profile) : prefix = 'profile.$profile.';

    final SettingsStore inner;
    final String prefix;

    @override
    Future<String?> read(String key) => inner.read('$prefix$key');

    @override
    Future<void> write(String key, String value) => inner.write('$prefix$key', value);

    @override
    Future<void> remove(String key) => inner.remove('$prefix$key');
}
