import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/strings.dart';
import '../../network/settings/player_identity.dart';
import '../../network/state/network_providers.dart';

final class SettingsScreen extends ConsumerStatefulWidget {
    const SettingsScreen({super.key});

    @override
    ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

final class _SettingsScreenState extends ConsumerState<SettingsScreen> {
    late final TextEditingController _nameController;
    late final TextEditingController _serverController;

    @override
    void initState() {
        super.initState();
        final config = ref.read(networkConfigProvider).value;
        _nameController = TextEditingController(text: config?.identity.name ?? '');
        _serverController = TextEditingController(text: config?.serverUrl.toString() ?? '');
    }

    @override
    void dispose() {
        _nameController.dispose();
        _serverController.dispose();
        super.dispose();
    }

    void _show(String message) {
        ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
    }

    Future<void> _saveName() async {
        final error = await ref.read(networkConfigProvider.notifier).setPlayerName(_nameController.text);
        if (!mounted) {
            return;
        }
        _show(error == null ? Strings.nameSaved : Strings.playerNameError(error));
    }

    Future<void> _saveServer() async {
        final saved = await ref.read(networkConfigProvider.notifier).setServerAddress(_serverController.text);
        if (!mounted) {
            return;
        }
        _show(saved ? Strings.serverSaved : Strings.serverInvalid);
    }

    Future<void> _resetServer() async {
        await ref.read(networkConfigProvider.notifier).resetServerAddress();
        if (!mounted) {
            return;
        }
        _serverController.text = ref.read(networkSettingsProvider).defaultServerUrl.toString();
        _show(Strings.serverSaved);
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            appBar: AppBar(title: const Text(Strings.settings)),
            body: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                            TextField(
                                key: const Key('name-field'),
                                controller: _nameController,
                                maxLength: maxPlayerNameLength,
                                decoration: const InputDecoration(
                                    labelText: Strings.playerName,
                                    helperText: Strings.nameAppliesNextConnection,
                                ),
                                onSubmitted: (_) => _saveName(),
                            ),
                            Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.tonal(onPressed: _saveName, child: const Text(Strings.save)),
                            ),
                            const SizedBox(height: 24),
                            TextField(
                                key: const Key('server-field'),
                                controller: _serverController,
                                keyboardType: TextInputType.url,
                                decoration: const InputDecoration(
                                    labelText: Strings.serverAddress,
                                    hintText: Strings.serverAddressHint,
                                ),
                                onSubmitted: (_) => _saveServer(),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 8,
                                children: [
                                    TextButton(onPressed: _resetServer, child: const Text(Strings.resetServer)),
                                    FilledButton.tonal(onPressed: _saveServer, child: const Text(Strings.save)),
                                ],
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}
