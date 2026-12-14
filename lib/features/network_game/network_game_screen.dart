import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../network/game/game_session.dart';
import '../../network/state/game_session_provider.dart';
import '../../network/state/lobby_controller.dart';
import '../../network/state/lobby_state.dart';
import '../../network/state/network_providers.dart';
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
    final _focusNode = FocusNode();
    Duration _lastElapsed = Duration.zero;

    GameSession get _session => widget.session;

    @override
    void initState() {
        super.initState();
        _controls = KeyboardControls(_session.sendCommand);
        _ticker = createTicker(_onTick)..start();
    }

    void _onTick(Duration elapsed) {
        final delta = elapsed - _lastElapsed;
        _lastElapsed = elapsed;
        _session.advance(delta.inMicroseconds / Duration.microsecondsPerSecond);
        _frame.value++;
    }

    @override
    void dispose() {
        _ticker.dispose();
        _frame.dispose();
        _focusNode.dispose();
        super.dispose();
    }

    void _backToLobby() {
        ref.read(lobbyProvider.notifier).clearNotice();
        Navigator.of(context).pop();
    }

    void _quit() {
        _controls.releaseAll();
        ref.read(lobbyProvider.notifier).leaveRoom();
        Navigator.of(context).pop();
    }

    @override
    Widget build(BuildContext context) {
        final sessionRunning = ref.watch(gameSessionProvider.select((session) => identical(session, _session)));
        final notice = ref.watch(lobbyProvider.select((state) => state.notice));

        return Focus(
            focusNode: _focusNode,
            autofocus: true,
            onKeyEvent: (_, event) => _controls.handle(event) ? KeyEventResult.handled : KeyEventResult.ignored,
            child: Scaffold(
                backgroundColor: Colors.black,
                body: Stack(
                    children: [
                        Positioned.fill(
                            child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _focusNode.requestFocus,
                                child: CustomPaint(painter: SimpleGamePainter(session: _session, repaint: _frame)),
                            ),
                        ),
                        Positioned(top: 8, left: 8, right: 8, child: _Hud(session: _session, onQuit: _quit)),
                        if (!sessionRunning || notice is GameFinished)
                            _EndOverlay(notice: notice, onBack: _backToLobby),
                    ],
                ),
            ),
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
        final role = session.isHost ? 'Hôte' : 'Invité';
        final ping = latency == null ? '-' : '${latency.inMilliseconds} ms';

        return Row(
            children: [
                Chip(label: Text('$role · joueur ${session.localPlayerId + 1}')),
                const SizedBox(width: 8),
                Chip(label: Text('Ping $ping')),
                const Spacer(),
                TextButton.icon(onPressed: onQuit, icon: const Icon(Icons.logout), label: const Text('Quitter')),
            ],
        );
    }
}

final class _EndOverlay extends StatelessWidget {
    const _EndOverlay({required this.notice, required this.onBack});

    final LobbyNotice? notice;
    final VoidCallback onBack;

    @override
    Widget build(BuildContext context) {
        final title = switch (notice) {
            GameFinished(isDraw: true) => 'Égalité',
            GameFinished(youWon: true) => 'Victoire !',
            GameFinished(:final winnerSlot) => 'Victoire du joueur ${winnerSlot! + 1}',
            _ => 'Partie interrompue',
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
                                FilledButton(onPressed: onBack, child: const Text('Retour au lobby')),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }
}
