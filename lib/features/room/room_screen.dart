import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/gamepad_menus.dart';
import '../../app/player_colors.dart';
import '../../l10n/l10n.dart';
import '../../network/protocol/protocol.dart';
import '../../network/state/lobby_controller.dart';
import '../home/connection_banner.dart';

const int _maxPlayers = 4;

final class RoomScreen extends ConsumerWidget {
    const RoomScreen({super.key});

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final lobby = ref.watch(lobbyProvider);
        final room = lobby.room;
        if (room == null) {
            return const Scaffold();
        }
        final controller = ref.read(lobbyProvider.notifier);

        return Scaffold(
            appBar: AppBar(title: Text('${context.l10n.room} ${room.code}')),
            body: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                            const ConnectionBanner(),
                            _CodeCard(code: room.code),
                            const SizedBox(height: 8),
                            for (var slot = 0; slot < _maxPlayers; slot++) _PlayerTile(room: room, slot: slot),
                            const SizedBox(height: 16),
                            Text(_hint(context.l10n, room), textAlign: TextAlign.center, key: const Key('room-hint')),
                            const SizedBox(height: 8),
                            if (room.isHost)
                                FilledButton.icon(
                                    onPressed: lobby.canStart ? controller.startGame : null,
                                    icon: const Icon(Icons.play_arrow),
                                    label: Text(context.l10n.startGame),
                                )
                            else
                                FilledButton.tonalIcon(
                                    onPressed: () => controller.setReady(!(room.me?.ready ?? false)),
                                    icon: Icon(room.me?.ready ?? false ? Icons.close : Icons.check),
                                    label: Text(room.me?.ready ?? false ? context.l10n.imNotReady : context.l10n.imReady),
                                ),
                            const SizedBox(height: 8),
                            TextButton(onPressed: controller.leaveRoom, child: Text(context.l10n.leaveRoom)),
                        ],
                    ),
                ),
            ),
        );
    }

    static String _hint(AppLocalizations l10n, RoomState room) {
        if (room.isHost) {
            if (room.players.length < 2) {
                return l10n.needMorePlayers;
            }
            return room.everyGuestReady ? l10n.everyoneReady : l10n.waitingForReady;
        }
        return room.me?.ready ?? false ? l10n.waitingForHost : l10n.tapWhenReady;
    }
}

final class _CodeCard extends StatelessWidget {
    const _CodeCard({required this.code});

    final String code;

    void _copy(BuildContext context) {
        Clipboard.setData(ClipboardData(text: code));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.codeCopied)));
    }

    @override
    Widget build(BuildContext context) {
        final textTheme = Theme.of(context).textTheme;
        return Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    children: [
                        Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                                SkippedByGamepad(
                                    child: SelectableText(code, style: textTheme.displaySmall?.copyWith(letterSpacing: 12)),
                                ),
                                IconButton(
                                    onPressed: () => _copy(context),
                                    tooltip: context.l10n.copyCode,
                                    icon: const Icon(Icons.copy),
                                ),
                            ],
                        ),
                        Text(context.l10n.shareCodeHint, style: textTheme.bodySmall),
                    ],
                ),
            ),
        );
    }
}

final class _PlayerTile extends StatelessWidget {
    const _PlayerTile({required this.room, required this.slot});

    final RoomState room;
    final int slot;

    @override
    Widget build(BuildContext context) {
        final player = room.playerAt(slot);
        final avatar = CircleAvatar(
            backgroundColor: player == null ? Colors.grey.shade400 : playerColor(slot),
            foregroundColor: Colors.white,
            child: Text('${slot + 1}'),
        );

        if (player == null) {
            return ListTile(
                leading: avatar,
                title: Text(context.l10n.freeSlot, style: TextStyle(color: Theme.of(context).disabledColor)),
            );
        }

        final isHost = player.slot == room.hostSlot;
        return ListTile(
            leading: avatar,
            title: Text(player.name),
            subtitle: Wrap(
                spacing: 6,
                children: [
                    if (player.slot == room.yourSlot) _Badge(context.l10n.you),
                    if (isHost) _Badge(context.l10n.host),
                    if (!isHost) _Badge(player.ready ? context.l10n.ready : context.l10n.notReadyYet, highlighted: player.ready),
                    if (!player.connected) _Badge(context.l10n.offline),
                ],
            ),
        );
    }
}

final class _Badge extends StatelessWidget {
    const _Badge(this.label, {this.highlighted = false});

    final String label;
    final bool highlighted;

    @override
    Widget build(BuildContext context) {
        final colors = Theme.of(context).colorScheme;
        return Chip(
            label: Text(label),
            visualDensity: VisualDensity.compact,
            backgroundColor: highlighted ? colors.primaryContainer : null,
        );
    }
}
