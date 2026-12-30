import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'gamepad_menus.dart';

/// Champ de texte qui devient un bouton quand on joue à la manette : le valider
/// ouvre un clavier à l'écran.
final class GamepadTextField extends ConsumerWidget {
    const GamepadTextField({
        super.key,
        required this.label,
        required this.controller,
        required this.onSubmitted,
        required this.child,
        this.maxLength,
    });

    final String label;
    final TextEditingController controller;
    final VoidCallback onSubmitted;
    final int? maxLength;

    /// Champ affiché tant qu'aucune manette n'est utilisée.
    final Widget child;

    Future<void> _edit(BuildContext context) async {
        final text = await showGamepadKeyboard(
            context,
            GamepadKeyboard(title: label, initialText: controller.text, maxLength: maxLength),
        );
        if (text != null && context.mounted) {
            controller.text = text;
            onSubmitted();
        }
    }

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        if (!ref.watch(gamepadInUseProvider)) {
            return child;
        }
        return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: OutlinedButton(
                onPressed: () => _edit(context),
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        children: [
                            Text(label),
                            ListenableBuilder(
                                listenable: controller,
                                builder: (context, _) => Text(controller.text, style: Theme.of(context).textTheme.titleLarge),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}

/// Renvoie le texte saisi, ou `null` si le joueur annule.
Future<String?> showGamepadKeyboard(BuildContext context, GamepadKeyboard keyboard) {
    return showDialog<String>(context: context, builder: (_) => keyboard);
}

/// Clavier dont chaque touche est un bouton : la croix passe de l'une à l'autre.
final class GamepadKeyboard extends StatefulWidget {
    const GamepadKeyboard({super.key, required this.title, this.initialText = '', this.maxLength}) : codeLength = null;

    /// Uniquement des majuscules, et validation possible une fois le code complet.
    const GamepadKeyboard.code({super.key, required this.title, required int length, this.initialText = ''})
        : codeLength = length,
          maxLength = length;

    final String title;
    final String initialText;
    final int? maxLength;
    final int? codeLength;

    @override
    State<GamepadKeyboard> createState() => _GamepadKeyboardState();
}

final class _GamepadKeyboardState extends State<GamepadKeyboard> {
    /// Rangées de même longueur, pour que haut et bas restent dans la colonne.
    static const _rows = ['1234567890', 'azertyuiop', 'qsdfghjklm', 'wxcvbn-_.:'];
    static const _codeRows = ['azertyuiop', 'qsdfghjklm'];
    static const _lastCodeRow = 'wxcvbn';
    static const _firstKey = 'a';

    final _confirmFocus = FocusNode();
    late String _text = widget.initialText;
    late bool _upperCase = _isCode;

    bool get _isCode => widget.codeLength != null;

    bool get _isComplete => !_isCode || _text.length == widget.codeLength;

    @override
    void dispose() {
        _confirmFocus.dispose();
        super.dispose();
    }

    void _type(String character) {
        final maxLength = widget.maxLength;
        if (maxLength == null || _text.characters.length < maxLength) {
            setState(() => _text += character);
            if (_isCode && _isComplete) {
                // La touche de validation n'est active qu'à l'image suivante.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                        _confirmFocus.requestFocus();
                    }
                });
            }
        }
    }

    void _confirm() => Navigator.of(context).pop(_text);

    void _erase() => setState(() => _text = _text.characters.skipLast(1).string);

    @override
    Widget build(BuildContext context) {
        final theme = Theme.of(context);
        return AlertDialog(
            scrollable: true,
            insetPadding: const EdgeInsets.all(12),
            contentPadding: const EdgeInsets.all(16),
            title: Text(widget.title, textAlign: TextAlign.center),
            content: SizedBox(
                width: 520,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                        Text('${_text}_', key: const Key('typed-text'), style: theme.textTheme.titleLarge),
                        const SizedBox(height: 12),
                        for (final row in _isCode ? _codeRows : _rows) Row(children: _characterKeys(row)),
                        Row(
                            children: [
                                if (_isCode)
                                    ..._characterKeys(_lastCodeRow)
                                else ...[
                                    _iconKey(
                                        'shift',
                                        _upperCase ? Icons.keyboard_capslock : Icons.keyboard_arrow_up,
                                        () => setState(() => _upperCase = !_upperCase),
                                    ),
                                    _key('/', const Text('/'), () => _type('/'), flex: 2),
                                    _iconKey('space', Icons.space_bar, () => _type(' ')),
                                ],
                                _iconKey('erase', Icons.backspace_outlined, _erase),
                                _iconKey(
                                    'confirm',
                                    Icons.check,
                                    _isComplete ? _confirm : null,
                                    focusNode: _confirmFocus,
                                ),
                            ],
                        ),
                    ],
                ),
            ),
            actions: [
                TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.l10n.cancel)),
            ],
        );
    }

    List<Widget> _characterKeys(String row) {
        return [for (final character in row.characters) _characterKey(character)];
    }

    Widget _characterKey(String character) {
        final shown = _upperCase ? character.toUpperCase() : character;
        return _key(character, Text(shown), () => _type(shown));
    }

    Widget _iconKey(String name, IconData icon, VoidCallback? onPressed, {FocusNode? focusNode}) {
        return _key(name, Icon(icon, size: 20), onPressed, flex: 2, focusNode: focusNode);
    }

    Widget _key(String name, Widget child, VoidCallback? onPressed, {int flex = 1, FocusNode? focusNode}) {
        return Expanded(
            flex: flex,
            child: Padding(
                padding: const EdgeInsets.all(2),
                child: TextButton(
                    key: Key('key-$name'),
                    focusNode: focusNode,
                    autofocus: name == _firstKey,
                    style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    onPressed: onPressed,
                    child: child,
                ),
            ),
        );
    }
}
