abstract interface class SettingsStore {
    Future<String?> read(String key);

    Future<void> write(String key, String value);

    Future<void> remove(String key);
}

final class InMemorySettingsStore implements SettingsStore {
    InMemorySettingsStore([Map<String, String>? initialValues]) : values = {...?initialValues};

    final Map<String, String> values;

    @override
    Future<String?> read(String key) async => values[key];

    @override
    Future<void> write(String key, String value) async => values[key] = value;

    @override
    Future<void> remove(String key) async => values.remove(key);
}
