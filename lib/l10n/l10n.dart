import 'package:flutter/widgets.dart';

import '../network/connection/connection_status.dart';
import '../network/protocol/protocol.dart';
import '../network/settings/player_identity.dart';
import '../network/state/lobby_state.dart';
import 'app_localizations.dart';

export 'app_localizations.dart';

extension L10nContext on BuildContext {
    AppLocalizations get l10n => AppLocalizations.of(this);
}

extension AppTexts on AppLocalizations {
    String playerLabel(int slot) => playerNumber(slot + 1);

    String role({required bool isHost, required int slot}) => isHost ? hostRole(slot + 1) : guestRole(slot + 1);

    String pingLabel(Duration? latency) => latency == null ? pingUnknown : ping(latency.inMilliseconds);

    String playerNameError(PlayerNameError error) {
        return switch (error) {
            PlayerNameError.empty => playerNameEmpty,
            PlayerNameError.tooLong => playerNameTooLong(maxPlayerNameLength),
        };
    }

    String connectionStatus(ConnectionStatus status) {
        return switch (status) {
            Disconnected() => statusDisconnected,
            Connecting() => statusConnecting,
            Connected() => statusConnected,
            WaitingToReconnect(:final delay) => statusWaitingToReconnect(delay.inMilliseconds / 1000),
            ConnectionStopped(reason: StopReason.unreachable) => statusUnreachable,
            ConnectionStopped(reason: StopReason.replaced) => statusReplaced,
            ConnectionStopped(reason: StopReason.protocolMismatch) => statusProtocolMismatch,
        };
    }

    String serverError(ServerErrorCode code) {
        return switch (code) {
            ServerErrorCode.roomNotFound => errorRoomNotFound,
            ServerErrorCode.roomFull => errorRoomFull,
            ServerErrorCode.gameInProgress => errorGameInProgress,
            ServerErrorCode.notHost => errorNotHost,
            ServerErrorCode.notEnoughPlayers => needMorePlayers,
            ServerErrorCode.notReady => errorNotReady,
            ServerErrorCode.roomClosed => errorRoomClosed,
            ServerErrorCode.protocolMismatch => statusProtocolMismatch,
            ServerErrorCode.unknown => errorUnknown,
        };
    }

    String? notice(LobbyNotice notice) {
        return switch (notice) {
            ServerRefused(:final code) => serverError(code),
            RoomLost() => roomLost,
            ConnectionLost(:final reason) => connectionStatus(ConnectionStopped(reason)),
            GameNotResumed() => gameNotResumed,
            GameEndedWhileAway() => null,
            GameFinished() => null,
        };
    }
}
