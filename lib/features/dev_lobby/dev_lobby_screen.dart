import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../network/connection/connection_status.dart';
import '../../network/connection/server_connection.dart';
import '../../network/game/game_session.dart';
import '../../network/settings/player_identity.dart';
import '../../network/state/game_session_provider.dart';
import '../../network/state/lobby_controller.dart';
import '../../network/state/lobby_state.dart';
import '../../network/state/network_providers.dart';
import '../network_game/network_game_screen.dart';

final class DevLobbyScreen extends ConsumerStatefulWidget {
    const DevLobbyScreen({super.key});

    @override
    ConsumerState<DevLobbyScreen> createState() => _DevLobbyScreenState();
}

final class _DevLobbyScreenState extends ConsumerState<DevLobbyScreen> {
    final _nameController = TextEditingController();
    final _serverController = TextEditingController();
    final _codeController = TextEditingController();

    @override
    void initState() {
        super.initState();
        ref.listenManual<ServerConnection?>(
            serverConnectionProvider,
            (_, connection) => connection?.connect(),
            fireImmediately: true,
        );
    }

    @override
    void dispose() {
        _nameController.dispose();
        _serverController.dispose();
        _codeController.dispose();
        super.dispose();
    }

    void _show(String message) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }

    Future<void> _saveName() async {
        final error = await ref.read(networkConfigProvider.notifier).setPlayerName(_nameController.text);
        _show(switch (error) {
            null => 'Pseudo enregistré, utilisé à la prochaine connexion',
            PlayerNameError.empty => 'Le pseudo est vide',
            PlayerNameError.tooLong => 'Le pseudo dépasse $maxPlayerNameLength caractères',
        });
    }

    Future<void> _saveServer() async {
        final saved = await ref.read(networkConfigProvider.notifier).setServerAddress(_serverController.text);
        _show(saved ? 'Serveur enregistré' : 'Adresse invalide');
    }

    void _openGame(GameSession session) {
        Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => NetworkGameScreen(session: session)),
        );
    }

    @override
    Widget build(BuildContext context) {
        ref.listen<GameSession?>(gameSessionProvider, (previous, session) {
            if (previous == null && session != null) {
                _openGame(session);
            }
        });
        ref.listen<LobbyNotice?>(lobbyProvider.select((state) => state.notice), (_, notice) {
            final message = switch (notice) {
                ServerRefused(:final code) => 'Refusé par le serveur : ${code.wireName}',
                RoomLost() => 'Le salon n\'existe plus',
                ConnectionLost(:final reason) => 'Connexion arrêtée : ${reason.name}',
                GameFinished() || null => null,
            };
            if (message != null) {
                _show(message);
                ref.read(lobbyProvider.notifier).clearNotice();
            }
        });

        final config = ref.watch(networkConfigProvider).value;
        final status = ref.watch(connectionStatusProvider);
        final latency = ref.watch(latencyProvider);
        final lobby = ref.watch(lobbyProvider);
        final controller = ref.read(lobbyProvider.notifier);

        return Scaffold(
            appBar: AppBar(title: const Text('Lobby de développement')),
            body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                    Text(
                        '${_describe(status)}${latency == null ? '' : ' · ${latency.inMilliseconds} ms'}',
                        key: const Key('connection-status'),
                    ),
                    if (config != null) Text('Je suis ${config.identity.name} sur ${config.serverUrl}'),
                    const SizedBox(height: 8),
                    Row(
                        children: [
                            Expanded(
                                child: TextField(
                                    controller: _nameController,
                                    decoration: const InputDecoration(labelText: 'Pseudo'),
                                ),
                            ),
                            TextButton(onPressed: _saveName, child: const Text('Enregistrer')),
                        ],
                    ),
                    Row(
                        children: [
                            Expanded(
                                child: TextField(
                                    controller: _serverController,
                                    decoration: const InputDecoration(labelText: 'Serveur (ex. 192.168.1.20:8080)'),
                                ),
                            ),
                            TextButton(onPressed: _saveServer, child: const Text('Enregistrer')),
                        ],
                    ),
                    const Divider(height: 32),
                    if (lobby.room == null) ...[
                        FilledButton(onPressed: controller.createRoom, child: const Text('Créer un salon')),
                        const SizedBox(height: 8),
                        Row(
                            children: [
                                Expanded(
                                    child: TextField(
                                        controller: _codeController,
                                        decoration: const InputDecoration(labelText: 'Code du salon'),
                                    ),
                                ),
                                TextButton(
                                    onPressed: () => controller.joinRoom(_codeController.text),
                                    child: const Text('Rejoindre'),
                                ),
                            ],
                        ),
                    ] else
                        _RoomPanel(lobby: lobby, controller: controller),
                ],
            ),
        );
    }

    static String _describe(ConnectionStatus status) {
        return switch (status) {
            Disconnected() => 'Déconnecté',
            Connecting() => 'Connexion…',
            Connected() => 'Connecté',
            WaitingToReconnect(:final delay) => 'Connexion perdue, nouvel essai dans ${delay.inMilliseconds} ms',
            ConnectionStopped(:final reason) => 'Connexion arrêtée (${reason.name})',
        };
    }
}

final class _RoomPanel extends StatelessWidget {
    const _RoomPanel({required this.lobby, required this.controller});

    final LobbyState lobby;
    final LobbyController controller;

    @override
    Widget build(BuildContext context) {
        final room = lobby.room!;
        final me = room.me;

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                Text('Salon ${room.code}', style: Theme.of(context).textTheme.headlineSmall),
                for (final player in room.players)
                    ListTile(
                        leading: CircleAvatar(child: Text('${player.slot + 1}')),
                        title: Text(player.name),
                        subtitle: Text(
                            [
                                if (player.slot == room.yourSlot) 'vous',
                                if (player.slot == room.hostSlot) 'hôte',
                                if (player.ready) 'prêt',
                                if (!player.connected) 'hors ligne',
                            ].join(' · '),
                        ),
                    ),
                const SizedBox(height: 8),
                if (room.isHost)
                    FilledButton(
                        onPressed: lobby.canStart ? controller.startGame : null,
                        child: const Text('Lancer la partie'),
                    )
                else
                    FilledButton(
                        onPressed: () => controller.setReady(!(me?.ready ?? false)),
                        child: Text(me?.ready ?? false ? 'Je ne suis plus prêt' : 'Je suis prêt'),
                    ),
                TextButton(onPressed: controller.leaveRoom, child: const Text('Quitter le salon')),
            ],
        );
    }
}
