# Scénario de test — : une partie synchronisée de bout en bout

Objectif : jouer **une vraie partie à deux** dans l'app, deux fenêtres connectées au serveur, et vérifier qu'elles affichent la même chose. La partie automatique vérifie la même chose sans intervention.

> L'écran de lobby et le rendu sont **provisoires** : ce sont des outils de développement. Les vrais menus arrivent en phase 4, et le vrai rendu vient du dev 1. Seul le branchement compte ici.

## Préparation

- Décompresse le zip **à la racine** du projet, en acceptant de remplacer les fichiers.
- Terminaux nécessaires :

| Terminal | Dossier | Rôle |
|---|---|---|
| T1 | `flutter-5a` (racine) | Tests, puis lancement de l'app |
| T2 | `flutter-5a\server` | Serveur |
| T3 | `flutter-5a` (racine) | Seconde instance de l'app (option A) |

---

## Partie 1 — Vérifications automatiques

### 1. Analyse

**T1**
```bash
flutter analyze lib test tool
```

- [ ] `No issues found!`. La remarque sur `test/widget_test.dart` a disparu : l'ancien test du compteur est remplacé.

### 2. Toute la suite Flutter

```bash
flutter test
```

- [ ] `+205: All tests passed!`

Les nouveaux tests :

| Fichier | Ce qu'il vérifie |
|---|---|
| `test/network/state/game_session_provider_test.dart` | Une session **hôte** (avec la graine et les places de la partie) ou **invité** est créée au lancement. C'est la même pendant toute la partie, et elle disparaît à la fin ou si le salon ferme. Gardée par l'écran, elle peut encore afficher ses dernières images |
| `test/features/network_game/keyboard_controls_test.dart` | Flèches, WASD (ZQSD sur clavier AZERTY), la dernière touche pressée l'emporte et relâcher revient à la précédente, répétition auto ignorée, espace pour la bombe |
| `test/features/network_game/network_game_screen_test.dart` | L'écran fait avancer le jeu à chaque image, les flèches déplacent le joueur, l'espace pose une bombe, et un écran de fin s'affiche |
| `test/app/launch_options_test.dart` | Les profils `--profile=…` et `?profile=…` ont des paramètres séparés |
| `test/widget_test.dart` | L'app démarre sur le lobby et se connecte au serveur |
| `test/e2e/synchronized_game_e2e_test.dart` | **Partie complète avec le vrai serveur** : lancement, déplacements des deux côtés, positions identiques chez l'hôte et l'invité, bombe, gagnant, retour au lobby |

### 3. La partie de bout en bout, seule

```bash
flutter test test/e2e/synchronized_game_e2e_test.dart --reporter expanded
```

- [ ] `+1: All tests passed!` en quelques secondes

---

## Partie 2 — Une vraie partie à deux fenêtres

### 4. Lancer le serveur

**T2**
```bash
npm run dev
```

### 5. Ouvrir deux instances de l'app

Les deux instances doivent avoir des **profils différents**, sinon elles partageraient le même identifiant de joueur et se remplaceraient l'une l'autre.

**Option A — deux fenêtres Windows**

**T1** : compile une fois.
```bash
flutter build windows
```

**T1** puis **T3** : lance chaque instance avec son profil.
```powershell
.\build\windows\x64\runner\Release\bomberman_multiplayer.exe --profile=alice
```
```powershell
.\build\windows\x64\runner\Release\bomberman_multiplayer.exe --profile=bob
```

> La compilation Windows demande Visual Studio avec la charge de travail « Développement Desktop en C++ ». Sinon, utilise l'option B.

**Option B — deux onglets Chrome**

**T1**
```bash
flutter run -d chrome --web-port=5050
```

Dans Chrome, ouvre un second onglet sur `http://localhost:5050/?profile=bob`.

- [ ] Dans chaque fenêtre, le lobby affiche `Connecté · N ms` et `Je suis Player-XXXX sur ws://localhost:8080`, avec un pseudo différent par fenêtre
- [ ] T2 affiche deux `identified`

### 6. Pseudo

Dans chaque fenêtre, saisis un pseudo (`Alice`, `Bob`), puis **Enregistrer**.

- [ ] Message : `Pseudo enregistré, utilisé à la prochaine connexion`

> Le pseudo est envoyé à la connexion suivante. Pour qu'il apparaisse tout de suite dans le salon, relance l'instance. Les paramètres sont conservés.

### 7. Salon

- **Alice** : **Créer un salon**
- **Bob** : tape le code affiché chez Alice, en minuscules si tu veux, puis **Rejoindre**

- [ ] Les deux fenêtres affichent `Salon XXXX` avec les deux joueurs. Chez Alice : `vous · hôte` pour elle. Chez Bob : `hôte` pour Alice et `vous` pour lui
- [ ] Chez Alice, **Lancer la partie** est grisé

- **Bob** : **Je suis prêt**

- [ ] Chez Alice, Bob apparaît `prêt` et **Lancer la partie** devient actif

### 8. La partie

- **Alice** : **Lancer la partie**

- [ ] Les deux fenêtres passent sur le plateau, **la même carte des deux côtés**
- [ ] En haut : `Hôte · joueur 1` chez Alice, `Invité · joueur 2` chez Bob, avec le ping
- [ ] Le joueur local est entouré de blanc : le bleu chez Alice, le rouge chez Bob

Clique sur le plateau pour lui donner le focus, puis joue au clavier : **flèches**, ou **ZQSD** sur un clavier AZERTY, et **espace** pour une bombe.

- [ ] Les déplacements de chaque joueur apparaissent **dans les deux fenêtres**, de façon fluide
- [ ] Chez Bob, le léger retard voulu de 100 ms est imperceptible
- [ ] Une bombe posée apparaît des deux côtés. 3 secondes plus tard, l'explosion en croix (orange) détruit les caisses (marron) **des deux côtés**

### 9. Fin de partie

Laisse un joueur dans l'explosion de sa propre bombe.

- [ ] Chez le survivant : `Victoire !`
- [ ] Chez l'autre : `Victoire du joueur N`
- [ ] T2 affiche `game over in room XXXX, winner slot N`
- [ ] **Retour au lobby** ramène au salon, avec tout le monde à nouveau « pas prêt ». Une nouvelle partie peut être lancée

### 10. Partie interrompue

Lance une nouvelle partie, puis ferme la fenêtre d'**Alice**, l'hôte.

- [ ] Chez Bob : l'écran `Partie interrompue` s'affiche, accompagné du message `Refusé par le serveur : ROOM_CLOSED`. **Retour au lobby** le ramène à l'accueil, sans salon

---

## Récapitulatif

| # | Vérification | OK |
|---|---|---|
| 1 | Analyse sans aucune remarque | ☐ |
| 2 | Toute la suite Flutter passe (205 tests) | ☐ |
| 3 | La partie de bout en bout automatique passe | ☐ |
| 5 | Deux instances avec deux profils, toutes deux connectées | ☐ |
| 7 | Salon, rôles et « prêt » visibles des deux côtés | ☐ |
| 8 | Même carte, déplacements et explosions synchronisés | ☐ |
| 9 | Résultat affiché, retour au lobby, nouvelle partie possible | ☐ |
| 10 | Départ de l'hôte : partie interrompue proprement chez l'invité | ☐ |
