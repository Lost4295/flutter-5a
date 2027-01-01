// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Bomberman';

  @override
  String get createGame => 'Créer une partie';

  @override
  String get joinGame => 'Rejoindre';

  @override
  String get roomCode => 'Code de la partie';

  @override
  String get roomCodeHint => '4 lettres';

  @override
  String get roomCodeInvalid => 'Le code fait 4 lettres';

  @override
  String get settings => 'Paramètres';

  @override
  String get retry => 'Réessayer';

  @override
  String get playingAs => 'Vous jouez en tant que';

  @override
  String get room => 'Salon';

  @override
  String roomTitle(String code) {
    return 'Salon $code';
  }

  @override
  String get copyCode => 'Copier le code';

  @override
  String get codeCopied => 'Code copié';

  @override
  String get shareCodeHint => 'Donnez ce code aux autres joueurs';

  @override
  String get you => 'vous';

  @override
  String get host => 'hôte';

  @override
  String get ready => 'prêt';

  @override
  String get offline => 'hors ligne';

  @override
  String get notReadyYet => 'pas prêt';

  @override
  String get imReady => 'Je suis prêt';

  @override
  String get imNotReady => 'Je ne suis plus prêt';

  @override
  String get startGame => 'Lancer la partie';

  @override
  String get leaveRoom => 'Quitter le salon';

  @override
  String get needMorePlayers => 'Il faut au moins 2 joueurs pour lancer';

  @override
  String get waitingForReady => 'En attente que tous les joueurs soient prêts';

  @override
  String get waitingForHost => 'En attente du lancement par l\'hôte';

  @override
  String get everyoneReady => 'Tout le monde est prêt';

  @override
  String get tapWhenReady => 'Indiquez quand vous êtes prêt';

  @override
  String get freeSlot => 'Place libre';

  @override
  String get quit => 'Quitter';

  @override
  String get quitGameTitle => 'Quitter la partie ?';

  @override
  String get quitGameMessage => 'Vous quitterez aussi le salon.';

  @override
  String get cancel => 'Annuler';

  @override
  String get waitingForFirstFrame => 'En attente de l\'hôte…';

  @override
  String get reconnecting => 'Connexion perdue, reconnexion…';

  @override
  String get gamePausedForEveryone =>
      'La partie est en pause pour tout le monde';

  @override
  String get hostAway => 'L\'hôte s\'est déconnecté';

  @override
  String get hostAwayHint => 'En attente de son retour…';

  @override
  String get draw => 'Égalité';

  @override
  String get youWon => 'Victoire !';

  @override
  String get gameInterrupted => 'Partie interrompue';

  @override
  String get backToRoom => 'Retour au salon';

  @override
  String get backToHome => 'Retour à l\'accueil';

  @override
  String get gameEndedWhileAway => 'Partie terminée pendant votre absence';

  @override
  String get gameNotResumed =>
      'Votre partie en cours n\'a pas pu reprendre après le redémarrage de l\'application';

  @override
  String get playerName => 'Pseudo';

  @override
  String get serverAddress => 'Adresse du serveur';

  @override
  String get serverAddressHint => 'ex. 192.168.1.20:8080 ou wss://…';

  @override
  String get save => 'Enregistrer';

  @override
  String get resetServer => 'Serveur par défaut';

  @override
  String get nameSaved => 'Pseudo enregistré';

  @override
  String get serverSaved => 'Serveur enregistré';

  @override
  String get serverInvalid =>
      'Adresse invalide : utilisez hôte:port, ws://, wss://, http:// ou https://';

  @override
  String get playerNameHelp => 'C\'est le nom que voient les autres joueurs.';

  @override
  String playerNumber(int number) {
    return 'Joueur $number';
  }

  @override
  String winnerIs(String name) {
    return 'Victoire de $name';
  }

  @override
  String hostRole(int number) {
    return 'Hôte · Joueur $number';
  }

  @override
  String guestRole(int number) {
    return 'Invité · Joueur $number';
  }

  @override
  String ping(int milliseconds) {
    return 'Ping $milliseconds ms';
  }

  @override
  String get pingUnknown => 'Ping -';

  @override
  String get playerNameEmpty => 'Le pseudo est vide';

  @override
  String playerNameTooLong(int max) {
    return 'Le pseudo dépasse $max caractères';
  }

  @override
  String get statusDisconnected => 'Déconnecté';

  @override
  String get statusConnecting => 'Connexion au serveur…';

  @override
  String get statusConnected => 'Connecté';

  @override
  String statusWaitingToReconnect(double seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Connexion perdue, nouvel essai dans $secondsString s';
  }

  @override
  String get statusUnreachable => 'Serveur injoignable';

  @override
  String get statusReplaced => 'Connexion reprise sur un autre appareil';

  @override
  String get statusProtocolMismatch =>
      'Version de l\'application trop ancienne';

  @override
  String get errorRoomNotFound => 'Aucune partie avec ce code';

  @override
  String get errorRoomFull => 'La partie est complète (4 joueurs)';

  @override
  String get errorGameInProgress => 'La partie a déjà commencé';

  @override
  String get errorNotHost => 'Seul l\'hôte peut faire ça';

  @override
  String get errorNotReady => 'Tous les joueurs doivent être prêts';

  @override
  String get errorRoomClosed => 'L\'hôte a quitté : la partie est fermée';

  @override
  String get errorUnknown => 'Le serveur a refusé l\'action';

  @override
  String get roomLost => 'La partie n\'existe plus (le serveur a redémarré ?)';

  @override
  String get sectionPlayer => 'Joueur';

  @override
  String get sectionServer => 'Serveur';

  @override
  String get sectionAppearance => 'Apparence';

  @override
  String get sectionInGame => 'En jeu';

  @override
  String get theme => 'Thème';

  @override
  String get themeSystem => 'Système';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDark => 'Sombre';

  @override
  String get language => 'Langue';

  @override
  String get languageSystem => 'Système';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageEnglish => 'English';

  @override
  String get showPing => 'Afficher le ping';

  @override
  String get gameSounds => 'Sons du jeu';

  @override
  String get gameMusic => 'Musique de fond';

  @override
  String get volume => 'Volume';

  @override
  String get volumeDown => 'Baisser le volume';

  @override
  String get volumeUp => 'Monter le volume';

  @override
  String get close => 'Fermer';

  @override
  String get showFps => 'Afficher les images par seconde';

  @override
  String get hudSize => 'Taille du HUD';

  @override
  String get hudSmall => 'Petit';

  @override
  String get hudMedium => 'Normal';

  @override
  String get hudLarge => 'Grand';

  @override
  String get eliminated => 'éliminé';

  @override
  String fps(int fps) {
    return '$fps i/s';
  }

  @override
  String get bombsTooltip => 'Bombes disponibles / maximum';

  @override
  String get rangeTooltip => 'Portée des explosions';

  @override
  String get speedTooltip => 'Vitesse (cases par seconde)';

  @override
  String get healthTooltip => 'Vies';

  @override
  String get elapsedTooltip => 'Durée de la partie';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Reprendre';

  @override
  String get gamePaused => 'Partie en pause';

  @override
  String get hostWillResume => 'L\'hôte va reprendre la partie';
}
