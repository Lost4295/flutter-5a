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
    { ok: true; slot: number } | { ok: false; code: "ROOM_FULL" | "GAME_IN_PROGRESS" };

export type LeaveOutcome = "not_member" | "left" | "room_empty" | "host_left_game";

export type StartResult =
    | { ok: true; slots: number[] }
    | { ok: false; code: "NOT_HOST" | "GAME_IN_PROGRESS" | "NOT_ENOUGH_PLAYERS" | "NOT_READY" };

export class Room {
    private readonly players: RoomPlayer[] = [];
    private hostClientId: string;
    private status: "lobby" | "playing" = "lobby";

    constructor(
        readonly code: string,
        hostClientId: string,
        hostName: string,
    ) {
        this.hostClientId = hostClientId;
        this.players.push({ clientId: hostClientId, slot: 0, name: hostName, ready: false });
    }

    get isPlaying(): boolean {
        return this.status === "playing";
    }

    get clientIds(): string[] {
        return this.players.map((player) => player.clientId);
    }

    get hostId(): string {
        return this.hostClientId;
    }

    isHost(clientId: string): boolean {
        return this.hostClientId === clientId;
    }

    slotOf(clientId: string): number | undefined {
        return this.find(clientId)?.slot;
    }

    join(clientId: string, name: string): JoinResult {
        const existing = this.find(clientId);
        if (existing !== undefined) {
            existing.name = name;
            return { ok: true, slot: existing.slot };
        }

        if (this.isPlaying) {
            return { ok: false, code: "GAME_IN_PROGRESS" };
        }

        const slot = this.firstFreeSlot();
        if (slot === undefined) {
            return { ok: false, code: "ROOM_FULL" };
        }

        this.players.push({ clientId, slot, name, ready: false });
        this.players.sort((a, b) => a.slot - b.slot);
        return { ok: true, slot };
    }

    rename(clientId: string, name: string): boolean {
        const player = this.find(clientId);
        if (player === undefined || player.name === name) {
            return false;
        }
        player.name = name;
        return true;
    }

    markOffline(clientId: string): void {
        const player = this.find(clientId);
        if (player !== undefined && !this.isPlaying) {
            player.ready = false;
        }
    }

    leave(clientId: string, canHost: (clientId: string) => boolean = () => true): LeaveOutcome {
        const index = this.players.findIndex((player) => player.clientId === clientId);
        if (index === -1) {
            return "not_member";
        }

        this.players.splice(index, 1);

        if (this.players.length === 0) {
            return "room_empty";
        }

        if (this.isHost(clientId)) {
            if (this.isPlaying) {
                return "host_left_game";
            }
            const nextHost =
                this.players.find((player) => canHost(player.clientId)) ?? this.players[0]!;
            this.hostClientId = nextHost.clientId;
        }

        return "left";
    }

    setReady(clientId: string, ready: boolean): boolean {
        const player = this.find(clientId);
        if (player === undefined || this.isPlaying) {
            return false;
        }

        player.ready = ready;
        return true;
    }

    start(clientId: string): StartResult {
        if (!this.isHost(clientId)) {
            return { ok: false, code: "NOT_HOST" };
        }
        if (this.isPlaying) {
            return { ok: false, code: "GAME_IN_PROGRESS" };
        }
        if (this.players.length < MIN_PLAYERS_TO_START) {
            return { ok: false, code: "NOT_ENOUGH_PLAYERS" };
        }
        const everyGuestReady = this.players.every(
            (player) => player.ready || this.isHost(player.clientId),
        );
        if (!everyGuestReady) {
            return { ok: false, code: "NOT_READY" };
        }

        this.status = "playing";
        return { ok: true, slots: this.players.map((player) => player.slot) };
    }

    end(clientId: string): boolean {
        if (!this.isHost(clientId) || !this.isPlaying) {
            return false;
        }

        this.status = "lobby";
        for (const player of this.players) {
            player.ready = false;
        }
        return true;
    }

    toState(isConnected: (clientId: string) => boolean): RoomState {
        return {
            code: this.code,
            hostSlot: this.find(this.hostClientId)!.slot,
            status: this.status,
            players: this.players.map((player) => ({
                slot: player.slot,
                name: player.name,
                ready: player.ready,
                connected: isConnected(player.clientId),
            })),
        };
    }

    private find(clientId: string): RoomPlayer | undefined {
        return this.players.find((player) => player.clientId === clientId);
    }

    private firstFreeSlot(): number | undefined {
        for (let slot = 0; slot < MAX_PLAYERS; slot++) {
            if (!this.players.some((player) => player.slot === slot)) {
                return slot;
            }
        }
        return undefined;
    }
}
