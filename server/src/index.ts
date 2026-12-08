import { createServer } from "node:http";
import { WebSocketServer } from "ws";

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

wss.on("connection", (socket, request) => {
    const address = request.socket.remoteAddress;
    console.log(`[ws] connexion from ${address}`);

    socket.on("message", (data) => {
        console.log(`[ws] message received: ${data.toString()}`);
    });

    socket.on("close", (code) => {
        console.log(`[ws] disconnection of ${address} (code ${code})`);
    });
});

httpServer.listen(port, () => {
    console.log(`[server] listening on port: ${port}`);
});
