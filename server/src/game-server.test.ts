import assert from "node:assert/strict";
import { beforeEach, describe, it } from "node:test";

import { CloseCode, type Connection } from "./connection.js";
import { GameServer, type Logger } from "./game-server.js";
import { PROTOCOL_VERSION, type ServerMessage } from "./protocol.js";

class FakeConnection implements Connection {
    readonly sent: ServerMessage[] = [];
    closed: { code: number; reason: string } | null = null;

    constructor(readonly address = "test") {}

    send(data: string): void {
        this.sent.push(JSON.parse(data) as ServerMessage);
    }

    close(code: number, reason: string): void {
        this.closed = { code, reason };
    }

    lastMessage(): ServerMessage | undefined {
        return this.sent.at(-1);
    }
}

const silentLogger: Logger = { info() {}, warn() {} };

function hello(clientId = "client-1", version = PROTOCOL_VERSION): string {
    return JSON.stringify({ t: "hello", v: version, clientId, name: "Alice" });
}

describe("GameServer", () => {
    let server: GameServer;
    let connection: FakeConnection;

    beforeEach(() => {
        server = new GameServer(silentLogger);
        connection = new FakeConnection();
        server.handleConnection(connection);
    });

    describe("hello", () => {
        it("replies with welcome to a valid hello", () => {
            server.handleMessage(connection, hello());

            assert.deepEqual(connection.lastMessage(), {
                t: "welcome",
                clientId: "client-1",
                room: null,
            });
            assert.equal(server.clientCount, 1);
        });

        it("rejects another protocol version and closes the connection", () => {
            server.handleMessage(connection, hello("client-1", PROTOCOL_VERSION + 1));

            assert.equal(connection.lastMessage()?.t, "error");
            assert.equal(connection.closed?.code, CloseCode.ProtocolMismatch);
            assert.equal(server.clientCount, 0);
        });

        it("ignores a second hello on the same connection", () => {
            server.handleMessage(connection, hello());
            server.handleMessage(connection, hello("client-2"));

            assert.equal(connection.sent.length, 1);
            assert.equal(server.clientCount, 1);
        });
    });

    describe("before hello", () => {
        it("answers ping", () => {
            server.handleMessage(connection, '{"t":"ping","ts":42}');

            assert.deepEqual(connection.lastMessage(), { t: "pong", ts: 42 });
        });

        it("ignores any other message", () => {
            server.handleMessage(connection, '{"t":"create_room"}');

            assert.equal(connection.sent.length, 0);
        });
    });

    describe("reconnection", () => {
        it("closes the previous connection when the same client says hello again", () => {
            server.handleMessage(connection, hello());

            const newConnection = new FakeConnection();
            server.handleConnection(newConnection);
            server.handleMessage(newConnection, hello());

            assert.equal(connection.closed?.code, CloseCode.Replaced);
            assert.equal(newConnection.lastMessage()?.t, "welcome");
            assert.equal(server.clientCount, 1);
        });

        it("keeps the new connection when the replaced one finishes closing", () => {
            server.handleMessage(connection, hello());
            const newConnection = new FakeConnection();
            server.handleConnection(newConnection);
            server.handleMessage(newConnection, hello());

            server.handleClose(connection);

            assert.equal(server.clientCount, 1);
        });
    });

    describe("disconnection", () => {
        it("forgets a client when its connection closes", () => {
            server.handleMessage(connection, hello());

            server.handleClose(connection);

            assert.equal(server.clientCount, 0);
        });
    });
});
