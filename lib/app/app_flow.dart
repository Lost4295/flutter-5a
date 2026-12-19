import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/home/home_screen.dart';
import '../features/network_game/network_game_screen.dart';
import '../features/room/room_screen.dart';
import '../network/connection/server_connection.dart';
import '../network/state/displayed_game_provider.dart';
import '../network/state/lobby_controller.dart';
import '../network/state/lobby_state.dart';
import '../network/state/network_providers.dart';
import '../l10n/l10n.dart';

const _homeKey = ValueKey('home');

final class AppFlow extends ConsumerStatefulWidget {
    const AppFlow({super.key});

    @override
    ConsumerState<AppFlow> createState() => _AppFlowState();
}

final class _AppFlowState extends ConsumerState<AppFlow> {
    final _navigatorKey = GlobalKey<NavigatorState>();
    late final AppLifecycleListener _lifecycle;

    @override
    void initState() {
        super.initState();
        _lifecycle = AppLifecycleListener(onResume: () => ref.read(lobbyProvider.notifier).resume());
        ref.listenManual<ServerConnection?>(
            serverConnectionProvider,
            (_, connection) => connection?.connect(),
            fireImmediately: true,
        );
    }

    @override
    void dispose() {
        _lifecycle.dispose();
        super.dispose();
    }

    void _onPageRemoved(Page<Object?> page) {
        final key = page.key;
        if (key is ValueKey<String> && key.value == 'room-${ref.read(lobbyProvider).room?.code}') {
            ref.read(lobbyProvider.notifier).leaveRoom();
        }
    }

    @override
    Widget build(BuildContext context) {
        ref.listen<LobbyNotice?>(lobbyProvider.select((state) => state.notice), (_, notice) {
            final message = notice == null ? null : context.l10n.notice(notice);
            if (message != null) {
                ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(message)));
                ref.read(lobbyProvider.notifier).clearNotice();
            }
        });

        final room = ref.watch(lobbyProvider.select((state) => state.room));
        final game = ref.watch(displayedGameProvider);

        return NavigatorPopHandler<Object?>(
            onPopWithResult: (_) => _navigatorKey.currentState?.maybePop(),
            child: Navigator(
                key: _navigatorKey,
                pages: [
                    const MaterialPage<void>(key: _homeKey, child: HomeScreen()),
                    if (room != null) MaterialPage<void>(key: ValueKey('room-${room.code}'), child: const RoomScreen()),
                    if (game != null) MaterialPage<void>(key: ObjectKey(game), child: NetworkGameScreen(session: game)),
                ],
                onDidRemovePage: _onPageRemoved,
            ),
        );
    }
}
