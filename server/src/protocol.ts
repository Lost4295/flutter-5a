export const PROTOCOL_VERSION = 1;

export type Direction = "up" | "down" | "left" | "right";

export type InputCommand = { k: "move"; d: Direction | null } | { k: "bomb" };

export type PlayerInfo = {
    slot: number;
    name: string;
    ready: boolean;
    connected: boolean;
};

export type RoomState = {
    code: string;
    hostSlot: number;
    status: "lobby" | "playing";
    players: PlayerInfo[];
};

export type RoomView = RoomState & { yourSlot: number };

export type ErrorCode =
    | "PROTOCOL_MISMATCH"
    | "ROOM_NOT_FOUND"
    | "ROOM_FULL"
    | "GAME_IN_PROGRESS"
    | "NOT_HOST"
    | "NOT_ENOUGH_PLAYERS"
    | "NOT_READY"
    | "ROOM_CLOSED";

export type ClientMessage =
    | { t: "hello"; v: number; clientId: string; name: string }
    | { t: "ping"; ts: number }
    | { t: "create_room" }
    | { t: "join_room"; code: string }
    | { t: "leave_room" }
    | { t: "set_ready"; ready: boolean }
    | { t: "start_game"; seed: number }
    | { t: "input"; seq: number; cmd: InputCommand }
    | { t: "snapshot" }
    | { t: "game_over"; winnerSlot: number | null };

export type ClientMessageOf<T extends ClientMessage["t"]> = Extract<ClientMessage, { t: T }>;

export type ServerMessage =
    | { t: "welcome"; clientId: string; room: RoomView | null }
    | { t: "pong"; ts: number }
    | ({ t: "room_state" } & RoomView)
    | { t: "game_started"; seed: number; slots: number[] }
    | { t: "input"; slot: number; seq: number; cmd: InputCommand }
    | { t: "game_over"; winnerSlot: number | null }
    | { t: "error"; code: ErrorCode; message: string };

export function encode(message: ServerMessage): string {
    return JSON.stringify(message);
}

const DIRECTIONS: readonly Direction[] = ["up", "down", "left", "right"];
const ROOM_CODE_PATTERN = /^[A-Z]{4}$/;
const MAX_NAME_LENGTH = 16;
const MAX_CLIENT_ID_LENGTH = 64;
const MAX_SLOT = 3;

export function parseClientMessage(raw: string): ClientMessage | null {
    let data: unknown;
    try {
        data = JSON.parse(raw);
    } catch {
        return null;
    }

    if (!isRecord(data) || typeof data.t !== "string") {
        return null;
    }

    switch (data.t) {
        case "hello": {
            const { v, clientId, name } = data;
            if (!isInteger(v)) return null;
            if (!isNonEmptyString(clientId, MAX_CLIENT_ID_LENGTH)) return null;
            if (typeof name !== "string") return null;
            const trimmedName = name.trim();
            if (!isNonEmptyString(trimmedName, MAX_NAME_LENGTH)) return null;
            return { t: "hello", v, clientId, name: trimmedName };
        }

        case "ping": {
            if (typeof data.ts !== "number" || !Number.isFinite(data.ts)) return null;
            return { t: "ping", ts: data.ts };
        }

        case "create_room":
            return { t: "create_room" };

        case "join_room": {
            if (typeof data.code !== "string") return null;
            const code = data.code.trim().toUpperCase();
            if (!ROOM_CODE_PATTERN.test(code)) return null;
            return { t: "join_room", code };
        }

        case "leave_room":
            return { t: "leave_room" };

        case "set_ready": {
            if (typeof data.ready !== "boolean") return null;
            return { t: "set_ready", ready: data.ready };
        }

        case "start_game": {
            if (!isInteger(data.seed)) return null;
            return { t: "start_game", seed: data.seed };
        }

        case "input": {
            const cmd = parseInputCommand(data.cmd);
            if (!isInteger(data.seq) || data.seq < 0 || cmd === null) return null;
            return { t: "input", seq: data.seq, cmd };
        }

        case "snapshot":
            return { t: "snapshot" };

        case "game_over": {
            const { winnerSlot } = data;
            if (winnerSlot !== null && !isSlot(winnerSlot)) return null;
            return { t: "game_over", winnerSlot };
        }

        default:
            return null;
    }
}

function parseInputCommand(value: unknown): InputCommand | null {
    if (!isRecord(value)) return null;

    if (value.k === "bomb") {
        return { k: "bomb" };
    }

    if (value.k === "move") {
        const { d } = value;
        if (d === null) return { k: "move", d: null };
        if (isDirection(d)) return { k: "move", d };
    }

    return null;
}

function isRecord(value: unknown): value is Record<string, unknown> {
    return typeof value === "object" && value !== null && !Array.isArray(value);
}

function isInteger(value: unknown): value is number {
    return Number.isInteger(value);
}

function isNonEmptyString(value: unknown, maxLength: number): value is string {
    return typeof value === "string" && value.length > 0 && value.length <= maxLength;
}

function isDirection(value: unknown): value is Direction {
    return DIRECTIONS.includes(value as Direction);
}

function isSlot(value: unknown): value is number {
    return isInteger(value) && value >= 0 && value <= MAX_SLOT;
}
