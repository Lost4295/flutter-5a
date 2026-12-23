import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../network/connection/connection_status.dart';
import '../../network/state/lobby_controller.dart';
import '../../network/state/network_providers.dart';

final class ConnectionBanner extends ConsumerWidget {
    const ConnectionBanner({super.key});

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final status = ref.watch(connectionStatusProvider);
        if (status is Connected) {
            return const SizedBox.shrink();
        }

        final colors = Theme.of(context).colorScheme;
        final canRetry = status is Disconnected || status is ConnectionStopped;
        final isError = status is ConnectionStopped || status is WaitingToReconnect;

        return Card(
            color: isError ? colors.errorContainer : colors.secondaryContainer,
            child: ListTile(
                leading: canRetry
                    ? Icon(Icons.cloud_off, color: colors.onErrorContainer)
                    : const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3)),
                title: Text(context.l10n.connectionStatus(status), key: const Key('connection-status')),
                trailing: canRetry
                    ? TextButton(
                          onPressed: ref.read(lobbyProvider.notifier).connect,
                          child: Text(context.l10n.retry),
                      )
                    : null,
            ),
        );
    }
}
