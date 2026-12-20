import assert from "node:assert/strict";
import { beforeEach, describe, it } from "node:test";

import { Room } from "./room.js";

const everyoneConnected = () => true;

describe("Room", () => {
    let room: Room;

    beforeEach(() => {
        room = new Room("ABCD", "host", "Host");
    });

    describe("creation", () => {
        it("puts the creator in slot 0 as host", () => {
            const state = room.toState(everyoneConnected);

            assert.equal(state.hostSlot, 0);
            assert.equal(state.status, "lobby");
            assert.deepEqual(state.players, [
                { slot: 0, name: "Host", ready: false, connected: true },
            ]);
        });
    });

    describe("join", () => {
        it("gives the next free slots", () => {
            assert.deepEqual(room.join("b", "B"), { ok: true, slot: 1 });
            assert.deepEqual(room.join("c", "C"), { ok: true, slot: 2 });
        });

        it("reuses the slot of a player who left", () => {
            room.join("b", "B");
            room.join("c", "C");
            room.leave("b");

            assert.deepEqual(room.join("d", "D"), { ok: true, slot: 1 });
        });

        it("keeps the same slot when a member joins again", () => {
            room.join("b", "B");

            assert.deepEqual(room.join("b", "B2"), { ok: true, slot: 1 });
            assert.equal(room.toState(everyoneConnected).players[1]?.name, "B2");
        });

        it("refuses a fifth player", () => {
            room.join("b", "B");
            room.join("c", "C");
            room.join("d", "D");

            assert.deepEqual(room.join("e", "E"), { ok: false, code: "ROOM_FULL" });
        });

        it("refuses a new player during a game", () => {
            room.join("b", "B");
            room.setReady("b", true);
            room.start("host");

            assert.deepEqual(room.join("c", "C"), { ok: false, code: "GAME_IN_PROGRESS" });
        });
    });

    describe("leave", () => {
        it("gives the host role to the lowest slot when the host leaves the lobby", () => {
            room.join("b", "B");
            room.join("c", "C");

            assert.equal(room.leave("host"), "left");
            assert.equal(room.isHost("b"), true);
            assert.equal(room.toState(everyoneConnected).hostSlot, 1);
        });

        it("reports an empty room when the last player leaves", () => {
            assert.equal(room.leave("host"), "room_empty");
        });

        it("reports when the host leaves during a game", () => {
            room.join("b", "B");
            room.setReady("b", true);
            room.start("host");

            assert.equal(room.leave("host"), "host_left_game");
        });

        it("ignores someone who is not a member", () => {
            assert.equal(room.leave("stranger"), "not_member");
        });
    });

    describe("start", () => {
        it("refuses a player who is not the host", () => {
            room.join("b", "B");

            assert.deepEqual(room.start("b"), { ok: false, code: "NOT_HOST" });
        });

        it("refuses to start alone", () => {
            assert.deepEqual(room.start("host"), { ok: false, code: "NOT_ENOUGH_PLAYERS" });
        });

        it("refuses while a guest is not ready", () => {
            room.join("b", "B");
            room.join("c", "C");
            room.setReady("b", true);

            assert.deepEqual(room.start("host"), { ok: false, code: "NOT_READY" });
        });

        it("starts when every guest is ready, even if the host is not", () => {
            room.join("b", "B");
            room.setReady("b", true);

            assert.deepEqual(room.start("host"), { ok: true, slots: [0, 1] });
            assert.equal(room.isPlaying, true);
        });

        it("refuses to start twice", () => {
            room.join("b", "B");
            room.setReady("b", true);
            room.start("host");

            assert.deepEqual(room.start("host"), { ok: false, code: "GAME_IN_PROGRESS" });
        });
    });

    describe("ready", () => {
        it("cannot change during a game", () => {
            room.join("b", "B");
            room.setReady("b", true);
            room.start("host");

            assert.equal(room.setReady("b", false), false);
        });
    });

    describe("state", () => {
        it("reports who is connected", () => {
            room.join("b", "B");

            const state = room.toState((clientId) => clientId === "host");

            assert.deepEqual(
                state.players.map((player) => player.connected),
                [true, false],
            );
        });
    });

    describe("end", () => {
        beforeEach(() => {
            room.join("b", "B");
            room.setReady("b", true);
            room.start("host");
        });

        it("sends the room back to the lobby and resets ready flags", () => {
            assert.equal(room.end("host"), true);

            const state = room.toState(everyoneConnected);
            assert.equal(state.status, "lobby");
            assert.deepEqual(
                state.players.map((player) => player.ready),
                [false, false],
            );
        });

        it("refuses a guest", () => {
            assert.equal(room.end("b"), false);
            assert.equal(room.isPlaying, true);
        });

        it("refuses when no game is running", () => {
            room.end("host");

            assert.equal(room.end("host"), false);
        });

        it("allows a new game afterwards", () => {
            room.end("host");
            room.setReady("b", true);

            assert.deepEqual(room.start("host"), { ok: true, slots: [0, 1] });
        });
    });

    describe("slotOf", () => {
        it("returns the slot of a member and undefined otherwise", () => {
            room.join("b", "B");

            assert.equal(room.slotOf("b"), 1);
            assert.equal(room.slotOf("stranger"), undefined);
        });
    });

    describe("reconnection support", () => {
        beforeEach(() => {
            room.join("b", "B");
            room.join("c", "C");
        });

        it("renames a member and tells if the name changed", () => {
            assert.equal(room.rename("b", "Bob"), true);
            assert.equal(room.rename("b", "Bob"), false);
            assert.equal(room.rename("stranger", "X"), false);
            assert.equal(room.toState(everyoneConnected).players[1]?.name, "Bob");
        });

        it("clears the ready flag of an offline player in the lobby", () => {
            room.setReady("b", true);

            room.markOffline("b");

            assert.equal(room.toState(everyoneConnected).players[1]?.ready, false);
        });

        it("keeps the ready flag of an offline player during a game", () => {
            room.setReady("b", true);
            room.setReady("c", true);
            room.start("host");

            room.markOffline("b");

            assert.equal(room.toState(everyoneConnected).players[1]?.ready, true);
        });

        it("gives the host role to the first player who can take it", () => {
            room.leave("host", (clientId) => clientId === "c");

            assert.equal(room.toState(everyoneConnected).hostSlot, 2);
        });

        it("falls back to the first player when nobody can take the host role", () => {
            room.leave("host", () => false);

            assert.equal(room.toState(everyoneConnected).hostSlot, 1);
        });
    });
});
