import { WebSocket } from "ws";

export type ReceivedMessage = { t: string; [key: string]: unknown };

type Waiter = {
    type: string;
    predicate: (message: ReceivedMessage) => boolean;
    resolve: (message: ReceivedMessage) => void;
    reject: (error: Error) => void;
    timer: NodeJS.Timeout;
};

export type CloseEvent = { code: number; reason: string };

export class BotClient {
    readonly history: ReceivedMessage[] = [];
    readonly rawHistory: string[] = [];
    readonly closed: Promise<CloseEvent>;

    private readonly pending: ReceivedMessage[] = [];
    private readonly waiters: Waiter[] = [];
    private readonly listeners: Array<(message: ReceivedMessage, raw: string) => void> = [];

    private constructor(
        private readonly socket: WebSocket,
        readonly name: string,
    ) {
        socket.on("message", (data) => this.receive(data.toString()));
        socket.on("error", () => {});
        this.closed = new Promise((resolve) => {
            socket.once("close", (code, reason) => resolve({ code, reason: reason.toString() }));
        });
    }

    static connect(url: string, name: string): Promise<BotClient> {
        return new Promise((resolve, reject) => {
            const socket = new WebSocket(url);
            socket.once("open", () => resolve(new BotClient(socket, name)));
            socket.once("error", reject);
        });
    }

    async hello(clientId: string, version = 1): Promise<ReceivedMessage> {
        this.send({ t: "hello", v: version, clientId, name: this.name });
        return this.waitFor("welcome");
    }

    send(message: object): void {
        this.sendRaw(JSON.stringify(message));
    }

    sendRaw(text: string): void {
        if (this.socket.readyState === WebSocket.OPEN) {
            this.socket.send(text);
        }
    }

    onMessage(listener: (message: ReceivedMessage, raw: string) => void): void {
        this.listeners.push(listener);
    }

    waitFor(
        type: string,
        predicate: (message: ReceivedMessage) => boolean = () => true,
        timeoutMs = 2000,
    ): Promise<ReceivedMessage> {
        const index = this.pending.findIndex((message) => message.t === type && predicate(message));
        if (index !== -1) {
            const [message] = this.pending.splice(index, 1);
            return Promise.resolve(message!);
        }

        return new Promise((resolve, reject) => {
            const timer = setTimeout(() => {
                this.waiters.splice(this.waiters.indexOf(waiter), 1);
                reject(new Error(`${this.name}: no "${type}" received within ${timeoutMs} ms`));
            }, timeoutMs);
            const waiter: Waiter = { type, predicate, resolve, reject, timer };
            this.waiters.push(waiter);
        });
    }

    count(type: string): number {
        return this.history.filter((message) => message.t === type).length;
    }

    close(): Promise<CloseEvent> {
        this.socket.close();
        return this.closed;
    }

    private receive(raw: string): void {
        const message = JSON.parse(raw) as ReceivedMessage;
        this.history.push(message);
        this.rawHistory.push(raw);
        for (const listener of this.listeners) {
            listener(message, raw);
        }

        const index = this.waiters.findIndex(
            (waiter) => waiter.type === message.t && waiter.predicate(message),
        );
        if (index === -1) {
            this.pending.push(message);
            return;
        }

        const [waiter] = this.waiters.splice(index, 1);
        clearTimeout(waiter!.timer);
        waiter!.resolve(message);
    }
}
