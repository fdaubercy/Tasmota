---
chantier: menu-sandwich-ecrans
titre: Menu sandwich des deux écrans 7B (débits et cave) à la place de la barre de boutons du bas
objectif: Changer de page sur les écrans 7B des débits et de la cave par une icône sandwich qui ouvre une grille de tuiles, fermée au choix d'une page ou après 6 s sans toucher
statut: actif
cree: 2026-12-02
maj: 2026-12-02 (plan écrit après approbation de la conception)
famille: graphiques-ecrans
parent: atelier-ecrans
liens: debits-pac-deux-cartes, ecran-cave-vues-commandes
spec: 2026-12-02-menu-sandwich-design.md
---
# Menu sandwich des écrans 7B

## Contexte
Demande du 2026-12-02 : une petite icône sandwich ouvre un menu, qui se ferme au choix d'une page ou seul après un délai, et
remplace les boutons du bas. Choix de l'utilisateur : visuel C2 (grille de tuiles, police MDI dédiée à 44 px), 6 s, cave dans
le même menu. Conception approuvée le 2026-12-02 : `docs/superpowers/specs/2026-12-02-menu-sandwich-design.md`, à relire avant
chaque action. Maquettes : `outils_docs/menu_sandwich/` (`maquettes_menu.html?seul=C2-ouvert`, `cave2-ouvert`,
`cave2-confirme`). Plan ouvert pendant l'action A9d de `debits-pac-deux-cartes` : sa dernière action y ramène la conversation.

### Décisions du plan (points laissés au bâtisseur par la conception)
1. **Chargement d'`ecranMenu`** : `.bec` compilé au démarrage, comme `ecranSysteme` et les interfaces, dans la ligne
   `demarrage.compile` de l'interface et avant elle (7B `["ecranMenu", "ecranHaspmota", "ecranLvgl"]`, cave
   `["ecranMenu", "ecranCaveHaspmota"]`). Tout le chantier part par le FS, sans firmware. Coût : une liste `ecran_menu` dans
   `[berry_commun]`, exclue dans les 20 envs sans écran, et le bloc `ecran` du manifeste. Le module garde la forme
   solidifiable (fonctions nommées, `import` dans chaque fonction, état dans la map d'une globale cachée `.ecranMenu` rendue
   par `ecranMenu.etat()`, piège 12 de `SOLIDIFICATION_BERRY.md`).
2. **Glyphes** : la police dédiée range le glyphe MDI de code `c` (F0000 à F0FFF) en U+E000 + (c & 0xFFF), comme
   `mdi-eprouvette.ttf` (glyphe rangé en U+E668, `ecranDebitsSimulation.be`). F058C devient U+E58C. La description garde le
   code MDI (`"icone": "F058C"`) ; le générateur écrit le caractère rangé dans le `text` du symbole (UTF-8 brut).
3. **Police** : script `outils_docs/scripts_python/outils_pc/genere_police_menu.py`, lancé par le Python système
   (`C:\Python312`, fontTools 4.63.0 ; fontTools manque au Python de PlatformIO, aucune dépendance ajoutée). Le TTF est commité,
   le script le refait (`--ecrire`) et le contrôle (`--verifier`).
4. **Couleurs des tuiles** : constantes de `ecranMenu` (fond, symbole et nom, normal et actif), comparées par le banc
   d'`ecranMenu` à `navigation.attributs` et `navigation.actif` des deux `ecran.json`.
5. **Géométrie** : panneau de colonnes × (l + ecart) + 16 de large et lignes × (h + ecart) + 24 de haut, tuiles à partir de
   (panneau.x + 12, panneau.y + 12). Référence 3 × 2 : 634 × 336, comme la maquette.
6. **Aperçu de l'atelier** : la page reçoit du serveur les objets du menu, par la voie des objets de la page Système ;
   `boutonsNav` ne calcule plus que la barre.
7. **Tuile « Redémarrer » de la cave** : symbole id 39, nom id 40 (libres sur la page 0).
8. **Générateur LVGL** : ses deux appels (`atelier_ecrans_ecriture.py::generes`, fenêtre des fichiers générés de
   `atelier_ecrans_web.py`) suivent la même règle. En mode menu, `ecranLvgl.be` n'est ni généré ni réécrit, et l'atelier
   affiche « ecranLvgl.be non régénéré : mode menu non géré par l'interface LVGL ».
9. **Tests LVGL** : ceux qui lisent la description réelle du 7B (`test_atelier_ecrans_lvgl.py` : compilation, fichier à
   jour, taille ; `test_atelier_ecrans_systeme.py`, comparaison au fichier) lisent une copie figée de la description
   actuelle, en mode barre : `outils_docs/atelier_ecrans/banc_ecran_debits_barre.json`. `ecranLvgl.be` reste comparé à la
   sortie du générateur sur cette copie.

### Contraintes communes (valent pour toutes les actions)
- `data/fs` : seul `ecranMenu.be` a l'accord. Interfaces et `ecran.json` des deux cartes : dans le périmètre approuvé.
- Avant d'éditer `data/` ou de lancer un banc lourd : aucun `pio` ni `scons` en cours (contrôle dans la même commande).
- Fichiers sous 500 lignes sans tasser ; `ecranHaspmota.be` (499) et `ecranCaveHaspmota.be` (493) doivent baisser.
- Logs : `logFonctions.log`, préfixes `ECRAN_MENU:` et `ECRAN_MENU_ERREUR:`, sans cible (seuil `general`, pas de nouvelle
  cible : `logFonctions.be` est hors accord) ; pas d'`info` dans `affiche` ni dans un toucher.
- `pages.jsonl` et `ecranLvgl.be` ne s'éditent jamais à la main : enregistrement de l'atelier (page 7960, ou
  `atelier_ecrans_ecriture.prevu` puis `ecrit` depuis le Python de PlatformIO).
- Python des tests de l'atelier : `"$USERPROFILE/.platformio/penv/Scripts/python.exe"` ; bancs Berry :
  `python outils_docs/scripts_python/berry/<banc>.py` ; vert = code de sortie 0, lu.
- Commit à la fin de chaque action : `controleur-secrets` seul, rapport lu, puis `git commit -- <chemins>` au message
  suivant. `.be` de `data/` : `verificateur-solidification` et `relecteur-berry` avant ; `.py` : `relecteur-outils-python` ;
  page : `relecteur-pages-web`.

## A1 — Conception, maquettes et plan commités
- [ ] Ligne 4 de la conception : renvoi vers `tasks/plans/menu-sandwich-ecrans.md` ; `menu_sandwich/` (C2 et cave2) dans la
  rangée « Choix de maquettes déjà tranchés » de `outils_docs/INDEX.md` (§ 7)
- [ ] `controleur-secrets` sur la conception, `outils_docs/menu_sandwich/`, `EXCEPTIONS_500_LIGNES.md`, ce plan,
  `tasks/README.md` et le hunk d'INDEX.md ; puis commit `docs: conception, maquettes et plan du menu sandwich des ecrans`

## A2 — Atelier : mode menu de la description et des générateurs
Fichiers : `atelier_ecrans_navigation.py`, `atelier_ecrans_description.py`, `atelier_ecrans_lvgl.py`,
`atelier_ecrans_ecriture.py`, `atelier_ecrans_web.py` ; tests `test_atelier_ecrans_navigation.py`,
`test_atelier_ecrans_ecriture.py`, `test_atelier_ecrans_lvgl.py` (cas de refus), `test_atelier_ecrans_web.py`.

Interfaces produites : `nav.menu(desc, catalogue=None) -> list` (objets du menu, ids 201 à 209, 211 à 219, 221 à 229, 230
à 236) ; `nav.deroule` met ces objets AVANT ceux de l'utilisateur en mode menu (après en mode barre, comme aujourd'hui),
`aes.deroule` toujours appelé avant ; `nav.estMenu(desc) -> bool` ; `nav.glyphe("F058C") -> "\ue58c"`.

- [ ] Cas rouges dans `test_atelier_ecrans_navigation.py`, sur un fixture de 6 pages au menu plus une `"menu": false` :
  « menu : ids » (ensemble exact) ; « menu : géométrie » (panneau 231 en 16, 64, 634 × 336 ; tuiles 201 en 28, 76, 203 en
  440, 76, 204 en 28, 232, toutes 190 × 140 ; voile 230 en 0, 0 à la taille de l'écran du catalogue ; sandwich 233 =
  `bouton`) ; « menu : ordre » (voile, panneau, chaque tuile suivie de son symbole et de son nom, trait 232, sandwich,
  traits 234 à 236, puis les objets de l'utilisateur) ; « menu : cachés » (`hidden` sur tous sauf 233 à 236) ;
  « menu : symbole » (21n : `text` = `"\ue58c"` pour F058C, `text_font` = `police_icone`, `click` 0) ; « menu : nom »
  (`court`, sinon `titre`) ; « menu : action p<n> » (ligne `pages.jsonl` de 20n) ; « sans mode : barre identique »
  (`pages.jsonl` du fixture en mode barre inchangé au caractère près)
- [ ] Cas rouges du validateur : page du menu sans `icone` ; `icone` « F158C » et « zz » ; 10 pages au menu ; `mode`
  inconnu ; `tuile` absente ; `obj` ou `btn` de la page 0 sans `toucher` ni `click` 0, en mode menu seulement
- [ ] Cas rouges du générateur LVGL et de l'écriture : `al.genere` lève `ValueError` contenant « mode menu » ; `generes` en
  mode menu rend `ecran.json` et `pages.jsonl` seulement ; `prevu` porte le message de la décision 8 ; `ecrit` laisse
  `ecranLvgl.be` identique (empreinte avant et après, racine temporaire) ; `atelier_ecrans_web.py` rend le message à la place
  du code LVGL
- [ ] Lancer les quatre tests : rouges sur ces cas, pour la bonne raison (fonction absente, attendu non obtenu)
- [ ] Écrire `menu`, `estMenu`, `glyphe`, le branchement de `deroule`, la validation, le refus LVGL et le saut de
  `ecranLvgl.be` ; les quatre tests verts, puis tous les `test_atelier_ecrans_*.py` (aucune description réelle n'a changé)
- [ ] `relecteur-outils-python`, puis commit `feat(atelier-ecrans): mode menu de la navigation`

## A3 — Atelier : aperçu de la page 7960 et page Système
Fichiers : `atelier_ecrans_page_navigation.py`, la page qui reçoit déjà les objets de la page Système (à suivre depuis
`atelier_ecrans_web.py`), `atelier_ecrans_systeme.py` (lecture seule sauf écart prouvé), sonde
`test_atelier_ecrans_page_chrome.py`, `test_atelier_ecrans_systeme.py`.

- [ ] Cas rouges : sonde Chrome « aperçu en mode menu » (sur une copie de description en mode menu : p0b231 dessiné en 16,
  64, 634 × 336 ; tuiles dessinées au-dessus du panneau ; panneau du menu caché comme les objets `hidden` d'aujourd'hui) ;
  `test_atelier_ecrans_systeme.py` « mode menu : la zone de la page Système va jusqu'au bas de l'écran » (repli de `zone`,
  hauteur 600 sur la description du 7B)
- [ ] Vérifier que l'aperçu dessine dans l'ordre de la liste des objets (sinon le corriger, l'ordre d'empilement en dépend)
- [ ] Brancher l'aperçu sur les objets du serveur en mode menu (décision 6) ; sonde et test verts ; la sonde arrête ses Chrome
- [ ] `relecteur-pages-web`, puis commit `feat(atelier-ecrans): apercu du menu`

## A4 — Police `mdi-menu.ttf`
Fichiers : créer `outils_docs/scripts_python/outils_pc/genere_police_menu.py`, `data/bureau/tasmota32s3-ecran-debits-pac/mdi-menu.ttf`,
`data/cave/tasmota32s3-ecran/mdi-menu.ttf` ; modifier `outils_docs/schemas/catalogue_ecran.json`,
`outils_docs/ICONES_IMAGES_SOURCES.md`.

`GLYPHES` du script : F058C water, F012A chart-line, F0493 cog, F05D1 scale-balance, F061A chip, F0432 qrcode, F02DC home,
F0127 chart-areaspline, F058F water-pump, F0709 restart. Source : `lib/libesp32_lvgl/LVGL_assets/fonts/Symbols/materialdesignicons-webfont.ttf`.

- [ ] Témoin d'abord : `python genere_police_menu.py --verifier` sans TTF rend 1 (police absente)
- [ ] Écrire le script (`--ecrire` : sous-ensemble des 10 glyphes rangés par la décision 2, même octets dans les deux
  dossiers ; `--verifier` : 0 si les deux TTF existent, sont identiques et portent exactement les 10 codes rangés, et si chaque
  `icone` des `ecran.json` en mode menu est dans `GLYPHES`) ; `--ecrire` puis `--verifier` = 0 ; témoin : une copie privée
  d'un glyphe rend 1
- [ ] Entrée `mdi-menu` du catalogue (`"source": "sd"`, `"taille_libre": true`, `"ecriture": "A:sd/polices/mdi-menu.ttf-<taille>"`,
  tailles avec 44) ; `test_atelier_ecrans_catalogue.py` et `test_atelier_ecrans_polices.py` verts ; ligne de
  `ICONES_IMAGES_SOURCES.md` (Pictogrammers, Apache 2.0, les 10 noms)
- [ ] `relecteur-outils-python`, puis commit `feat(ecrans): police mdi-menu des tuiles du menu`

## A5 — Module commun `data/fs/ecranMenu.be` et son banc
Fichiers : créer `data/fs/ecranMenu.be`, `outils_docs/scripts_python/berry/banc_ecran_menu.be` et `banc_ecran_menu.py`
(même forme que `banc_ecran_systeme.py` : banc, puis témoins par mutants sur une copie du module).

Interfaces produites : `ecranMenu.demarre(enPlus)` (`enPlus` : map état -> liste d'ids de la page 0) ;
`ecranMenu.montre(etat)` ; `ecranMenu.affiche()` ; `ecranMenu.etat()` (map, clé `"etat"` : 0 fermé, 1 ouvert, 2 et plus) ;
`ecranMenu.DELAI = 6000` ; ids `TUILE = 200`, `SYMBOLE = 210`, `NOM = 220`, `VOILE = 230`, `PANNEAU = 231`, `TRAIT = 232`,
`SANDWICH = 233`. La largeur pleine du trait est relevée sur p0b232 dans `demarre`. Touchers sur l'événement « up » seulement.

- [ ] Banc écrit d'abord (bouchon HASPmota : objets à attributs, `lvh_page_cur_idx`, `page_show` enregistré, règles
  déclenchables, compteur d'écritures ; `ecranFonctions.inactivite` piloté). Cas : « ouverture » (up sur 233 : état 1 ; 230,
  231, 232 et les tuiles visibles) ; « ouvert à 5 900 ms, fermé à 6 000 ms » ; « tuile touchée » (up sur 203 :
  `page_show("p3", 0, 0)` et état 0) ; « trait » (3 000 ms : largeur pleine / 2) ; « tuile active » (page 2 : couleurs
  actif sur 202, 212, 222 seulement) ; « page hors menu » (page 7 : aucune tuile active, pas d'erreur) ; « écrit ce qui
  change seulement » (deux `affiche` de suite : aucune écriture la seconde fois) ; « états en plus » (`demarre({1: [34, 39,
  40], 2: [35, 36, 37, 38]})` : `montre(1)` montre 34, 39, 40 ; `montre(2)` montre 35 à 38 et le voile, cache tuiles et 34) ;
  « confirmation fermée à 6 s » (état 2, 6 000 ms : état 0, 35 à 38 cachés) ; « sandwich menu ouvert » et « voile » (up :
  état 0) ; « sandwich actif » (couleurs actif menu ouvert) ; « down ignoré » ; « couleurs = ecran.json » (constantes du
  module comparées à `navigation.attributs` et `navigation.actif` des deux descriptions, côté Python)
- [ ] Lancer le banc : rouge (module absent)
- [ ] Écrire `ecranMenu.be` ; banc vert (`BANC_ECRAN_MENU (enveloppe): VERT`, code 0)
- [ ] Témoins par mutants, chacun rouge : délai ignoré ; tuile qui ne ferme pas ; état 2 qui montre les tuiles ; voile
  jamais montré ; écriture à chaque seconde ; trait figé ; règle posée sur « down »
- [ ] `verificateur-solidification` et `relecteur-berry`, puis commit `feat(ecrans): module commun ecranMenu et son banc`

## A6 — Livraison du module : cenv et manifeste
Fichiers : `platformio_tasmota_cenv.ini`, `outils_docs/schemas/modele_persist.json`.

- [ ] `[berry_commun]` : `ecran_menu = data/fs/ecranMenu.be` sous `ecran_systeme` ; `${berry_commun.ecran_menu}` ajouté à
  côté de chaque `${berry_commun.ecran}` des `custom_files_exclude` (20 envs sans écran), jamais dans un
  `custom_berry_solidify`
- [ ] Bloc `ecran` du manifeste : `data/fs/ecranMenu.be` dans `fichiers`, `${berry_commun.ecran_menu}` dans
  `exclude_si_inactif`
- [ ] `python outils_docs/scripts_python/outils_pc/verifie_manifeste.py --verifier` : 0 (« ACCORD ») ; témoin : sans la
  ligne du bloc, 1
- [ ] Commit `chore(ecrans): ecranMenu dans le cenv et le manifeste`

## A7 — Écran des débits (7B)
Fichiers : `outils_docs/atelier_ecrans/cartes/tasmota32s3-bureau-ecran-debits-pac/ecran.json`, `pages.jsonl` régénéré,
`ecranHaspmota.be`, `autoexec.be` du 7B, `outils_docs/atelier_ecrans/banc_ecran_debits_barre.json` (copie figée, décision 9),
`test_atelier_ecrans_lvgl.py`, `test_atelier_ecrans_systeme.py`, bancs `banc_ecran_debits`, `banc_dalle_memo`,
`banc_demarrage` (références), `build/test_interface_ecran.py`.

- [ ] Copie figée de la description actuelle avant tout changement ; tests LVGL et Système repointés sur elle ; verts
- [ ] Cas rouges : `banc_ecran_debits` « menu : `ecranMenu.demarre` appelé, plus de `NAV` » et « `navigue` ne connaît que
  `SAUTS` » ; `banc_demarrage` : `ecranMenu` avant `ecranHaspmota` dans la ligne de l'interface
- [ ] `ecran.json` : `navigation` en mode menu (valeurs de la conception), `icone` des 6 pages du menu, en-tête décalé de
  72 px (p0b1, p0b2, p0b3, p0b6 à p0b8, positions de la maquette C2), `click` 0 sur p0b2 et p0b6 ; enregistrement par
  l'atelier ; `genere_police_menu.py --verifier` = 0
- [ ] `ecranHaspmota.be` : `NAV`, la boucle 201..209 de `demarre` et les couleurs de la barre dans `affiche` remplacés par
  `ecranMenu.demarre({})` et `ecranMenu.affiche()` ; `navigue` sur `SAUTS` seuls ; commentaire d'en-tête des objets à jour ;
  moins de 500 lignes ; autoexec du 7B (décision 1)
- [ ] Bancs verts : `banc_ecran_debits`, `banc_dalle_memo`, `banc_demarrage`, `banc_ecran_systeme`, `banc_page_systeme`,
  `build/test_interface_ecran.py`, tous les `test_atelier_ecrans_*.py`, `banc_ecran_menu`
- [ ] `verificateur-solidification` et `relecteur-berry`, puis commit `feat(ecran-debits): menu sandwich du 7B`

## A8 — Écran de la cave
Fichiers : `outils_docs/atelier_ecrans/cartes/tasmota32s3-cave-ecran/ecran.json`, `pages.jsonl` régénéré,
`ecranCaveHaspmota.be`, `autoexec.be` de la cave, `banc_ecran_cave`, `banc_demarrage` (références).

- [ ] Cas rouges : `banc_ecran_cave` « `demande` -> état 2, `annule` -> état 1, `confirme` -> touche 5 puis état 0 » et
  « `BOUTONS` sans p0b1, p0b30, p0b33 » (comparaison à `ecran.json` gardée) ; `banc_demarrage` : `ecranMenu` avant
  `ecranCaveHaspmota`
- [ ] `ecran.json` : retrait des objets 1 à 4, 30 à 33 et 91 à 94 ; `navigation` en mode menu, `icone` des 4 pages, `court`
  « Cuve » et « Réglages » ; tuile « Redémarrer » (34 avec symbole 39 en F0709 `#FF5A5A` et nom 40, en 234, 232, 396 × 140,
  bord 2 px `#D93636`) ; confirmation 35 à 38 aux coordonnées de la conception ; enregistrement par l'atelier ;
  `genere_police_menu.py --verifier` = 0
- [ ] `ecranCaveHaspmota.be` : retrait de `NAV`, `menuEtat`, `montre`, `menu`, `navigue`, de la boucle de couleur
  d'`affiche` et des entrées p0b1, p0b30, p0b33 de `BOUTONS` ; `ecranMenu.demarre({1: [34, 39, 40], 2: [35, 36, 37, 38]})`,
  `ecranMenu.affiche()` ; `demande`, `annule`, `confirme` sur `ecranMenu.montre` ; autoexec de la cave (décision 1)
- [ ] Bancs verts : `banc_ecran_cave`, `banc_demarrage`, `banc_ecran_menu`, tous les `test_atelier_ecrans_*.py`
- [ ] `verificateur-solidification` et `relecteur-berry`, puis commit `feat(ecran-cave): menu sandwich de la cave`

## A9 — Documentation et relecture d'ensemble
- [ ] `outils_docs/reference_berry/DEBITS_PAC.md`, `ECRAN_CAVE.md`, `outils_docs/guides_outils/atelier_ecrans.md` (mode
  menu, clés, police), `outils_docs/ecran_debits_7B/README.md` ; une ligne d'INDEX.md (§ 2) pour `ecranMenu` ;
  `CARTE_MODULES_BERRY.md` régénéré par son script
- [ ] `maintenance/verifie_references_docs.py` : 0 ; `relecteur-docs`
- [ ] Relecture du lot entier par un agent neuf (modèle le plus capable) ; constats importants corrigés avec un cas rouge puis
  vert ; constats mineurs dans « Améliorations restantes »
- [ ] Commit `docs(ecrans): menu sandwich`

## A10 — Essai sur les deux cartes (avec l'accord de l'utilisateur, à chaque envoi)
- [ ] 7B : FS par la page Build (UfsFree et identité de l'image comparés, fichiers absents de l'image supprimés) ; tas noté
  avant et après la première ouverture du menu ; BootCount relu avant et 2 min après le redémarrage (+1 seulement)
- [ ] 7B : captures `lv.screenshot` menu fermé, menu ouvert ; tuile touchée = page changée et menu fermé ; fermeture seule à
  6 s vue ; glyphes rendus (sinon repli : textes posés par `ecranMenu.demarre`, avec un cas de banc)
- [ ] Cave : FS par la page Build, mêmes contrôles ; durée du chargement de `pages.jsonl` relevée dans le journal de démarrage
  (au-delà de 3 s : amélioration « chargement ligne à ligne comme le 7B » ouverte)
- [ ] Cave : captures fermé, ouvert, confirmation ; « Annuler » et fermeture à 6 s sans redémarrage du serveur ; un essai
  « Confirmer » seulement avec l'accord de l'utilisateur
- [ ] Toucher hors du panneau, menu ouvert, sur un bouton de la page dessous (« + » des réglages du 7B, une touche de la
  cave) : le menu se ferme, la page ne réagit pas

## A11 — Retour au plan debits-pac-deux-cartes
- [ ] Ce plan passé en `statut: clos` avec son `## Bilan` (marché, raté, règle retenue, cases ouvertes reportées ou
  abandonnées) ; index régénéré
- [ ] Ligne de renvoi dans `tasks/plans/debits-pac-deux-cartes.md` (A9d : menu sandwich livré par ce plan)
- [ ] Conversation rattachée de nouveau par `/suivi suivre debits-pac-deux-cartes` ; prochaine étape proposée à
  l'utilisateur : reprise des puissances de l'acquisition (A9d)

## Améliorations restantes
- [ ] [projet] Interface LVGL du 7B en mode menu (hors chantier, décision de l'utilisateur du 2026-12-02)

## Vérification
Points que les tests des actions ne couvrent pas tous, du plus probable au moins probable :
1. Un objet de la page 0 cliquable posé au-dessus du voile avale le toucher : la page dessous ne réagit pas, mais le menu
   ne se ferme pas. Pris par le validateur (A2, `obj` ou `btn` sans `toucher` ni `click` 0) et par l'essai d'A10.
2. Une page hors menu affichée (page 7 « Radiateurs » par p4b186) : aucune tuile active, aucune erreur (banc d'A5).
3. Une description sans `mode` (toute autre carte) : `pages.jsonl` identique au caractère près (test d'A2).
4. La cave charge `pages.jsonl` d'un seul tenant : quelques lignes de plus rapprochent la limite Berry de 4 s et le chien de
   garde (`USE_ESP32_WDT`) ; relevé en A10.
5. Le caractère U+Exxx écrit tel quel dans `pages.jsonl` n'a jamais été essayé (l'éprouvette est posée par Berry) ; capture
   en A10, repli prévu.
