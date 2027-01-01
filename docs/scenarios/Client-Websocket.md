# Scénario de test : client WebSocket

Objectif : vérifier que le client Dart se connecte au serveur, s'identifie, mesure sa latence, se reconnecte tout seul après une coupure et s'arrête dans les cas où il ne doit pas insister. Pour le voir en vrai sans attendre les écrans, cette étape fournit un **client console** (`tool/net_client.dart`) qui utilise exactement la même couche réseau que l'app.

## Préparation

Il te faut **3 terminaux** :

| Terminal | Dossier | Rôle |
|---|---|---|
| T1 | `flutter-5a\server` | Serveur Node |
| T2 | `flutter-5a` (racine) | Client console « Brice » |
| T3 | `flutter-5a` (racine) | Client console « Bob » |

### Dépendances

À la racine (`flutter-5a`) :

```bash
flutter pub add meta dev:fake_async
```

- [ ] `pubspec.yaml` contient maintenant `meta` dans `dependencies` et `fake_async` dans `dev_dependencies`

> Je n'ai pas mis `pubspec.yaml` dans le zip : cette commande choisit des versions compatibles avec **ta** version de Flutter. Commite ensuite `pubspec.yaml` et `pubspec.lock`.

### Analyse et tests

```bash
flutter analyze lib/network test/network tool
flutter test test/network
```

- [ ] L'analyse affiche `No issues found!`
- [ ] Les tests se terminent par `+46: All tests passed!`

Les 20 nouveaux tests contrôlent le temps (bibliothèque `fake_async`) : les 30 secondes de tentatives de reconnexion sont simulées instantanément.

---

## Étapes

### 1. Serveur absent : le client finit par abandonner

Ne lance **pas** encore le serveur.

**T2**
```bash
dart run tool/net_client.dart ws://localhost:8080 brice-pc Brice
```

- [ ] `[status] connecting`, puis une série de `connection lost, retry #N in ... ms` avec des délais de **500, 1000, 2000, 4000, 4000...** ms
- [ ] Au bout d'environ 30 secondes : `[status] stopped (unreachable)`, et plus aucune tentative

> Sous Windows, une connexion refusée sur `localhost` peut mettre une ou deux secondes à échouer : les lignes s'espacent un peu plus que les délais affichés. C'est normal.

**T2**
```
create
```

- [ ] `[client] not sent: the connection is stopped (unreachable)`

### 2. Reconnexion manuelle

**T1**
```bash
cd server
npm run dev
```

**T2**
```
connect
```

- [ ] `[status] connecting`, puis `[status] connected`
- [ ] `[server] welcome brice-pc, not in a room`
- [ ] Dans T1 : `[ws] Brice identified`

### 3. État et latence

**T2** : attends 2 ou 3 secondes, puis :
```
status
latency
```

- [ ] `[client] connected`
- [ ] `[client] latency N ms`, avec N petit en local (moins de 10 ms). Le client envoie un `ping` toutes les 2 secondes, et cette valeur alimentera l'indicateur du HUD.

### 4. Lobby et partie entre deux clients

**T2**
```
create
```

- [ ] `[server] room XXXX [lobby] 0:Brice (host)`. Note le code.

**T3**
```bash
dart run tool/net_client.dart ws://localhost:8080 bob-pc Bob
```
```
join xxxx
ready
```

- [ ] T2 et T3 affichent `room XXXX [lobby] 0:Brice (host) | 1:Bob`, puis `1:Bob (ready)`

**T2**
```
start 42
```

- [ ] Les deux affichent `game started, seed 42, slots [0, 1]`, puis `room XXXX [playing] ...`

**T3**
```
move up
bomb
move stop
```

- [ ] T2 (l'hôte) affiche, dans l'ordre :
  - `input from slot 1 (#0): move up`
  - `input from slot 1 (#1): bomb`
  - `input from slot 1 (#2): stop`
- [ ] T3 n'affiche rien : les inputs ne vont qu'à l'hôte

**T2**
```
over 1
```

- [ ] Les deux affichent `game over, winner slot 1`, puis `room XXXX [lobby] ...` avec plus personne en `ready`

### 5. Coupure du serveur : reconnexion automatique

**T1** : fais `Ctrl+C`. Puis, **en moins de 30 secondes**, relance :
```bash
npm run dev
```

- [ ] Pendant la coupure, T2 et T3 affichent `connection lost, retry #1 in 500 ms`, `connecting (attempt 2)`, `retry #2 in 1000 ms`, etc.
- [ ] Dès que le serveur est relancé, T2 et T3 affichent `connected` **sans rien taper**
- [ ] Ils affichent ensuite `welcome ..., not in a room`. C'est normal : le serveur garde les salons en mémoire, et un redémarrage les efface.

### 6. Même identifiant sur deux appareils : remplacement

**T3** : tape `quit`, puis relance avec **le même identifiant que T2** :
```bash
dart run tool/net_client.dart ws://localhost:8080 brice-pc Brice
```

- [ ] T3 : `connected`
- [ ] T2 : `[status] stopped (replaced)`. Pas de tentative de reconnexion, car l'autre connexion a pris la place.
- [ ] Dans T1 : `[ws] Brice reconnected, closing previous connection`

**T2**
```
create
```

- [ ] `[client] not sent: the connection is stopped (replaced)`

**T3** : tape `quit`.

### 7. Fermeture volontaire

**T2**
```
connect
close
create
connect
```

- [ ] Après `close` : `[status] disconnected`, et aucune tentative de reconnexion
- [ ] `create` répond `not sent: the connection is disconnected`
- [ ] Le dernier `connect` affiche `connected` et `welcome brice-pc, ...`

### 8. Quitter

**T2**
```
quit
```

- [ ] Le programme se termine
- [ ] Dans T1 : `[ws] Brice disconnected`

---

## Récapitulatif

| # | Vérification | OK |
|---|---|---|
| — | `flutter analyze` sans remarque, 46 tests passent | ☐ |
| 1 | Délais croissants (0,5 / 1 / 2 / 4 s), puis abandon après environ 30 s | ☐ |
| 2 | Reconnexion manuelle avec `connect` | ☐ |
| 3 | Latence mesurée par ping/pong | ☐ |
| 4 | Lobby et partie complète entre deux clients Dart | ☐ |
| 5 | Reconnexion automatique après une coupure du serveur | ☐ |
| 6 | Arrêt sans réessayer quand la connexion est remplacée | ☐ |
| 7 | `close` coupe proprement, sans reconnexion | ☐ |
| 8 | `quit` ferme la connexion | ☐ |
