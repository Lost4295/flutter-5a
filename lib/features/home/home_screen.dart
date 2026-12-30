import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/gamepad_keyboard.dart';
import '../../app/gamepad_menus.dart';
import '../../l10n/l10n.dart';
import '../../network/connection/connection_status.dart';
import '../../network/state/lobby_controller.dart';
import '../../network/state/lobby_state.dart';
import '../../network/state/network_providers.dart';
import '../settings/settings_screen.dart';
import 'connection_banner.dart';

const int _roomCodeLength = 4;

final _upperCase = TextInputFormatter.withFunction(
    (_, value) => value.copyWith(text: value.text.toUpperCase()),
);

final class HomeScreen extends ConsumerStatefulWidget {
    const HomeScreen({super.key});

    @override
    ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

final class _HomeScreenState extends ConsumerState<HomeScreen> {
    final _formKey = GlobalKey<FormState>();
    final _codeController = TextEditingController();

    @override
    void dispose() {
        _codeController.dispose();
        super.dispose();
    }

    /// À la manette, le champ de texte est remplacé par un clavier à l'écran.
    Future<void> _pickCode() async {
        final code = await showGamepadKeyboard(
            context,
            GamepadKeyboard.code(
                title: context.l10n.roomCode,
                length: _roomCodeLength,
                initialText: _codeController.text,
            ),
        );
        if (code != null && mounted) {
            setState(() => _codeController.text = code);
            ref.read(lobbyProvider.notifier).joinRoom(code);
        }
    }

    void _join() {
        if (ref.read(gamepadInUseProvider) && normalizeRoomCode(_codeController.text) == null) {
            unawaited(_pickCode());
            return;
        }
        if (_formKey.currentState?.validate() ?? false) {
            ref.read(lobbyProvider.notifier).joinRoom(_codeController.text);
        }
    }

    void _openSettings() {
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    }

    @override
    Widget build(BuildContext context) {
        final connected = ref.watch(connectionStatusProvider) is Connected;
        final name = ref.watch(networkConfigProvider.select((config) => config.value?.identity.name));
        final gamepadInUse = ref.watch(gamepadInUseProvider);
        final textTheme = Theme.of(context).textTheme;

        return Scaffold(
            appBar: AppBar(
                title: Text(context.l10n.appTitle),
                actions: [
                    IconButton(onPressed: _openSettings, tooltip: context.l10n.settings, icon: const Icon(Icons.settings)),
                ],
            ),
            body: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: ListView(
                        padding: const EdgeInsets.all(24),
                        shrinkWrap: true,
                        children: [
                            const ConnectionBanner(),
                            const SizedBox(height: 16),
                            Text(context.l10n.playingAs, textAlign: TextAlign.center, style: textTheme.bodyMedium),
                            Text(name ?? '…', textAlign: TextAlign.center, style: textTheme.headlineSmall),
                            const SizedBox(height: 32),
                            FilledButton.icon(
                                onPressed: connected ? ref.read(lobbyProvider.notifier).createRoom : null,
                                icon: const Icon(Icons.add),
                                label: Text(context.l10n.createGame),
                            ),
                            const SizedBox(height: 32),
                            if (gamepadInUse)
                                Padding(
                                    padding: const EdgeInsets.only(bottom: 24),
                                    child: _CodeButton(code: _codeController.text, onPressed: _pickCode),
                                )
                            else
                                Form(
                                    key: _formKey,
                                    child: TextFormField(
                                        controller: _codeController,
                                        decoration: InputDecoration(
                                            labelText: context.l10n.roomCode,
                                            hintText: context.l10n.roomCodeHint,
                                            border: OutlineInputBorder(),
                                        ),
                                        textAlign: TextAlign.center,
                                        style: textTheme.headlineSmall?.copyWith(letterSpacing: 8),
                                        maxLength: _roomCodeLength,
                                        textCapitalization: TextCapitalization.characters,
                                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')), _upperCase],
                                        validator: (value) => normalizeRoomCode(value ?? '') == null ? context.l10n.roomCodeInvalid : null,
                                        onFieldSubmitted: (_) => _join(),
                                    ),
                                ),
                            OutlinedButton.icon(
                                onPressed: connected ? _join : null,
                                icon: const Icon(Icons.login),
                                label: Text(context.l10n.joinGame),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}

final class _CodeButton extends StatelessWidget {
    const _CodeButton({required this.code, required this.onPressed});

    final String code;
    final VoidCallback onPressed;

    @override
    Widget build(BuildContext context) {
        final textTheme = Theme.of(context).textTheme;
        return OutlinedButton(
            key: const Key('gamepad-code'),
            onPressed: onPressed,
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    children: [
                        Text(context.l10n.roomCode),
                        Text(code.isEmpty ? '----' : code, style: textTheme.headlineSmall?.copyWith(letterSpacing: 8)),
                    ],
                ),
            ),
        );
    }
}
