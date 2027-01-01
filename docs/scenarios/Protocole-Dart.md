# Scénario de test  : protocole en Dart

Objectif : vérifier que l'app Flutter sait **écrire** les messages que le serveur attend et **lire** ceux qu'il envoie, exactement comme décrit dans `docs/protocole-reseau.md`. Il n'y a encore ni connexion ni écran : tout se vérifie avec l'analyseur et les tests.

## Préparation

Ouvre **1 terminal** à la racine du dépôt (`flutter-5a/`), sur la branche `feature/network-client`.

```bash
flutter --version
flutter pub get
```

- [ ] `flutter pub get` se termine par `Got dependencies!`

> J'ai vérifié cette étape avec Flutter 3.50.3 (Dart 3.14.3). Avec une version plus ancienne, il peut y avoir de petites différences d'analyse : dis-le-moi le cas échéant.

---

## Étapes

### 1. Analyse statique

```bash
flutter analyze lib/network lib/game_engine test/network
```

- [ ] La commande affiche `No issues found!`

> Sur tout le projet (`flutter analyze` sans argument), il reste 4 remarques qui ne viennent pas de cette étape : 3 dossiers d'assets déclarés dans `pubspec.yaml` mais absents, et l'import de `material.dart` dans `test/widget_test.dart`, déprécié depuis Flutter 3.47.

### 2. Tests du protocole

```bash
flutter test test/network
```

- [ ] La dernière ligne affiche `+26: All tests passed!`

Les tests vérifient notamment :

| Sujet | Ce qui est testé |
|---|---|
| Envoi | Chaque message client produit exactement le JSON attendu par le serveur (`hello`, `ping`, messages de lobby, `input`, `game_over`) |
| Commandes | Un déplacement envoie le nom de la direction, un arrêt envoie `null`, une bombe n'a pas de direction |
| Réception | Chaque message serveur est décodé dans la bonne classe avec les bons champs |
| Robustesse | Un texte non JSON, un type inconnu, un champ manquant ou mal typé donnent `null`, sans plantage |
| Salon | Un salon dont un seul joueur est mal formé est rejeté en entier |
| Snapshot | Tous les champs sont conservés, même ceux qui n'existent pas encore dans le protocole |
| Compatibilité | Un code d'erreur que le serveur ajouterait plus tard devient `unknown` au lieu de faire échouer le décodage |

### 3. Vérifier que les tests détectent une erreur

Cette étape montre que les tests protègent vraiment le format des messages.

Dans `lib/network/protocol/client_message.dart`, remplace `'join_room'` par `'join'` dans la classe `JoinRoom`, puis relance :

```bash
flutter test test/network
```

- [ ] Le test `lobby messages use the server names` échoue, et l'affichage montre `join` au lieu de `join_room`

Annule la modification :

```bash
git checkout lib/network/protocol/client_message.dart
```

- [ ] `flutter test test/network` affiche de nouveau `All tests passed!`

### 4. Le serveur n'a pas bougé

```bash
cd server
npm test
cd ..
```

- [ ] `# pass 74` et `# fail 0` : cette étape ne touche pas au serveur

---

## Récapitulatif

| # | Vérification | OK |
|---|---|---|
| 1 | Aucune remarque de l'analyseur sur le code réseau | ☐ |
| 2 | 26 tests du protocole passent | ☐ |
| 3 | Une erreur de nom de message est détectée par les tests | ☐ |
| 4 | Les tests du serveur passent toujours | ☐ |
