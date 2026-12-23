import type { Connection } from "../connection.js";
import type { GameServer, Logger, Timers } from "../game-server.js";
import { PROTOCOL_VERSION, type ServerMessage } from "../protocol.js";

export class FakeConnection implements Connection {
    readonly sent: ServerMessage[] = [];
    readonly raw: string[] = [];
    closed: { code: number; reason: string } | null = null;

    constructor(readonly address = "test") {}

    send(data: string): void {
        this.raw.push(data);
        this.sent.push(JSON.parse(data) as ServerMessage);
    }

    close(code: number, reason: string): void {
        this.closed = { code, reason };
    }

    lastMessage(): ServerMessage | undefined {
        return this.sent.at(-1);
    }

    messagesOfType<T extends ServerMessage["t"]>(t: T): Extract<ServerMessage, { t: T }>[] {
        return this.sent.filter(
            (message): message is Extract<ServerMessage, { t: T }> => message.t === t,
        );
    }

    clear(): void {
        this.sent.length = 0;
        this.raw.length = 0;
    }
}

export const silentLogger: Logger = { info() {}, warn() {} };

export const ROOM_CODE_LETTER_COUNT = 24;

export function letterIndexRandom(indexes: number[]): () => number {
    let position = 0;
    return () => {
        const index = indexes[position % indexes.length] ?? 0;
        position++;
        return index / ROOM_CODE_LETTER_COUNT;
    };
}

export function sequentialRandom(): () => number {
    let index = 0;
    return () => {
        const value = (index % ROOM_CODE_LETTER_COUNT) / ROOM_CODE_LETTER_COUNT;
        index++;
        return value;
    };
}

export function helloMessage(
    clientId: string,
    name = clientId,
    version = PROTOCOL_VERSION,
): string {
    return JSON.stringify({ t: "hello", v: version, clientId, name });
}

export function connectClient(
    server: GameServer,
    clientId: string,
    name = clientId,
): FakeConnection {
    const connection = new FakeConnection(clientId);
    server.handleConnection(connection);
    server.handleMessage(connection, helloMessage(clientId, name));
    connection.clear();
    return connection;
}

export function sendTo(server: GameServer, connection: FakeConnection, message: object): void {
    server.handleMessage(connection, JSON.stringify(message));
}

type ScheduledCall = { id: number; at: number; callback: () => void };

export class FakeTimers implements Timers {
    private now = 0;
    private nextId = 1;
    private scheduled: ScheduledCall[] = [];

    get pending(): number {
        return this.scheduled.length;
    }

    setTimeout(callback: () => void, delayMs: number): unknown {
        const call = { id: this.nextId++, at: this.now + delayMs, callback };
        this.scheduled.push(call);
        return call.id;
    }

    clearTimeout(handle: unknown): void {
        this.scheduled = this.scheduled.filter((call) => call.id !== handle);
    }

    advance(ms: number): void {
        const target = this.now + ms;
        for (;;) {
            const due = this.scheduled
                .filter((call) => call.at <= target)
                .sort((a, b) => a.at - b.at || a.id - b.id)[0];
            if (due === undefined) {
                break;
            }
            this.scheduled = this.scheduled.filter((call) => call !== due);
            this.now = due.at;
            due.callback();
        }
        this.now = target;
    }
}
