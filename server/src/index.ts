import { createServer } from "node:http";
import { WebSocketServer } from "ws";

import { fromWebSocket } from "./connection.js";
import { GameServer } from "./game-server.js";

const port = Number(process.env.PORT ?? 8080);
const maxMessageSize = 16 * 1024;

const httpServer = createServer((request, response) => {
    if (request.url === "/health") {
        response.writeHead(200, { "Content-Type": "text/plain" });
        response.end("ok");
        return;
    }
    response.writeHead(404);
    response.end();
});

const wss = new WebSocketServer({ server: httpServer, maxPayload: maxMessageSize });
const gameServer = new GameServer();

wss.on("connection", (socket, request) => {
    const connection = fromWebSocket(socket, request.socket.remoteAddress ?? "unknown");
    gameServer.handleConnection(connection);

    socket.on("message", (data, isBinary) => {
        if (isBinary) {
            console.warn(`[ws] binary message ignored (${connection.address})`);
            return;
        }
        gameServer.handleMessage(connection, data.toString());
    });

    socket.on("close", () => {
        gameServer.handleClose(connection);
    });
});

httpServer.listen(port, () => {
    console.log(`[server] listening on port ${port}`);
});
