import 'dart:convert';

import 'package:bomberman_multiplayer/game_engine/contracts/player_command.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

Object? decoded(ClientMessage message) => jsonDecode(message.encode());

void main() {
    group('ClientMessage.encode', () {
        test('hello carries the protocol version, the client id and the name', () {
            expect(
                decoded(const Hello(clientId: 'abc', name: 'Brice')),
                {'t': 'hello', 'v': protocolVersion, 'clientId': 'abc', 'name': 'Brice'},
            );
        });

        test('ping carries the timestamp', () {
            expect(decoded(const Ping(123)), {'t': 'ping', 'ts': 123});
        });

        test('lobby messages use the server names', () {
            expect(decoded(const CreateRoom()), {'t': 'create_room'});
            expect(decoded(const JoinRoom('ABCD')), {'t': 'join_room', 'code': 'ABCD'});
            expect(decoded(const LeaveRoom()), {'t': 'leave_room'});
            expect(decoded(const SetReady(true)), {'t': 'set_ready', 'ready': true});
            expect(decoded(const StartGame(42)), {'t': 'start_game', 'seed': 42});
        });

        test('a move input carries the direction name', () {
            expect(
                decoded(const SendInput(sequence: 3, command: MoveCommand(Direction.left))),
                {
                    't': 'input',
                    'seq': 3,
                    'cmd': {'k': 'move', 'd': 'left'},
                },
            );
        });

        test('a stop input carries a null direction', () {
            expect(
                decoded(const SendInput(sequence: 4, command: MoveCommand(null))),
                {
                    't': 'input',
                    'seq': 4,
                    'cmd': {'k': 'move', 'd': null},
                },
            );
        });

        test('a bomb input has no direction', () {
            expect(
                decoded(const SendInput(sequence: 5, command: PlaceBombCommand())),
                {
                    't': 'input',
                    'seq': 5,
                    'cmd': {'k': 'bomb'},
                },
            );
        });

        test('game over carries the winner or null for a draw', () {
            expect(decoded(const EndGame(2)), {'t': 'game_over', 'winnerSlot': 2});
            expect(decoded(const EndGame(null)), {'t': 'game_over', 'winnerSlot': null});
        });
    });
}
