import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/gamepad_keyboard.dart';
import '../../app/preferences/app_preferences.dart';
import '../../app/preferences/preferences_provider.dart';
import '../../l10n/l10n.dart';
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
        _show(error == null ? context.l10n.nameSaved : context.l10n.playerNameError(error));
    }

    Future<void> _saveServer() async {
        final saved = await ref.read(networkConfigProvider.notifier).setServerAddress(_serverController.text);
        if (!mounted) {
            return;
        }
        _show(saved ? context.l10n.serverSaved : context.l10n.serverInvalid);
    }

    Future<void> _resetServer() async {
        await ref.read(networkConfigProvider.notifier).resetServerAddress();
        if (!mounted) {
            return;
        }
        _serverController.text = ref.read(networkSettingsProvider).defaultServerUrl.toString();
        _show(context.l10n.serverSaved);
    }

    @override
    Widget build(BuildContext context) {
        return Scaffold(
            appBar: AppBar(title: Text(context.l10n.settings)),
            body: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                            _SectionTitle(context.l10n.sectionPlayer),
                            GamepadTextField(
                                label: context.l10n.playerName,
                                controller: _nameController,
                                maxLength: maxPlayerNameLength,
                                onSubmitted: _saveName,
                                child: TextField(
                                    key: const Key('name-field'),
                                    controller: _nameController,
                                    maxLength: maxPlayerNameLength,
                                    decoration: InputDecoration(
                                        labelText: context.l10n.playerName,
                                        helperText: context.l10n.playerNameHelp,
                                    ),
                                    onSubmitted: (_) => _saveName(),
                                ),
                            ),
                            Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.tonal(onPressed: _saveName, child: Text(context.l10n.save)),
                            ),
                            const SizedBox(height: 16),
                            _SectionTitle(context.l10n.sectionServer),
                            GamepadTextField(
                                label: context.l10n.serverAddress,
                                controller: _serverController,
                                onSubmitted: _saveServer,
                                child: TextField(
                                    key: const Key('server-field'),
                                    controller: _serverController,
                                    keyboardType: TextInputType.url,
                                    decoration: InputDecoration(
                                        labelText: context.l10n.serverAddress,
                                        hintText: context.l10n.serverAddressHint,
                                    ),
                                    onSubmitted: (_) => _saveServer(),
                                ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 8,
                                children: [
                                    TextButton(onPressed: _resetServer, child: Text(context.l10n.resetServer)),
                                    FilledButton.tonal(onPressed: _saveServer, child: Text(context.l10n.save)),
                                ],
                            ),
                            const SizedBox(height: 16),
                            const _AppearanceSection(),
                            const SizedBox(height: 16),
                            const _InGameSection(),
                        ],
                    ),
                ),
            ),
        );
    }
}

final class _SectionTitle extends StatelessWidget {
    const _SectionTitle(this.title);

    final String title;

    @override
    Widget build(BuildContext context) {
        final theme = Theme.of(context);
        return Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Text(title, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
        );
    }
}

final class _ChoiceRow<T> extends StatelessWidget {
    const _ChoiceRow({super.key, required this.label, required this.choices, required this.selected, required this.onSelected});

    final String label;
    final Map<T, String> choices;
    final T selected;
    final ValueChanged<T> onSelected;

    @override
    Widget build(BuildContext context) {
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text(label),
                    const SizedBox(height: 8),
                    SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<T>(
                            showSelectedIcon: false,
                            segments: [
                                for (final MapEntry(:key, :value) in choices.entries)
                                    ButtonSegment(value: key, label: Text(value)),
                            ],
                            selected: {selected},
                            onSelectionChanged: (values) => onSelected(values.single),
                        ),
                    ),
                ],
            ),
        );
    }
}

final class _AppearanceSection extends ConsumerWidget {
    const _AppearanceSection();

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final l10n = context.l10n;
        final preferences = ref.watch(currentPreferencesProvider);
        final controller = ref.read(appPreferencesProvider.notifier);

        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                _SectionTitle(l10n.sectionAppearance),
                _ChoiceRow<ThemeMode>(
                    key: const Key('theme-choice'),
                    label: l10n.theme,
                    choices: {
                        ThemeMode.system: l10n.themeSystem,
                        ThemeMode.light: l10n.themeLight,
                        ThemeMode.dark: l10n.themeDark,
                    },
                    selected: preferences.themeMode,
                    onSelected: (mode) => controller.change((current) => current.copyWith(themeMode: mode)),
                ),
                _ChoiceRow<AppLanguage>(
                    key: const Key('language-choice'),
                    label: l10n.language,
                    choices: {
                        AppLanguage.system: l10n.languageSystem,
                        AppLanguage.french: l10n.languageFrench,
                        AppLanguage.english: l10n.languageEnglish,
                    },
                    selected: preferences.language,
                    onSelected: (language) => controller.change((current) => current.copyWith(language: language)),
                ),
            ],
        );
    }
}

final class _InGameSection extends ConsumerWidget {
    const _InGameSection();

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final l10n = context.l10n;
        final preferences = ref.watch(currentPreferencesProvider);
        final controller = ref.read(appPreferencesProvider.notifier);

        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                _SectionTitle(l10n.sectionInGame),
                SwitchListTile(
                    key: const Key('sound-enabled'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.gameSounds),
                    value: preferences.soundEnabled,
                    onChanged: (value) => controller.change((current) => current.copyWith(soundEnabled: value)),
                ),
                SwitchListTile(
                    key: const Key('music-enabled'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.gameMusic),
                    value: preferences.musicEnabled,
                    onChanged: (value) => controller.change((current) => current.copyWith(musicEnabled: value)),
                ),
                SwitchListTile(
                    key: const Key('show-ping'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.showPing),
                    value: preferences.showPing,
                    onChanged: (value) => controller.change((current) => current.copyWith(showPing: value)),
                ),
                SwitchListTile(
                    key: const Key('show-fps'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.showFps),
                    value: preferences.showFps,
                    onChanged: (value) => controller.change((current) => current.copyWith(showFps: value)),
                ),
                _ChoiceRow<HudSize>(
                    key: const Key('hud-size-choice'),
                    label: l10n.hudSize,
                    choices: {HudSize.small: l10n.hudSmall, HudSize.medium: l10n.hudMedium, HudSize.large: l10n.hudLarge},
                    selected: preferences.hudSize,
                    onSelected: (size) => controller.change((current) => current.copyWith(hudSize: size)),
                ),
            ],
        );
    }
}
