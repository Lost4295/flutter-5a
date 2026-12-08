import { ClientRegistry } from "./client-registry.js";
import { CloseCode, type Connection } from "./connection.js";
import {
    PROTOCOL_VERSION,
    encode,
    parseClientMessage,
    type ClientMessageOf,
    type ServerMessage,
} from "./protocol.js";

export interface Logger {
    info(message: string): void;
    warn(message: string): void;
}

export class GameServer {
    private readonly clients = new ClientRegistry();

    constructor(private readonly logger: Logger = console) {}

    get clientCount(): number {
        return this.clients.size;
    }

    handleConnection(connection: Connection): void {
        this.logger.info(`[ws] connection from ${connection.address}`);
    }

    handleMessage(connection: Connection, raw: string): void {
        const message = parseClientMessage(raw);
        if (message === null) {
            this.logger.warn(`[ws] invalid message ignored (${connection.address})`);
            return;
        }

        if (message.t === "ping") {
            this.send(connection, { t: "pong", ts: message.ts });
            return;
        }

        if (message.t === "hello") {
            this.handleHello(connection, message);
            return;
        }

        const client = this.clients.findByConnection(connection);
        if (client === undefined) {
            this.logger.warn(`[ws] "${message.t}" ignored: no hello yet (${connection.address})`);
            return;
        }

        this.logger.info(`[ws] "${message.t}" from ${client.name} not handled yet`);
    }

    handleClose(connection: Connection): void {
        const client = this.clients.removeConnection(connection);
        if (client === undefined) {
            this.logger.info(`[ws] anonymous connection closed (${connection.address})`);
            return;
        }

        this.logger.info(`[ws] ${client.name} disconnected`);
    }

    private handleHello(connection: Connection, message: ClientMessageOf<"hello">): void {
        if (message.v !== PROTOCOL_VERSION) {
            this.send(connection, {
                t: "error",
                code: "PROTOCOL_MISMATCH",
                message: `Server expects protocol version ${PROTOCOL_VERSION}`,
            });
            connection.close(CloseCode.ProtocolMismatch, "protocol mismatch");
            return;
        }

        if (this.clients.findByConnection(connection) !== undefined) {
            this.logger.warn(`[ws] duplicate hello ignored (${connection.address})`);
            return;
        }

        const previous = this.clients.register(message.clientId, message.name, connection);
        if (previous !== undefined) {
            this.logger.info(`[ws] ${message.name} reconnected, closing previous connection`);
            previous.close(CloseCode.Replaced, "replaced by a new connection");
        } else {
            this.logger.info(`[ws] ${message.name} identified`);
        }

        this.send(connection, { t: "welcome", clientId: message.clientId, room: null });
    }

    private send(connection: Connection, message: ServerMessage): void {
        connection.send(encode(message));
    }
}
