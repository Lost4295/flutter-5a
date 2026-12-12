# Scénario de test : test de bout en bout

**Phase 1 — Serveur minimal** › Test complet de bout en bout

Objectif : vérifier le serveur dans son ensemble sur de vraies connexions réseau. Les tests de bout en bout passent, la démo joue une partie complète avec des bots, le serveur résiste à un message trop gros et s'arrête proprement.

## Préparation

Ouvre **2 terminaux** dans le dossier `server/`. Comme `package.json` a changé, commence par :

```bash
npm install
```

---

## Étapes

### 1. Vérification des types

**T1**
```bash
npm run typecheck
```

- [ ] La commande ne renvoie aucune erreur

### 2. Tests automatiques

**T1**
```bash
npm test
```

- [ ] Le résumé affiche `# pass 74` et `# fail 0`
- [ ] La liste contient le bloc `server over real WebSocket connections` avec 5 tests :
  - `answers the health check`
  - `plays a full game with a host and two guests`
  - `closes the room for the guests when the host disconnects during a game`
  - `closes the previous connection when the same client reconnects`
  - `closes the connection when a message is bigger than the limit`

> Le dernier test vérifie la correction d'un bug trouvé pendant cette étape : avant la 1.6, un message de plus de 16 Ko **faisait planter tout le serveur**.

### 3. Démo sans serveur lancé

**T2**
```bash
npm run demo
```

- [ ] La démo s'arrête avec `✖ Demo failed: connect ECONNREFUSED ...:8080`
- [ ] Le message d'erreur est clair, sans pile d'appels

### 4. Lancer le serveur

**T1**
```bash
npm run dev
```

- [ ] Le serveur affiche `[server] listening on port 8080`

### 5. Démo complète

**T2**
```bash
npm run demo
```

- [ ] La démo affiche les étapes dans l'ordre :
  - `▶ Connecting 3 bots` : `Host`, `Bot-1` et `Bot-2` sont identifiés
  - `▶ Creating a room` : `Room code: XXXX`
  - `▶ Guests join and get ready` : `Bot-1` en place 1, `Bot-2` en place 2, puis `Every guest is ready`
  - `▶ Starting the game` : `Game started with slots 0, 1, 2`
  - `▶ Playing for 5 s (snapshots every 50 ms)` : pause de 5 secondes
  - `▶ Ending the game` : `Winner: slot N, room back to the lobby`
  - `▶ Summary` : un tableau, puis les positions finales
- [ ] Dans le tableau :
  - **inputs sent** vaut environ 20 pour chaque invité (une commande toutes les 250 ms pendant 5 s)
  - **inputs received** de l'hôte est égal à la somme des inputs envoyés par les deux invités, environ 40 : aucun input n'est perdu
  - **snapshots received** vaut environ 100 pour chaque invité (20 par seconde pendant 5 s)
  - **avg ping (ms)** reste très faible en local, en dessous de 5 ms
- [ ] Les positions finales des places 1 et 2 ont changé par rapport à leur coin de départ. La place 0, l'hôte, ne bouge pas, car les bots n'envoient pas de commandes pour lui
- [ ] La commande se termine d'elle-même

**T1** : les logs du serveur
- [ ] On y lit, dans l'ordre : 3 connexions identifiées, `created room`, deux `joined room`, `game started`, `game over in room XXXX, winner slot N`, 3 `disconnected`, puis `room XXXX closed: empty`
- [ ] Aucune ligne `[game] ... ignored` : aucun message n'a été refusé

### 6. Démo plus longue

**T2**, avec Git Bash :
```bash
DEMO_SECONDS=10 npm run demo
```

ou avec PowerShell :
```powershell
$env:DEMO_SECONDS=10; npm run demo; Remove-Item Env:DEMO_SECONDS
```

- [ ] La démo annonce `Playing for 10 s`
- [ ] **snapshots received** vaut environ 200 et **inputs sent** environ 40

### 7. Démo vers un autre port

**T1** : arrête le serveur avec `Ctrl+C`, puis relance-le sur le port 9000.

Avec Git Bash :
```bash
PORT=9000 npm run dev
```

ou avec PowerShell :
```powershell
$env:PORT=9000; npm run dev
```

**T2**
```bash
npm run demo ws://localhost:9000
```

- [ ] Le serveur affiche `[server] listening on port 9000`
- [ ] La démo annonce `Bomberman server demo on ws://localhost:9000` et va jusqu'au bout

> Cette commande servira à tester le serveur déployé dans le cloud : `npm run demo wss://<adresse-du-serveur>`.

### 8. Route de santé

Ouvre http://localhost:9000/health dans un navigateur.

- [ ] La page affiche `ok`

### 9. Arrêt propre

**T1** : fais `Ctrl+C`

- [ ] Le serveur affiche `[server] SIGINT received, shutting down` avant de s'arrêter

> Sous Windows, npm peut ensuite demander `Terminate batch job (Y/N)?` : réponds `Y`. Les hébergeurs cloud envoient `SIGTERM` lors d'un redéploiement, et le serveur le gère de la même façon.

Si tu as utilisé PowerShell à l'étape 7, nettoie la variable :
```powershell
Remove-Item Env:PORT
```

---

## Récapitulatif

| # | Vérification | OK |
|---|---|---|
| 1 | Typecheck sans erreur | ☐ |
| 2 | 74 tests passent, dont 5 de bout en bout | ☐ |
| 3 | Démo sans serveur : erreur claire | ☐ |
| 4–5 | Partie complète jouée par 3 bots, aucun input perdu, snapshots à 20 Hz | ☐ |
| 6 | Durée de la démo réglable | ☐ |
| 7 | Port du serveur et URL de la démo configurables | ☐ |
| 8 | `/health` répond `ok` | ☐ |
| 9 | Arrêt propre sur `Ctrl+C` | ☐ |
