# Bomberman Multiplayer

Jeu d'arcade multijoueur en temps réel inspiré de Bomberman, développé avec **Flutter et Dart 3**, accompagné d'un serveur de salons **Node.js / TypeScript** communiquant par WebSocket.

Projet de fin du module *Flutter, programmation multiplateforme* (sujet 2 : jeu graphique multijoueur).

## Sommaire

- [Bomberman Multiplayer](#bomberman-multiplayer)
  - [Sommaire](#sommaire)
  - [Présentation](#présentation)
  - [Captures d'écran](#captures-décran)
  - [Architecture](#architecture)
    - [Organisation du code](#organisation-du-code)
  - [Modèle de données](#modèle-de-données)
  - [Répartition des tâches](#répartition-des-tâches)
  - [Installation et lancement](#installation-et-lancement)
    - [Prérequis](#prérequis)
    - [1. Cloner le dépôt](#1-cloner-le-dépôt)
    - [2. Démarrer le serveur](#2-démarrer-le-serveur)
    - [3. Lancer le jeu](#3-lancer-le-jeu)
    - [4. Jouer sur un téléphone physique](#4-jouer-sur-un-téléphone-physique)
    - [5. Tester à plusieurs sur une seule machine](#5-tester-à-plusieurs-sur-une-seule-machine)
  - [Build](#build)
    - [Application](#application)
    - [Serveur](#serveur)
  - [Variables d'environnement et configuration](#variables-denvironnement-et-configuration)
  - [Commandes du jeu](#commandes-du-jeu)
  - [Choix techniques](#choix-techniques)
    - [Paquets tiers](#paquets-tiers)
    - [Moteur, rendu et réseau](#moteur-rendu-et-réseau)
  - [Tests et qualité](#tests-et-qualité)
  - [Performances](#performances)
  - [Limites connues](#limites-connues)

## Présentation

De 2 à 4 joueurs rejoignent un salon à l'aide d'un code de 4 lettres, puis s'affrontent sur une grille de 13 × 15 cases. Le dernier en vie gagne.

- Bombes à retardement, explosions en croix et réactions en chaîne.
- Caisses destructibles et 8 bonus : portée, bombe supplémentaire, vitesse, flamme d'or, gilet d'invincibilité, coup de pied, vie supplémentaire et maladie (ralentissement, flammes réduites, touches inversées ou bombes automatiques).
- Réduction progressive de la zone de jeu après 2 minutes.
- Reconnexion : la place d'un joueur déconnecté est gardée 30 secondes.
- Contrôles tactiles, clavier et manette, avec retours haptiques sur mobile.
- Effets sonores et musiques, réglables séparément.
- Interface en français et en anglais, thèmes clair, sombre ou système. Les choix sont conservés d'un lancement à l'autre.

## Captures d'écran

| Accueil, thème clair | Accueil, thème sombre |
|---|---|
| ![Accueil en thème clair](docs/captures/accueil-clair.jpg) | ![Accueil en thème sombre](docs/captures/accueil-sombre.jpg) |

| Partie, thème clair | Partie, thème sombre |
|---|---|
| ![Partie en thème clair](docs/captures/jeu-clair.jpg) | ![Partie en thème sombre](docs/captures/jeu-60fps-explosion.jpg) |

Bombes posées en cours de partie :

![Partie avec des bombes](docs/captures/jeu-60fps-bombes.jpg)

Effets visuels (bouclier, coup de pied, maladie, chute de blocs) :

![Effets de jeu](docs/captures/effets-bonus.png)

## Architecture

Le serveur **ne simule pas la partie** : il gère les salons et relaie les messages. Le joueur **hôte** exécute la simulation à 60 pas par seconde et diffuse un instantané (*snapshot*) tous les 3 pas, soit 20 par seconde. Les **invités** envoient leurs commandes et affichent les instantanés avec 100 ms d'interpolation.

```mermaid
flowchart LR
    subgraph HOTE["Application de l'hôte"]
        UIH["Widgets : écrans et HUD"]
        HS["HostSession"]
        SIM["EngineGameSimulation<br/>systèmes de jeu"]
        RH["BoardRenderer<br/>CustomPainter"]
        UIH -- commandes --> HS
        HS -- "step(dt)" --> SIM
        HS -- vue lissée --> RH
    end

    subgraph SERVEUR["Serveur Node.js"]
        GS["GameServer : salons et relais"]
    end

    subgraph INVITE["Application d'un invité"]
        UIG["Widgets : écrans et HUD"]
        GUS["GuestSession<br/>interpolation"]
        RG["BoardRenderer<br/>CustomPainter"]
        UIG -- commandes --> GUS
        GUS -- vue interpolée --> RG
    end

    GUS -- input --> GS
    GS -- input --> HS
    HS -- snapshot --> GS
    GS -- snapshot --> GUS
```

### Organisation du code

```text
lib/
├── app/            Application, navigation, préférences, menus à la manette
├── core/           Constantes du jeu
├── features/       Écrans : accueil, salon, partie (HUD, contrôles, sons), réglages
├── game_engine/    Simulation, contrats, modèles, systèmes et rendu
├── l10n/           Traductions FR et EN
└── network/        Protocole, connexion, sessions hôte et invité, état Riverpod
server/             Serveur WebSocket (TypeScript) et ses tests
test/               Tests unitaires, de widgets et de bout en bout
tool/               Client réseau en ligne de commande
```

Le moteur est isolé de l'interface par le contrat `GameSimulation` : `apply(commande)` et `step(dt)` d'un côté, une vue en lecture seule `GameView` de l'autre.

## Modèle de données

```mermaid
classDiagram
    class GameState {
        List~List~TileType~~ map
        List~Player~ players
    }
    class Player {
        int id
        Offset position
        Offset velocity
        int health
        int bombCapacity
        int explosionRange
        bool hasKick
        DiseaseEffect diseaseEffect
    }
    class Bomb {
        int id
        Offset position
        int explosionRange
    }
    class Explosion {
        Offset position
        double remainingTime
    }
    class Bonus {
        int id
        BonusType type
        Offset position
    }
    class GameSimulation {
        <<interface>>
        apply(playerId, command)
        step(dt) List~GameEvent~
    }
    class GameSession {
        <<interface>>
        sendCommand(command)
        advance(elapsedSeconds)
    }

    GameState "1" *-- "2..4" Player
    GameState "1" *-- "*" Bomb : BombSystem
    GameState "1" *-- "*" Explosion : ExplosionSystem
    GameState "1" *-- "*" Bonus : BonusSystem
    GameSimulation <|.. EngineGameSimulation
    EngineGameSimulation *-- GameState
    GameSession <|.. HostSession
    GameSession <|.. GuestSession
    HostSession --> GameSimulation
```

## Répartition des tâches

Tableau établi à partir de l'historique Git.

| Membre (compte Git) | Tâches principales |
|---|---|
| **Makav77** | Serveur WebSocket et salons ; protocole et client réseau ; sessions hôte et invité ; état Riverpod ; écrans d'accueil, de salon et de réglages ; reconnexion ; traductions FR/EN ; HUD ; tests associés |
| **Ylan Turin--Kondi** | Initialisation du projet et conventions de commits ; base du moteur ; déplacements ; bombes et explosions ; bonus et maladies ; corrections de localisation |
| **Wayykoe** | Intégration du moteur au réseau ; réduction de la zone ; rendu (atlas de sprites, caméra) et animations ; contrôles tactiles et haptiques ; manette ; sons et musiques ; captures et mesure de fluidité |

## Installation et lancement

### Prérequis

- Git
- [Flutter](https://docs.flutter.dev/get-started/install) stable fournissant Dart **3.13.3 ou plus récent**
- [Node.js](https://nodejs.org/) **22 ou plus récent** (serveur)
- Android Studio pour Android ; macOS et Xcode pour iOS

Vérifier l'environnement avec `flutter doctor`.

### 1. Cloner le dépôt

```bash
git clone https://github.com/Lost4295/flutter-5a.git
cd flutter-5a
```

### 2. Démarrer le serveur

```bash
cd server
npm ci
npm run dev
```

Le serveur écoute sur le port `8080`. L'adresse `http://localhost:8080/health` doit répondre `ok`.

### 3. Lancer le jeu

Dans un second terminal, à la racine du projet :

```bash
flutter pub get
flutter devices
flutter run -d <device_id>
```

### 4. Jouer sur un téléphone physique

Sur un téléphone, `localhost` désigne le téléphone lui-même.

1. Connecter le téléphone et l'ordinateur qui héberge le serveur au même réseau.
2. Relever l'adresse IP locale de l'ordinateur (par exemple `192.168.1.20`).
3. Autoriser le port `8080` dans le pare-feu de l'ordinateur.
4. Lancer l'application avec cette adresse, ou la saisir dans **Réglages** :

```bash
flutter run --release -d <device_id> --dart-define=SERVER_URL=ws://192.168.1.20:8080
```

Sur iPhone, choisir au préalable une équipe de signature dans Xcode (`ios/Runner.xcworkspace`, cible *Runner*, *Signing & Capabilities*) et accepter l'accès au réseau local s'il est demandé.

### 5. Tester à plusieurs sur une seule machine

Chaque *profil* a sa propre identité et ses propres réglages.

```bash
flutter run -d chrome --web-port=5050
```

Ouvrir ensuite un second onglet sur `http://localhost:5050/?profile=bob`. Sur ordinateur, l'exécutable accepte aussi `--profile=bob`.

## Build

### Application

| Cible | Commande | Résultat |
|---|---|---|
| Android (APK) | `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` |
| Android (App Bundle) | `flutter build appbundle` | `build/app/outputs/bundle/release/` |
| iOS (sur macOS) | `flutter build ios --release` | `build/ios/iphoneos/` |
| Web | `flutter build web` | `build/web/` |
| Windows, Linux, macOS | `flutter build windows` (ou `linux`, `macos`) | `build/` |

Ajouter `--dart-define=SERVER_URL=...` pour intégrer l'adresse du serveur au build. La version Android *release* est actuellement signée avec la clé de débogage : elle convient à la démonstration, pas à une publication.

### Serveur

```bash
cd server
npm run build
npm start
```

## Variables d'environnement et configuration

Le projet n'utilise **ni clé d'API, ni fichier `.env`, ni secret**.

| Nom | Portée | Défaut | Rôle |
|---|---|---|---|
| `SERVER_URL` | Application, à la compilation (`--dart-define`) | `ws://localhost:8080` | Adresse du serveur, modifiable dans les réglages |
| `PORT` | Serveur | `8080` | Port d'écoute |
| `RECONNECT_GRACE_MS` | Serveur | `30000` | Durée pendant laquelle une place est gardée |
| `IDLE_TIMEOUT_MS` | Serveur | `15000` | Délai avant de couper une connexion silencieuse |

Exemple : `PORT=9000 npm run dev` (macOS, Linux) ou `$env:PORT=9000; npm run dev` (PowerShell).

## Commandes du jeu

| Action | Tactile | Clavier | Manette |
|---|---|---|---|
| Se déplacer | Croix à l'écran | Flèches, WASD / ZQSD | Croix ou stick gauche |
| Poser une bombe | Bouton bombe | Espace | A (croix sur PlayStation) |
| Mettre en pause ou reprendre (hôte) | Bouton pause | P | Y (triangle sur PlayStation) |
| Quitter | Bouton *Quitter* | | Start |
| Régler le son | Bouton de volume | | Select |

La manette permet aussi de naviguer dans les menus et de saisir du texte avec un clavier à l'écran.

## Choix techniques

### Paquets tiers

| Paquet | Rôle et raison du choix |
|---|---|
| `flutter_riverpod` | Relie le réseau et l'état des salons à l'interface ; les dépendances se remplacent facilement dans les tests |
| `web_socket_channel` | WebSocket commun au mobile, au bureau et au Web |
| `shared_preferences` | Conservation de l'identité, de l'adresse du serveur et des préférences |
| `audioplayers` | Musiques en boucle et effets superposés (`AudioPool`) |
| `gamepads` | Lecture des manettes avec des noms de boutons communs aux plateformes |
| `material_ui`, `flutter_localizations`, `intl` | Composants Material et traductions FR/EN |
| `ws` (serveur) | Bibliothèque WebSocket légère pour Node.js |
| `fake_async` (dev) | Tests des délais et de la reconnexion sans attente réelle |
| `commitlint_cli`, `husky` (dev) | Vérification du format *Conventional Commits* |

### Moteur, rendu et réseau

- **Boucle personnalisée** : un `Ticker` et un accumulateur à pas fixe (`FixedStepClock`), pour une simulation indépendante de la fréquence d'affichage.
- **Mise à jour et dessin séparés** : `BoardRenderer.update` anime, `render` dessine.
- **Un seul appel pour les sprites** : atlas généré au chargement et `drawRawAtlas`. Le décor est enregistré dans une `Picture`, refaite seulement quand la grille change.
- **Collisions sur grille** : boîte englobante contre les murs, distance entre cercles entre joueurs, explosions case par case. Un moteur physique comme Forge2D n'apporterait rien ici.
- **Hôte autoritaire** : les règles restent en Dart et le serveur reste simple. En contrepartie, la partie est en pause si l'hôte se déconnecte.
- **Isolate pour la génération procédurale** : la carte de chaque partie est générée hors du thread principal (`compute`, donc `Isolate.run` sur mobile et ordinateur ; sur le Web, qui n'a pas d'isolates, le calcul reste sur le thread principal). L'hôte attend la carte avant de lancer la simulation et garde les commandes reçues entre-temps. Sur une grille de 13 × 15, la génération prend environ 10 µs alors qu'un aller-retour vers un isolate coûte environ 0,3 ms : le gain est nul aujourd'hui, mais le mécanisme est en place pour des calculs plus lourds (cartes plus grandes, IA, recherche de chemin).
- **Machine à états** : au niveau de l'application, la pile d'écrans (accueil, salon, partie) est calculée à partir de l'état du salon (`app_flow.dart`). En partie, la classe scellée `GamePhase` (`GamePlaying`, `GamePaused`, `GameWaiting`, `GameOver`) décide de ce qui s'affiche par-dessus le plateau, avec un `switch` exhaustif.
- **Pause** : seul l'hôte, qui fait tourner la simulation, peut mettre en pause. L'état de pause voyage dans les instantanés (4 par seconde pendant la pause), sans nouveau message serveur. Un invité qui se reconnecte pendant une pause la voit donc aussitôt.
- **Classes scellées** pour les messages, les commandes, les événements et l'état de la connexion.

## Tests et qualité

```bash
flutter analyze
flutter test
```

Les tests couvrent le moteur, le rendu, le protocole, les sessions, les écrans, les préférences et les traductions. Ceux de `test/e2e/` démarrent le vrai serveur : exécuter d'abord `npm ci` dans `server/`.

```bash
cd server
npm test
npm run typecheck
npm run demo   # partie jouée par des robots, serveur déjà démarré
```

## Performances

Un premier relevé en mode *profile*, sur PC dans un navigateur Chromium (écran 60 Hz, 4 personnages automatiques), donne **59,85 images par seconde en moyenne**, avec 3 images en retard sur 3 596. Détails : [docs/captures/mesure-fps.md](docs/captures/mesure-fps.md).

Ce relevé ne vient pas de Flutter DevTools et n'a pas été fait sur un téléphone.

## Limites connues

- Pas de contrôle par les capteurs matériels (accéléromètre, gyroscope).
- La simulation dépend de l'appareil de l'hôte.
- La communication se fait en `ws://` non chiffré, prévu pour un réseau local.
- Profilage Flutter DevTools sur appareil physique non fourni.
