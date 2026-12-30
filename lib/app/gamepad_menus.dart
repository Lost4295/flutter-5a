import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gamepads/gamepads.dart';
import 'package:material_ui/material_ui.dart';

import '../features/network_game/gamepad_controls.dart';
import '../game_engine/contracts/player_command.dart';

/// Vrai dès qu'une manette est utilisée, jusqu'à ce que l'écran soit touché.
final class GamepadInUse extends Notifier<bool> {
    @override
    bool build() => false;

    void change({required bool inUse}) => state = inUse;
}

final gamepadInUseProvider = NotifierProvider<GamepadInUse, bool>(GamepadInUse.new);

/// Rend tous les menus utilisables à la manette : croix ou stick pour changer
/// de bouton, A pour valider, B pour revenir en arrière.
///
/// S'appuie sur le focus de Flutter, comme la navigation au clavier : les
/// écrans n'ont rien à faire de particulier.
final class GamepadMenus extends ConsumerStatefulWidget {
    const GamepadMenus({super.key, required this.child});

    final Widget child;

    @override
    ConsumerState<GamepadMenus> createState() => _GamepadMenusState();
}

final class _GamepadMenusState extends ConsumerState<GamepadMenus> {
    static const _repeatDelay = Duration(milliseconds: 400);
    static const _repeatInterval = Duration(milliseconds: 110);

    late final GamepadControls _controls = GamepadControls(_onCommand);
    late final StreamSubscription<NormalizedGamepadEvent> _events;
    late final StreamSubscription<GamepadConnectionEvent> _disconnections;
    Timer? _repeat;
    bool _backHeld = false;

    @override
    void initState() {
        super.initState();
        _events = ref.read(gamepadEventsProvider).listen(_onEvent);
        _disconnections = ref.read(gamepadDisconnectionsProvider).listen((_) => _controls.releaseAll());
    }

    @override
    void dispose() {
        _repeat?.cancel();
        unawaited(_events.cancel());
        unawaited(_disconnections.cancel());
        super.dispose();
    }

    void _onEvent(NormalizedGamepadEvent event) {
        if (event.button != GamepadButton.b) {
            _controls.handle(event);
            return;
        }
        final pressed = event.value > 0.5;
        if (pressed && !_backHeld) {
            _markInUse();
            _goBack();
        }
        _backHeld = pressed;
    }

    void _onCommand(PlayerCommand command) {
        _repeat?.cancel();
        switch (command) {
            case PlaceBombCommand():
                _markInUse();
                _activate();
            case MoveCommand(:final direction?):
                _markInUse();
                _move(direction);
                _repeat = Timer(_repeatDelay, () {
                    _repeat = Timer.periodic(_repeatInterval, (_) => _move(direction));
                });
            case MoveCommand():
                break;
        }
    }

    void _markInUse() {
        if (!ref.read(gamepadInUseProvider)) {
            ref.read(gamepadInUseProvider.notifier).change(inUse: true);
            FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
        }
    }

    void _onTouch(PointerDownEvent event) {
        if (ref.read(gamepadInUseProvider)) {
            ref.read(gamepadInUseProvider.notifier).change(inUse: false);
            FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
        }
    }

    /// Élément sélectionné, ou `null` pendant une partie : la manette dirige
    /// alors le joueur et ne doit appuyer sur aucun bouton.
    FocusNode? get _selected {
        final node = FocusManager.instance.primaryFocus;
        final context = node?.context;
        if (context == null || !context.mounted) {
            return null;
        }
        final scope = context.getInheritedWidgetOfExactType<GamepadMenuScope>();
        return scope == null || scope.enabled ? node : null;
    }

    void _move(Direction direction) {
        final node = _selected;
        if (node != null && !_selectFirst(node)) {
            final intent = DirectionalFocusIntent(switch (direction) {
                Direction.up => TraversalDirection.up,
                Direction.down => TraversalDirection.down,
                Direction.left => TraversalDirection.left,
                Direction.right => TraversalDirection.right,
            }, ignoreTextFields: false);
            Actions.maybeInvoke(node.context!, intent);
        }
    }

    void _activate() {
        final node = _selected;
        if (node != null && !_selectFirst(node)) {
            Actions.maybeInvoke(node.context!, const ActivateIntent());
        }
    }

    void _goBack() {
        final context = _selected?.context;
        if (context != null) {
            unawaited(Navigator.maybeOf(context)?.maybePop());
        }
    }

    /// Sur un écran où rien n'est encore sélectionné, choisit le premier bouton,
    /// de préférence hors de la barre du haut.
    bool _selectFirst(FocusNode node) {
        FocusNode? first;
        for (final candidate in node.traversalDescendants) {
            final context = candidate.context;
            // Sélectionner un champ de texte ouvrirait le clavier de la tablette.
            if (context == null || context.findAncestorWidgetOfExactType<EditableText>() != null) {
                continue;
            }
            first ??= candidate;
            if (context.findAncestorWidgetOfExactType<AppBar>() == null) {
                first = candidate;
                break;
            }
        }
        first?.requestFocus();
        return first != null;
    }

    @override
    Widget build(BuildContext context) => Listener(onPointerDown: _onTouch, child: widget.child);
}

/// Suspend la navigation dans les menus pour les écrans qui lisent eux-mêmes la manette.
final class GamepadMenuScope extends InheritedWidget {
    const GamepadMenuScope({super.key, required this.enabled, required super.child});

    final bool enabled;

    @override
    bool updateShouldNotify(GamepadMenuScope oldWidget) => enabled != oldWidget.enabled;
}

/// Texte que l'on peut copier à la souris, mais sans intérêt à la manette.
final class SkippedByGamepad extends ConsumerWidget {
    const SkippedByGamepad({super.key, required this.child});

    final Widget child;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        return ExcludeFocus(excluding: ref.watch(gamepadInUseProvider), child: child);
    }
}

/// Entoure le bouton sélectionné, pour le repérer de loin sur un grand écran.
ThemeData withFocusRing(ThemeData theme) {
    final colors = theme.colorScheme;
    final highlight = colors.primary.withValues(alpha: 0.25);
    final ring = ButtonStyle(
        side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused) ? BorderSide(color: colors.onSurface, width: 3) : null,
        ),
    );
    return theme.copyWith(
        focusColor: highlight,
        filledButtonTheme: FilledButtonThemeData(style: ring),
        outlinedButtonTheme: OutlinedButtonThemeData(style: ring),
        textButtonTheme: TextButtonThemeData(style: ring),
        iconButtonTheme: IconButtonThemeData(style: ring),
        segmentedButtonTheme: SegmentedButtonThemeData(
            style: ButtonStyle(
                overlayColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.focused) ? colors.primary.withValues(alpha: 0.45) : null,
                ),
            ),
        ),
    );
}
