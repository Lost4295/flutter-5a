import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/strings.dart';
import '../../network/connection/connection_status.dart';
import '../../network/game/game_session.dart';
import '../../network/protocol/protocol.dart';
import '../../network/state/displayed_game_provider.dart';
import '../../network/state/game_session_provider.dart';
import '../../network/state/lobby_controller.dart';
import '../../network/state/lobby_state.dart';
import '../../network/state/network_providers.dart';
import 'game_wait.dart';
import 'keyboard_controls.dart';
import 'simple_game_painter.dart';

final class NetworkGameScreen extends ConsumerStatefulWidget {
    const NetworkGameScreen({super.key, required this.session});

    final GameSession session;

    @override
    ConsumerState<NetworkGameScreen> createState() => _NetworkGameScreenState();
}

final class _NetworkGameScreenState extends ConsumerState<NetworkGameScreen> with SingleTickerProviderStateMixin {
    late final Ticker _ticker;
    late final KeyboardControls _controls;
    final _frame = ValueNotifier<int>(0);
    final _ready = ValueNotifier<bool>(false);
    final _stalled = ValueNotifier<bool>(false);
    final _focusNode = FocusNode();
    Duration _lastElapsed = Duration.zero;

    GameSession get _session => widget.session;

    @override
    void initState() {
        super.initState();
        _controls = KeyboardControls(_session.sendCommand);
        _ready.value = _session.isReady;
        _stalled.value = _session.isWaiting;
        _ticker = createTicker(_onTick)..start();
    }

    void _onTick(Duration elapsed) {
        final delta = elapsed - _lastElapsed;
        _lastElapsed = elapsed;
        _session.advance(delta.inMicroseconds / Duration.microsecondsPerSecond);
        _ready.value = _session.isReady;
        _stalled.value = _session.isWaiting;
        _frame.value++;
    }

    @override
    void dispose() {
        _ticker.dispose();
        _frame.dispose();
        _ready.dispose();
        _stalled.dispose();
        _focusNode.dispose();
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
                title: const Text(Strings.quitGameTitle),
                content: const Text(Strings.quitGameMessage),
                actions: [
                    TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text(Strings.cancel)),
                    FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text(Strings.quit)),
                ],
            ),
        );
        if (quit ?? false) {
            _controls.releaseAll();
            ref.read(lobbyProvider.notifier).leaveRoom();
            _close();
        }
    }

    @override
    Widget build(BuildContext context) {
        final running = ref.watch(gameSessionProvider.select((session) => identical(session, _session)));
        final notice = ref.watch(lobbyProvider.select((state) => state.notice));
        final finished = !running || notice is GameFinished;

        return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
                if (!didPop) {
                    finished ? _close() : _confirmQuit();
                }
            },
            child: Focus(
                focusNode: _focusNode,
                autofocus: true,
                onKeyEvent: (_, event) => _controls.handle(event) ? KeyEventResult.handled : KeyEventResult.ignored,
                child: Scaffold(
                    backgroundColor: Colors.black,
                    body: Stack(
                        fit: StackFit.expand,
                        children: [
                            Positioned.fill(
                                child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _focusNode.requestFocus,
                                    child: CustomPaint(painter: SimpleGamePainter(session: _session, repaint: _frame)),
                                ),
                            ),
                            _WaitBanner(session: _session, ready: _ready, stalled: _stalled, finished: finished),
                            Positioned(
                                top: 8,
                                left: 8,
                                right: 8,
                                child: SafeArea(child: _Hud(session: _session, onQuit: _confirmQuit)),
                            ),
                            if (finished) _EndOverlay(notice: notice, onClose: _close),
                        ],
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
                        Strings.reconnecting,
                        session.isHost ? Strings.gamePausedForEveryone : null,
                    ),
                    GameWait.hostAway => (Strings.hostAway, Strings.hostAwayHint),
                    GameWait.waitingForHost => (Strings.waitingForFirstFrame, null),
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

final class _Hud extends ConsumerWidget {
    const _Hud({required this.session, required this.onQuit});

    final GameSession session;
    final VoidCallback onQuit;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final latency = ref.watch(latencyProvider);
        final offline = offlinePlayers(ref.watch(lobbyProvider.select((state) => state.room)));

        return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Expanded(
                    child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                            Chip(label: Text(Strings.role(isHost: session.isHost, slot: session.localPlayerId))),
                            Chip(label: Text(Strings.ping(latency))),
                            for (final player in offline)
                                Chip(
                                    avatar: const Icon(Icons.wifi_off, size: 18),
                                    label: Text(Strings.playerOffline(player.name)),
                                ),
                        ],
                    ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(onPressed: onQuit, icon: const Icon(Icons.logout), label: const Text(Strings.quit)),
            ],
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
            GameFinished(isDraw: true) => Strings.draw,
            GameFinished(youWon: true) => Strings.youWon,
            GameFinished(:final winnerSlot) => Strings.winnerIs(_nameOf(room, winnerSlot!)),
            GameEndedWhileAway() => Strings.gameEndedWhileAway,
            _ => Strings.gameInterrupted,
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
                                    child: Text(room == null ? Strings.backToHome : Strings.backToRoom),
                                ),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }

    static String _nameOf(RoomState? room, int slot) => room?.playerAt(slot)?.name ?? Strings.playerNumber(slot);
}
