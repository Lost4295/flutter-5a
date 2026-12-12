import { BotClient, type ReceivedMessage } from "./bot-client.js";

const url = process.argv[2] ?? process.env.SERVER_URL ?? "ws://localhost:8080";
const durationSeconds = Number(process.env.DEMO_SECONDS ?? 5);

const SNAPSHOT_INTERVAL_MS = 50;
const INPUT_INTERVAL_MS = 250;
const PING_INTERVAL_MS = 500;
const ROWS = 13;
const COLUMNS = 15;
const DIRECTIONS = ["up", "down", "left", "right"] as const;
const SPAWNS: ReadonlyArray<readonly [number, number]> = [
    [1.5, 1.5],
    [COLUMNS - 1.5, 1.5],
    [1.5, ROWS - 1.5],
    [COLUMNS - 1.5, ROWS - 1.5],
];

type Direction = (typeof DIRECTIONS)[number];
type Avatar = { x: number; y: number; facing: Direction };

const MOVES: Record<Direction, readonly [number, number]> = {
    up: [0, -1],
    down: [0, 1],
    left: [-1, 0],
    right: [1, 0],
};

class FakeWorld {
    private readonly avatars = new Map<number, Avatar>();
    private readonly events: unknown[][] = [];
    private readonly grid = buildGrid();
    private tick = 0;
    private nextBombId = 0;

    constructor(slots: number[]) {
        for (const slot of slots) {
            const [x, y] = SPAWNS[slot]!;
            this.avatars.set(slot, { x, y, facing: "down" });
        }
    }

    move(slot: number, direction: Direction): void {
        const avatar = this.avatars.get(slot);
        if (avatar === undefined) {
            return;
        }
        const [dx, dy] = MOVES[direction];
        avatar.x = clamp(avatar.x + dx, 1.5, COLUMNS - 1.5);
        avatar.y = clamp(avatar.y + dy, 1.5, ROWS - 1.5);
        avatar.facing = direction;
    }

    placeBomb(slot: number): void {
        this.events.push(["placed", slot, this.nextBombId++]);
    }

    snapshot(): string {
        this.tick += 3;
        const players = [...this.avatars].map(([slot, a]) => [
            slot,
            a.x,
            a.y,
            a.facing,
            true,
            1,
            1,
            2,
            3,
        ]);
        const events = this.events.splice(0);
        return JSON.stringify({
            t: "snapshot",
            tick: this.tick,
            grid: this.grid,
            p: players,
            b: [],
            f: [],
            o: [],
            e: events,
            over: false,
            winner: null,
        });
    }

    positions(): Map<number, Avatar> {
        return this.avatars;
    }
}

function buildGrid(): string {
    const rows: string[] = [];
    for (let row = 0; row < ROWS; row++) {
        let line = "";
        for (let column = 0; column < COLUMNS; column++) {
            const border = row === 0 || column === 0 || row === ROWS - 1 || column === COLUMNS - 1;
            const pillar = row % 2 === 0 && column % 2 === 0;
            line += border || pillar ? "#" : ".";
        }
        rows.push(line);
    }
    return rows.join("\n");
}

function clamp(value: number, min: number, max: number): number {
    return Math.min(max, Math.max(min, value));
}

function sleep(ms: number): Promise<void> {
    return new Promise((resolve) => setTimeout(resolve, ms));
}

function randomItem<T>(items: readonly T[]): T {
    return items[Math.floor(Math.random() * items.length)]!;
}

function step(title: string): void {
    console.log(`\n▶ ${title}`);
}

function trackLatency(bot: BotClient): number[] {
    const samples: number[] = [];
    bot.onMessage((message) => {
        if (message.t === "pong") {
            samples.push(Date.now() - (message.ts as number));
        }
    });
    return samples;
}

function average(values: number[]): string {
    if (values.length === 0) {
        return "-";
    }
    return (values.reduce((sum, value) => sum + value, 0) / values.length).toFixed(1);
}

async function main(): Promise<void> {
    console.log(`Bomberman server demo on ${url}`);
    const runId = Date.now().toString(36);

    step("Connecting 3 bots");
    const host = await BotClient.connect(url, "Host");
    const guests = [await BotClient.connect(url, "Bot-1"), await BotClient.connect(url, "Bot-2")];
    const bots = [host, ...guests];
    for (const bot of bots) {
        await bot.hello(`demo-${bot.name}-${runId}`);
        console.log(`  ${bot.name} identified`);
    }

    step("Creating a room");
    host.send({ t: "create_room" });
    const room = await host.waitFor("room_state");
    console.log(`  Room code: ${room.code}`);

    step("Guests join and get ready");
    for (const guest of guests) {
        guest.send({ t: "join_room", code: room.code });
        const state = await guest.waitFor("room_state");
        const me = (state.players as { name: string; slot: number }[]).find(
            (p) => p.name === guest.name,
        );
        console.log(`  ${guest.name} joined in slot ${me?.slot}`);
        guest.send({ t: "set_ready", ready: true });
    }
    await host.waitFor("room_state", (state) => {
        const players = state.players as { ready: boolean }[];
        return players.length === bots.length && players.slice(1).every((player) => player.ready);
    });
    console.log("  Every guest is ready");

    step("Starting the game");
    host.send({ t: "start_game", seed: 42 });
    const started = await Promise.all(bots.map((bot) => bot.waitFor("game_started")));
    const slots = started[0]!.slots as number[];
    console.log(`  Game started with slots ${slots.join(", ")}`);

    const world = new FakeWorld(slots);
    let inputsReceivedByHost = 0;
    host.onMessage((message: ReceivedMessage) => {
        if (message.t !== "input") {
            return;
        }
        inputsReceivedByHost++;
        const slot = message.slot as number;
        const cmd = message.cmd as { k: string; d?: Direction | null };
        if (cmd.k === "move" && cmd.d) {
            world.move(slot, cmd.d);
        } else if (cmd.k === "bomb") {
            world.placeBomb(slot);
        }
    });

    const latency = new Map(bots.map((bot) => [bot, trackLatency(bot)]));
    const inputsSent = new Map(guests.map((guest) => [guest, 0]));
    const timers: NodeJS.Timeout[] = [
        setInterval(() => host.sendRaw(world.snapshot()), SNAPSHOT_INTERVAL_MS),
        setInterval(() => {
            for (const bot of bots) {
                bot.send({ t: "ping", ts: Date.now() });
            }
        }, PING_INTERVAL_MS),
        ...guests.map((guest) => {
            let seq = 0;
            return setInterval(() => {
                const cmd =
                    Math.random() < 0.15 ? { k: "bomb" } : { k: "move", d: randomItem(DIRECTIONS) };
                guest.send({ t: "input", seq: seq++, cmd });
                inputsSent.set(guest, (inputsSent.get(guest) ?? 0) + 1);
            }, INPUT_INTERVAL_MS);
        }),
    ];

    step(`Playing for ${durationSeconds} s (snapshots every ${SNAPSHOT_INTERVAL_MS} ms)`);
    await sleep(durationSeconds * 1000);
    for (const timer of timers) {
        clearInterval(timer);
    }

    step("Ending the game");
    const winner = randomItem(slots);
    host.send({ t: "game_over", winnerSlot: winner });
    await Promise.all(bots.map((bot) => bot.waitFor("game_over")));
    await Promise.all(
        bots.map((bot) => bot.waitFor("room_state", (state) => state.status === "lobby")),
    );
    console.log(`  Winner: slot ${winner}, room back to the lobby`);

    step("Summary");
    console.table(
        bots.map((bot, index) => ({
            bot: bot.name,
            role: index === 0 ? "host" : "guest",
            slot: slots[index],
            "inputs sent": index === 0 ? "-" : inputsSent.get(bot),
            "inputs received": index === 0 ? inputsReceivedByHost : "-",
            "snapshots received": index === 0 ? "-" : bot.count("snapshot"),
            "avg ping (ms)": average(latency.get(bot) ?? []),
        })),
    );
    console.log("  Final positions (in tiles):");
    for (const [slot, avatar] of world.positions()) {
        console.log(`    slot ${slot}: (${avatar.x}, ${avatar.y}) facing ${avatar.facing}`);
    }

    await Promise.all(bots.map((bot) => bot.close()));
}

main().catch((error: unknown) => {
    console.error(`\n✖ Demo failed: ${error instanceof Error ? error.message : String(error)}`);
    process.exit(1);
});
