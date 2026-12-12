import { WebSocket } from "ws";

export interface Connection {
    readonly address: string;
    send(data: string): void;
    close(code: number, reason: string): void;
}

export const CloseCode = {
    ProtocolMismatch: 4000,
    Replaced: 4001,
} as const;

export function fromWebSocket(socket: WebSocket, address: string): Connection {
    return {
        address,
        send(data) {
            if (socket.readyState === WebSocket.OPEN) {
                socket.send(data);
            }
        },
        close(code, reason) {
            socket.close(code, reason);
        },
    };
}
