import assert from "node:assert/strict";
import { describe, it } from "node:test";

import { parseClientMessage } from "./protocol.js";

describe("parseClientMessage", () => {
    describe("invalid message", () => {
        it("rejects text that is not JSON", () => {
            assert.equal(parseClientMessage("bonjour"), null);
        });

        it("rejects JSON that is not an object", () => {
            assert.equal(parseClientMessage("42"), null);
            assert.equal(parseClientMessage("[]"), null);
            assert.equal(parseClientMessage("null"), null);
        });

        it("rejects an object with no type or an unknown type", () => {
            assert.equal(parseClientMessage("{}"), null);
            assert.equal(parseClientMessage('{"t":"dance"}'), null);
        });
    });

    describe("hello", () => {
        it("accepts a full 'hello' and cleans up the nickname", () => {
            const message = parseClientMessage(
                '{"t":"hello","v":1,"clientId":"abc-123","name":"  Brice  "}',
            );
            assert.deepEqual(message, { t: "hello", v: 1, clientId: "abc-123", name: "Brice" });
        });

        it("rejects an empty or overly long username", () => {
            assert.equal(
                parseClientMessage('{"t":"hello","v":1,"clientId":"a","name":"   "}'),
                null,
            );
            const longName = "x".repeat(17);
            assert.equal(
                parseClientMessage(`{"t":"hello","v":1,"clientId":"a","name":"${longName}"}`),
                null,
            );
        });

        it("rejects a 'hello' without a clientId", () => {
            assert.equal(parseClientMessage('{"t":"hello","v":1,"name":"Brice"}'), null);
        });
    });

    describe("join_room", () => {
        it("puts the code in uppercase", () => {
            assert.deepEqual(parseClientMessage('{"t":"join_room","code":"abcd"}'), {
                t: "join_room",
                code: "ABCD",
            });
        });

        it("rejects any code that does not have 4 letters", () => {
            assert.equal(parseClientMessage('{"t":"join_room","code":"AB1D"}'), null);
            assert.equal(parseClientMessage('{"t":"join_room","code":"ABCDE"}'), null);
        });
    });

    describe("input", () => {
        it("allows for a move, a stop, and a bomb", () => {
            assert.deepEqual(
                parseClientMessage('{"t":"input","seq":1,"cmd":{"k":"move","d":"up"}}'),
                {
                    t: "input",
                    seq: 1,
                    cmd: { k: "move", d: "up" },
                },
            );
            assert.deepEqual(
                parseClientMessage('{"t":"input","seq":2,"cmd":{"k":"move","d":null}}'),
                {
                    t: "input",
                    seq: 2,
                    cmd: { k: "move", d: null },
                },
            );
            assert.deepEqual(parseClientMessage('{"t":"input","seq":3,"cmd":{"k":"bomb"}}'), {
                t: "input",
                seq: 3,
                cmd: { k: "bomb" },
            });
        });

        it("rejects an unknown direction or a negative sequence", () => {
            assert.equal(
                parseClientMessage('{"t":"input","seq":1,"cmd":{"k":"move","d":"diagonal"}}'),
                null,
            );
            assert.equal(parseClientMessage('{"t":"input","seq":-1,"cmd":{"k":"bomb"}}'), null);
        });
    });

    describe("game_over", () => {
        it("allows for a winner or a draw", () => {
            assert.deepEqual(parseClientMessage('{"t":"game_over","winnerSlot":2}'), {
                t: "game_over",
                winnerSlot: 2,
            });
            assert.deepEqual(parseClientMessage('{"t":"game_over","winnerSlot":null}'), {
                t: "game_over",
                winnerSlot: null,
            });
        });

        it("rejects any position outside the 0–3 range", () => {
            assert.equal(parseClientMessage('{"t":"game_over","winnerSlot":4}'), null);
        });
    });
});
