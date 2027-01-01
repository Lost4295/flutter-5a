import '../../game_engine/contracts/game_simulation.dart';

abstract interface class GameSession {
    bool get isReady;

    GameView get view;

    int get localPlayerId;

    bool get isHost;

    bool get isOver;

    bool get isWaiting;

    bool get isPaused;

    bool get canPause;

    void setPaused(bool paused);

    Stream<GameEvent> get events;

    void sendCommand(PlayerCommand command);

    void advance(double elapsedSeconds);

    Future<void> dispose();
}

const double maxFrameTime = 0.25;

const double stallThreshold = 1;

const double pausedSnapshotInterval = 0.25;
