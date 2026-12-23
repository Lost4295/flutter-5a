import 'package:bomberman_multiplayer/game_engine/contracts/player_command.dart';
import 'package:bomberman_multiplayer/network/protocol/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

const roomJson =
    '"code":"ABCD","hostSlot":0,"status":"lobby","players":['
    '{"slot":0,"name":"Alice","ready":false,"connected":true},'
    '{"slot":1,"name":"Bob","ready":true,"connected":false}],"yourSlot":1';

const expectedRoom = RoomState(
    code: 'ABCD',
    hostSlot: 0,
    status: RoomStatus.lobby,
    players: [
        PlayerInfo(slot: 0, name: 'Alice', ready: false, connected: true),
        PlayerInfo(slot: 1, name: 'Bob', ready: true, connected: false),
    ],
    yourSlot: 1,
);

void main() {
    group('ServerMessage.decode', () {
        group('invalid input', () {
            test('returns null for text that is not JSON', () {
                expect(ServerMessage.decode('hello'), isNull);
            });

            test('returns null for JSON that is not an object', () {
                expect(ServerMessage.decode('42'), isNull);
                expect(ServerMessage.decode('[]'), isNull);
            });

            test('returns null for an unknown type or a missing field', () {
                expect(ServerMessage.decode('{"t":"dance"}'), isNull);
                expect(ServerMessage.decode('{"t":"pong"}'), isNull);
                expect(ServerMessage.decode('{"t":"pong","ts":"soon"}'), isNull);
            });
        });

        group('welcome', () {
            test('decodes a welcome without room', () {
                final message = ServerMessage.decode('{"t":"welcome","clientId":"abc","room":null}');

                expect(message, isA<Welcome>().having((m) => m.clientId, 'clientId', 'abc'));
                expect((message as Welcome).room, isNull);
            });

            test('decodes a welcome with the room the client is still in', () {
                final message = ServerMessage.decode('{"t":"welcome","clientId":"abc","room":{$roomJson}}');

                expect((message as Welcome).room, expectedRoom);
            });

            test('returns null when the room is malformed', () {
                expect(
                    ServerMessage.decode('{"t":"welcome","clientId":"abc","room":{"code":"ABCD"}}'),
                    isNull,
                );
            });
        });

        test('decodes a pong', () {
            expect(
                ServerMessage.decode('{"t":"pong","ts":123}'),
                isA<Pong>().having((m) => m.timestamp, 'timestamp', 123),
            );
        });

        group('room_state', () {
            test('decodes every player', () {
                final message = ServerMessage.decode('{"t":"room_state",$roomJson}');

                expect((message as RoomUpdate).room, expectedRoom);
            });

            test('returns null for an unknown status', () {
                expect(
                    ServerMessage.decode(
                        '{"t":"room_state","code":"ABCD","hostSlot":0,"status":"paused","players":[],"yourSlot":0}',
                    ),
                    isNull,
                );
            });

            test('returns null when one player is malformed', () {
                expect(
                    ServerMessage.decode(
                        '{"t":"room_state","code":"ABCD","hostSlot":0,"status":"lobby",'
                        '"players":[{"slot":0,"name":"Alice"}],"yourSlot":0}',
                    ),
                    isNull,
                );
            });
        });

        test('decodes game_started with the seed and slots', () {
            final message = ServerMessage.decode('{"t":"game_started","seed":42,"slots":[0,1,2]}');

            expect(message, isA<GameStarted>().having((m) => m.seed, 'seed', 42));
            expect((message as GameStarted).slots, [0, 1, 2]);
        });

        group('input', () {
            test('decodes a relayed move with the sender slot', () {
                final message = ServerMessage.decode(
                    '{"t":"input","slot":2,"seq":7,"cmd":{"k":"move","d":"up"}}',
                );

                expect(message, isA<RemoteInput>().having((m) => m.slot, 'slot', 2));
                expect((message as RemoteInput).sequence, 7);
                expect(
                    message.command,
                    isA<MoveCommand>().having((c) => c.direction, 'direction', Direction.up),
                );
            });

            test('decodes a stop and a bomb', () {
                final stop = ServerMessage.decode('{"t":"input","slot":1,"seq":1,"cmd":{"k":"move","d":null}}');
                final bomb = ServerMessage.decode('{"t":"input","slot":1,"seq":2,"cmd":{"k":"bomb"}}');

                expect(
                    (stop as RemoteInput).command,
                    isA<MoveCommand>().having((c) => c.direction, 'direction', isNull),
                );
                expect((bomb as RemoteInput).command, isA<PlaceBombCommand>());
            });

            test('returns null for an unknown direction', () {
                expect(
                    ServerMessage.decode('{"t":"input","slot":1,"seq":1,"cmd":{"k":"move","d":"diagonal"}}'),
                    isNull,
                );
            });
        });

        test('keeps every field of a snapshot, including unknown ones', () {
            final message = ServerMessage.decode('{"t":"snapshot","tick":12,"futureField":true}');

            expect((message as SnapshotReceived).data, {'t': 'snapshot', 'tick': 12, 'futureField': true});
        });

        test('decodes game_over with a winner or a draw', () {
            expect(
                ServerMessage.decode('{"t":"game_over","winnerSlot":1}'),
                isA<GameEnded>().having((m) => m.winnerSlot, 'winnerSlot', 1),
            );
            expect(
                ServerMessage.decode('{"t":"game_over","winnerSlot":null}'),
                isA<GameEnded>().having((m) => m.winnerSlot, 'winnerSlot', isNull),
            );
        });

        group('error', () {
            test('decodes a known error code', () {
                final message = ServerMessage.decode(
                    '{"t":"error","code":"ROOM_FULL","message":"The room is full"}',
                );

                expect(message, isA<ServerError>().having((m) => m.code, 'code', ServerErrorCode.roomFull));
                expect((message as ServerError).message, 'The room is full');
            });

            test('maps an error code added later on the server to unknown', () {
                final message = ServerMessage.decode('{"t":"error","code":"BANNED","message":"Bye"}');

                expect((message as ServerError).code, ServerErrorCode.unknown);
            });
        });
    });

    group('RoomState', () {
        test('finds a player by slot', () {
            expect(expectedRoom.playerAt(1)?.name, 'Bob');
            expect(expectedRoom.playerAt(3), isNull);
        });

        test('knows which player is this client', () {
            expect(expectedRoom.me?.name, 'Bob');
            expect(expectedRoom.isHost, isFalse);
        });

        test('tells whether every guest is ready', () {
            expect(expectedRoom.everyGuestReady, isTrue);
        });

        test('returns null when yourSlot is missing', () {
            expect(
                ServerMessage.decode(
                    '{"t":"room_state","code":"ABCD","hostSlot":0,"status":"lobby","players":[]}',
                ),
                isNull,
            );
        });
    });
}
