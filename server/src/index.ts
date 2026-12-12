import { startServer } from "./app.js";

const port = Number(process.env.PORT ?? 8080);

const server = await startServer({ port });

for (const signal of ["SIGINT", "SIGTERM"] as const) {
    process.once(signal, () => {
        console.log(`[server] ${signal} received, shutting down`);
        server.close().finally(() => process.exit(0));
    });
}
