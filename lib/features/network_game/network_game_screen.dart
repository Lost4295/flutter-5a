import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gamepads/gamepads.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/gamepad_menus.dart';
import '../../app/player_colors.dart';
import '../../app/preferences/app_preferences.dart';
import '../../app/preferences/preferences_provider.dart';
import '../../game_engine/contracts/game_event.dart';
import '../../game_engine/rendering/board_renderer.dart';
import '../../game_engine/rendering/sprite_atlas.dart';
import '../../l10n/l10n.dart';
import '../../network/connection/connection_status.dart';
import '../../network/game/game_session.dart';
import '../../network/protocol/protocol.dart';
import '../../network/state/displayed_game_provider.dart';
import '../../network/state/game_session_provider.dart';
import '../../network/state/lobby_controller.dart';
import '../../network/state/lobby_state.dart';
import '../../network/state/network_providers.dart';
import '../settings/audio_settings.dart';
import 'audio/game_sound.dart';
import 'audio/game_sound_effects.dart';
import 'audio/sound_player.dart';
import 'board_painter.dart';
import 'game_haptics.dart';
import 'game_wait.dart';
import 'gamepad_controls.dart';
import 'hud/hud_state.dart';
import 'hud/hud_widgets.dart';
import 'keyboard_controls.dart';
import 'touch_controls.dart';

final class NetworkGameScreen extends ConsumerStatefulWidget {
    const NetworkGameScreen({super.key, required this.session});

    final GameSession session;

    @override
    ConsumerState<NetworkGameScreen> createState() => _NetworkGameScreenState();
}

final class _NetworkGameScreenState extends ConsumerState<NetworkGameScreen> with SingleTickerProviderStateMixin {
    late final Ticker _ticker;
    late final KeyboardControls _controls;
    late final GamepadControls _gamepad;
    late final StreamSubscription<NormalizedGamepadEvent> _gamepadEvents;
    late final StreamSubscription<GamepadConnectionEvent> _gamepadDisconnections;
    late final StreamSubscription<GameEvent> _events;
    late final GameSoundEffects _sounds;
    late final SoundPlayer _soundPlayer;
    late final AppLifecycleListener _lifecycle;
    bool _gameFinished = false;
    final _frame = ValueNotifier<int>(0);
    final _ready = ValueNotifier<bool>(false);
    final _stalled = ValueNotifier<bool>(false);
    final _hud = ValueNotifier<HudState>(HudState.empty);
    final _fps = ValueNotifier<int>(0);
    final _frameRate = FrameRateCounter();
    final _renderer = BoardRenderer();
    final _focusNode = FocusNode();
    Duration _lastElapsed = Duration.zero;

    GameSession get _session => widget.session;

    @override
    void initState() {
        super.initState();
        _controls = KeyboardControls(_session.sendCommand);
        _gamepad = GamepadControls(_session.sendCommand);
        _gamepadEvents = ref.read(gamepadEventsProvider).listen(_onGamepad);
        _gamepadDisconnections = ref.read(gamepadDisconnectionsProvider).listen((_) => _gamepad.releaseAll());
        _soundPlayer = ref.read(soundPlayerProvider);
        _lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _startMusic);
        _startMusic();
        _sounds = GameSoundEffects(localPlayerId: _session.localPlayerId, play: _play);
        _events = _session.events.listen(_onEvent);
        _ready.value = _session.isReady;
        _stalled.value = _session.isWaiting;
        _ticker = createTicker(_onTick)..start();
        unawaited(_loadSprites());
    }

    /// Start propose de quitter et Select de régler le son ; tant qu'une fenêtre
    /// est affichée, la manette choisit un bouton et ne dirige plus le joueur.
    void _onGamepad(NormalizedGamepadEvent event) {
        final playing = identical(ref.read(gameSessionProvider), _session) && (ModalRoute.of(context)?.isCurrent ?? true);
        if (!playing) {
            return;
        }
        final pressed = event.value > 0.5;
        switch (event.button) {
            case GamepadButton.start:
                if (pressed) {
                    _gamepad.releaseAll();
                    unawaited(_confirmQuit());
                }
            case GamepadButton.back:
                if (pressed) {
                    unawaited(_showVolume());
                }
            default:
                _gamepad.handle(event);
        }
    }

    void _onHide() {
        _soundPlayer.stopMusic();
        _gamepad.releaseAll();
    }

    void _play(GameSound sound) {
        if (!mounted) {
            return;
        }
        final preferences = ref.read(currentPreferencesProvider);
        if (preferences.soundEnabled) {
            _soundPlayer.play(sound, volume: preferences.soundVolume / AppPreferences.maxVolume);
        }
    }

    void _startMusic() {
        final preferences = ref.read(currentPreferencesProvider);
        _soundPlayer.setMusicVolume(preferences.musicVolume / AppPreferences.maxVolume);
        if (!_gameFinished && preferences.musicEnabled) {
            _soundPlayer.startMusic();
        }
    }

    void _onPreferences(AppPreferences? previous, AppPreferences next) {
        _soundPlayer.setMusicVolume(next.musicVolume / AppPreferences.maxVolume);
        if (previous?.musicEnabled != next.musicEnabled) {
            next.musicEnabled ? _startMusic() : _soundPlayer.stopMusic();
        }
    }

    /// La partie continue derrière : elle est commune à tous les joueurs.
    Future<void> _showVolume() {
        _gamepad.releaseAll();
        return showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
                scrollable: true,
                title: Text(context.l10n.volume),
                content: const SizedBox(width: 420, child: AudioSettings()),
                actions: [
                    TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.l10n.close)),
                ],
            ),
        );
    }

    void _onEvent(GameEvent event) {
        _sounds.onEvent(event);
        playHaptics(event, localPlayerId: _session.localPlayerId);
        if (event case BonusCollected(:final playerId, :final kind)) {
            _renderer.showPickup(playerId, kind);
        }
    }

    Future<void> _loadSprites() async {
        final atlas = await SpriteAtlas.load(playerColors);
        if (mounted) {
            _renderer.atlas = atlas;
        } else {
            atlas.dispose();
        }
    }

    void _onTick(Duration elapsed) {
        final delta = (elapsed - _lastElapsed).inMicroseconds / Duration.microsecondsPerSecond;
        _lastElapsed = elapsed;
        _session.advance(delta);
        _ready.value = _session.isReady;
        _stalled.value = _session.isWaiting;
        if (_session.isReady) {
            _renderer.update(
                renderViewOf(_session),
                localPlayerId: _session.localPlayerId,
                dt: min(delta, maxFrameTime),
            );
            _sounds.onFrame(_session.view);
            _hud.value = HudState.from(
                _session.view,
                localPlayerId: _session.localPlayerId,
                room: ref.read(lobbyProvider).room,
            );
        }
        final rate = _frameRate.addFrame(elapsed);
        if (rate != null) {
            _fps.value = rate;
        }
        _frame.value++;
    }

    @override
    void dispose() {
        _ticker.dispose();
        _lifecycle.dispose();
        _soundPlayer.stopMusic();
        unawaited(_events.cancel());
        unawaited(_gamepadEvents.cancel());
        unawaited(_gamepadDisconnections.cancel());
        _frame.dispose();
        _ready.dispose();
        _stalled.dispose();
        _hud.dispose();
        _fps.dispose();
        _focusNode.dispose();
        _renderer.dispose();
        super.dispose();
    }

    void _close() {
        ref.read(lobbyProvider.notifier).clearNotice();
        ref.read(displayedGameProvider.notifier).close();
    }

    Future<void> _confirmQuit() async {
        final quit = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
                title: Text(context.l10n.quitGameTitle),
                content: Text(context.l10n.quitGameMessage),
                actions: [
                    TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(context.l10n.cancel)),
                    FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(context.l10n.quit)),
                ],
            ),
        );
        if (quit ?? false) {
            _controls.releaseAll();
            _gamepad.releaseAll();
            ref.read(lobbyProvider.notifier).leaveRoom();
            _close();
        }
    }

    Widget _layout(BoxConstraints constraints, bool finished) {
        final wide = constraints.maxWidth >= 720 && constraints.maxWidth > constraints.maxHeight;
        final touch = usesTouchControls && !finished;
        final board = Stack(
            fit: StackFit.expand,
            children: [
                GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _focusNode.requestFocus,
                    child: RepaintBoundary(
                        child: CustomPaint(
                            painter: BoardPainter(session: _session, renderer: _renderer, repaint: _frame),
                        ),
                    ),
                ),
                _WaitBanner(session: _session, ready: _ready, stalled: _stalled, finished: finished),
                if (touch && wide)
                    Positioned(left: 0, right: 0, bottom: 0, child: TouchControls(onCommand: _session.sendCommand)),
            ],
        );

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                Padding(
                    padding: const EdgeInsets.all(8),
                    child: GameTopBar(session: _session, hud: _hud, fps: _fps, onVolume: _showVolume, onQuit: _confirmQuit),
                ),
                if (!wide) PlayerPanels(key: const Key('hud-panels'), hud: _hud, direction: Axis.horizontal),
                Expanded(
                    child: wide
                        ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                  SizedBox(
                                      width: 250,
                                      child: PlayerPanels(
                                          key: const Key('hud-panels'),
                                          hud: _hud,
                                          direction: Axis.vertical,
                                      ),
                                  ),
                                  Expanded(child: board),
                              ],
                          )
                        : board,
                ),
                if (touch && !wide) TouchControls(onCommand: _session.sendCommand),
            ],
        );
    }

    @override
    Widget build(BuildContext context) {
        final running = ref.watch(gameSessionProvider.select((session) => identical(session, _session)));
        final notice = ref.watch(lobbyProvider.select((state) => state.notice));
        final finished = !running || notice is GameFinished;
        ref.listen(currentPreferencesProvider, _onPreferences);
        ref.listen(lobbyProvider.select((state) => state.notice), (_, notice) {
            if (notice is GameFinished) {
                _gameFinished = true;
                _soundPlayer.stopMusic();
                _play(notice.youWon ? GameSound.win : GameSound.lose);
            }
        });

        return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
                if (!didPop) {
                    finished ? _close() : _confirmQuit();
                }
            },
            child: GamepadMenuScope(
                enabled: finished,
                child: Focus(
                    focusNode: _focusNode,
                    autofocus: true,
                    onKeyEvent: (_, event) => _controls.handle(event) ? KeyEventResult.handled : KeyEventResult.ignored,
                    child: Scaffold(
                        backgroundColor: Colors.black,
                        body: Stack(
                            fit: StackFit.expand,
                            children: [
                                ExcludeFocus(
                                    excluding: finished,
                                    child: SafeArea(
                                        child: HudScale(
                                            child: LayoutBuilder(
                                                builder: (context, constraints) => _layout(constraints, finished),
                                            ),
                                        ),
                                    ),
                                ),
                                if (finished) _EndOverlay(notice: notice, onClose: _close),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }
}

final class _WaitBanner extends ConsumerWidget {
    const _WaitBanner({required this.session, required this.ready, required this.stalled, required this.finished});

    final GameSession session;
    final ValueListenable<bool> ready;
    final ValueListenable<bool> stalled;
    final bool finished;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final connected = ref.watch(connectionStatusProvider.select((status) => status is Connected));
        final room = ref.watch(lobbyProvider.select((state) => state.room));

        return ListenableBuilder(
            listenable: Listenable.merge([ready, stalled]),
            builder: (context, _) {
                final wait = gameWaitFor(
                    finished: finished,
                    connected: connected,
                    isHost: session.isHost,
                    ready: ready.value,
                    stalled: stalled.value,
                    room: room,
                );
                final (String title, String? hint) = switch (wait) {
                    GameWait.none => ('', null),
                    GameWait.reconnecting => (
                        context.l10n.reconnecting,
                        session.isHost ? context.l10n.gamePausedForEveryone : null,
                    ),
                    GameWait.hostAway => (context.l10n.hostAway, context.l10n.hostAwayHint),
                    GameWait.waitingForHost => (context.l10n.waitingForFirstFrame, null),
                };
                if (wait == GameWait.none) {
                    return const SizedBox.shrink();
                }
                return ColoredBox(
                    color: Colors.black38,
                    child: Center(
                        child: Card(
                            key: Key('wait-${wait.name}'),
                            child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                        const CircularProgressIndicator(),
                                        const SizedBox(height: 16),
                                        Text(title, style: Theme.of(context).textTheme.titleMedium),
                                        if (hint != null) ...[const SizedBox(height: 4), Text(hint)],
                                    ],
                                ),
                            ),
                        ),
                    ),
                );
            },
        );
    }
}

final class _EndOverlay extends ConsumerWidget {
    const _EndOverlay({required this.notice, required this.onClose});

    final LobbyNotice? notice;
    final VoidCallback onClose;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final room = ref.watch(lobbyProvider.select((state) => state.room));
        final title = switch (notice) {
            GameFinished(isDraw: true) => context.l10n.draw,
            GameFinished(youWon: true) => context.l10n.youWon,
            GameFinished(:final winnerSlot) => context.l10n.winnerIs(_nameOf(context.l10n, room, winnerSlot!)),
            GameEndedWhileAway() => context.l10n.gameEndedWhileAway,
            _ => context.l10n.gameInterrupted,
        };

        return ColoredBox(
            color: Colors.black54,
            child: Center(
                child: Card(
                    child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                                Text(title, style: Theme.of(context).textTheme.headlineMedium),
                                const SizedBox(height: 16),
                                FilledButton(
                                    onPressed: onClose,
                                    child: Text(room == null ? context.l10n.backToHome : context.l10n.backToRoom),
                                ),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }

    static String _nameOf(AppLocalizations l10n, RoomState? room, int slot) => room?.playerAt(slot)?.name ?? l10n.playerLabel(slot);
}
