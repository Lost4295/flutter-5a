import { createServer, type Server } from "node:http";
import { WebSocketServer } from "ws";

import { fromWebSocket } from "./connection.js";
import { GameServer, type Logger } from "./game-server.js";

export const MAX_MESSAGE_SIZE = 16 * 1024;
export const DEFAULT_IDLE_TIMEOUT_MS = 15_000;

export type ServerOptions = {
    port: number;
    logger?: Logger;
    reconnectGraceMs?: number;
    idleTimeoutMs?: number;
};

export type RunningServer = {
    readonly port: number;
    close(): Promise<void>;
};

export function startServer(options: ServerOptions): Promise<RunningServer> {
    const logger = options.logger ?? console;

    const httpServer = createServer((request, response) => {
        if (request.url === "/health") {
            response.writeHead(200, { "Content-Type": "text/plain" });
            response.end("ok");
            return;
        }
        response.writeHead(404);
        response.end();
    });

    const idleTimeoutMs = options.idleTimeoutMs ?? DEFAULT_IDLE_TIMEOUT_MS;
    const wss = new WebSocketServer({ server: httpServer, maxPayload: MAX_MESSAGE_SIZE });
    const gameServer = new GameServer({ logger, reconnectGraceMs: options.reconnectGraceMs });

    wss.on("connection", (socket, request) => {
        const connection = fromWebSocket(socket, request.socket.remoteAddress ?? "unknown");
        gameServer.handleConnection(connection);

        let idleTimer: NodeJS.Timeout | undefined;
        const restartIdleTimer = () => {
            clearTimeout(idleTimer);
            idleTimer = setTimeout(() => {
                logger.warn(
                    `[ws] no message for ${idleTimeoutMs} ms, dropping ${connection.address}`,
                );
                socket.terminate();
            }, idleTimeoutMs);
        };
        restartIdleTimer();

        socket.on("message", (data, isBinary) => {
            restartIdleTimer();
            if (isBinary) {
                logger.warn(`[ws] binary message ignored (${connection.address})`);
                return;
            }
            gameServer.handleMessage(connection, data.toString());
        });

        socket.on("error", (error) => {
            logger.warn(`[ws] socket error (${connection.address}): ${error.message}`);
        });

        socket.on("close", () => {
            clearTimeout(idleTimer);
            gameServer.handleClose(connection);
        });
    });

    return new Promise((resolve, reject) => {
        httpServer.once("error", reject);
        httpServer.listen(options.port, () => {
            const port = listeningPort(httpServer, options.port);
            logger.info(`[server] listening on port ${port}`);
            resolve({
                port,
                close: () => {
                    gameServer.dispose();
                    return stop(wss, httpServer);
                },
            });
        });
    });
}

function listeningPort(httpServer: Server, fallback: number): number {
    const address = httpServer.address();
    return typeof address === "object" && address !== null ? address.port : fallback;
}

function stop(wss: WebSocketServer, httpServer: Server): Promise<void> {
    for (const socket of wss.clients) {
        socket.terminate();
    }
    wss.close();
    return new Promise((resolve, reject) => {
        httpServer.close((error) => (error ? reject(error) : resolve()));
    });
}
