import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/player_colors.dart';
import '../../../app/preferences/preferences_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../network/game/game_session.dart';
import '../../../network/state/network_providers.dart';
import 'hud_state.dart';

final class HudScale extends ConsumerWidget {
    const HudScale({super.key, required this.child});

    final Widget child;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final scale = ref.watch(currentPreferencesProvider.select((preferences) => preferences.hudSize.scale));
        final media = MediaQuery.of(context);
        return MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(media.textScaler.scale(14) / 14 * scale)),
            child: IconTheme.merge(data: IconThemeData(size: 18 * scale), child: child),
        );
    }
}

final class GameTopBar extends ConsumerWidget {
    const GameTopBar({
        super.key,
        required this.session,
        required this.hud,
        required this.fps,
        required this.onVolume,
        required this.onQuit,
        required this.paused,
        required this.onTogglePause,
    });

    final GameSession session;
    final ValueListenable<HudState> hud;
    final ValueListenable<int> fps;
    final VoidCallback onVolume;
    final VoidCallback onQuit;
    final ValueListenable<bool> paused;
    final VoidCallback onTogglePause;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final l10n = context.l10n;
        final showPing = ref.watch(currentPreferencesProvider.select((preferences) => preferences.showPing));
        final showFps = ref.watch(currentPreferencesProvider.select((preferences) => preferences.showFps));
        final latency = showPing ? ref.watch(latencyProvider) : null;

        return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Expanded(
                    child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                            Tooltip(
                                message: l10n.elapsedTooltip,
                                child: Chip(
                                    key: const Key('hud-elapsed'),
                                    avatar: const Icon(Icons.timer_outlined),
                                    label: ValueListenableBuilder<HudState>(
                                        valueListenable: hud,
                                        builder: (context, state, _) => Text(formatElapsed(state.elapsedSeconds)),
                                    ),
                                ),
                            ),
                            Chip(label: Text(l10n.role(isHost: session.isHost, slot: session.localPlayerId))),
                            if (showPing) Chip(key: const Key('hud-ping'), label: Text(l10n.pingLabel(latency))),
                            if (showFps)
                                Chip(
                                    key: const Key('hud-fps'),
                                    label: ValueListenableBuilder<int>(
                                        valueListenable: fps,
                                        builder: (context, value, _) => Text(l10n.fps(value)),
                                    ),
                                ),
                        ],
                    ),
                ),
                if (session.isHost) ...[
                    const SizedBox(width: 8),
                    ValueListenableBuilder<bool>(
                        valueListenable: paused,
                        builder: (context, isPaused, _) => IconButton.filledTonal(
                            key: const Key('hud-pause'),
                            onPressed: onTogglePause,
                            tooltip: isPaused ? l10n.resume : l10n.pause,
                            icon: Icon(isPaused ? Icons.play_arrow : Icons.pause),
                        ),
                    ),
                ],
                const SizedBox(width: 8),
                IconButton.filledTonal(onPressed: onVolume, tooltip: l10n.volume, icon: const Icon(Icons.volume_up)),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(onPressed: onQuit, icon: const Icon(Icons.logout), label: Text(l10n.quit)),
            ],
        );
    }
}

final class PlayerPanels extends StatelessWidget {
    const PlayerPanels({super.key, required this.hud, required this.direction});

    final ValueListenable<HudState> hud;
    final Axis direction;

    @override
    Widget build(BuildContext context) {
        return ValueListenableBuilder<HudState>(
            valueListenable: hud,
            builder: (context, state, _) {
                final panels = [for (final player in state.players) PlayerPanel(player: player)];
                return SingleChildScrollView(
                    scrollDirection: direction,
                    child: Flex(
                        direction: direction,
                        crossAxisAlignment: direction == Axis.vertical ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: panels,
                    ),
                );
            },
        );
    }
}

final class PlayerPanel extends StatelessWidget {
    const PlayerPanel({super.key, required this.player});

    final HudPlayer player;

    @override
    Widget build(BuildContext context) {
        final l10n = context.l10n;
        final theme = Theme.of(context);
        final name = player.name ?? l10n.playerLabel(player.id);
        final speed = NumberFormat.decimalPatternDigits(
            locale: Localizations.localeOf(context).toString(),
            decimalDigits: 1,
        ).format(player.speed);
        final status = !player.isAlive
            ? l10n.eliminated
            : !player.isOnline
            ? l10n.offline
            : null;

        return Opacity(
            opacity: player.isAlive ? 1 : 0.55,
            child: Card(
                key: Key('hud-player-${player.id}'),
                margin: const EdgeInsets.all(4),
                shape: player.isLocal
                    ? RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: playerColor(player.id), width: 2),
                      )
                    : null,
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                    Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(color: playerColor(player.id), shape: BoxShape.circle),
                                    ),
                                    const SizedBox(width: 6),
                                    ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 140),
                                        child: Text(
                                            player.isLocal ? '$name (${l10n.you})' : name,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelLarge?.copyWith(
                                                fontWeight: player.isLocal ? FontWeight.bold : null,
                                                decoration: player.isAlive ? null : TextDecoration.lineThrough,
                                            ),
                                        ),
                                    ),
                                    if (status != null) ...[
                                        const SizedBox(width: 6),
                                        Icon(player.isAlive ? Icons.wifi_off : Icons.close, color: theme.colorScheme.error),
                                        const SizedBox(width: 2),
                                        Text(status, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.error)),
                                    ],
                                ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                                runSpacing: 4,
                                children: [
                                    _Stat(
                                        key: const Key('stat-health'),
                                        icon: Icons.favorite,
                                        value: '${player.health}',
                                        tooltip: l10n.healthTooltip,
                                    ),
                                    _Stat(
                                        key: const Key('stat-bombs'),
                                        icon: Icons.brightness_1,
                                        value: '${player.bombsLeft}/${player.bombCapacity}',
                                        tooltip: l10n.bombsTooltip,
                                    ),
                                    _Stat(
                                        key: const Key('stat-range'),
                                        icon: Icons.local_fire_department,
                                        value: '${player.explosionRange}',
                                        tooltip: l10n.rangeTooltip,
                                    ),
                                    _Stat(
                                        key: const Key('stat-speed'),
                                        icon: Icons.bolt,
                                        value: speed,
                                        tooltip: l10n.speedTooltip,
                                    ),
                                ],
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}

final class _Stat extends StatelessWidget {
    const _Stat({super.key, required this.icon, required this.value, required this.tooltip});

    final IconData icon;
    final String value;
    final String tooltip;

    @override
    Widget build(BuildContext context) {
        return Tooltip(
            message: tooltip,
            child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [Icon(icon), const SizedBox(width: 3), Text(value)],
                ),
            ),
        );
    }
}
