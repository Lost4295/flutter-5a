# Scénario de test : providers Riverpod

Objectif : vérifier les briques que les écrans utiliseront (paramètres, connexion, état de connexion, latence, lobby) ainsi que la petite évolution du serveur qui indique à chaque joueur **sa propre place** dans le salon.

Les providers n'ont pas encore d'écran : ils sont vérifiés par les tests automatiques, qui simulent le serveur. L'évolution du serveur se vérifie en vrai avec le client console.

## Préparation

Il te faut **4 terminaux** :

| Terminal | Dossier | Rôle |
|---|---|---|
| T1 | `flutter-5a\server` | Serveur |
| T2 | `flutter-5a` (racine) | Client console « alice » |
| T3 | `flutter-5a` (racine) | Client console « bob » |
| T4 | `flutter-5a` (racine) | Bob sur un « autre appareil » (étape 5) |

---

## Étapes

### 1. Tests du serveur

**T1**
```bash
npm run typecheck
npm test
```

- [ ] Aucune erreur de types
- [ ] `# pass 75` et `# fail 0`, dont le nouveau test `tells each member its own slot`

### 2. Analyse et tests Flutter

À la racine :
```bash
flutter analyze lib/network test/network tool
flutter test test/network
```

- [ ] `No issues found!`
- [ ] `+103: All tests passed!`

Les 33 nouveaux tests couvrent :

| Sujet | Ce qui est vérifié |
|---|---|
| Paramètres | Le pseudo et l'adresse sont chargés, modifiés et refusés s'ils sont invalides |
| Connexion | Elle est **recréée** quand l'adresse change (l'ancienne est fermée) et **gardée** quand seul le pseudo change. Après une reconnexion, le `hello` porte le nouveau pseudo |
| État de connexion | Il suit la connexion (`Connecting`, puis `Connected`) |
| Lobby, actions | Créer, rejoindre (code mis en majuscules, code invalide refusé sans rien envoyer), quitter, lancer (graine choisie ou tirée au hasard), tout refuser hors connexion |
| Lobby, salon | Hôte ou invité, « peut lancer » seulement si on est l'hôte et que tous les invités sont prêts, salon retrouvé après une reconnexion |
| Lobby, partie | `game_started`, puis partie en cours, puis résultat (« tu as gagné », égalité) gardé jusqu'à ce que l'écran l'ait affiché |
| Lobby, erreurs | Refus du serveur (le salon est gardé), salon fermé, reconnexion en cours (le salon est gardé), connexion remplacée (le salon est oublié et le joueur prévenu) |

### 3. Lancer le serveur

**T1**
```bash
npm run dev
```

### 4. Chaque joueur connaît sa place

**T2**
```bash
dart run tool/net_client.dart alice
```
```
name Alice
close
connect
create
```

- [ ] `room XXXX [lobby] 0:Alice (you, host)`. Note le code.

> `close` puis `connect` font prendre en compte le nouveau pseudo : il est envoyé dans le `hello` de la connexion suivante.

**T3**
```bash
dart run tool/net_client.dart bob
```
```
name Bob
close
connect
join xxxx
```

- [ ] T3 affiche `room XXXX [lobby] 0:Alice (host) | 1:Bob (you)`
- [ ] T2 affiche `room XXXX [lobby] 0:Alice (you, host) | 1:Bob`

> Le serveur envoie un `room_state` **différent à chaque joueur** : seul le champ `yourSlot` change. On n'envoie pas l'identifiant des autres joueurs, car c'est lui qui permet de reprendre sa place après une coupure : le partager permettrait à quelqu'un de prendre la place d'un autre.

### 5. Reprendre sa place depuis un autre terminal

Ouvre un **4e terminal** (T4) à la racine, avec **le même profil que Bob** :
```bash
dart run tool/net_client.dart bob
```

- [ ] T4 affiche `welcome ..., back in room XXXX [lobby] 0:Alice (host) | 1:Bob (you)` : il récupère la place de Bob, avec `yourSlot` à 1
- [ ] T3 affiche `stopped (replaced)`

> Ce cas correspond à un téléphone qui se reconnecte (passage du Wi-Fi à la 4G, par exemple) avant que le serveur ait remarqué la coupure. À l'inverse, un `close` suivi d'un `connect` fait **quitter** le salon, car une déconnexion vaut pour l'instant un départ. Le délai de grâce viendra en phase 5.

### 6. Nettoyage

**T2**, **T3** et **T4** : `quit`. **T1** : `Ctrl+C`.

---

## Récapitulatif

| # | Vérification | OK |
|---|---|---|
| 1 | Tests serveur : 75 passent | ☐ |
| 2 | Analyse Flutter sans remarque, 103 tests passent | ☐ |
| 4 | Chaque joueur voit `(you)` à sa propre place | ☐ |
| 5 | En reprenant sa place, le client reçoit le salon avec sa place (`yourSlot`) | ☐ |
