import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/player_colors.dart';
import '../../app/strings.dart';
import '../../network/protocol/protocol.dart';
import '../../network/state/lobby_controller.dart';
import '../../network/state/lobby_state.dart';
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
            appBar: AppBar(title: Text('${Strings.room} ${room.code}')),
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
                            Text(_hint(lobby, room), textAlign: TextAlign.center, key: const Key('room-hint')),
                            const SizedBox(height: 8),
                            if (room.isHost)
                                FilledButton.icon(
                                    onPressed: lobby.canStart ? controller.startGame : null,
                                    icon: const Icon(Icons.play_arrow),
                                    label: const Text(Strings.startGame),
                                )
                            else
                                FilledButton.tonalIcon(
                                    onPressed: () => controller.setReady(!(room.me?.ready ?? false)),
                                    icon: Icon(room.me?.ready ?? false ? Icons.close : Icons.check),
                                    label: Text(room.me?.ready ?? false ? Strings.imNotReady : Strings.imReady),
                                ),
                            const SizedBox(height: 8),
                            TextButton(onPressed: controller.leaveRoom, child: const Text(Strings.leaveRoom)),
                        ],
                    ),
                ),
            ),
        );
    }

    static String _hint(LobbyState lobby, RoomState room) {
        if (room.isHost) {
            if (room.players.length < 2) {
                return Strings.needMorePlayers;
            }
            return room.everyGuestReady ? Strings.everyoneReady : Strings.waitingForReady;
        }
        return room.me?.ready ?? false ? Strings.waitingForHost : Strings.tapWhenReady;
    }
}

final class _CodeCard extends StatelessWidget {
    const _CodeCard({required this.code});

    final String code;

    void _copy(BuildContext context) {
        Clipboard.setData(ClipboardData(text: code));
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(Strings.codeCopied)));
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
                                SelectableText(code, style: textTheme.displaySmall?.copyWith(letterSpacing: 12)),
                                IconButton(
                                    onPressed: () => _copy(context),
                                    tooltip: Strings.copyCode,
                                    icon: const Icon(Icons.copy),
                                ),
                            ],
                        ),
                        Text(Strings.shareCodeHint, style: textTheme.bodySmall),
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
                title: Text(Strings.freeSlot, style: TextStyle(color: Theme.of(context).disabledColor)),
            );
        }

        final isHost = player.slot == room.hostSlot;
        return ListTile(
            leading: avatar,
            title: Text(player.name),
            subtitle: Wrap(
                spacing: 6,
                children: [
                    if (player.slot == room.yourSlot) const _Badge(Strings.you),
                    if (isHost) const _Badge(Strings.host),
                    if (!isHost) _Badge(player.ready ? Strings.ready : Strings.notReadyYet, highlighted: player.ready),
                    if (!player.connected) const _Badge(Strings.offline),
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
