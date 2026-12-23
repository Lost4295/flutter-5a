import type { Connection } from "./connection.js";

export type Client = {
    readonly id: string;
    readonly name: string;
    readonly connection: Connection;
};

export class ClientRegistry {
    private readonly byId = new Map<string, Client>();
    private readonly byConnection = new Map<Connection, Client>();

    get size(): number {
        return this.byId.size;
    }

    register(id: string, name: string, connection: Connection): Connection | undefined {
        const previous = this.byId.get(id)?.connection;
        if (previous !== undefined) {
            this.byConnection.delete(previous);
        }

        const client: Client = { id, name, connection };
        this.byId.set(id, client);
        this.byConnection.set(connection, client);

        return previous !== connection ? previous : undefined;
    }

    findByConnection(connection: Connection): Client | undefined {
        return this.byConnection.get(connection);
    }

    findById(id: string): Client | undefined {
        return this.byId.get(id);
    }

    removeConnection(connection: Connection): Client | undefined {
        const client = this.byConnection.get(connection);
        if (client === undefined) {
            return undefined;
        }

        this.byConnection.delete(connection);
        this.byId.delete(client.id);
        return client;
    }
}
