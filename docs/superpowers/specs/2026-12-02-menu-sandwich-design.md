# Menu sandwich des écrans tactiles (7B des débits et écran de la cave)

Conception du 2026-12-02. Maquettes : `outils_docs/menu_sandwich/maquettes_menu.html` (`?seul=C2-ouvert`, `?seul=cave2-ouvert`,
`?seul=cave2-confirme`) et son `README.md`, captures dans `captures/`. Plan : `tasks/plans/menu-sandwich-ecrans.md`.

## Intention

Les deux écrans 7B (débits de la PAC au bureau, écran de la cave) changent de page par une rangée de boutons au bas de la dalle
(y 540 à 586). L'utilisateur veut à la place une petite icône sandwich qui ouvre un menu. Le menu se ferme dès qu'une page est
choisie, ou seul après un délai sans toucher. La rangée du bas disparaît.

## Choix de l'utilisateur (2026-12-02)

- Visuel C : grille de tuiles sur 3 colonnes, symbole au-dessus du nom, sandwich en haut à gauche, panneau sous l'en-tête.
- Fermeture au bout de 6 s sans toucher.
- Symboles : petite police MDI dédiée à 44 px (version C2 des maquettes), pas les glyphes du firmware à 28 px.
- Cave : les 4 pages et « Redémarrer le serveur » dans le même menu ; la confirmation s'affiche dans le panneau.
- Tuiles générées par l'atelier des écrans (nouveau mode de la clé `navigation`).
- Code Berry dans un module commun `data/fs/ecranMenu.be` (accord donné pour ce nouveau fichier de `data/fs`).
- Interface LVGL du 7B hors chantier.

## Buts

- Un toucher sur le sandwich ouvre le panneau ; un toucher sur une tuile change de page (sans animation, comme aujourd'hui) et
  ferme le panneau ; un toucher sur le sandwich, menu ouvert, le ferme.
- Sans toucher pendant 6 s, le panneau se ferme. Un trait au bas du panneau montre le temps restant.
- La tuile de la page affichée prend les couleurs `actif` d'aujourd'hui (fond bleu, symbole et nom foncés).
- Une page ajoutée dans l'atelier reçoit sa tuile sans objet à saisir, comme dans la barre d'aujourd'hui ; `"menu": false` la
  garde hors du menu (page 7 « Radiateurs » du 7B).
- Les deux écrans ont le même comportement, porté par le même code.

## Non-buts

- Réagencer les pages pour occuper la place libérée au bas de l'écran. Seule la page Système, construite par l'atelier,
  s'agrandit d'elle-même.
- L'interface LVGL du 7B (`ecranLvgl.be`, non compilée : les deux cenv sont en `custom_interface_ecran = haspmota`). Son
  générateur refuse le mode menu avec un message clair et le fichier reste tel quel, avec l'ancienne barre (détail sous
  « Atelier des écrans »). Son banc `banc_ecran_lvgl` était déjà rouge avant ce chantier.
- Une animation d'ouverture ou de fermeture : le glissement de HASPmota fait décrocher la dalle (essai du 2026-11-29).
- L'ouverture par un glissement du doigt.

## Anti-buts

- Un toucher qui traverse le panneau ouvert et actionne un bouton de la page dessous (un « + » des réglages, une touche de la cave).
- Un redémarrage du serveur de la cave lancé sans confirmation, ou une confirmation qui reste affichée sans fin.
- Une interface qui ne peut plus changer de page (tuiles cachées que rien ne montre).
- Un fichier de plus de 500 lignes tassé pour passer sous la limite.

## Contraintes

- HASPmota sur les deux cartes. La page 0 est le calque du dessus, présent sur toutes les pages. Les objets se dessinent dans
  l'ordre du `pages.jsonl` : le dernier écrit est au-dessus.
- Changement de page sans animation : action « p<n> » relevée puis vidée au démarrage, `haspmota.page_show("p<n>", 0, 0)` dans
  la règle du bouton (`ecranHaspmota.be::ecranHaspmota_demarre`, boucle sur p0b201 à p0b209).
- Pas d'image. Les symboles viennent d'une police TTF posée à la racine du FS, rangée sous `/sd/polices` par
  `ecranFonctions.rangePolices`, citée `A:sd/polices/<nom>.ttf-<taille>` et déclarée dans `outils_docs/schemas/catalogue_ecran.json`.
- `ecranFonctions.inactivite()` rend les ms écoulées depuis le dernier toucher (LVGL) sur les deux écrans. Les interfaces
  reçoivent `affiche(m)` chaque seconde de leur driver.
- Charte des logs du `CLAUDE.md` : pas d'`info` dans `affiche` ni dans un toucher.
- Fichiers sous 500 lignes : `ecranHaspmota.be` en fait 499, `ecranCaveHaspmota.be` 493.
- `data/fs` : seul le nouveau module a l'accord de l'utilisateur. Tout autre fichier de `data/fs` touché demande un nouvel accord.
- L'envoi du FS d'une carte se fait avec l'accord de l'utilisateur, à chaque fois.

## Approches

1. **Retenue** : menu généré par l'atelier, clé `navigation` avec `"mode": "menu"`. Une page donne une tuile, comme la barre.
   Coût : générateur Python, aperçu JavaScript de la page de l'atelier et sa sonde Chrome.
2. Objets saisis à la main dans `ecran.json`, comme le menu actuel de la cave. Moins de code, mais une page ajoutée demande trois
   objets écrits à la main, et la page Système perd la clé `navigation` d'où elle tire sa hauteur et son style.

Visuels écartés (maquettes) : A, liste sous l'icône ; B, tiroir latéral pleine hauteur ; D, bouton rond en bas à droite.
Code Berry : un module commun (retenu) plutôt qu'une copie dans chaque interface, qui ferait passer le 7B à environ 515 lignes.

## Conception

### Description (`ecran.json`)

`navigation` garde `attributs` (style des tuiles et police du nom) et `actif` (couleurs de la tuile de la page affichée). En mode menu :

```json
"navigation": {"mode": "menu", "bouton": {"x": 16, "y": 8, "l": 64, "h": 48}, "panneau": {"x": 16, "y": 64},
               "tuile": {"l": 190, "h": 140, "ecart": 16, "colonnes": 3}, "police_icone": "A:sd/polices/mdi-menu.ttf-44",
               "attributs": {...}, "actif": {...}}
```

Chaque page du menu porte `"icone": "F058C"` (code MDI en hexadécimal) et, si son titre déborde de la tuile, `"court": "Cuve"`
(nom affiché sur la tuile). Sans `mode`, c'est la barre d'aujourd'hui : une description existante ne change pas.

### Objets générés (page 0, plage réservée 200 à 254)

| id | type | rôle |
|---|---|---|
| 200 + n | btn | tuile de la page n (1 à 9) : toucher `{"page": n}`, couleurs `actif` sur la page de démarrage |
| 210 + n | label, `click: 0` | symbole de la tuile (police `police_icone`) |
| 220 + n | label, `click: 0` | nom de la tuile (`court`, sinon `titre`) |
| 230 | btn plein écran, fond transparent | voile : un toucher hors du panneau ferme le menu |
| 231 | obj | fond du panneau (cliquable sans action : un toucher entre deux tuiles ne ferme rien) |
| 232 | obj | trait de décompte, au bas du panneau |
| 233 | btn | sandwich |
| 234 à 236 | obj, `click: 0` | ses trois traits (comme le sandwich actuel de la cave) |

Tous sont cachés au démarrage (`hidden: 1`), sauf le sandwich et ses traits. Ordre d'écriture : voile, panneau, tuiles avec
leurs symboles et noms, trait, sandwich et ses traits (le sandwich reste touchable menu ouvert). Tuiles en lignes de `colonnes`,
au pas de `l + ecart` et `h + ecart`, à partir de `panneau.x + 12` et `panneau.y + 12`. Largeur et hauteur du panneau tirées du
nombre de colonnes et de lignes, plus la place du trait. Référence (maquettes C2 et cave2, 3 colonnes, 2 lignes) : panneau en
x 16, y 64, de 634 × 336, bord de 2 px, rayon 20 ; tuiles de 190 × 140, rayon 16, à x 12, 218, 424 et y 12, 168 dans le panneau ;
trait de décompte de 4 px au bas du panneau.

Le générateur écrit ces objets **avant** les objets de la page 0 saisis à la main (la barre d'aujourd'hui les écrit après).
Raison : une carte pose ses propres objets dans le panneau (la cave : tuile « Redémarrer le serveur » et sa confirmation), qui
doivent se dessiner au-dessus du fond du panneau. Effet connu : l'en-tête et le bandeau d'alerte de la cave restent au-dessus du
voile, visibles menu ouvert. Un objet non cliquable laisse passer le toucher au voile, qui ferme le menu ; un objet cliquable
l'avale. Les `obj` décoratifs de la page 0 prennent donc `click: 0` : sur le 7B, la pastille p0b2 et le fond du bandeau de
simulation p0b6 ne l'ont pas aujourd'hui (la cave l'a déjà sur 7, 8 et 20).

### Module commun `data/fs/ecranMenu.be`

État `etat` : 0 fermé, 1 ouvert, 2 et plus pour les états propres à une carte (cave : confirmation).

- `demarre(enPlus)` : appelée par l'interface une fois les objets créés. Relève les tuiles présentes (p0b201 à p0b209 : action
  « p<n> » gardée puis vidée, comme aujourd'hui), pose les règles HASPmota des tuiles, du sandwich (233) et du voile (230).
  `enPlus` : map état -> liste d'ids de la page 0 à montrer dans cet état (cave : `{1: [tuile Redémarrer], 2: [confirmation]}`).
- `montre(etat)` : montre ou cache. État 1 : voile, panneau, trait, tuiles, et `enPlus[1]`. État 2 ou plus : voile, panneau,
  trait et `enPlus[etat]`, sans les tuiles. État 0 : rien d'autre que le sandwich. Menu ouvert, le sandwich prend les couleurs
  `actif`.
- `affiche()` : appelée chaque seconde par `affiche` de l'interface. État différent de 0 et `ecranFonctions.inactivite()` au moins
  égal à `DELAI` (6000 ms) : `montre(0)`. Sinon, largeur du trait = largeur du panneau × temps restant / `DELAI`. Puis couleurs
  de la tuile active (fond, symbole, nom) d'après `haspmota.lvh_page_cur_idx`. N'écrit un attribut que s'il a changé.
- Toucher d'une tuile (événement « up ») : `montre(0)`, puis `haspmota.page_show("p<n>", 0, 0)`.

Les 6 s ferment aussi la confirmation de la cave : cela vaut « Annuler », rien n'est envoyé.

### 7B (`ecranHaspmota.be`, `ecran.json` du 7B)

- En-tête décalé de 72 px vers la droite pour laisser la place au sandwich : titre p0b1, pastille p0b2, relevé p0b3, bandeau de
  simulation p0b6 à p0b8 (positions de la maquette C2).
- Sa navigation part dans `ecranMenu` : `NAV`, la boucle 201..209 de `demarre`, la couleur active dans `affiche`. Restent dans le
  fichier : `SAUTS` (p4b186, p7b91), leur règle, et `navigue`, qui ne cherche plus que dans `SAUTS` (aujourd'hui
  `NAV.find(id, SAUTS.find(id))`).
- Le commentaire d'en-tête qui décrit les objets (« p0b201-205 barre de navigation ») est remis à jour.
- Le fichier reste sous 500 lignes.
- Icônes : water F058C, chart-line F012A, cog F0493, scale-balance F05D1, chip F061A, qrcode F0432.

### Cave (`ecranCaveHaspmota.be`, `ecran.json` de la cave)

- Disparaissent : le sandwich saisi à la main (objets 1 à 4), la fenêtre 30 à 33, les boutons 91 à 94 ; dans le module, `NAV`,
  `menuEtat`, `montre`, `menu`, `navigue`, la boucle de couleur de `affiche` et les entrées `p0b1`, `p0b30`, `p0b33` de `BOUTONS`.
- Restent saisis à la main, redisposés dans le panneau : la tuile « Redémarrer le serveur » (bouton 34, plus un libellé pour son
  symbole restart F0709 en `#FF5A5A` et un pour son nom) en x 234, y 232, 396 × 140, bord de 2 px `#D93636`, à droite de la tuile
  « Réglages » ; la confirmation 35 à 38 (maquette `cave2-confirme`, coordonnées dans le panneau) : question centrée en y 40,
  « Confirmer » (fond `#D93636`) en x 40, y 130, 262 × 96, « Annuler » en x 330, y 130, 262 × 96, note centrée en y 262.
- `demande` -> `ecranMenu.montre(2)` ; `annule` -> `montre(1)` ; `confirme` -> touche 5 puis `montre(0)`.
- Le titre « Cave » (p0b5, x 96) et le bandeau d'alerte (20 et 21, y 476) ne bougent pas.
- Icônes : home F02DC, chart-areaspline F0127, water-pump F058F, cog F0493 ; noms courts « Cuve » et « Réglages ».

### Police `mdi-menu.ttf`

Sous-ensemble de `lib/libesp32_lvgl/LVGL_assets/fonts/Symbols/materialdesignicons-webfont.ttf` (Pictogrammers, licence
Apache 2.0), fait comme `mdi-eprouvette.ttf` : les 10 glyphes des deux écrans. Le même fichier dans les dossiers des deux cartes ;
une entrée dans `catalogue_ecran.json` ; une ligne dans `outils_docs/ICONES_IMAGES_SOURCES.md`.

### Atelier des écrans

- `atelier_ecrans_navigation.py` : mode menu à côté de la barre. `atelier_ecrans_description.py` valide les nouvelles clés
  (page du menu sans `icone`, code non hexadécimal, plus de 9 pages : erreur).
- Page Système : `atelier_ecrans_systeme.py::zone` ne change pas. Sans `navigation.y` (mode menu), son repli prend déjà le bas de
  l'écran sur le 7B (aucun objet de la page 0 dans sa moitié basse) ; le style reste tiré de `navigation.attributs`. La cave n'a
  pas de page Système.
- Aperçu de la page de l'atelier (`atelier_ecrans_page_navigation.py::boutonsNav`) : mêmes objets en mode menu ; sonde Chrome à jour.
- `atelier_ecrans_lvgl.py::genere` refuse le mode menu (`ValueError`, message clair). `atelier_ecrans_ecriture.py::generes`, qui
  rend aujourd'hui les trois fichiers d'un coup, ne rend plus `ecranLvgl.be` en mode menu : le fichier existant n'est ni réécrit
  ni effacé, et l'atelier l'écrit dans ses remarques (« ecranLvgl.be non régénéré : mode menu non géré par l'interface LVGL »).
  Sans cela, aucune des deux cartes ne pourrait plus être enregistrée.

### Tests

- Banc Berry neuf pour `ecranMenu` (bouchon HASPmota : objets à attribut `hidden`, `lvh_page_cur_idx`, `page_show` ; inactivité
  pilotée par le banc) : ouverture ; encore ouvert à 5,9 s, fermé à 6 s ; tuile touchée = page changée et menu fermé ; largeur du
  trait ; tuile active ; états en plus de la cave ; confirmation fermée à 6 s sans touche 5. Témoins par mutants (délai ignoré,
  tuile qui ne ferme pas, état 2 qui montre les tuiles, voile jamais montré).
- Bancs touchés : `banc_ecran_debits`, `banc_dalle_memo`, `banc_ecran_cave` (BOUTONS et touchers comparés à `ecran.json`),
  références de `banc_demarrage`, `test_atelier_ecrans_navigation`, `test_atelier_ecrans_systeme`, `banc_page_systeme`,
  `banc_ecran_systeme`, `test_atelier_ecrans_lvgl` (sa comparaison du `ecranLvgl.be` du 7B à la sortie du générateur devient
  « refus en mode menu, fichier intact »), `test_atelier_ecrans_ecriture`, `test_atelier_ecrans_haspmota`,
  `test_atelier_ecrans_web`, `build/test_interface_ecran.py`, sonde Chrome de l'atelier.
- Sur carte : captures LVGL (`lv.screenshot`) des deux écrans, menu fermé, ouvert, confirmation de la cave ; fermeture à 6 s vue.

### Livraison

`pages.jsonl` régénérés par l'atelier ; FS des deux cartes envoyés avec accord ; relecteurs `relecteur-berry`,
`verificateur-solidification`, `relecteur-outils-python`, `relecteur-pages-web`. Docs : `DEBITS_PAC.md`, `ECRAN_CAVE.md`,
`guides_outils/atelier_ecrans.md`, `ecran_debits_7B/README.md`, une ligne dans `INDEX.md` pour le module commun. Les maquettes
sont déjà rangées dans `outils_docs/menu_sandwich/` avec leur `README.md` (polices citées par chemin relatif, pas recopiées).

## Mes choix (à relire)

- Tuiles, voile, panneau, trait et sandwich écrits avant les objets de la page 0 saisis à la main (ordre d'empilement ci-dessus).
- Voile transparent : il ne grise pas la page, il protège seulement ses boutons.
- La confirmation de la cave se ferme aussi au bout de 6 s, comme un « Annuler ».
- `ecranLvgl.be` sauté par l'écriture en mode menu plutôt qu'un blocage de l'atelier.
- Noms courts sur les tuiles de la cave (clé `court`) : « Cuve » et « Réglages ».

## Laissé au bâtisseur

- Coordonnées exactes de l'en-tête décalé du 7B et du panneau, d'après les maquettes.
- Voie de chargement de `ecranMenu` (`.bec` comme les interfaces, ou solidifié) et son entrée dans les listes du cenv et le
  manifeste, à trancher avec `SOLIDIFICATION_BERRY.md` et `verificateur-solidification`.
- Fabrication du sous-ensemble TTF (outil de `mdi-eprouvette.ttf` s'il existe, sinon fontTools).
- Ids de la page 0 de la cave pour le symbole et le nom de la tuile « Redémarrer », hors de la plage 200 à 254.
