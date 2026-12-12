import { createServer, type Server } from "node:http";
import { WebSocketServer } from "ws";

import { fromWebSocket } from "./connection.js";
import { GameServer, type Logger } from "./game-server.js";

export const MAX_MESSAGE_SIZE = 16 * 1024;

export type ServerOptions = {
    port: number;
    logger?: Logger;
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

    const wss = new WebSocketServer({ server: httpServer, maxPayload: MAX_MESSAGE_SIZE });
    const gameServer = new GameServer({ logger });

    wss.on("connection", (socket, request) => {
        const connection = fromWebSocket(socket, request.socket.remoteAddress ?? "unknown");
        gameServer.handleConnection(connection);

        socket.on("message", (data, isBinary) => {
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
                close: () => stop(wss, httpServer),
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
