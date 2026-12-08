import { createServer } from "node:http";
import { WebSocket, WebSocketServer } from "ws";

import { encode, parseClientMessage, type ServerMessage } from "./protocol.js";

const port = Number(process.env.PORT ?? 8080);

const httpServer = createServer((request, response) => {
    if (request.url === "/health") {
        response.writeHead(200, { "Content-Type": "text/plain" });
        response.end("ok");
        return;
    }
    response.writeHead(404);
    response.end();
});

const wss = new WebSocketServer({ server: httpServer, maxPayload: 16 * 1024 });

function send(socket: WebSocket, message: ServerMessage): void {
    if (socket.readyState === WebSocket.OPEN) {
        socket.send(encode(message));
    }
}

wss.on("connection", (socket, request) => {
    const address = request.socket.remoteAddress;
    console.log(`[ws] connexion from ${address}`);

    socket.on("message", (data, isBinary) => {
        if (isBinary) {
            console.warn(`[ws] binary message ignored: (${address})`);
            return;
        }

        const message = parseClientMessage(data.toString());
        if (message === null) {
            console.warn(`[ws] invalid message ignored (${address})`);
            return;
        }

        switch (message.t) {
            case "ping":
                send(socket, { t: "pong", ts: message.ts });
                break;

            default:
                console.log(`[ws] message "${message.t}" not yet handled`);
        }
    });

    socket.on("close", (code) => {
        console.log(`[ws] disconnection from: ${address} (code ${code})`);
    });
});

httpServer.listen(port, () => {
    console.log(`[server] listening on port: ${port}`);
});
