# Bomberman Multiplayer

Jeu inspiré de Bomberman, développé avec **Flutter et Dart**. Le projet repose sur un moteur de jeu personnalisé, une carte générée dynamiquement et un système de simulation à fréquence fixe.

> **État du projet :** développement en cours. L'architecture contient des dépendances prévues pour certaines fonctionnalités réseau, mais le fonctionnement multijoueur via WebSocket n'est pas encore implémenté dans le code actuellement vérifié.

---

## Sommaire

- [Bomberman Multiplayer](#bomberman-multiplayer)
  - [Sommaire](#sommaire)
  - [Présentation](#présentation)
  - [Technologies utilisées](#technologies-utilisées)
  - [Fonctionnalités et architecture](#fonctionnalités-et-architecture)
    - [Moteur de jeu](#moteur-de-jeu)
    - [Caractéristiques techniques](#caractéristiques-techniques)
  - [Prérequis](#prérequis)
  - [Installation](#installation)
    - [1. Cloner le dépôt](#1-cloner-le-dépôt)
    - [2. Accéder au projet](#2-accéder-au-projet)
    - [3. Installer les dépendances](#3-installer-les-dépendances)
    - [4. Vérifier les appareils disponibles](#4-vérifier-les-appareils-disponibles)
  - [Lancement du projet](#lancement-du-projet)
    - [Mode développement](#mode-développement)
    - [Rechargement à chaud](#rechargement-à-chaud)
  - [Exécution des tests](#exécution-des-tests)
    - [Test actuellement présent](#test-actuellement-présent)
  - [Analyse du code](#analyse-du-code)
  - [Compilation](#compilation)
    - [Android](#android)
    - [Web](#web)
    - [Windows](#windows)
    - [Linux](#linux)
    - [macOS](#macos)
    - [iOS](#ios)
  - [Structure du projet](#structure-du-projet)
    - [Description des principaux dossiers](#description-des-principaux-dossiers)
  - [Configuration et dépendances](#configuration-et-dépendances)
    - [Variables d'environnement](#variables-denvironnement)
    - [Communication réseau](#communication-réseau)
  - [État du développement](#état-du-développement)
  - [Ressources utiles](#ressources-utiles)
  - [Auteur et dépôt](#auteur-et-dépôt)

---

## Présentation

**Bomberman Multiplayer** est un projet Flutter visant à développer un jeu de type Bomberman.

Le projet dispose d'un moteur de simulation indépendant de l'interface graphique, permettant de gérer l'évolution de l'état du jeu et son rendu à l'écran.

La carte est générée automatiquement et comporte différents types de cases :

- Cases vides.
- Murs indestructibles.
- Blocs destructibles.
- Cases réservées aux bombes, explosions et bonus dans le modèle de données.

Le rendu graphique est réalisé avec `CustomPainter`, tandis que la boucle de jeu repose sur un `Ticker` Flutter.

## Technologies utilisées

| Technologie | Utilisation |
|---|---|
| Flutter | Framework de développement multiplateforme |
| Dart | Langage de programmation |
| Material UI | Interface graphique |
| Flutter Riverpod | Gestion d'état (dépendance déclarée) |
| WebSocket Channel | Communication WebSocket (dépendance déclarée) |
| Shared Preferences | Stockage local (dépendance déclarée) |
| Flutter Test | Tests automatisés |
| Flutter Lints | Analyse statique et conventions de code |

## Fonctionnalités et architecture

### Moteur de jeu

Le moteur est organisé autour de plusieurs composants :

- `GameState` : représente l'état de la partie et génère la carte.
- `GameLoop` : gère la simulation du jeu.
- `GamePainter` : dessine la carte et les différents éléments graphiques.
- `GameConstants` : centralise les paramètres de configuration.
- `Player` : représente les propriétés d'un joueur.
- `Bomb` : représente les propriétés d'une bombe.

### Caractéristiques techniques

- Carte de jeu de **13 lignes × 15 colonnes**.
- Simulation à fréquence fixe de **60 mises à jour par seconde**.
- Gestion du temps écoulé.
- Interpolation temporelle dans le moteur.
- Adaptation de la taille de la carte à l'espace disponible.
- Capacité maximale configurée à 8 joueurs.

## Prérequis

Avant de commencer, il faut disposer des outils suivants :

- [Git](https://git-scm.com/downloads)
- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- Dart SDK compatible avec la contrainte du projet (`^3.13.3`).
- Un éditeur de code : [Visual Studio Code](https://code.visualstudio.com/) ou [Android Studio](https://developer.android.com/studio).

Pour vérifier l'installation de Flutter :

```bash
flutter --version
```

Pour vérifier la configuration de l'environnement :

```bash
flutter doctor
```

Corriger les éventuels problèmes signalés par Flutter avant de lancer l'application.

## Installation

### 1. Cloner le dépôt

```bash
git clone https://github.com/Lost4295/flutter-5a.git
```

### 2. Accéder au projet

```bash
cd flutter-5a
```

### 3. Installer les dépendances

```bash
flutter pub get
flutter install
```

Cette commande télécharge les dépendances définies dans `pubspec.yaml`. De plus, elle installe les outils nécessaires pour le projet.

### 4. Vérifier les appareils disponibles

```bash
flutter devices
```

Flutter affiche les appareils physiques et les émulateurs disponibles pour exécuter l'application.

## Lancement du projet

### Mode développement

Pour lancer l'application :

```bash
flutter run
```

Flutter utilise par défaut un appareil disponible.

Pour sélectionner explicitement un appareil :

```bash
flutter run -d <device_id>
```

Pour lancer l'application sur Chrome :

```bash
flutter run -d chrome
```

Pour connaître les identifiants disponibles :

```bash
flutter devices
```

### Rechargement à chaud

Pendant le développement, Flutter propose le Hot Reload.

Il permet de visualiser rapidement les modifications apportées au code sans redémarrer complètement l'application.

Dans le terminal où `flutter run` est exécuté :

- `r` : Hot Reload.
- `R` : Hot Restart.
- `q` : arrêter l'application.

## Exécution des tests

Le projet utilise le framework de test intégré à Flutter.

Pour lancer l'ensemble des tests :

```bash
flutter test
```

Pour exécuter un fichier de test spécifique :

```bash
flutter test test/widget_test.dart
```

### Test actuellement présent

Le fichier `test/widget_test.dart` contient un test de chargement de l'application.

Il vérifie que le widget principal `BombermanApp` peut être construit avec succès.

**Remarque :** il s'agit actuellement d'un test de base. Des tests supplémentaires pourront être ajoutés pour couvrir la génération de la carte, le moteur de simulation, les joueurs et les bombes.

## Analyse du code

Pour effectuer une analyse statique du projet :

```bash
flutter analyze
```

Cette commande permet notamment de détecter :

- Les erreurs de compilation.
- Les problèmes de typage.
- Les avertissements.
- Les violations des règles de lint.

Le projet utilise les règles définies dans `analysis_options.yaml`, basées sur `flutter_lints`.

## Compilation

Flutter permet de générer des versions exécutables pour différentes plateformes.

### Android

Pour générer un APK :

```bash
flutter build apk
```

Le fichier généré se trouve normalement dans :

```text
build/app/outputs/flutter-apk/app-release.apk
```

Pour générer un App Bundle :

```bash
flutter build appbundle
```

### Web

Pour compiler le projet pour le Web :

```bash
flutter build web
```

Les fichiers générés sont disponibles dans :

```text
build/web/
```

### Windows

```bash
flutter build windows
```

### Linux

```bash
flutter build linux
```

### macOS

```bash
flutter build macos
```

### iOS

```bash
flutter build ios
```

La compilation iOS nécessite un environnement macOS avec Xcode correctement configuré.

## Structure du projet

L'organisation principale du code est la suivante :

```text
flutter-5a/
│
├── android/
├── ios/
├── linux/
├── macos/
├── web/
├── windows/
│
├── assets/
│   ├── images/
│   ├── sprites/
│   └── audio/
│
├── lib/
│   ├── main.dart
│   │
│   ├── core/
│   │   └── constants/
│   │       └── game_constants.dart
│   │
│   ├── features/
│   │   └── game/
│   │       └── game_screen.dart
│   │
│   └── game_engine/
│       ├── game_loop.dart
│       ├── game_state.dart
│       │
│       ├── models/
│       │   ├── tile_type.dart
│       │   ├── player.dart
│       │   └── bomb.dart
│       │
│       └── rendering/
│           └── game_painter.dart
│
├── test/
│   └── widget_test.dart
│
├── analysis_options.yaml
├── pubspec.yaml
├── pubspec.lock
└── README.md
```

### Description des principaux dossiers

| Dossier | Description |
|---|---|
| `lib/core/` | Constantes et configuration générale |
| `lib/features/` | Fonctionnalités et écrans de l'application |
| `lib/game_engine/` | Moteur de simulation du jeu |
| `lib/game_engine/models/` | Modèles des objets du jeu |
| `lib/game_engine/rendering/` | Rendu graphique |
| `assets/images/` | Images utilisées par le jeu |
| `assets/sprites/` | Sprites et ressources graphiques |
| `assets/audio/` | Ressources sonores |
| `test/` | Tests automatisés |

## Configuration et dépendances

Les dépendances du projet sont centralisées dans `pubspec.yaml`.

Pour installer ou actualiser les dépendances :

```bash
flutter pub get
```

Pour consulter les dépendances qui disposent de mises à jour :

```bash
flutter pub outdated
```

Pour vérifier les dépendances :

```bash
flutter pub deps
```

### Variables d'environnement

Aucun fichier `.env` ni aucune variable d'environnement obligatoire n'ont été identifiés dans le code examiné.

Aucune configuration de serveur externe n'est actuellement documentée.

### Communication réseau

La bibliothèque `web_socket_channel` est déclarée dans les dépendances.

Cependant, aucune connexion WebSocket effective n'a été identifiée dans les fichiers sources examinés.

Le lancement actuel ne nécessite donc pas de serveur WebSocket identifié.

## État du développement

Les éléments suivants sont présents dans le code :

- [x] Initialisation de l'application Flutter.
- [x] Écran principal du jeu.
- [x] Génération de la carte.
- [x] Gestion des différents types de cases.
- [x] Boucle de simulation à fréquence fixe.
- [x] Rendu graphique avec CustomPainter.
- [x] Modèles de données pour les joueurs et les bombes.
- [x] Test élémentaire de chargement de l'application.

Les éléments suivants restent à implémenter ou à vérifier :

- [ ] Déplacement et contrôle effectif des joueurs.
- [ ] Placement et explosion des bombes.
- [ ] Gestion des collisions.
- [ ] Gestion des bonus.
- [ ] Gestion complète des parties et des conditions de victoire.
- [ ] Communication multijoueur via WebSocket.
- [ ] Synchronisation des joueurs entre plusieurs clients.
- [ ] Tests unitaires et tests d'intégration du moteur de jeu.

---

## Ressources utiles

- [Documentation officielle Flutter](https://docs.flutter.dev/)
- [Documentation officielle Dart](https://dart.dev/guides)
- [Flutter Testing](https://docs.flutter.dev/testing)
- [Flutter Deployment](https://docs.flutter.dev/deployment)

## Auteur et dépôt

**Dépôt GitHub :** [Lost4295/flutter-5a](https://github.com/Lost4295/flutter-5a)

Projet développé avec Flutter et Dart.

---

*Documentation basée sur l'état du code source consulté. Les fonctionnalités non encore vérifiées ne sont pas présentées comme opérationnelles.*