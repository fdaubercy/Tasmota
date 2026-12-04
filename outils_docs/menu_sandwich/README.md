# Maquettes du menu sandwich des écrans 7B (débits et cave)

Conception : `docs/superpowers/specs/2026-12-02-menu-sandwich-design.md`.

`maquettes_menu.html` s'ouvre dans Chrome depuis le dépôt : les polices sont lues par chemin relatif (Roboto Condensed du dossier
de la carte des débits, police MDI de `lib/libesp32_lvgl/LVGL_assets/fonts/Symbols/`). Sans paramètre, toutes les variantes côte à
côte ; `?seul=<vue>` montre un seul écran à la taille réelle (1024 × 600), comme les captures du dossier `captures/` :

| Vue | Ce qu'elle montre |
|---|---|
| `actuel` | l'écran des débits avec la barre de boutons du bas (jusqu'au 2026-12-03) |
| `A-ferme`, `A-ouvert` | liste sous l'icône, voile sur le reste |
| `B-ferme`, `B-ouvert` | tiroir latéral pleine hauteur |
| `C-ferme`, `C-ouvert` | grille 3 × 2, glyphes MDI du firmware à 28 px |
| `C2-ferme`, `C2-ouvert` | grille 3 × 2, police MDI dédiée à 44 px |
| `D-ferme`, `D-ouvert` | bouton rond en bas à droite |
| `cave-ferme`, `cave-ouvert` | écran de la cave, glyphes du firmware |
| `cave2-ferme`, `cave2-ouvert`, `cave2-confirme` | écran de la cave, police dédiée ; confirmation du redémarrage dans le panneau |

## Choix tranchés (2026-12-02)

- Variante **C2** : grille de tuiles, symbole au-dessus du nom, police MDI dédiée à 44 px. Les glyphes du firmware (C) étaient
  plus petits et moins parlants (radiateur pour Équilibrage, ordinateur pour Système, téléphone pour QR code).
- Fermeture seule au bout de **6 s** sans toucher ; le trait bleu au bas du panneau montre le temps restant.
- Cave : les 4 pages et « Redémarrer le serveur » dans le **même menu** (`cave2-ouvert`) ; la confirmation remplace les tuiles
  dans le panneau (`cave2-confirme`).
- Écartées : A (liste), B (tiroir), D (bouton rond en bas à droite).
