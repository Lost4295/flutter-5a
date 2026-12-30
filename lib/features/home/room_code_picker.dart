import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';

const int _codeLength = 4;
const int _alphabetLength = 26;
final int _firstLetter = 'A'.codeUnitAt(0);

/// Demande le code d'une partie sans clavier : les flèches choisissent les
/// lettres. Renvoie `null` si le joueur annule.
Future<String?> showRoomCodePicker(BuildContext context, {String initialCode = ''}) {
    return showDialog<String>(context: context, builder: (_) => RoomCodePicker(initialCode: initialCode));
}

final class RoomCodePicker extends StatefulWidget {
    const RoomCodePicker({super.key, this.initialCode = ''});

    final String initialCode;

    @override
    State<RoomCodePicker> createState() => _RoomCodePickerState();
}

final class _RoomCodePickerState extends State<RoomCodePicker> {
    late final List<int> _letters = [
        for (var i = 0; i < _codeLength; i++)
            i < widget.initialCode.length ? widget.initialCode.codeUnitAt(i) - _firstLetter : 0,
    ];
    int _position = 0;

    void _move(TraversalDirection direction) {
        setState(() {
            switch (direction) {
                case TraversalDirection.up:
                    _letters[_position] = (_letters[_position] + 1) % _alphabetLength;
                case TraversalDirection.down:
                    _letters[_position] = (_letters[_position] - 1) % _alphabetLength;
                case TraversalDirection.left:
                    _position = (_position - 1).clamp(0, _codeLength - 1);
                case TraversalDirection.right:
                    _position = (_position + 1).clamp(0, _codeLength - 1);
            }
        });
    }

    /// Passe à la lettre suivante, et valide le code sur la dernière.
    void _confirm() {
        if (_position < _codeLength - 1) {
            setState(() => _position++);
        } else {
            Navigator.of(context).pop([for (var i = 0; i < _codeLength; i++) _letterAt(i)].join());
        }
    }

    String _letterAt(int position) => String.fromCharCode(_firstLetter + _letters[position]);

    @override
    Widget build(BuildContext context) {
        return AlertDialog(
            scrollable: true,
            title: Text(context.l10n.roomCode, textAlign: TextAlign.center),
            content: Actions(
                actions: {
                    DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
                        onInvoke: (intent) => _move(intent.direction),
                    ),
                    ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _confirm()),
                },
                child: Focus(
                    autofocus: true,
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                            Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                    for (var i = 0; i < _codeLength; i++)
                                        _LetterBox(key: Key('letter-$i'), letter: _letterAt(i), selected: i == _position),
                                ],
                            ),
                            const SizedBox(height: 16),
                            Text(context.l10n.roomCodePickerHelp, textAlign: TextAlign.center),
                        ],
                    ),
                ),
            ),
        );
    }
}

final class _LetterBox extends StatelessWidget {
    const _LetterBox({super.key, required this.letter, required this.selected});

    final String letter;
    final bool selected;

    @override
    Widget build(BuildContext context) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final arrowColor = selected ? colors.primary : Colors.transparent;
        return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
                children: [
                    Icon(Icons.keyboard_arrow_up, color: arrowColor),
                    Container(
                        width: 52,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: selected ? colors.primaryContainer : null,
                            border: Border.all(color: selected ? colors.primary : colors.outline, width: selected ? 3 : 1),
                            borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(letter, style: theme.textTheme.headlineMedium),
                    ),
                    Icon(Icons.keyboard_arrow_down, color: arrowColor),
                ],
            ),
        );
    }
}
