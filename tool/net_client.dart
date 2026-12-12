import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bomberman_multiplayer/game_engine/contracts/player_command.dart';
import 'package:bomberman_multiplayer/network/connection/connection_status.dart';
import 'package:bomberman_multiplayer/network/connection/server_connection.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';

const help = '''
Commands:
  create                 create a room
  join <code>            join a room
  leave                  leave the room
  ready | unready        set the ready flag
  start [seed]           start the game (host only)
  move <up|down|left|right|stop>
  bomb                   place a bomb
  over <slot|draw>       end the game (host only)
  latency                show the last measured latency
  status                 show the connection status
  close                  close the connection
  connect                connect again
  quit                   leave the program
''';

Future<void> main(List<String> args) async {
    final url = Uri.parse(args.isNotEmpty ? args[0] : 'ws://localhost:8080');
    final clientId = args.length > 1 ? args[1] : 'console-$pid';
    final name = args.length > 2 ? args[2] : 'Console';

    final connection = ServerConnection(
        url: url,
        hello: () => Hello(clientId: clientId, name: name),
    );
    connection.statusChanges.listen((status) => log('status', describeStatus(status)));
    connection.messages.where((message) => message is! Pong).listen((message) {
        log('server', describeMessage(message));
    });

    stdout.writeln('Connecting to $url as "$name" (clientId: $clientId). Type "help" for commands.');
    connection.connect();

    var sequence = 0;
    final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
    await for (final line in lines) {
        final words = line.trim().split(RegExp(r'\s+'));
        final command = words.first.toLowerCase();
        final argument = words.length > 1 ? words[1] : null;

        final ClientMessage? message = switch (command) {
            'create' => const CreateRoom(),
            'join' when argument != null => JoinRoom(argument),
            'leave' => const LeaveRoom(),
            'ready' => const SetReady(true),
            'unready' => const SetReady(false),
            'start' => StartGame(int.tryParse(argument ?? '') ?? 42),
            'move' => switch (parseDirection(argument)) {
                (true, final direction) => SendInput(sequence: sequence++, command: MoveCommand(direction)),
                _ => null,
            },
            'bomb' => SendInput(sequence: sequence++, command: const PlaceBombCommand()),
            'over' when argument != null => EndGame(int.tryParse(argument)),
            _ => null,
        };

        if (message != null) {
            if (!connection.send(message)) {
                log('client', 'not sent: the connection is ${describeStatus(connection.status)}');
            }
            continue;
        }

        switch (command) {
            case 'latency':
                final latency = connection.latency;
                log('client', latency == null ? 'no pong received yet' : 'latency ${latency.inMilliseconds} ms');
            case 'status':
                log('client', describeStatus(connection.status));
            case 'close':
                await connection.close();
            case 'connect':
                connection.connect();
            case 'quit':
                await connection.dispose();
                return;
            case 'help':
                stdout.write(help);
            case '':
                break;
            default:
                log('client', 'unknown or incomplete command, type "help"');
        }
    }
    await connection.dispose();
}

(bool, Direction?) parseDirection(String? word) {
    if (word == 'stop') {
        return (true, null);
    }
    final direction = Direction.values.asNameMap()[word];
    return direction == null ? (false, null) : (true, direction);
}

void log(String source, String text) {
    final time = DateTime.now().toIso8601String().substring(11, 23);
    stdout.writeln('$time [$source] $text');
}

String describeStatus(ConnectionStatus status) {
    return switch (status) {
        Disconnected() => 'disconnected',
        Connecting(attempt: 0) => 'connecting',
        Connecting(:final attempt) => 'connecting (attempt ${attempt + 1})',
        Connected() => 'connected',
        WaitingToReconnect(:final attempt, :final delay) =>
            'connection lost, retry #$attempt in ${delay.inMilliseconds} ms',
        ConnectionStopped(:final reason) => 'stopped (${reason.name})',
    };
}

String describeMessage(ServerMessage message) {
    return switch (message) {
        Welcome(:final clientId, room: null) => 'welcome $clientId, not in a room',
        Welcome(:final clientId, :final RoomState room) => 'welcome $clientId, back in ${describeRoom(room)}',
        Pong(:final timestamp) => 'pong $timestamp',
        RoomUpdate(:final room) => describeRoom(room),
        GameStarted(:final seed, :final slots) => 'game started, seed $seed, slots $slots',
        RemoteInput(:final slot, :final sequence, :final command) =>
            'input from slot $slot (#$sequence): ${describeCommand(command)}',
        SnapshotReceived(:final data) => 'snapshot tick ${data['tick']}',
        GameEnded(winnerSlot: null) => 'game over, draw',
        GameEnded(:final int winnerSlot) => 'game over, winner slot $winnerSlot',
        ServerError(:final code, :final message) => 'error ${code.wireName}: $message',
    };
}

String describeRoom(RoomState room) {
    final players = room.players.map((player) {
        final flags = [
            if (player.slot == room.hostSlot) 'host',
            if (player.ready) 'ready',
            if (!player.connected) 'offline',
        ];
        return '${player.slot}:${player.name}${flags.isEmpty ? '' : ' (${flags.join(', ')})'}';
    });
    return 'room ${room.code} [${room.status.name}] ${players.join(' | ')}';
}

String describeCommand(PlayerCommand command) {
    return switch (command) {
        MoveCommand(direction: null) => 'stop',
        MoveCommand(:final Direction direction) => 'move ${direction.name}',
        PlaceBombCommand() => 'bomb',
    };
}
