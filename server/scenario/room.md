# Scénario de test — Étape 1.4 : salons et lobby

**Phase 1 — Serveur minimal** › 1.4 Salons et lobby

Objectif : vérifier sur de vraies connexions WebSocket la création d'un salon, l'arrivée et le départ des joueurs, l'état « prêt », le lancement de la partie et les cas d'erreur.

## Préparation

Ouvre **4 terminaux** dans le dossier `server/` :

| Terminal | Rôle |
|---|---|
| T1 | Serveur |
| T2 | Alice |
| T3 | Bob, puis Carol à partir de l'étape 16 |
| T4 | Carol, puis Bob à partir de l'étape 12 |

### T1 — tests automatiques et serveur

```bash
npm test
npm run dev
```

- [ ] `npm test` affiche `# pass 54` et `# fail 0`
- [ ] Le serveur affiche `[server] listening on port 8080`

### T2, T3, T4 — connexion des clients

Dans chacun des trois terminaux :

```bash
npx wscat -c ws://localhost:8080
```

Puis identifie chaque client :

**T2**
```json
{"t":"hello","v":1,"clientId":"alice","name":"Alice"}
```

**T3**
```json
{"t":"hello","v":1,"clientId":"bob","name":"Bob"}
```

**T4**
```json
{"t":"hello","v":1,"clientId":"carol","name":"Carol"}
```

- [ ] Chaque client reçoit un `welcome` avec `"room":null`

> Le code du salon est tiré au hasard. Partout où tu vois `XXXX`, remplace-le par le code reçu à l'étape 1.

---

## Étapes

### 1. Créer un salon

**T2 (Alice)**
```json
{"t":"create_room"}
```

- [ ] Alice reçoit un `room_state` avec `"code":"XXXX"`, `"hostSlot":0`, `"status":"lobby"` et Alice seule en place 0
- [ ] Log du serveur : `[room] Alice created room XXXX`

### 2. Lancer seul

**T2 (Alice)**
```json
{"t":"start_game","seed":1}
```

- [ ] Alice reçoit `error` avec `"code":"NOT_ENOUGH_PLAYERS"`

### 3. Rejoindre un salon inexistant

**T3 (Bob)**
```json
{"t":"join_room","code":"ZZZZ"}
```

- [ ] Bob reçoit `error` avec `"code":"ROOM_NOT_FOUND"` (sauf si le hasard a justement donné `ZZZZ`)

### 4. Rejoindre avec le code en minuscules

**T3 (Bob)** : tape le code **en minuscules**
```json
{"t":"join_room","code":"xxxx"}
```

- [ ] Alice **et** Bob reçoivent un `room_state` avec 2 joueurs : Alice en place 0, Bob en place 1
- [ ] Log du serveur : `[room] Bob joined room XXXX in slot 1`

### 5. Lancer alors qu'un invité n'est pas prêt

**T2 (Alice)**
```json
{"t":"start_game","seed":1}
```

- [ ] Alice reçoit `error` avec `"code":"NOT_READY"`

### 6. Lancer sans être l'hôte

**T3 (Bob)**
```json
{"t":"start_game","seed":1}
```

- [ ] Bob reçoit `error` avec `"code":"NOT_HOST"`

### 7. Se déclarer prêt

**T3 (Bob)**
```json
{"t":"set_ready","ready":true}
```

- [ ] Alice et Bob reçoivent un `room_state` où Bob a `"ready":true`

### 8. Un troisième joueur arrive

**T4 (Carol)**
```json
{"t":"join_room","code":"XXXX"}
```

- [ ] Les trois reçoivent un `room_state` avec Carol en place 2
- [ ] Log du serveur : `[room] Carol joined room XXXX in slot 2`

### 9. L'hôte quitte le lobby

**T2 (Alice)**
```json
{"t":"leave_room"}
```

- [ ] Bob et Carol reçoivent un `room_state` avec **`"hostSlot":1`** : Bob est le nouvel hôte
- [ ] Alice ne reçoit rien

### 10. Revenir dans le salon

**T2 (Alice)**
```json
{"t":"join_room","code":"XXXX"}
```

- [ ] Alice récupère la **place 0**, la première place libre
- [ ] L'hôte reste Bob : `"hostSlot":1`

### 11. Déconnexion dans le lobby

**T4 (Carol)** : fais `Ctrl+C`

- [ ] Alice et Bob reçoivent un `room_state` sans Carol
- [ ] Log du serveur : `[ws] Carol disconnected`

### 12. Reconnexion de Bob depuis un autre terminal

**T4** : relance wscat
```bash
npx wscat -c ws://localhost:8080
```
```json
{"t":"hello","v":1,"clientId":"bob","name":"Bob"}
```

- [ ] T4 reçoit un `welcome` dont le champ `room` contient le salon XXXX, avec Alice et Bob
- [ ] T3 est fermé : `Disconnected (code: 4001, reason: "replaced by a new connection")`
- [ ] Log du serveur : `[ws] Bob reconnected, closing previous connection`

> À partir d'ici, **Bob joue depuis T4**.

### 13. Le nouvel hôte lance trop tôt

**T4 (Bob)**
```json
{"t":"start_game","seed":42}
```

- [ ] Bob reçoit `error` avec `"code":"NOT_READY"`, car Alice n'est pas prête

### 14. Alice se déclare prête

**T2 (Alice)**
```json
{"t":"set_ready","ready":true}
```

- [ ] Alice et Bob reçoivent un `room_state` où Alice a `"ready":true`

### 15. Lancer la partie

**T4 (Bob)**
```json
{"t":"start_game","seed":42}
```

- [ ] Alice et Bob reçoivent `{"t":"game_started","seed":42,"slots":[0,1]}`
- [ ] Juste après, ils reçoivent un `room_state` avec `"status":"playing"`
- [ ] Log du serveur : `[room] game started in room XXXX`

### 16. Rejoindre pendant une partie

**T3** : relance wscat
```bash
npx wscat -c ws://localhost:8080
```
```json
{"t":"hello","v":1,"clientId":"carol","name":"Carol"}
```
```json
{"t":"join_room","code":"XXXX"}
```

- [ ] Carol reçoit `error` avec `"code":"GAME_IN_PROGRESS"`

### 17. Changer « prêt » pendant une partie

**T2 (Alice)**
```json
{"t":"set_ready","ready":false}
```

- [ ] Aucune réponse
- [ ] Log du serveur : `[room] set_ready ignored for Alice`

### 18. L'hôte quitte pendant la partie

**T4 (Bob)** : fais `Ctrl+C`

- [ ] Alice reçoit `error` avec `"code":"ROOM_CLOSED"`
- [ ] Log du serveur : `[room] room XXXX closed: host left during the game`

---

## Hors scénario

- `ROOM_FULL` demanderait 5 clients en même temps. Ce cas est couvert par les tests automatiques (`game-server.test.ts`, bloc `join_room`).
- Limite connue : un joueur qui se reconnecte avec un **autre pseudo** garde l'ancien nom dans le salon. L'app renverra toujours le même pseudo, donc ce sera traité dans la phase « Reconnexion ».

## Récapitulatif

| # | Règle vérifiée | OK |
|---|---|---|
| 1 | Création d'un salon, le créateur est hôte en place 0 | ☐ |
| 2 | `NOT_ENOUGH_PLAYERS` seul dans le salon | ☐ |
| 3 | `ROOM_NOT_FOUND` avec un code inconnu | ☐ |
| 4 | Code accepté en minuscules, diffusion à tout le salon | ☐ |
| 5 | `NOT_READY` si un invité n'est pas prêt | ☐ |
| 6 | `NOT_HOST` si un invité lance | ☐ |
| 7 | `set_ready` diffusé à tout le salon | ☐ |
| 8 | Première place libre attribuée | ☐ |
| 9 | Transfert de l'hôte au plus petit slot | ☐ |
| 10 | Place libérée réutilisée, l'hôte ne change pas | ☐ |
| 11 | Déconnexion dans le lobby = départ | ☐ |
| 12 | Reconnexion : on garde sa place et `welcome` contient le salon | ☐ |
| 13–15 | Lancement : `game_started` puis `room_state` « playing » | ☐ |
| 16 | `GAME_IN_PROGRESS` pour rejoindre en cours de partie | ☐ |
| 17 | `set_ready` ignoré pendant la partie | ☐ |
| 18 | `ROOM_CLOSED` si l'hôte part pendant la partie | ☐ |
