import { ClientRegistry, type Client } from "./client-registry.js";
import { CloseCode, type Connection } from "./connection.js";
import {
    PROTOCOL_VERSION,
    encode,
    parseClientMessage,
    type ClientMessage,
    type ClientMessageOf,
    type ErrorCode,
    type RoomView,
    type ServerMessage,
} from "./protocol.js";
import { Room } from "./room.js";

export interface Logger {
    info(message: string): void;
    warn(message: string): void;
}

export interface Timers {
    setTimeout(callback: () => void, delayMs: number): unknown;
    clearTimeout(handle: unknown): void;
}

export type GameServerOptions = {
    logger?: Logger;
    random?: () => number;
    reconnectGraceMs?: number;
    timers?: Timers;
};

export const DEFAULT_RECONNECT_GRACE_MS = 30_000;

const systemTimers: Timers = {
    setTimeout: (callback, delayMs) => setTimeout(callback, delayMs),
    clearTimeout: (handle) => clearTimeout(handle as NodeJS.Timeout),
};

const ROOM_CODE_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ";
const ROOM_CODE_LENGTH = 4;

const ERROR_MESSAGES: Record<ErrorCode, string> = {
    PROTOCOL_MISMATCH: `Server expects protocol version ${PROTOCOL_VERSION}`,
    ROOM_NOT_FOUND: "No room with this code",
    ROOM_FULL: "The room is full",
    GAME_IN_PROGRESS: "A game is already in progress in this room",
    NOT_HOST: "Only the host can do this",
    NOT_ENOUGH_PLAYERS: "At least 2 players are needed to start",
    NOT_READY: "Every player must be ready",
    ROOM_CLOSED: "The room has been closed",
};

export class GameServer {
    private readonly clients = new ClientRegistry();
    private readonly rooms = new Map<string, Room>();
    private readonly roomCodeByClientId = new Map<string, string>();
    private readonly graceTimers = new Map<string, unknown>();
    private readonly logger: Logger;
    private readonly random: () => number;
    private readonly reconnectGraceMs: number;
    private readonly timers: Timers;

    constructor(options: GameServerOptions = {}) {
        this.logger = options.logger ?? console;
        this.random = options.random ?? Math.random;
        this.reconnectGraceMs = options.reconnectGraceMs ?? DEFAULT_RECONNECT_GRACE_MS;
        this.timers = options.timers ?? systemTimers;
    }

    get clientCount(): number {
        return this.clients.size;
    }

    get roomCount(): number {
        return this.rooms.size;
    }

    get awayCount(): number {
        return this.graceTimers.size;
    }

    dispose(): void {
        for (const handle of this.graceTimers.values()) {
            this.timers.clearTimeout(handle);
        }
        this.graceTimers.clear();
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

        this.handleClientMessage(client, message, raw);
    }

    handleClose(connection: Connection): void {
        const client = this.clients.removeConnection(connection);
        if (client === undefined) {
            this.logger.info(`[ws] anonymous connection closed (${connection.address})`);
            return;
        }

        const room = this.roomOf(client.id);
        if (room === undefined) {
            this.logger.info(`[ws] ${client.name} disconnected`);
            return;
        }

        this.logger.info(
            `[ws] ${client.name} disconnected, slot kept in room ${room.code} for ${this.reconnectGraceMs} ms`,
        );
        room.markOffline(client.id);
        const handle = this.timers.setTimeout(
            () => this.expireGrace(client.id, client.name),
            this.reconnectGraceMs,
        );
        this.graceTimers.set(client.id, handle);
        this.broadcastRoomState(room);
    }

    private expireGrace(clientId: string, name: string): void {
        this.graceTimers.delete(clientId);
        this.logger.info(`[ws] ${name} did not come back in time`);
        this.leaveCurrentRoom(clientId);
    }

    private cancelGrace(clientId: string): boolean {
        const handle = this.graceTimers.get(clientId);
        if (handle === undefined) {
            return false;
        }
        this.timers.clearTimeout(handle);
        this.graceTimers.delete(clientId);
        return true;
    }

    private handleHello(connection: Connection, message: ClientMessageOf<"hello">): void {
        if (message.v !== PROTOCOL_VERSION) {
            this.sendError(connection, "PROTOCOL_MISMATCH");
            connection.close(CloseCode.ProtocolMismatch, "protocol mismatch");
            return;
        }

        const known = this.clients.findByConnection(connection);
        if (known !== undefined) {
            if (known.id === message.clientId) {
                this.rename(known, message.name);
            } else {
                this.logger.warn(`[ws] duplicate hello ignored (${connection.address})`);
            }
            return;
        }

        const previous = this.clients.register(message.clientId, message.name, connection);
        const cameBack = this.cancelGrace(message.clientId);
        if (previous !== undefined) {
            this.logger.info(`[ws] ${message.name} reconnected, closing previous connection`);
            previous.close(CloseCode.Replaced, "replaced by a new connection");
        } else if (cameBack) {
            this.logger.info(`[ws] ${message.name} came back in time`);
        } else {
            this.logger.info(`[ws] ${message.name} identified`);
        }

        const room = this.roomOf(message.clientId);
        const renamed = room?.rename(message.clientId, message.name) ?? false;
        this.send(connection, {
            t: "welcome",
            clientId: message.clientId,
            room: room === undefined ? null : this.viewFor(room, message.clientId),
        });
        if (room !== undefined && (cameBack || renamed)) {
            this.broadcastRoomState(room, message.clientId);
        }
    }

    private rename(client: Client, name: string): void {
        if (client.name === name) {
            return;
        }
        this.logger.info(`[ws] ${client.name} is now called ${name}`);
        this.clients.register(client.id, name, client.connection);
        const room = this.roomOf(client.id);
        if (room !== undefined && room.rename(client.id, name)) {
            this.broadcastRoomState(room);
        }
    }

    private handleClientMessage(client: Client, message: ClientMessage, raw: string): void {
        switch (message.t) {
            case "create_room":
                this.createRoom(client);
                break;
            case "join_room":
                this.joinRoom(client, message.code);
                break;
            case "leave_room":
                this.leaveCurrentRoom(client.id);
                break;
            case "set_ready":
                this.setReady(client, message.ready);
                break;
            case "start_game":
                this.startGame(client, message.seed);
                break;
            case "input":
                this.relayInput(client, message);
                break;
            case "snapshot":
                this.relaySnapshot(client, raw);
                break;
            case "game_over":
                this.endGame(client, message.winnerSlot);
                break;
            default:
                this.logger.warn(`[ws] unexpected "${message.t}" from ${client.name}`);
        }
    }

    private createRoom(client: Client): void {
        this.leaveCurrentRoom(client.id);

        const room = new Room(this.generateRoomCode(), client.id, client.name);
        this.rooms.set(room.code, room);
        this.roomCodeByClientId.set(client.id, room.code);

        this.logger.info(`[room] ${client.name} created room ${room.code}`);
        this.broadcastRoomState(room);
    }

    private joinRoom(client: Client, code: string): void {
        const room = this.rooms.get(code);
        if (room === undefined) {
            this.sendError(client.connection, "ROOM_NOT_FOUND");
            return;
        }

        const result = room.join(client.id, client.name);
        if (!result.ok) {
            this.sendError(client.connection, result.code);
            return;
        }

        if (this.roomOf(client.id) !== room) {
            this.leaveCurrentRoom(client.id);
        }
        this.roomCodeByClientId.set(client.id, room.code);
        this.logger.info(`[room] ${client.name} joined room ${room.code} in slot ${result.slot}`);
        this.broadcastRoomState(room);
    }

    private leaveCurrentRoom(clientId: string): void {
        const room = this.roomOf(clientId);
        if (room === undefined) {
            return;
        }

        this.roomCodeByClientId.delete(clientId);
        this.cancelGrace(clientId);
        const outcome = room.leave(clientId, (id) => this.clients.findById(id) !== undefined);

        switch (outcome) {
            case "not_member":
                return;
            case "room_empty":
                this.rooms.delete(room.code);
                this.logger.info(`[room] room ${room.code} closed: empty`);
                return;
            case "host_left_game":
                this.closeRoom(room);
                return;
            case "left":
                this.broadcastRoomState(room);
                return;
        }
    }

    private setReady(client: Client, ready: boolean): void {
        const room = this.roomOf(client.id);
        if (room === undefined || !room.setReady(client.id, ready)) {
            this.logger.warn(`[room] set_ready ignored for ${client.name}`);
            return;
        }

        this.broadcastRoomState(room);
    }

    private startGame(client: Client, seed: number): void {
        const room = this.roomOf(client.id);
        if (room === undefined) {
            this.logger.warn(`[room] start_game ignored: ${client.name} is not in a room`);
            return;
        }

        const result = room.start(client.id);
        if (!result.ok) {
            this.sendError(client.connection, result.code);
            return;
        }

        this.logger.info(`[room] game started in room ${room.code}`);
        this.broadcast(room, { t: "game_started", seed, slots: result.slots });
        this.broadcastRoomState(room);
    }

    private relayInput(client: Client, message: ClientMessageOf<"input">): void {
        const room = this.runningGameOf(client, "input");
        if (room === undefined) {
            return;
        }

        const slot = room.slotOf(client.id);
        if (room.isHost(client.id) || slot === undefined) {
            this.logger.warn(`[game] input ignored: ${client.name} is the host`);
            return;
        }

        const host = this.clients.findById(room.hostId);
        host?.connection.send(encode({ t: "input", slot, seq: message.seq, cmd: message.cmd }));
    }

    private relaySnapshot(client: Client, raw: string): void {
        const room = this.runningGameOf(client, "snapshot");
        if (room === undefined) {
            return;
        }

        if (!room.isHost(client.id)) {
            this.logger.warn(`[game] snapshot ignored: ${client.name} is not the host`);
            return;
        }

        for (const clientId of room.clientIds) {
            if (clientId !== client.id) {
                this.clients.findById(clientId)?.connection.send(raw);
            }
        }
    }

    private endGame(client: Client, winnerSlot: number | null): void {
        const room = this.roomOf(client.id);
        if (room === undefined || !room.end(client.id)) {
            this.logger.warn(`[game] game_over ignored from ${client.name}`);
            return;
        }

        this.logger.info(`[game] game over in room ${room.code}, winner slot ${winnerSlot}`);
        this.broadcast(room, { t: "game_over", winnerSlot });
        this.broadcastRoomState(room);
    }

    private runningGameOf(client: Client, messageType: string): Room | undefined {
        const room = this.roomOf(client.id);
        if (room === undefined || !room.isPlaying) {
            this.logger.warn(
                `[game] ${messageType} ignored: ${client.name} is not in a running game`,
            );
            return undefined;
        }
        return room;
    }

    private closeRoom(room: Room): void {
        this.rooms.delete(room.code);
        for (const clientId of room.clientIds) {
            this.roomCodeByClientId.delete(clientId);
            this.cancelGrace(clientId);
            const connection = this.clients.findById(clientId)?.connection;
            if (connection !== undefined) {
                this.sendError(connection, "ROOM_CLOSED");
            }
        }
        this.logger.info(`[room] room ${room.code} closed: host left during the game`);
    }

    private roomOf(clientId: string): Room | undefined {
        const code = this.roomCodeByClientId.get(clientId);
        return code === undefined ? undefined : this.rooms.get(code);
    }

    private viewFor(room: Room, clientId: string): RoomView {
        const state = room.toState((id) => this.clients.findById(id) !== undefined);
        return { ...state, yourSlot: room.slotOf(clientId) ?? -1 };
    }

    private broadcastRoomState(room: Room, exceptClientId?: string): void {
        for (const clientId of room.clientIds) {
            if (clientId === exceptClientId) {
                continue;
            }
            const connection = this.clients.findById(clientId)?.connection;
            connection?.send(encode({ t: "room_state", ...this.viewFor(room, clientId) }));
        }
    }

    private broadcast(room: Room, message: ServerMessage): void {
        const data = encode(message);
        for (const clientId of room.clientIds) {
            this.clients.findById(clientId)?.connection.send(data);
        }
    }

    private generateRoomCode(): string {
        for (;;) {
            let code = "";
            for (let i = 0; i < ROOM_CODE_LENGTH; i++) {
                const index = Math.floor(this.random() * ROOM_CODE_LETTERS.length);
                code += ROOM_CODE_LETTERS.charAt(index);
            }
            if (!this.rooms.has(code)) {
                return code;
            }
        }
    }

    private sendError(connection: Connection, code: ErrorCode): void {
        this.send(connection, { t: "error", code, message: ERROR_MESSAGES[code] });
    }

    private send(connection: Connection, message: ServerMessage): void {
        connection.send(encode(message));
    }
}
