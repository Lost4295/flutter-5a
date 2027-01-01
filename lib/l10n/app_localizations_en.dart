// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Bomberman';

  @override
  String get createGame => 'Create a game';

  @override
  String get joinGame => 'Join';

  @override
  String get roomCode => 'Game code';

  @override
  String get roomCodeHint => '4 letters';

  @override
  String get roomCodeInvalid => 'The code has 4 letters';

  @override
  String get settings => 'Settings';

  @override
  String get retry => 'Try again';

  @override
  String get playingAs => 'You are playing as';

  @override
  String get room => 'Room';

  @override
  String roomTitle(String code) {
    return 'Room $code';
  }

  @override
  String get copyCode => 'Copy the code';

  @override
  String get codeCopied => 'Code copied';

  @override
  String get shareCodeHint => 'Give this code to the other players';

  @override
  String get you => 'you';

  @override
  String get host => 'host';

  @override
  String get ready => 'ready';

  @override
  String get offline => 'offline';

  @override
  String get notReadyYet => 'not ready';

  @override
  String get imReady => 'I\'m ready';

  @override
  String get imNotReady => 'I\'m not ready';

  @override
  String get startGame => 'Start the game';

  @override
  String get leaveRoom => 'Leave the room';

  @override
  String get needMorePlayers => 'At least 2 players are needed to start';

  @override
  String get waitingForReady => 'Waiting for every player to be ready';

  @override
  String get waitingForHost => 'Waiting for the host to start';

  @override
  String get everyoneReady => 'Everyone is ready';

  @override
  String get tapWhenReady => 'Tell the others when you\'re ready';

  @override
  String get freeSlot => 'Free slot';

  @override
  String get quit => 'Quit';

  @override
  String get quitGameTitle => 'Quit the game?';

  @override
  String get quitGameMessage => 'You will also leave the room.';

  @override
  String get cancel => 'Cancel';

  @override
  String get waitingForFirstFrame => 'Waiting for the host…';

  @override
  String get reconnecting => 'Connection lost, reconnecting…';

  @override
  String get gamePausedForEveryone => 'The game is paused for everyone';

  @override
  String get hostAway => 'The host is disconnected';

  @override
  String get hostAwayHint => 'Waiting for them to come back…';

  @override
  String get draw => 'Draw';

  @override
  String get youWon => 'You won!';

  @override
  String get gameInterrupted => 'Game interrupted';

  @override
  String get backToRoom => 'Back to the room';

  @override
  String get backToHome => 'Back to home';

  @override
  String get gameEndedWhileAway => 'The game ended while you were away';

  @override
  String get gameNotResumed =>
      'Your game could not resume after the app restarted';

  @override
  String get playerName => 'Name';

  @override
  String get serverAddress => 'Server address';

  @override
  String get serverAddressHint => 'e.g. 192.168.1.20:8080 or wss://…';

  @override
  String get save => 'Save';

  @override
  String get resetServer => 'Default server';

  @override
  String get nameSaved => 'Name saved';

  @override
  String get serverSaved => 'Server saved';

  @override
  String get serverInvalid =>
      'Invalid address: use host:port, ws://, wss://, http:// or https://';

  @override
  String get playerNameHelp => 'This is the name other players see.';

  @override
  String playerNumber(int number) {
    return 'Player $number';
  }

  @override
  String winnerIs(String name) {
    return '$name wins';
  }

  @override
  String hostRole(int number) {
    return 'Host · Player $number';
  }

  @override
  String guestRole(int number) {
    return 'Guest · Player $number';
  }

  @override
  String ping(int milliseconds) {
    return 'Ping $milliseconds ms';
  }

  @override
  String get pingUnknown => 'Ping -';

  @override
  String get playerNameEmpty => 'The name is empty';

  @override
  String playerNameTooLong(int max) {
    return 'The name is longer than $max characters';
  }

  @override
  String get statusDisconnected => 'Disconnected';

  @override
  String get statusConnecting => 'Connecting to the server…';

  @override
  String get statusConnected => 'Connected';

  @override
  String statusWaitingToReconnect(double seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Connection lost, trying again in $secondsString s';
  }

  @override
  String get statusUnreachable => 'Server unreachable';

  @override
  String get statusReplaced => 'Connection taken over by another device';

  @override
  String get statusProtocolMismatch => 'This version of the app is too old';

  @override
  String get errorRoomNotFound => 'No game with this code';

  @override
  String get errorRoomFull => 'The game is full (4 players)';

  @override
  String get errorGameInProgress => 'The game has already started';

  @override
  String get errorNotHost => 'Only the host can do that';

  @override
  String get errorNotReady => 'Every player must be ready';

  @override
  String get errorRoomClosed => 'The host left: the game is closed';

  @override
  String get errorUnknown => 'The server refused the action';

  @override
  String get roomLost => 'The game no longer exists (did the server restart?)';

  @override
  String get sectionPlayer => 'Player';

  @override
  String get sectionServer => 'Server';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get sectionInGame => 'In game';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageEnglish => 'English';

  @override
  String get showPing => 'Show the ping';

  @override
  String get gameSounds => 'Game sounds';

  @override
  String get gameMusic => 'Background music';

  @override
  String get volume => 'Volume';

  @override
  String get volumeDown => 'Turn the volume down';

  @override
  String get volumeUp => 'Turn the volume up';

  @override
  String get close => 'Close';

  @override
  String get showFps => 'Show the frames per second';

  @override
  String get hudSize => 'HUD size';

  @override
  String get hudSmall => 'Small';

  @override
  String get hudMedium => 'Normal';

  @override
  String get hudLarge => 'Large';

  @override
  String get eliminated => 'out';

  @override
  String fps(int fps) {
    return '$fps FPS';
  }

  @override
  String get bombsTooltip => 'Bombs available / maximum';

  @override
  String get rangeTooltip => 'Blast range';

  @override
  String get speedTooltip => 'Speed (tiles per second)';

  @override
  String get healthTooltip => 'Lives';

  @override
  String get elapsedTooltip => 'Game time';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String get gamePaused => 'Game paused';

  @override
  String get hostWillResume => 'The host will resume the game';
}
