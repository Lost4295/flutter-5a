import assert from "node:assert/strict";
import { after, before, describe, it } from "node:test";

import { MAX_MESSAGE_SIZE, startServer, type RunningServer } from "./app.js";
import { CloseCode } from "./connection.js";
import { silentLogger } from "./testing/fakes.js";
import { BotClient } from "./tools/bot-client.js";

describe("server over real WebSocket connections", () => {
    let server: RunningServer;
    let url: string;
    const openClients: BotClient[] = [];

    before(async () => {
        server = await startServer({ port: 0, logger: silentLogger });
        url = `ws://127.0.0.1:${server.port}`;
    });

    after(async () => {
        await Promise.all(openClients.map((client) => client.close()));
        await server.close();
    });

    async function connect(name: string): Promise<BotClient> {
        const client = await BotClient.connect(url, name);
        openClients.push(client);
        return client;
    }

    async function startGameWith(names: string[]): Promise<BotClient[]> {
        const clients = await Promise.all(names.map((name) => connect(name)));
        await Promise.all(clients.map((client) => client.hello(`${client.name}-id`)));

        const [host, ...guests] = clients;
        host!.send({ t: "create_room" });
        const created = await host!.waitFor("room_state");

        for (const guest of guests) {
            guest.send({ t: "join_room", code: created.code });
            await guest.waitFor("room_state");
            guest.send({ t: "set_ready", ready: true });
        }
        await host!.waitFor("room_state", (state) => {
            const players = state.players as { ready: boolean }[];
            return players.length === names.length && players.slice(1).every((p) => p.ready);
        });

        host!.send({ t: "start_game", seed: 42 });
        await Promise.all(clients.map((client) => client.waitFor("game_started")));
        return clients;
    }

    it("answers the health check", async () => {
        const response = await fetch(`http://127.0.0.1:${server.port}/health`);

        assert.equal(response.status, 200);
        assert.equal(await response.text(), "ok");
    });

    it("plays a full game with a host and two guests", async () => {
        const [host, bob, carol] = await startGameWith(["host-a", "bob-a", "carol-a"]);

        bob!.send({ t: "input", seq: 1, cmd: { k: "move", d: "up" } });
        carol!.send({ t: "input", seq: 1, cmd: { k: "bomb" } });
        const bobInput = await host!.waitFor("input", (message) => message.slot === 1);
        const carolInput = await host!.waitFor("input", (message) => message.slot === 2);
        assert.deepEqual(bobInput.cmd, { k: "move", d: "up" });
        assert.deepEqual(carolInput.cmd, { k: "bomb" });

        const snapshot = '{"t":"snapshot","tick":3,"extra":[1,2,3]}';
        host!.sendRaw(snapshot);
        await bob!.waitFor("snapshot");
        await carol!.waitFor("snapshot");
        assert.equal(bob!.rawHistory.at(-1), snapshot);
        assert.equal(carol!.rawHistory.at(-1), snapshot);

        host!.send({ t: "game_over", winnerSlot: 2 });
        for (const client of [host!, bob!, carol!]) {
            const over = await client.waitFor("game_over");
            assert.equal(over.winnerSlot, 2);
            await client.waitFor("room_state", (state) => state.status === "lobby");
        }
    });

    it("closes the room for the guests when the host disconnects during a game", async () => {
        const [host, guest] = await startGameWith(["host-b", "guest-b"]);

        await host!.close();

        const error = await guest!.waitFor("error");
        assert.equal(error.code, "ROOM_CLOSED");
    });

    it("closes the previous connection when the same client reconnects", async () => {
        const first = await connect("dave");
        await first.hello("dave-id");

        const second = await connect("dave");
        await second.hello("dave-id");

        const event = await first.closed;
        assert.equal(event.code, CloseCode.Replaced);
    });

    it("closes the connection when a message is bigger than the limit", async () => {
        const client = await connect("eve");

        client.sendRaw("x".repeat(MAX_MESSAGE_SIZE + 1));

        const event = await client.closed;
        assert.equal(event.code, 1009);
    });
});
