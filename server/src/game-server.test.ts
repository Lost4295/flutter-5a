import assert from "node:assert/strict";
import { beforeEach, describe, it } from "node:test";

import { CloseCode } from "./connection.js";
import { GameServer } from "./game-server.js";
import { PROTOCOL_VERSION } from "./protocol.js";
import {
    FakeConnection,
    connectClient,
    helloMessage,
    letterIndexRandom,
    sendTo,
    sequentialRandom,
    silentLogger,
} from "./testing/fakes.js";

describe("GameServer", () => {
    let server: GameServer;

    beforeEach(() => {
        server = new GameServer({ logger: silentLogger, random: sequentialRandom() });
    });

    describe("identification", () => {
        let connection: FakeConnection;

        beforeEach(() => {
            connection = new FakeConnection();
            server.handleConnection(connection);
        });

        it("replies with welcome to a valid hello", () => {
            server.handleMessage(connection, helloMessage("client-1"));

            assert.deepEqual(connection.lastMessage(), {
                t: "welcome",
                clientId: "client-1",
                room: null,
            });
            assert.equal(server.clientCount, 1);
        });

        it("rejects another protocol version and closes the connection", () => {
            server.handleMessage(connection, helloMessage("client-1", "A", PROTOCOL_VERSION + 1));

            assert.equal(connection.lastMessage()?.t, "error");
            assert.equal(connection.closed?.code, CloseCode.ProtocolMismatch);
            assert.equal(server.clientCount, 0);
        });

        it("ignores a second hello on the same connection", () => {
            server.handleMessage(connection, helloMessage("client-1"));
            server.handleMessage(connection, helloMessage("client-2"));

            assert.equal(connection.sent.length, 1);
            assert.equal(server.clientCount, 1);
        });

        it("answers ping before hello", () => {
            sendTo(server, connection, { t: "ping", ts: 42 });

            assert.deepEqual(connection.lastMessage(), { t: "pong", ts: 42 });
        });

        it("ignores any other message before hello", () => {
            sendTo(server, connection, { t: "create_room" });

            assert.equal(connection.sent.length, 0);
            assert.equal(server.roomCount, 0);
        });

        it("closes the previous connection when the same client says hello again", () => {
            server.handleMessage(connection, helloMessage("client-1"));
            const newConnection = new FakeConnection();
            server.handleConnection(newConnection);
            server.handleMessage(newConnection, helloMessage("client-1"));

            assert.equal(connection.closed?.code, CloseCode.Replaced);
            assert.equal(newConnection.lastMessage()?.t, "welcome");
            assert.equal(server.clientCount, 1);
        });

        it("keeps the new connection when the replaced one finishes closing", () => {
            server.handleMessage(connection, helloMessage("client-1"));
            const newConnection = new FakeConnection();
            server.handleConnection(newConnection);
            server.handleMessage(newConnection, helloMessage("client-1"));

            server.handleClose(connection);

            assert.equal(server.clientCount, 1);
        });

        it("forgets a client when its connection closes", () => {
            server.handleMessage(connection, helloMessage("client-1"));

            server.handleClose(connection);

            assert.equal(server.clientCount, 0);
        });
    });

    describe("create_room", () => {
        it("creates a room with a 4 letter code and the creator as host", () => {
            const alice = connectClient(server, "alice", "Alice");

            sendTo(server, alice, { t: "create_room" });

            assert.deepEqual(alice.lastMessage(), {
                t: "room_state",
                code: "ABCD",
                hostSlot: 0,
                status: "lobby",
                players: [{ slot: 0, name: "Alice", ready: false, connected: true }],
            });
            assert.equal(server.roomCount, 1);
        });

        it("draws another code when the first one is already used", () => {
            server = new GameServer({
                logger: silentLogger,
                random: letterIndexRandom([0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1]),
            });
            const alice = connectClient(server, "alice");
            const bob = connectClient(server, "bob");

            sendTo(server, alice, { t: "create_room" });
            sendTo(server, bob, { t: "create_room" });

            const bobRoom = bob.messagesOfType("room_state")[0];
            assert.equal(bobRoom?.code, "BBBB");
        });

        it("leaves the previous room", () => {
            const alice = connectClient(server, "alice");
            sendTo(server, alice, { t: "create_room" });

            sendTo(server, alice, { t: "create_room" });

            assert.equal(server.roomCount, 1);
            assert.equal(alice.messagesOfType("room_state").at(-1)?.code, "EFGH");
        });
    });

    describe("join_room", () => {
        let alice: FakeConnection;
        let bob: FakeConnection;

        beforeEach(() => {
            alice = connectClient(server, "alice", "Alice");
            bob = connectClient(server, "bob", "Bob");
            sendTo(server, alice, { t: "create_room" });
            alice.clear();
        });

        it("sends the new room state to every member", () => {
            sendTo(server, bob, { t: "join_room", code: "abcd" });

            for (const connection of [alice, bob]) {
                const state = connection.messagesOfType("room_state").at(-1);
                assert.deepEqual(
                    state?.players.map((player) => player.name),
                    ["Alice", "Bob"],
                );
            }
        });

        it("answers ROOM_NOT_FOUND for an unknown code", () => {
            sendTo(server, bob, { t: "join_room", code: "ZZZZ" });

            assert.equal(bob.messagesOfType("error")[0]?.code, "ROOM_NOT_FOUND");
        });

        it("answers ROOM_FULL when 4 players are already in", () => {
            for (const id of ["c", "d", "e"]) {
                sendTo(server, connectClient(server, id), { t: "join_room", code: "ABCD" });
            }

            sendTo(server, bob, { t: "join_room", code: "ABCD" });

            assert.equal(bob.messagesOfType("error")[0]?.code, "ROOM_FULL");
        });

        it("keeps the player in his room when joining another one fails", () => {
            const carol = connectClient(server, "carol");
            sendTo(server, carol, { t: "create_room" });
            for (const id of ["c", "d", "e"]) {
                sendTo(server, connectClient(server, id), { t: "join_room", code: "ABCD" });
            }

            sendTo(server, carol, { t: "join_room", code: "ABCD" });

            assert.equal(server.roomCount, 2);
            assert.equal(carol.messagesOfType("error")[0]?.code, "ROOM_FULL");
        });
    });

    describe("leave_room and disconnection", () => {
        let alice: FakeConnection;
        let bob: FakeConnection;

        beforeEach(() => {
            alice = connectClient(server, "alice", "Alice");
            bob = connectClient(server, "bob", "Bob");
            sendTo(server, alice, { t: "create_room" });
            sendTo(server, bob, { t: "join_room", code: "ABCD" });
            alice.clear();
            bob.clear();
        });

        it("tells the remaining players and moves the host role", () => {
            sendTo(server, alice, { t: "leave_room" });

            const state = bob.messagesOfType("room_state").at(-1);
            assert.equal(state?.hostSlot, 1);
            assert.deepEqual(
                state?.players.map((player) => player.name),
                ["Bob"],
            );
            assert.equal(alice.sent.length, 0);
        });

        it("deletes the room when the last player leaves", () => {
            sendTo(server, alice, { t: "leave_room" });
            sendTo(server, bob, { t: "leave_room" });

            assert.equal(server.roomCount, 0);
        });

        it("treats a disconnection in the lobby as leaving", () => {
            server.handleClose(bob);

            const state = alice.messagesOfType("room_state").at(-1);
            assert.deepEqual(
                state?.players.map((player) => player.name),
                ["Alice"],
            );
        });

        it("closes the room when the host disconnects during a game", () => {
            sendTo(server, bob, { t: "set_ready", ready: true });
            sendTo(server, alice, { t: "start_game", seed: 7 });

            server.handleClose(alice);

            assert.equal(bob.messagesOfType("error").at(-1)?.code, "ROOM_CLOSED");
            assert.equal(server.roomCount, 0);
        });

        it("keeps the player in the room when the same client reconnects", () => {
            const newBob = new FakeConnection();
            server.handleConnection(newBob);
            server.handleMessage(newBob, helloMessage("bob", "Bob"));
            server.handleClose(bob);

            const welcome = newBob.messagesOfType("welcome")[0];
            assert.equal(welcome?.room?.code, "ABCD");
            assert.equal(welcome?.room?.players.length, 2);
        });
    });

    describe("set_ready and start_game", () => {
        let alice: FakeConnection;
        let bob: FakeConnection;

        beforeEach(() => {
            alice = connectClient(server, "alice", "Alice");
            bob = connectClient(server, "bob", "Bob");
            sendTo(server, alice, { t: "create_room" });
            sendTo(server, bob, { t: "join_room", code: "ABCD" });
            alice.clear();
            bob.clear();
        });

        it("sends the ready flag to every member", () => {
            sendTo(server, bob, { t: "set_ready", ready: true });

            const state = alice.messagesOfType("room_state").at(-1);
            assert.equal(state?.players[1]?.ready, true);
        });

        it("refuses to start while a guest is not ready", () => {
            sendTo(server, alice, { t: "start_game", seed: 7 });

            assert.equal(alice.messagesOfType("error")[0]?.code, "NOT_READY");
            assert.equal(bob.sent.length, 0);
        });

        it("refuses a start from a guest", () => {
            sendTo(server, bob, { t: "start_game", seed: 7 });

            assert.equal(bob.messagesOfType("error")[0]?.code, "NOT_HOST");
        });

        it("sends game_started with the seed and slots to every member", () => {
            sendTo(server, bob, { t: "set_ready", ready: true });

            sendTo(server, alice, { t: "start_game", seed: 7 });

            for (const connection of [alice, bob]) {
                assert.deepEqual(connection.messagesOfType("game_started")[0], {
                    t: "game_started",
                    seed: 7,
                    slots: [0, 1],
                });
                assert.equal(connection.lastMessage()?.t, "room_state");
                assert.equal(connection.messagesOfType("room_state").at(-1)?.status, "playing");
            }
        });

        it("refuses a new player once the game has started", () => {
            sendTo(server, bob, { t: "set_ready", ready: true });
            sendTo(server, alice, { t: "start_game", seed: 7 });
            const carol = connectClient(server, "carol");

            sendTo(server, carol, { t: "join_room", code: "ABCD" });

            assert.equal(carol.messagesOfType("error")[0]?.code, "GAME_IN_PROGRESS");
        });
    });
});
