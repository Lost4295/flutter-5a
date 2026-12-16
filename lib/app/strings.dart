import '../network/connection/connection_status.dart';
import '../network/protocol/protocol.dart';
import '../network/settings/player_identity.dart';
import '../network/state/lobby_state.dart';

abstract final class Strings {
    static const appTitle = 'Bomberman';

    static const createGame = 'Créer une partie';
    static const joinGame = 'Rejoindre';
    static const roomCode = 'Code de la partie';
    static const roomCodeHint = '4 lettres';
    static const roomCodeInvalid = 'Le code fait 4 lettres';
    static const settings = 'Paramètres';
    static const retry = 'Réessayer';
    static const playingAs = 'Vous jouez en tant que';

    static const room = 'Salon';
    static const copyCode = 'Copier le code';
    static const codeCopied = 'Code copié';
    static const shareCodeHint = 'Donnez ce code aux autres joueurs';
    static const you = 'vous';
    static const host = 'hôte';
    static const ready = 'prêt';
    static const offline = 'hors ligne';
    static const notReadyYet = 'pas prêt';
    static const imReady = 'Je suis prêt';
    static const imNotReady = 'Je ne suis plus prêt';
    static const startGame = 'Lancer la partie';
    static const leaveRoom = 'Quitter le salon';
    static const needMorePlayers = 'Il faut au moins 2 joueurs pour lancer';
    static const waitingForReady = 'En attente que tous les joueurs soient prêts';
    static const waitingForHost = 'En attente du lancement par l\'hôte';
    static const everyoneReady = 'Tout le monde est prêt';
    static const tapWhenReady = 'Indiquez quand vous êtes prêt';
    static const freeSlot = 'Place libre';

    static const quit = 'Quitter';
    static const quitGameTitle = 'Quitter la partie ?';
    static const quitGameMessage = 'Vous quitterez aussi le salon.';
    static const cancel = 'Annuler';
    static const waitingForFirstFrame = 'En attente de l\'hôte…';
    static const reconnecting = 'Connexion perdue, reconnexion…';
    static const gamePausedForEveryone = 'La partie est en pause pour tout le monde';
    static const hostAway = 'L\'hôte s\'est déconnecté';
    static const hostAwayHint = 'En attente de son retour…';
    static const draw = 'Égalité';
    static const youWon = 'Victoire !';
    static const gameInterrupted = 'Partie interrompue';
    static const backToRoom = 'Retour au salon';
    static const backToHome = 'Retour à l\'accueil';
    static const gameEndedWhileAway = 'Partie terminée pendant votre absence';
    static const gameNotResumed = 'Votre partie en cours n\'a pas pu reprendre après le redémarrage de l\'application';

    static const playerName = 'Pseudo';
    static const serverAddress = 'Adresse du serveur';
    static const serverAddressHint = 'ex. 192.168.1.20:8080 ou wss://…';
    static const save = 'Enregistrer';
    static const resetServer = 'Serveur par défaut';
    static const nameSaved = 'Pseudo enregistré';
    static const serverSaved = 'Serveur enregistré';
    static const serverInvalid = 'Adresse invalide : utilisez hôte:port, ws://, wss://, http:// ou https://';
    static const nameAppliesNextConnection = 'Le nouveau pseudo sera utilisé à la prochaine connexion.';

    static String playerNumber(int slot) => 'Joueur ${slot + 1}';

    static String winnerIs(String name) => 'Victoire de $name';

    static String playerOffline(String name) => '$name hors ligne';

    static String role({required bool isHost, required int slot}) {
        return '${isHost ? 'Hôte' : 'Invité'} · ${playerNumber(slot)}';
    }

    static String ping(Duration? latency) => latency == null ? 'Ping -' : 'Ping ${latency.inMilliseconds} ms';

    static String playerNameError(PlayerNameError error) {
        return switch (error) {
            PlayerNameError.empty => 'Le pseudo est vide',
            PlayerNameError.tooLong => 'Le pseudo dépasse $maxPlayerNameLength caractères',
        };
    }

    static String connectionStatus(ConnectionStatus status) {
        return switch (status) {
            Disconnected() => 'Déconnecté',
            Connecting() => 'Connexion au serveur…',
            Connected() => 'Connecté',
            WaitingToReconnect(:final delay) =>
                'Connexion perdue, nouvel essai dans ${(delay.inMilliseconds / 1000).toStringAsFixed(1)} s',
            ConnectionStopped(reason: StopReason.unreachable) => 'Serveur injoignable',
            ConnectionStopped(reason: StopReason.replaced) => 'Connexion reprise sur un autre appareil',
            ConnectionStopped(reason: StopReason.protocolMismatch) => 'Version de l\'application trop ancienne',
        };
    }

    static String serverError(ServerErrorCode code) {
        return switch (code) {
            ServerErrorCode.roomNotFound => 'Aucune partie avec ce code',
            ServerErrorCode.roomFull => 'La partie est complète (4 joueurs)',
            ServerErrorCode.gameInProgress => 'La partie a déjà commencé',
            ServerErrorCode.notHost => 'Seul l\'hôte peut faire ça',
            ServerErrorCode.notEnoughPlayers => needMorePlayers,
            ServerErrorCode.notReady => 'Tous les joueurs doivent être prêts',
            ServerErrorCode.roomClosed => 'L\'hôte a quitté : la partie est fermée',
            ServerErrorCode.protocolMismatch => 'Version de l\'application trop ancienne',
            ServerErrorCode.unknown => 'Le serveur a refusé l\'action',
        };
    }

    static String? notice(LobbyNotice notice) {
        return switch (notice) {
            ServerRefused(:final code) => serverError(code),
            RoomLost() => 'La partie n\'existe plus (le serveur a redémarré ?)',
            ConnectionLost(:final reason) => connectionStatus(ConnectionStopped(reason)),
            GameNotResumed() => gameNotResumed,
            GameEndedWhileAway() => null,
            GameFinished() => null,
        };
    }
}
