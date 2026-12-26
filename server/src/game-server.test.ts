import assert from "node:assert/strict";
import { beforeEach, describe, it } from "node:test";

import { CloseCode } from "./connection.js";
import { GameServer } from "./game-server.js";
import { PROTOCOL_VERSION } from "./protocol.js";
import {
    FakeConnection,
    FakeTimers,
    connectClient,
    helloMessage,
    letterIndexRandom,
    sendTo,
    sequentialRandom,
    silentLogger,
} from "./testing/fakes.js";

const GRACE_MS = 30_000;

describe("GameServer", () => {
    let server: GameServer;
    let timers: FakeTimers;

    beforeEach(() => {
        timers = new FakeTimers();
        server = new GameServer({
            logger: silentLogger,
            random: sequentialRandom(),
            reconnectGraceMs: GRACE_MS,
            timers,
        });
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

        it("uses the new name of a client that says hello again", () => {
            server.handleMessage(connection, helloMessage("client-1", "Old"));
            server.handleMessage(connection, helloMessage("client-1", "New"));
            sendTo(server, connection, { t: "create_room" });

            assert.equal(connection.messagesOfType("welcome").length, 1);
            assert.equal(connection.messagesOfType("room_state").at(-1)?.players[0]?.name, "New");
        });

        it("tells the whole room when a player changes name", () => {
            const alice = connectClient(server, "alice", "Alice");
            const bob = connectClient(server, "bob", "Bob");
            sendTo(server, alice, { t: "create_room" });
            const code = alice.messagesOfType("room_state")[0]!.code;
            sendTo(server, bob, { t: "join_room", code });

            server.handleMessage(bob, helloMessage("bob", "Robert"));

            for (const player of [alice, bob]) {
                const names = player.messagesOfType("room_state").at(-1)?.players.map((p) => p.name);
                assert.deepEqual(names, ["Alice", "Robert"]);
            }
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
                yourSlot: 0,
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

        it("tells each member its own slot", () => {
            sendTo(server, bob, { t: "join_room", code: "ABCD" });

            assert.equal(alice.messagesOfType("room_state").at(-1)?.yourSlot, 0);
            assert.equal(bob.messagesOfType("room_state").at(-1)?.yourSlot, 1);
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

        it("keeps a disconnected player in the room as offline", () => {
            server.handleClose(bob);

            const state = alice.messagesOfType("room_state").at(-1);
            assert.deepEqual(
                state?.players.map((player) => [player.name, player.connected]),
                [
                    ["Alice", true],
                    ["Bob", false],
                ],
            );
            assert.equal(server.awayCount, 1);
        });

        it("removes the player once the grace period is over", () => {
            server.handleClose(bob);
            alice.clear();

            timers.advance(GRACE_MS - 1);
            assert.equal(alice.sent.length, 0);

            timers.advance(1);
            const state = alice.messagesOfType("room_state").at(-1);
            assert.deepEqual(
                state?.players.map((player) => player.name),
                ["Alice"],
            );
            assert.equal(server.awayCount, 0);
        });

        it("gives the slot back when the player returns in time", () => {
            server.handleClose(bob);
            timers.advance(GRACE_MS / 2);
            alice.clear();

            const newBob = new FakeConnection();
            server.handleConnection(newBob);
            server.handleMessage(newBob, helloMessage("bob", "Bob"));

            const welcome = newBob.messagesOfType("welcome")[0];
            assert.equal(welcome?.room?.code, "ABCD");
            assert.equal(welcome?.room?.yourSlot, 1);
            assert.equal(newBob.messagesOfType("room_state").length, 0);
            const state = alice.messagesOfType("room_state").at(-1);
            assert.equal(state?.players[1]?.connected, true);

            timers.advance(GRACE_MS);
            assert.equal(server.awayCount, 0);
            assert.equal(alice.messagesOfType("room_state").at(-1)?.players.length, 2);
        });

        it("clears the ready flag of a player who disconnects in the lobby", () => {
            sendTo(server, bob, { t: "set_ready", ready: true });
            server.handleClose(bob);

            assert.equal(alice.messagesOfType("room_state").at(-1)?.players[1]?.ready, false);
            sendTo(server, alice, { t: "start_game", seed: 1 });
            assert.equal(alice.messagesOfType("error").at(-1)?.code, "NOT_READY");
        });

        it("gives the host role to a connected player", () => {
            const carol = connectClient(server, "carol", "Carol");
            sendTo(server, carol, { t: "join_room", code: "ABCD" });
            server.handleClose(bob);

            sendTo(server, alice, { t: "leave_room" });

            assert.equal(carol.messagesOfType("room_state").at(-1)?.hostSlot, 2);
        });

        it("updates the name of a player who comes back with a new one", () => {
            server.handleClose(bob);
            alice.clear();

            const newBob = new FakeConnection();
            server.handleConnection(newBob);
            server.handleMessage(newBob, helloMessage("bob", "Robert"));

            assert.equal(alice.messagesOfType("room_state").at(-1)?.players[1]?.name, "Robert");
        });

        it("closes the room when the host does not come back during a game", () => {
            sendTo(server, bob, { t: "set_ready", ready: true });
            sendTo(server, alice, { t: "start_game", seed: 7 });

            server.handleClose(alice);
            assert.equal(bob.messagesOfType("room_state").at(-1)?.players[0]?.connected, false);
            assert.equal(server.roomCount, 1);

            timers.advance(GRACE_MS);
            assert.equal(bob.messagesOfType("error").at(-1)?.code, "ROOM_CLOSED");
            assert.equal(server.roomCount, 0);
        });

        it("keeps the game running when the host comes back in time", () => {
            sendTo(server, bob, { t: "set_ready", ready: true });
            sendTo(server, alice, { t: "start_game", seed: 7 });
            server.handleClose(alice);

            const newAlice = new FakeConnection();
            server.handleConnection(newAlice);
            server.handleMessage(newAlice, helloMessage("alice", "Alice"));
            timers.advance(GRACE_MS);

            assert.equal(newAlice.messagesOfType("welcome")[0]?.room?.status, "playing");
            assert.equal(bob.messagesOfType("error").length, 0);
            sendTo(server, bob, { t: "input", seq: 1, cmd: { k: "move", d: "up" } });
            assert.equal(newAlice.lastMessage()?.t, "input");
        });

        it("deletes the room when nobody comes back", () => {
            server.handleClose(alice);
            server.handleClose(bob);

            timers.advance(GRACE_MS);

            assert.equal(server.roomCount, 0);
            assert.equal(server.awayCount, 0);
        });

        it("forgets the grace timers when disposed", () => {
            server.handleClose(bob);

            server.dispose();

            assert.equal(server.awayCount, 0);
            assert.equal(timers.pending, 0);
        });

        it("keeps the player in the room when the same client reconnects", () => {
            const newBob = new FakeConnection();
            server.handleConnection(newBob);
            server.handleMessage(newBob, helloMessage("bob", "Bob"));
            server.handleClose(bob);

            const welcome = newBob.messagesOfType("welcome")[0];
            assert.equal(welcome?.room?.code, "ABCD");
            assert.equal(welcome?.room?.players.length, 2);
            assert.equal(welcome?.room?.yourSlot, 1);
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

    describe("during a game", () => {
        let alice: FakeConnection;
        let bob: FakeConnection;
        let carol: FakeConnection;

        beforeEach(() => {
            alice = connectClient(server, "alice", "Alice");
            bob = connectClient(server, "bob", "Bob");
            carol = connectClient(server, "carol", "Carol");
            sendTo(server, alice, { t: "create_room" });
            sendTo(server, bob, { t: "join_room", code: "ABCD" });
            sendTo(server, carol, { t: "join_room", code: "ABCD" });
            sendTo(server, bob, { t: "set_ready", ready: true });
            sendTo(server, carol, { t: "set_ready", ready: true });
            sendTo(server, alice, { t: "start_game", seed: 7 });
            for (const connection of [alice, bob, carol]) {
                connection.clear();
            }
        });

        describe("input", () => {
            it("relays a guest input to the host with the guest slot", () => {
                sendTo(server, carol, { t: "input", seq: 3, cmd: { k: "move", d: "left" } });

                assert.deepEqual(alice.sent, [
                    { t: "input", slot: 2, seq: 3, cmd: { k: "move", d: "left" } },
                ]);
            });

            it("does not send the input to the other guests", () => {
                sendTo(server, carol, { t: "input", seq: 1, cmd: { k: "bomb" } });

                assert.equal(bob.sent.length, 0);
                assert.equal(carol.sent.length, 0);
            });

            it("ignores an input from the host", () => {
                sendTo(server, alice, { t: "input", seq: 1, cmd: { k: "bomb" } });

                assert.equal(alice.sent.length, 0);
            });

            it("ignores an input when no game is running", () => {
                sendTo(server, alice, { t: "game_over", winnerSlot: null });
                alice.clear();

                sendTo(server, bob, { t: "input", seq: 1, cmd: { k: "bomb" } });

                assert.equal(alice.sent.length, 0);
            });
        });

        describe("snapshot", () => {
            const snapshot = JSON.stringify({
                t: "snapshot",
                tick: 12,
                p: [[0, 1.5, 1.5, "down", true, 1, 1, 2, 3]],
                futureField: { anything: true },
            });

            it("relays the exact text to every guest but not to the host", () => {
                server.handleMessage(alice, snapshot);

                assert.deepEqual(bob.raw, [snapshot]);
                assert.deepEqual(carol.raw, [snapshot]);
                assert.equal(alice.raw.length, 0);
            });

            it("ignores a snapshot from a guest", () => {
                server.handleMessage(bob, snapshot);

                for (const connection of [alice, bob, carol]) {
                    assert.equal(connection.raw.length, 0);
                }
            });
        });

        describe("game_over", () => {
            it("tells everyone and sends the room back to the lobby", () => {
                sendTo(server, alice, { t: "game_over", winnerSlot: 1 });

                for (const connection of [alice, bob, carol]) {
                    assert.deepEqual(connection.sent[0], { t: "game_over", winnerSlot: 1 });
                    const state = connection.messagesOfType("room_state").at(-1);
                    assert.equal(state?.status, "lobby");
                    assert.deepEqual(
                        state?.players.map((player) => player.ready),
                        [false, false, false],
                    );
                }
            });

            it("ignores a game_over from a guest", () => {
                sendTo(server, bob, { t: "game_over", winnerSlot: 1 });

                for (const connection of [alice, bob, carol]) {
                    assert.equal(connection.sent.length, 0);
                }
            });

            it("allows a new game afterwards", () => {
                sendTo(server, alice, { t: "game_over", winnerSlot: null });
                sendTo(server, bob, { t: "set_ready", ready: true });
                sendTo(server, carol, { t: "set_ready", ready: true });
                alice.clear();

                sendTo(server, alice, { t: "start_game", seed: 8 });

                assert.equal(alice.messagesOfType("game_started")[0]?.seed, 8);
            });
        });

        describe("guest disconnection", () => {
            it("tells the host so the player can be stopped", () => {
                server.handleClose(carol);

                const state = alice.messagesOfType("room_state").at(-1);
                assert.equal(state?.status, "playing");
                assert.deepEqual(
                    state?.players.map((player) => [player.slot, player.connected]),
                    [
                        [0, true],
                        [1, true],
                        [2, false],
                    ],
                );
            });

            it("removes the player from the game after the grace period", () => {
                server.handleClose(carol);
                timers.advance(GRACE_MS);

                const state = alice.messagesOfType("room_state").at(-1);
                assert.equal(state?.status, "playing");
                assert.deepEqual(
                    state?.players.map((player) => player.slot),
                    [0, 1],
                );
            });
        });
    });
});
