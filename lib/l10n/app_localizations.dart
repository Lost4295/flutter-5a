import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bomberman'**
  String get appTitle;

  /// No description provided for @createGame.
  ///
  /// In fr, this message translates to:
  /// **'Créer une partie'**
  String get createGame;

  /// No description provided for @joinGame.
  ///
  /// In fr, this message translates to:
  /// **'Rejoindre'**
  String get joinGame;

  /// No description provided for @roomCode.
  ///
  /// In fr, this message translates to:
  /// **'Code de la partie'**
  String get roomCode;

  /// No description provided for @roomCodeHint.
  ///
  /// In fr, this message translates to:
  /// **'4 lettres'**
  String get roomCodeHint;

  /// No description provided for @roomCodeInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Le code fait 4 lettres'**
  String get roomCodeInvalid;

  /// No description provided for @settings.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get settings;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @playingAs.
  ///
  /// In fr, this message translates to:
  /// **'Vous jouez en tant que'**
  String get playingAs;

  /// No description provided for @room.
  ///
  /// In fr, this message translates to:
  /// **'Salon'**
  String get room;

  /// No description provided for @roomTitle.
  ///
  /// In fr, this message translates to:
  /// **'Salon {code}'**
  String roomTitle(String code);

  /// No description provided for @copyCode.
  ///
  /// In fr, this message translates to:
  /// **'Copier le code'**
  String get copyCode;

  /// No description provided for @codeCopied.
  ///
  /// In fr, this message translates to:
  /// **'Code copié'**
  String get codeCopied;

  /// No description provided for @shareCodeHint.
  ///
  /// In fr, this message translates to:
  /// **'Donnez ce code aux autres joueurs'**
  String get shareCodeHint;

  /// No description provided for @you.
  ///
  /// In fr, this message translates to:
  /// **'vous'**
  String get you;

  /// No description provided for @host.
  ///
  /// In fr, this message translates to:
  /// **'hôte'**
  String get host;

  /// No description provided for @ready.
  ///
  /// In fr, this message translates to:
  /// **'prêt'**
  String get ready;

  /// No description provided for @offline.
  ///
  /// In fr, this message translates to:
  /// **'hors ligne'**
  String get offline;

  /// No description provided for @notReadyYet.
  ///
  /// In fr, this message translates to:
  /// **'pas prêt'**
  String get notReadyYet;

  /// No description provided for @imReady.
  ///
  /// In fr, this message translates to:
  /// **'Je suis prêt'**
  String get imReady;

  /// No description provided for @imNotReady.
  ///
  /// In fr, this message translates to:
  /// **'Je ne suis plus prêt'**
  String get imNotReady;

  /// No description provided for @startGame.
  ///
  /// In fr, this message translates to:
  /// **'Lancer la partie'**
  String get startGame;

  /// No description provided for @leaveRoom.
  ///
  /// In fr, this message translates to:
  /// **'Quitter le salon'**
  String get leaveRoom;

  /// No description provided for @needMorePlayers.
  ///
  /// In fr, this message translates to:
  /// **'Il faut au moins 2 joueurs pour lancer'**
  String get needMorePlayers;

  /// No description provided for @waitingForReady.
  ///
  /// In fr, this message translates to:
  /// **'En attente que tous les joueurs soient prêts'**
  String get waitingForReady;

  /// No description provided for @waitingForHost.
  ///
  /// In fr, this message translates to:
  /// **'En attente du lancement par l\'hôte'**
  String get waitingForHost;

  /// No description provided for @everyoneReady.
  ///
  /// In fr, this message translates to:
  /// **'Tout le monde est prêt'**
  String get everyoneReady;

  /// No description provided for @tapWhenReady.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez quand vous êtes prêt'**
  String get tapWhenReady;

  /// No description provided for @freeSlot.
  ///
  /// In fr, this message translates to:
  /// **'Place libre'**
  String get freeSlot;

  /// No description provided for @quit.
  ///
  /// In fr, this message translates to:
  /// **'Quitter'**
  String get quit;

  /// No description provided for @quitGameTitle.
  ///
  /// In fr, this message translates to:
  /// **'Quitter la partie ?'**
  String get quitGameTitle;

  /// No description provided for @quitGameMessage.
  ///
  /// In fr, this message translates to:
  /// **'Vous quitterez aussi le salon.'**
  String get quitGameMessage;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @waitingForFirstFrame.
  ///
  /// In fr, this message translates to:
  /// **'En attente de l\'hôte…'**
  String get waitingForFirstFrame;

  /// No description provided for @reconnecting.
  ///
  /// In fr, this message translates to:
  /// **'Connexion perdue, reconnexion…'**
  String get reconnecting;

  /// No description provided for @gamePausedForEveryone.
  ///
  /// In fr, this message translates to:
  /// **'La partie est en pause pour tout le monde'**
  String get gamePausedForEveryone;

  /// No description provided for @hostAway.
  ///
  /// In fr, this message translates to:
  /// **'L\'hôte s\'est déconnecté'**
  String get hostAway;

  /// No description provided for @hostAwayHint.
  ///
  /// In fr, this message translates to:
  /// **'En attente de son retour…'**
  String get hostAwayHint;

  /// No description provided for @draw.
  ///
  /// In fr, this message translates to:
  /// **'Égalité'**
  String get draw;

  /// No description provided for @youWon.
  ///
  /// In fr, this message translates to:
  /// **'Victoire !'**
  String get youWon;

  /// No description provided for @gameInterrupted.
  ///
  /// In fr, this message translates to:
  /// **'Partie interrompue'**
  String get gameInterrupted;

  /// No description provided for @backToRoom.
  ///
  /// In fr, this message translates to:
  /// **'Retour au salon'**
  String get backToRoom;

  /// No description provided for @backToHome.
  ///
  /// In fr, this message translates to:
  /// **'Retour à l\'accueil'**
  String get backToHome;

  /// No description provided for @gameEndedWhileAway.
  ///
  /// In fr, this message translates to:
  /// **'Partie terminée pendant votre absence'**
  String get gameEndedWhileAway;

  /// No description provided for @gameNotResumed.
  ///
  /// In fr, this message translates to:
  /// **'Votre partie en cours n\'a pas pu reprendre après le redémarrage de l\'application'**
  String get gameNotResumed;

  /// No description provided for @playerName.
  ///
  /// In fr, this message translates to:
  /// **'Pseudo'**
  String get playerName;

  /// No description provided for @serverAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse du serveur'**
  String get serverAddress;

  /// No description provided for @serverAddressHint.
  ///
  /// In fr, this message translates to:
  /// **'ex. 192.168.1.20:8080 ou wss://…'**
  String get serverAddressHint;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @resetServer.
  ///
  /// In fr, this message translates to:
  /// **'Serveur par défaut'**
  String get resetServer;

  /// No description provided for @nameSaved.
  ///
  /// In fr, this message translates to:
  /// **'Pseudo enregistré'**
  String get nameSaved;

  /// No description provided for @serverSaved.
  ///
  /// In fr, this message translates to:
  /// **'Serveur enregistré'**
  String get serverSaved;

  /// No description provided for @serverInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Adresse invalide : utilisez hôte:port, ws://, wss://, http:// ou https://'**
  String get serverInvalid;

  /// No description provided for @playerNameHelp.
  ///
  /// In fr, this message translates to:
  /// **'C\'est le nom que voient les autres joueurs.'**
  String get playerNameHelp;

  /// No description provided for @playerNumber.
  ///
  /// In fr, this message translates to:
  /// **'Joueur {number}'**
  String playerNumber(int number);

  /// No description provided for @winnerIs.
  ///
  /// In fr, this message translates to:
  /// **'Victoire de {name}'**
  String winnerIs(String name);

  /// No description provided for @hostRole.
  ///
  /// In fr, this message translates to:
  /// **'Hôte · Joueur {number}'**
  String hostRole(int number);

  /// No description provided for @guestRole.
  ///
  /// In fr, this message translates to:
  /// **'Invité · Joueur {number}'**
  String guestRole(int number);

  /// No description provided for @ping.
  ///
  /// In fr, this message translates to:
  /// **'Ping {milliseconds} ms'**
  String ping(int milliseconds);

  /// No description provided for @pingUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Ping -'**
  String get pingUnknown;

  /// No description provided for @playerNameEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Le pseudo est vide'**
  String get playerNameEmpty;

  /// No description provided for @playerNameTooLong.
  ///
  /// In fr, this message translates to:
  /// **'Le pseudo dépasse {max} caractères'**
  String playerNameTooLong(int max);

  /// No description provided for @statusDisconnected.
  ///
  /// In fr, this message translates to:
  /// **'Déconnecté'**
  String get statusDisconnected;

  /// No description provided for @statusConnecting.
  ///
  /// In fr, this message translates to:
  /// **'Connexion au serveur…'**
  String get statusConnecting;

  /// No description provided for @statusConnected.
  ///
  /// In fr, this message translates to:
  /// **'Connecté'**
  String get statusConnected;

  /// No description provided for @statusWaitingToReconnect.
  ///
  /// In fr, this message translates to:
  /// **'Connexion perdue, nouvel essai dans {seconds} s'**
  String statusWaitingToReconnect(double seconds);

  /// No description provided for @statusUnreachable.
  ///
  /// In fr, this message translates to:
  /// **'Serveur injoignable'**
  String get statusUnreachable;

  /// No description provided for @statusReplaced.
  ///
  /// In fr, this message translates to:
  /// **'Connexion reprise sur un autre appareil'**
  String get statusReplaced;

  /// No description provided for @statusProtocolMismatch.
  ///
  /// In fr, this message translates to:
  /// **'Version de l\'application trop ancienne'**
  String get statusProtocolMismatch;

  /// No description provided for @errorRoomNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucune partie avec ce code'**
  String get errorRoomNotFound;

  /// No description provided for @errorRoomFull.
  ///
  /// In fr, this message translates to:
  /// **'La partie est complète (4 joueurs)'**
  String get errorRoomFull;

  /// No description provided for @errorGameInProgress.
  ///
  /// In fr, this message translates to:
  /// **'La partie a déjà commencé'**
  String get errorGameInProgress;

  /// No description provided for @errorNotHost.
  ///
  /// In fr, this message translates to:
  /// **'Seul l\'hôte peut faire ça'**
  String get errorNotHost;

  /// No description provided for @errorNotReady.
  ///
  /// In fr, this message translates to:
  /// **'Tous les joueurs doivent être prêts'**
  String get errorNotReady;

  /// No description provided for @errorRoomClosed.
  ///
  /// In fr, this message translates to:
  /// **'L\'hôte a quitté : la partie est fermée'**
  String get errorRoomClosed;

  /// No description provided for @errorUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Le serveur a refusé l\'action'**
  String get errorUnknown;

  /// No description provided for @roomLost.
  ///
  /// In fr, this message translates to:
  /// **'La partie n\'existe plus (le serveur a redémarré ?)'**
  String get roomLost;

  /// No description provided for @sectionPlayer.
  ///
  /// In fr, this message translates to:
  /// **'Joueur'**
  String get sectionPlayer;

  /// No description provided for @sectionServer.
  ///
  /// In fr, this message translates to:
  /// **'Serveur'**
  String get sectionServer;

  /// No description provided for @sectionAppearance.
  ///
  /// In fr, this message translates to:
  /// **'Apparence'**
  String get sectionAppearance;

  /// No description provided for @sectionInGame.
  ///
  /// In fr, this message translates to:
  /// **'En jeu'**
  String get sectionInGame;

  /// No description provided for @theme.
  ///
  /// In fr, this message translates to:
  /// **'Thème'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In fr, this message translates to:
  /// **'Système'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In fr, this message translates to:
  /// **'Système'**
  String get languageSystem;

  /// No description provided for @languageFrench.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get languageFrench;

  /// No description provided for @languageEnglish.
  ///
  /// In fr, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @showPing.
  ///
  /// In fr, this message translates to:
  /// **'Afficher le ping'**
  String get showPing;

  /// No description provided for @gameSounds.
  ///
  /// In fr, this message translates to:
  /// **'Sons du jeu'**
  String get gameSounds;

  /// No description provided for @gameMusic.
  ///
  /// In fr, this message translates to:
  /// **'Musique de fond'**
  String get gameMusic;

  /// No description provided for @volume.
  ///
  /// In fr, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @volumeDown.
  ///
  /// In fr, this message translates to:
  /// **'Baisser le volume'**
  String get volumeDown;

  /// No description provided for @volumeUp.
  ///
  /// In fr, this message translates to:
  /// **'Monter le volume'**
  String get volumeUp;

  /// No description provided for @close.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get close;

  /// No description provided for @showFps.
  ///
  /// In fr, this message translates to:
  /// **'Afficher les images par seconde'**
  String get showFps;

  /// No description provided for @hudSize.
  ///
  /// In fr, this message translates to:
  /// **'Taille du HUD'**
  String get hudSize;

  /// No description provided for @hudSmall.
  ///
  /// In fr, this message translates to:
  /// **'Petit'**
  String get hudSmall;

  /// No description provided for @hudMedium.
  ///
  /// In fr, this message translates to:
  /// **'Normal'**
  String get hudMedium;

  /// No description provided for @hudLarge.
  ///
  /// In fr, this message translates to:
  /// **'Grand'**
  String get hudLarge;

  /// No description provided for @eliminated.
  ///
  /// In fr, this message translates to:
  /// **'éliminé'**
  String get eliminated;

  /// No description provided for @fps.
  ///
  /// In fr, this message translates to:
  /// **'{fps} i/s'**
  String fps(int fps);

  /// No description provided for @bombsTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Bombes disponibles / maximum'**
  String get bombsTooltip;

  /// No description provided for @rangeTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Portée des explosions'**
  String get rangeTooltip;

  /// No description provided for @speedTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Vitesse (cases par seconde)'**
  String get speedTooltip;

  /// No description provided for @healthTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Vies'**
  String get healthTooltip;

  /// No description provided for @elapsedTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Durée de la partie'**
  String get elapsedTooltip;

  /// No description provided for @pause.
  ///
  /// In fr, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre'**
  String get resume;

  /// No description provided for @gamePaused.
  ///
  /// In fr, this message translates to:
  /// **'Partie en pause'**
  String get gamePaused;

  /// No description provided for @hostWillResume.
  ///
  /// In fr, this message translates to:
  /// **'L\'hôte va reprendre la partie'**
  String get hostWillResume;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
