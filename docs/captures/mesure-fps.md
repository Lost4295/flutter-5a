# Mesure des images par seconde

- **Date :** 30 décembre 2026
- **Version :** branche `feature/gamepad`, commit `0621b00`, en mode profile
- **Appareil :** PC Windows, moteur Chromium 156, écran à 60 Hz
- **Partie :** 4 personnages pilotés automatiquement, serveur simulé dans la page
- **Durée :** 60 secondes de jeu, jusqu'à 9 bombes en même temps

| Mesure | Résultat |
|---|---|
| Images par seconde, en moyenne | 59,85 |
| Écart médian entre deux images | 16,7 ms |
| Écart pour 99 % des images | 17 ms au plus |
| Images en retard (plus de 20 ms) | 3 sur 3 596 |
| Écart le plus long | 116,7 ms, au début de la mesure |
| Calcul par image, en moyenne | 2,6 ms (16,7 ms disponibles) |
| Calcul par image, pour 99 % des images | 10,1 ms au plus |

Les 57 dernières secondes sont toutes à 60 images.

Relevé fait dans la page, image par image, avec `requestAnimationFrame`. Ce n'est
pas une mesure Flutter DevTools, et elle ne remplace pas celle sur un appareil physique.
