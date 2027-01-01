# Scénario de test : moteur factice


Objectif : vérifier que le moteur factice respecte le **contrat** (`lib/game_engine/contracts/`) et ses règles simples : carte, déplacements, bombes, explosions, fin de partie. Il est aussi branché via le provider que le vrai moteur remplacera.

Le moteur n'a pas encore d'écran (le rendu est la partie du dev 1, et la synchro réseau arrive en phase 3). Tout se vérifie donc avec les tests.

## Préparation

Ouvre **1 terminal** à la racine du projet (`flutter-5a`).

---

## Étapes

### 1. Analyse

```bash
flutter analyze lib test tool
```

- [ ] Une seule remarque, déjà présente avant ce travail : l'import de `material.dart` dans `test/widget_test.dart`

### 2. Tests du moteur, en détail

```bash
flutter test test/game_engine --reporter expanded
```

- [ ] La dernière ligne affiche `+24: All tests passed!`
- [ ] Chaque règle apparaît par son nom. Coche celles que tu vois passer :

**Carte**
- [ ] `has the size of the game constants` : 13 lignes × 15 colonnes, valeurs reprises de `GameConstants`
- [ ] `has walls on the border and pillars on even tiles`
- [ ] `keeps the spawn corners free of crates` : un joueur n'est jamais enfermé au départ
- [ ] `is the same for the same seed and different for another seed` : tous les téléphones générent la même carte à partir de la graine

**Joueurs**
- [ ] `start in their corner, in tile units` : positions en cases, comme le prévoit le contrat
- [ ] `move at their speed and stop on a tile center when released`
- [ ] `face the direction they were asked to go`
- [ ] `are blocked by walls`
- [ ] `can turn back in the middle of a tile`
- [ ] `ignore commands for an unknown player`

**Bombes**
- [ ] `are placed on the player tile with an event`
- [ ] `are limited by the bomb capacity`
- [ ] `block the way of players`
- [ ] `explode after the delay in a cross stopped by walls`
- [ ] `destroy the first crate in each direction`
- [ ] `leave flames that disappear after half a second`
- [ ] `set off other bombs in their blast` : réaction en chaîne

**Fin de partie**
- [ ] `eliminates a player caught in a blast and names the winner`
- [ ] `is a draw when the last players die together`
- [ ] `ignores commands from an eliminated player and stops once over`

**Déterminisme et performance**
- [ ] `replays the same game from the same seed and commands`
- [ ] `reuses the same event list on every step` : aucune nouvelle liste à chaque frame
- [ ] `exposes the same view and player objects on every step` : aucune copie de l'état à chaque frame

**Branchement**
- [ ] `the provider gives the fake engine until the real one is plugged in`

### 3. Les tests repèrent un changement de règle

Dans `lib/game_engine/fake/fake_game_simulation.dart`, remplace :

```dart
const double fakeFlameDuration = 0.5;
```

par :

```dart
const double fakeFlameDuration = 5.0;
```

```bash
flutter test test/game_engine
```

- [ ] Le test `leave flames that disappear after half a second` échoue, et lui seul (`+23 -1`)

Annule la modification :

```bash
git checkout lib/game_engine/fake/fake_game_simulation.dart
```

- [ ] `flutter test test/game_engine` affiche de nouveau `All tests passed!`

### 4. Toute la suite Flutter

```bash
flutter test
```

- [ ] `+128: All tests passed!` : 24 tests du moteur factice, 103 tests réseau et le test d'origine du projet

---

## Récapitulatif

| # | Vérification | OK |
|---|---|---|
| 1 | Aucune nouvelle remarque de l'analyseur | ☐ |
| 2 | Les 24 règles du moteur factice passent | ☐ |
| 3 | Un changement de règle est détecté par le bon test | ☐ |
| 4 | Toute la suite Flutter passe (128 tests) | ☐ |
