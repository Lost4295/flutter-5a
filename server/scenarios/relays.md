# Scénario de test : relais en jeu

**Phase 1 — Serveur minimal** › Relais en jeu

Objectif : vérifier que, pendant une partie, le serveur transmet les commandes des invités à l'hôte, diffuse les snapshots de l'hôte aux invités, gère la fin de partie, et ignore tout message envoyé par la mauvaise personne ou au mauvais moment.

## Préparation

Ouvre **4 terminaux** dans le dossier `server/` :

| Terminal | Rôle |
|---|---|
| T1 | Serveur |
| T2 | Alice (hôte) |
| T3 | Bob (invité, place 1) |
| T4 | Carol (invitée, place 2) |

### T1 — tests automatiques et serveur

```bash
npm test
npm run dev
```

- [ ] `npm test` affiche `# pass 69` et `# fail 0`
- [ ] Le serveur affiche `[server] listening on port 8080`

### T2, T3, T4 — connexion et salon

Dans chacun des trois terminaux :

```bash
npx wscat -c ws://localhost:8080
```

**T2**
```json
{"t":"hello","v":1,"clientId":"alice","name":"Alice"}
```
```json
{"t":"create_room"}
```

> Note le code reçu dans `room_state`. Partout où tu vois `XXXX`, remplace-le par ce code.

**T3**
```json
{"t":"hello","v":1,"clientId":"bob","name":"Bob"}
```
```json
{"t":"join_room","code":"XXXX"}
```

**T4**
```json
{"t":"hello","v":1,"clientId":"carol","name":"Carol"}
```
```json
{"t":"join_room","code":"XXXX"}
```

- [ ] Le dernier `room_state` reçu par chacun contient Alice (0), Bob (1) et Carol (2), avec `"hostSlot":0`

---

## Étapes

### 1. Input avant le début de la partie

**T3 (Bob)**
```json
{"t":"input","seq":1,"cmd":{"k":"bomb"}}
```

- [ ] Alice ne reçoit rien
- [ ] Log du serveur : `[game] input ignored: Bob is not in a running game`

### 2. Snapshot avant le début de la partie

**T2 (Alice)**
```json
{"t":"snapshot","tick":1}
```

- [ ] Bob et Carol ne reçoivent rien
- [ ] Log du serveur : `[game] snapshot ignored: Alice is not in a running game`

### 3. Lancer la partie

**T3 (Bob)**
```json
{"t":"set_ready","ready":true}
```

**T4 (Carol)**
```json
{"t":"set_ready","ready":true}
```

**T2 (Alice)**
```json
{"t":"start_game","seed":42}
```

- [ ] Les trois reçoivent `{"t":"game_started","seed":42,"slots":[0,1,2]}`, puis un `room_state` avec `"status":"playing"`

### 4. Un invité se déplace

**T3 (Bob)**
```json
{"t":"input","seq":1,"cmd":{"k":"move","d":"up"}}
```

- [ ] **Seule Alice** reçoit `{"t":"input","slot":1,"seq":1,"cmd":{"k":"move","d":"up"}}`. Le serveur a ajouté `"slot":1`, la place de Bob
- [ ] Bob et Carol ne reçoivent rien

### 5. Une autre invitée pose une bombe

**T4 (Carol)**
```json
{"t":"input","seq":1,"cmd":{"k":"bomb"}}
```

- [ ] Alice reçoit `{"t":"input","slot":2,"seq":1,"cmd":{"k":"bomb"}}`

### 6. L'hôte envoie un input

**T2 (Alice)**
```json
{"t":"input","seq":1,"cmd":{"k":"bomb"}}
```

- [ ] Personne ne reçoit rien. L'hôte applique ses propres commandes dans son moteur, sans passer par le réseau
- [ ] Log du serveur : `[game] input ignored: Alice is the host`

### 7. L'hôte envoie un snapshot

**T2 (Alice)** : ce snapshot contient un champ inventé, `demo`
```json
{"t":"snapshot","tick":60,"p":[[0,1.5,1.5,"down",true,1,1,2,3]],"demo":"champ libre"}
```

- [ ] Bob **et** Carol reçoivent exactement le même texte, champ `demo` compris. Le serveur ne lit pas le snapshot et ne le modifie pas
- [ ] Alice ne reçoit rien
- [ ] Aucun log côté serveur : les snapshots arrivent 20 fois par seconde, les journaliser rendrait les logs illisibles

### 8. Un invité envoie un snapshot

**T3 (Bob)**
```json
{"t":"snapshot","tick":61}
```

- [ ] Personne ne reçoit rien
- [ ] Log du serveur : `[game] snapshot ignored: Bob is not the host`

### 9. Un invité déclare la fin de partie

**T3 (Bob)**
```json
{"t":"game_over","winnerSlot":1}
```

- [ ] Personne ne reçoit rien
- [ ] Log du serveur : `[game] game_over ignored from Bob`

### 10. Une commande invalide

**T3 (Bob)**
```json
{"t":"input","seq":2,"cmd":{"k":"move","d":"diagonal"}}
```

- [ ] Alice ne reçoit rien
- [ ] Log du serveur : `[ws] invalid message ignored (...)`

### 11. Fin de partie

**T2 (Alice)**
```json
{"t":"game_over","winnerSlot":1}
```

- [ ] Les trois reçoivent `{"t":"game_over","winnerSlot":1}`
- [ ] Juste après, ils reçoivent un `room_state` avec `"status":"lobby"` et **tous les joueurs à `"ready":false`**
- [ ] Log du serveur : `[game] game over in room XXXX, winner slot 1`

### 12. Input après la fin de partie

**T4 (Carol)**
```json
{"t":"input","seq":2,"cmd":{"k":"move","d":null}}
```

- [ ] Alice ne reçoit rien
- [ ] Log du serveur : `[game] input ignored: Carol is not in a running game`

### 13. Rejouer dans le même salon

**T3 (Bob)** et **T4 (Carol)**
```json
{"t":"set_ready","ready":true}
```

**T2 (Alice)**
```json
{"t":"start_game","seed":43}
```

- [ ] Les trois reçoivent `{"t":"game_started","seed":43,"slots":[0,1,2]}`

### 14. Un invité quitte pendant la partie

**T4 (Carol)** : fais `Ctrl+C`

- [ ] Alice et Bob reçoivent un `room_state` avec `"status":"playing"` et seulement les places 0 et 1. C'est ce message qui permettra à l'hôte d'arrêter le personnage de Carol dans le moteur
- [ ] Log du serveur : `[ws] Carol disconnected`

---

## Récapitulatif

| # | Règle vérifiée | OK |
|---|---|---|
| 1–2 | `input` et `snapshot` ignorés hors partie | ☐ |
| 3 | Lancement à 3 joueurs | ☐ |
| 4–5 | Input d'un invité transmis **uniquement à l'hôte**, avec sa place ajoutée par le serveur | ☐ |
| 6 | Input de l'hôte ignoré | ☐ |
| 7 | Snapshot relayé à l'identique aux invités, pas à l'hôte | ☐ |
| 8 | Snapshot d'un invité ignoré | ☐ |
| 9 | `game_over` d'un invité ignoré | ☐ |
| 10 | Commande invalide rejetée | ☐ |
| 11 | `game_over` diffusé, retour au lobby, « prêt » remis à zéro | ☐ |
| 12 | Input ignoré après la fin de partie | ☐ |
| 13 | Nouvelle partie possible dans le même salon | ☐ |
| 14 | Départ d'un invité en partie signalé à l'hôte | ☐ |
