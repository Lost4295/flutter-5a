import { startServer } from "./app.js";

const port = Number(process.env.PORT ?? 8080);
const reconnectGraceMs = optionalNumber(process.env.RECONNECT_GRACE_MS);
const idleTimeoutMs = optionalNumber(process.env.IDLE_TIMEOUT_MS);

const server = await startServer({ port, reconnectGraceMs, idleTimeoutMs });

for (const signal of ["SIGINT", "SIGTERM"] as const) {
    process.once(signal, () => {
        console.log(`[server] ${signal} received, shutting down`);
        server.close().finally(() => process.exit(0));
    });
}

function optionalNumber(value: string | undefined): number | undefined {
    if (value === undefined || value.trim() === "") {
        return undefined;
    }
    const parsed = Number(value);
    return Number.isFinite(parsed) && parsed >= 0 ? parsed : undefined;
}
