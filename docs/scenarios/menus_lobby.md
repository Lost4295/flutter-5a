# Scénario de test : menus et salon


Objectif : faire le **parcours complet d'un joueur avec les vrais écrans** (accueil, paramètres, salon, partie, résultat, retour), dans deux fenêtres connectées au même serveur. La partie automatique vérifie le même parcours avec un faux serveur.

> Le rendu du plateau reste **provisoire** (dev 1). Ici on vérifie les écrans autour de la partie.

## Préparation

- Décompresse le zip **à la racine** du projet, en acceptant de remplacer les fichiers.
- **Supprime** le fichier `lib/features/dev_lobby/dev_lobby_screen.dart` (et son dossier, désormais vide). Le zip ne peut pas supprimer de fichier.
  ```powershell
  Remove-Item -Recurse lib\features\dev_lobby
  ```
- Aucune nouvelle dépendance.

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

- [ ] `No issues found!`. Si l'analyse cite `dev_lobby_screen.dart`, le fichier n'a pas été supprimé (voir Préparation)

### 2. Toute la suite Flutter

```bash
flutter test
```

- [ ] `+230: All tests passed!`

Les nouveaux tests :

| Fichier | Ce qu'il vérifie |
|---|---|
| `test/support/fake_server_app.dart` | Pas un test : l'**app entière** branchée sur un faux serveur. Le test « reçoit » des messages du serveur et lit ceux que l'app envoie |
| `test/app/app_flow_test.dart` | Le **parcours complet** accueil → salon → partie → « Victoire de Bob » → retour au salon ; le retour arrière quitte le salon ; la confirmation avant de quitter une partie ; l'hôte qui part (partie interrompue, retour à l'accueil) ; un refus du serveur en message |
| `test/features/home/home_screen_test.dart` | Boutons grisés tant qu'on n'est pas connecté ; code filtré (lettres seulement, majuscules) ; code incomplet refusé ; rejoindre par le bouton ou par Entrée ; bouton Réessayer quand la connexion s'arrête ; ouverture des paramètres |
| `test/features/room/room_screen_test.dart` | L'invité se dit prêt / plus prêt ; badges vous, hôte, prêt, hors ligne, places libres ; Lancer actif seulement quand tous les invités sont prêts ; copie du code ; quitter le salon ; salon fermé par l'hôte |
| `test/features/settings/settings_screen_test.dart` | Valeurs actuelles affichées ; nouveau pseudo enregistré et visible sur l'accueil ; pseudo vide refusé ; nouvelle adresse = reconnexion immédiate ; adresse invalide refusée ; retour au serveur par défaut |
| `network_game_screen_test.dart` (nouveau cas) | Le bouton Quitter reste cliquable une fois la partie affichée (régression du bug décrit plus bas) |

### 3. Le parcours complet, seul

```bash
flutter test test/app/app_flow_test.dart --reporter expanded
```

- [ ] `+5: All tests passed!`

---

## Partie 2 — Le parcours à deux fenêtres

### 4. Lancer le serveur

**T2**
```bash
npm run dev
```

### 5. Ouvrir deux instances

Comme en phase 3, avec **deux profils différents**.

**Option A — Windows**

**T1**
```bash
flutter build windows
```

**T1** puis **T3**
```powershell
.\build\windows\x64\runner\Release\bomberman_multiplayer.exe --profile=alice
```
```powershell
.\build\windows\x64\runner\Release\bomberman_multiplayer.exe --profile=bob
```

**Option B — Chrome**

**T1**
```bash
flutter run -d chrome --web-port=5050
```

Ouvre un second onglet sur `http://localhost:5050/?profile=bob`.

- [ ] Chaque fenêtre affiche l'**accueil** : titre `Bomberman`, `Vous jouez en tant que Player-XXXX`, **Créer une partie**, un champ `Code de la partie` et **Rejoindre**
- [ ] Aucun bandeau de connexion : il n'apparaît que si la connexion n'est pas établie

### 6. Bandeau de connexion

Arrête le serveur (**T2** : `Ctrl+C`).

- [ ] Un bandeau apparaît en haut de l'accueil : `Connexion perdue, nouvel essai dans … s`, puis `Connexion au serveur…`
- [ ] **Créer une partie** et **Rejoindre** sont grisés

Relance le serveur (`npm run dev`).

- [ ] Le bandeau disparaît tout seul en quelques secondes, et les boutons redeviennent actifs

### 7. Paramètres

Dans chaque fenêtre : icône ⚙ en haut à droite.

- [ ] L'écran `Paramètres` affiche le pseudo actuel et `ws://localhost:8080`

Saisis `Alice` (puis `Bob` dans l'autre fenêtre), puis **Enregistrer** sous le pseudo.

- [ ] Message `Pseudo enregistré`

Champ serveur : saisis `ftp://serveur`, puis **Enregistrer**.

- [ ] Message `Adresse invalide : …`, et rien ne change

Clique sur **Serveur par défaut**.

- [ ] Message `Serveur enregistré`, et le champ revient à `ws://localhost:8080`

Reviens à l'accueil (flèche ←).

- [ ] `Vous jouez en tant que Alice` (et `Bob` dans l'autre fenêtre)

> Le pseudo est envoyé au serveur à la **connexion suivante**. Pour le voir dans le salon tout de suite, relance les deux instances (les paramètres sont conservés).

### 8. Code invalide

Chez **Bob** : tape `ab1`, puis **Rejoindre**.

- [ ] Le `1` n'apparaît pas : le champ n'accepte que des lettres, en majuscules (`AB`)
- [ ] Message sous le champ : `Le code fait 4 lettres`

Tape `zzzz`, puis **Rejoindre**.

- [ ] Message en bas : `Aucune partie avec ce code`, et on reste sur l'accueil

### 9. Le salon

Chez **Alice** : **Créer une partie**.

- [ ] Écran `Salon XXXX` : le code en grand, `Donnez ce code aux autres joueurs`, Alice en 1 (bleu) avec `vous` et `hôte`, puis 3 `Place libre`
- [ ] Phrase d'aide : `Il faut au moins 2 joueurs pour lancer`, et **Lancer la partie** est grisé
- [ ] L'icône de copie affiche `Code copié`, et le code peut être collé ailleurs (Bloc-notes)

Chez **Bob** : colle ou tape le code (en minuscules si tu veux), puis **Rejoindre** (ou **Entrée**).

- [ ] Chez Bob : le même salon, avec `hôte` pour Alice, `vous` et `pas prêt` pour lui (rouge, place 2), et l'aide `Indiquez quand vous êtes prêt`
- [ ] Chez Alice : Bob apparaît avec `pas prêt`, et l'aide devient `En attente que tous les joueurs soient prêts`

Chez **Bob** : **Je suis prêt**.

- [ ] Chez Bob : le bouton devient **Je ne suis plus prêt**, et l'aide `En attente du lancement par l'hôte`
- [ ] Chez Alice : Bob est `prêt`, l'aide affiche `Tout le monde est prêt`, et **Lancer la partie** est actif

### 10. Quitter le salon (sans partie)

Chez **Bob** : flèche ← (ou **Quitter le salon**).

- [ ] Bob revient à l'accueil
- [ ] Chez Alice, la place 2 redevient `Place libre`

Bob rejoint à nouveau et se met prêt.

### 11. La partie et le résultat

Chez **Alice** : **Lancer la partie**.

- [ ] Les deux fenêtres passent sur le plateau. En haut : `Hôte · Joueur 1` chez Alice et `Invité · Joueur 2` chez Bob, le ping, et un bouton **Quitter** à droite

Fais exploser un joueur avec sa propre bombe (clic sur le plateau, puis flèches/ZQSD et espace).

- [ ] Chez le survivant : `Victoire !`
- [ ] Chez l'autre : `Victoire de <pseudo du gagnant>` (le pseudo, plus « joueur N »)
- [ ] Le bouton s'appelle **Retour au salon**. Il ramène au salon, où tout le monde est à nouveau `pas prêt`

### 12. Quitter une partie en cours

Bob se remet prêt, puis Alice relance une partie.

Chez **Bob** : **Quitter** (ou le bouton retour sur Android).

- [ ] Une boîte de dialogue s'affiche : `Quitter la partie ?`, `Vous quitterez aussi le salon.`
- [ ] **Annuler** : on reste dans la partie, qui continue
- [ ] **Quitter** : Bob revient directement à l'**accueil**

### 13. L'hôte part

Bob rejoint à nouveau, se met prêt, et Alice lance. Puis chez **Alice** : **Quitter** → **Quitter**.

- [ ] Chez Alice : retour à l'accueil
- [ ] Chez Bob : `Partie interrompue`, avec le message `L'hôte a quitté : la partie est fermée`
- [ ] Le bouton s'appelle **Retour à l'accueil** (le salon n'existe plus), et il ramène à l'accueil

---

## Récapitulatif

| # | Vérification | OK |
|---|---|---|
| 1 | Analyse sans aucune remarque | ☐ |
| 2 | Toute la suite Flutter passe (230 tests) | ☐ |
| 3 | Le parcours automatique passe | ☐ |
| 5 | Accueil affiché dans les deux fenêtres | ☐ |
| 6 | Bandeau de connexion et boutons grisés quand le serveur est coupé | ☐ |
| 7 | Paramètres : pseudo, adresse invalide refusée, serveur par défaut | ☐ |
| 8 | Code filtré, code incomplet et code inconnu refusés | ☐ |
| 9 | Salon : code copiable, badges, aides, prêt, Lancer actif au bon moment | ☐ |
| 10 | Quitter le salon libère la place | ☐ |
| 11 | Résultat avec le pseudo, retour au salon | ☐ |
| 12 | Confirmation avant de quitter une partie | ☐ |
| 13 | Départ de l'hôte : partie interrompue, retour à l'accueil | ☐ |
