import type { RoomState } from "./protocol.js";

export const MAX_PLAYERS = 4;
export const MIN_PLAYERS_TO_START = 2;

export type RoomPlayer = {
    readonly clientId: string;
    readonly slot: number;
    name: string;
    ready: boolean;
};

export type JoinResult =
    { ok: true; slot: number } |
    { ok: false; code: "ROOM_FULL" | "GAME_IN_PROGRESS" };

export type LeaveOutcome = "not_member" | "left" | "room_empty" | "host_left_the_game";

export type StartResult =
    { ok: true; slots: number[] } |
    { ok: false; code: "NOT_HOST" | "GAME_IN_PROGRESS" | "NOT_ENOUGH_PLAYERS" | "NOT_READY" };

export class Room {
    private readonly players: RoomPlayer[] = [];
    private hostClientId: string;
    private status: "lobby" | "playing" = "lobby";

    constructor(
        readonly code: string,
        hostClientId: string,
        hostName: string
    ) {
        this.hostClientId = hostClientId;
        this.players.push({ clientId: hostClientId, slot: 0, name: hostName, ready: false });
    }
}
