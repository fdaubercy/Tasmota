# Écran des débits sur le Waveshare 7B : maquettes

Maquettes du 2026-11-11 pour la page principale de la carte d'affichage `tasmota32s3-bureau-ecran-debits-pac` (Waveshare
ESP32-S3-Touch-LCD-7B, 1024 × 600, tactile). Plan `tasks/plans/debits-deux-cartes.md`, action A8 ; fiche du module :
`outils_docs/Schémas de branchement - Attribution des PINS des modules/bureau/tasmota32s3-ecran-debits-pac/WAVESHARE_ESP32-S3-Touch-LCD-7B.md`.

- Images : `modele-A.png` à `modele-D.png` (taille réelle de l'écran).
- Code : `maquettes_ecran_7B.html`, à ouvrir dans un navigateur (`?m=A` pour une seule maquette). Rendu des images :
  Chrome sans tête, `--window-size=1024,600 --screenshot`.
- Palette de l'écran actuel (`pages.jsonl` : fond `#10161E`, bleu `#3FA7FF`) ; états montrés partout : normal, imprécis
  (< 1 L/min, orange), muet (rouge), inconnu (gris, pas de relevé depuis 2 fenêtres). En-tête : total et âge du relevé ModBus.

| | Disposition | HASPmota | LVGL pur en Berry |
|---|---|---|---|
| A | Six lignes : nom, barre, débit, part du total | `label` + `bar` (l'écran actuel, agrandi) | `lv.label` + `lv.bar` |
| B | Six tuiles 3 × 2, gros chiffres, cadre coloré selon l'état | `obj` (cadre) + `label` + `bar` | `lv.obj` + `lv.label` + `lv.bar` |
| C | Six arcs 270° (0 à 10 L/min) | `arc` | `lv.arc` |
| D | Valeurs à gauche, courbe des 30 dernières minutes à droite | `chart` : 2 séries natives ; les 6 demandent l'objet LVGL dessous (`_lv_obj.add_series`) | `lv.chart`, 6 séries |

Toutes gardaient alors un pied de page tactile : « Débits », « Courbes » (A, C), « Réglages » (fenêtre, veille, luminosité). B ouvre
la courbe d'une voie par appui long sur sa tuile.

**Choix de l'utilisateur (2026-11-11) : A et D, avec bascule sur l'écran.** Deux pages, « Débits » (A, six lignes à barre)
et « Courbes » (D, valeurs et courbe des 30 dernières minutes), choisies par les boutons du pied de page, plus la page
« Réglages ». À réaliser dans les deux interfaces (HASPmota et LVGL pur), sélectionnées à la compilation.

Depuis le 2026-12-04, le pied de page est remplacé par un menu sandwich en haut à gauche (plan
`tasks/plans/menu-sandwich-ecrans.md`, maquettes `outils_docs/menu_sandwich/`, interface HASPmota seulement).

## Contour des barres (2026-12-06)

Maquettes `contours-0.png` (état prévu sans contour) et `contours-A.png` à `contours-C.png`, code
`maquettes_contours_barres.html` (`?v=0`, `A`, `B` ou `C`). Sur la vraie dalle, la piste n'était pas visible du tout : le thème
LVGL laisse son `bg_opa` à 51 (20 %), lu sur la carte.

**Choix de l'utilisateur (2026-12-06) : C**, contour de 2 px à la couleur de l'état (bleu normal, orange imprécis ou pression
hors plage, rouge muet ou capteur en erreur, gris à l'arrêt ou inconnu), piste opaque `#1F2B38`, remplissage en retrait de 3 px. Réalisé pour les 7
barres de la page 1 (plan `tasks/plans/debits-pac-deux-cartes.md`, A9e).

## Page PAC et choix des courbes (2026-12-08)

Plan `tasks/plans/debits-pac-deux-cartes.md`, A9f. Code `maquettes_pac_courbes.html` (`?v=P1`, `P2`, `C1`, `C1d`, `C2`, `C2d`),
valeurs du relevé MQTT `cave/capteurs` du 2026-12-08 à 04:48 (aller 45,3 °C, retour 53,2 °C, pression 0,84 bar).

- `pac-P1.png`, `pac-P2.png` : nouvelle page « Pression et T° eau PAC », en lignes à barre (comme la page 1) ou en trois tuiles.
- `pac-C1.png`, `pac-C1d.png` : page « Courbes », liste déroulante en haut de la colonne de gauche, case à cocher à la place
  de la pastille de couleur ; courbe à droite, °C sur l'axe de gauche, bar sur celui de droite, 5 h pour la liste PAC.
- `pac-C2.png`, `pac-C2d.png` : courbe pleine largeur, liste et cases en légende dessous (deux rangées de trois).

**Choix de l'utilisateur (2026-12-08) : C1 et P1**, avec l'écart aller - retour ; ligne des T° eau PAC aussi sur la page d'accueil web du 7B ; liste PAC sur 5 h (60 points à 5 min) ; cases toutes cochées au démarrage, non gardées.

## Durée de la courbe des débits, page Réglages (2026-12-08)

Plan `tasks/plans/debits-pac-deux-cartes.md`, A9f. Code `maquettes_reglages_courbe.html` (`?v=A`, `B`) ; captures
`reglages-A.png` (ligne « Courbe des débits » en 4e position) et `reglages-B.png` (en 2e, sous « Relevé des débits »).
Six lignes au pas de 86 px à partir de y 72 (la dernière finit à 574).

**Choix de l'utilisateur (2026-12-08) : B.** Durées 30 min, 1 h, 2 h, 6 h, 12 h ; 60 points, un point = moyenne des
relevés depuis le précédent ; changer la durée vide la courbe ; la liste PAC reste sur 5 h. Aussi sur la page d'accueil
web du 7B et par `ReglageEcranDebits courbe <min>`.
