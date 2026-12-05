---
chantier: menu-sandwich-ecrans
titre: Menu sandwich des deux écrans 7B (débits et cave) à la place de la barre de boutons du bas
objectif: Changer de page sur les écrans 7B des débits et de la cave par une icône sandwich qui ouvre une grille de tuiles, fermée au choix d'une page ou après 6 s sans toucher
statut: clos
cree: 2026-12-02
maj: 2026-12-05 (clos : 7B essayé, cave reportée à ecran-cave-vues-commandes A9 ; preuves relues par verificateur-plans)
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
- [x] Renvoi au plan en ligne 4 de la conception, `menu_sandwich/` dans INDEX.md § 7 — preuve : commit 5f8a48663
  (conception ligne 4 vers `tasks/plans/menu-sandwich-ecrans.md` ; INDEX.md ligne 121, « C2 et cave2 »)
- [x] `controleur-secrets` puis commit du lot de conception — preuve : rapport du 2026-12-02 « aucun bloquant » (26
  fichiers, 16 PNG sans métadonnées texte) ; commit 5f8a48663 `docs: conception, maquettes et plan du menu sandwich des ecrans`

## A2 — Atelier : mode menu de la description et des générateurs
Fichiers : `atelier_ecrans_navigation.py`, `atelier_ecrans_description.py`, `atelier_ecrans_lvgl.py`,
`atelier_ecrans_ecriture.py`, `atelier_ecrans_web.py` ; tests `test_atelier_ecrans_navigation.py`,
`test_atelier_ecrans_ecriture.py`, `test_atelier_ecrans_lvgl.py` (cas de refus), `test_atelier_ecrans_web.py`.

Interfaces produites : `nav.menu(desc, catalogue=None) -> list` (objets du menu, ids 201 à 209, 211 à 219, 221 à 229, 230
à 236) ; `nav.deroule` met ces objets AVANT ceux de l'utilisateur en mode menu (après en mode barre, comme aujourd'hui),
`aes.deroule` toujours appelé avant ; `nav.estMenu(desc) -> bool` ; `nav.glyphe("F058C") -> "\ue58c"`.

- [x] Cas rouges dans `test_atelier_ecrans_navigation.py` — preuve : `test_menu` (fixture `MENU`, pages 1, 2, 3, 5, 6, 7), 15 KO avant le code ; `nav.menu` absent :
  « menu : ids » (ensemble exact) ; « menu : géométrie » (panneau 231 en 16, 64, 634 × 336 ; tuiles 201 en 28, 76, 203 en
  440, 76, 204 en 28, 232, toutes 190 × 140 ; voile 230 en 0, 0 à la taille de l'écran du catalogue ; sandwich 233 =
  `bouton`) ; « menu : ordre » (voile, panneau, chaque tuile suivie de son symbole et de son nom, trait 232, sandwich,
  traits 234 à 236, puis les objets de l'utilisateur) ; « menu : cachés » (`hidden` sur tous sauf 233 à 236) ;
  « menu : symbole » (21n : `text` = `"\ue58c"` pour F058C, `text_font` = `police_icone`, `click` 0) ; « menu : nom »
  (`court`, sinon `titre`) ; « menu : action p<n> » (ligne `pages.jsonl` de 20n) ; « sans mode : barre identique »
  (`pages.jsonl` du fixture en mode barre inchangé au caractère près)
- [x] Cas rouges du validateur — preuve : `MUTANTS_MENU` (12 mutants : icone absente, F158C, zz, page 10, mode, tuile, colonnes 0,
  police_icone, panneau hors écran, obj et btn cliquables, id 232) ; `obj` ou `btn` de la page 0 sans `toucher` ni `click`
  false, en mode menu seulement
- [x] Cas rouges du générateur LVGL et de l'écriture — preuve : refus LVGL dans `test_menu` (navigation, pas dans
  `test_atelier_ecrans_lvgl.py`) ; `test_atelier_ecrans_ecriture.py` (3 cas mode menu, `ecranLvgl.be` identique octet pour
  octet) ; `test_atelier_ecrans_web.py` (`/apercu` en mode menu : 2 fichiers et `remarques`) ; plus la mise à l'échelle
  (`atelier_ecrans_ecran.met_a_echelle`, cas ajouté à `test_echelle`)
- [x] Lancer les tests : rouges pour la bonne raison — preuve : navigation 15 KO (`AttributeError ... 'menu'`, description
  refusée « x, y, h, ecart ») ; écriture `ValueError: description refusee` ; web `AttributeError ... REFUS_MENU`
- [x] Écrire le code ; tests verts, puis tous les `test_atelier_ecrans_*.py` — preuve : navigation 46 OK, écriture 19, web
  87, et code 0 pour capture, display, display_fichiers, haspmota, images, import, lvgl, polices, remarques, systeme,
  `build/test_interface_ecran.py`, `build/test_cible_atelier_ecrans.py` ; rouges SANS LIEN (données changées après leur
  écriture, aucun ne passe par le code modifié) : catalogue (polices RobotoCondensed), description (pages du 7B sans
  Équilibrage ni Radiateurs), ecran (police d'un objet du 7B, broches du serveur) ; sonde Chrome : 99 OK, 12 KO (console
  `icone.svg` refusé sur toutes les vues, broches du changement d'écran), contrôles de la barre verts ; à reprendre en A3
- [x] `relecteur-outils-python`, puis commit — preuve : relecture « aucun bloquant », `/diff` sans `remarques` corrigé (cas
  rouge puis vert dans `test_atelier_ecrans_web.py`), variable `cible` renommée ; secrets « aucun bloquant » ; commit 6faaeb59a.
  Laissés : `boutonsNav` (JS) en mode menu traité en A3 ; lien Build d'une carte en interface LVGL inchangé (les deux écrans
  sont en HASPmota, l'ancien `ecranLvgl.be` garde sa barre et reste utilisable)

## A3 — Atelier : aperçu de la page 7960 et page Système
Fichiers : `atelier_ecrans_page_navigation.py`, la page qui reçoit déjà les objets de la page Système (à suivre depuis
`atelier_ecrans_web.py`), `atelier_ecrans_systeme.py` (lecture seule sauf écart prouvé), sonde
`test_atelier_ecrans_page_chrome.py`, `test_atelier_ecrans_systeme.py`.

- [x] Cas rouges : sonde Chrome « aperçu en mode menu » (sur une copie de description en mode menu : p0b231 dessiné en 16, — preuve : `sonde_menu` rouge le 2026-12-02 (tuile 212 en U+E12A brut ; `pointer-events` auto en page 0 sans la règle `.o.menu` ; menu resté aux places du 1024 x 600 après « Proposer le changement d'écran ») ; `test_menu` de `test_atelier_ecrans_systeme.py` vert d'emblée, repli de `zone` déjà fait en A2
  64, 634 × 336 ; tuiles dessinées au-dessus du panneau ; panneau du menu caché comme les objets `hidden` d'aujourd'hui) ;
  `test_atelier_ecrans_systeme.py` « mode menu : la zone de la page Système va jusqu'au bas de l'écran » (repli de `zone`,
  hauteur 600 sur la description du 7B)
- [x] Vérifier que l'aperçu dessine dans l'ordre de la liste des objets (sinon le corriger, l'ordre d'empilement en dépend) — preuve : sonde « menu ouvert : tous les objets du menu, dans l'ordre et aux places de Python » et « menu dessine sous les objets de la page 0 » OK
- [x] Brancher l'aperçu sur les objets du serveur en mode menu (décision 6) ; sonde et test verts ; la sonde arrête ses Chrome — preuve : sonde 119 OK, les 10 contrôles du menu verts, 3 KO antérieurs (Améliorations) ; `test_atelier_ecrans_web.py` 0 échec ; `/ecran/diff` rend `menu` et `systeme` (`atelier_ecrans_web.py::construits`) ; un Chrome de sonde orphelin arrêté à la main
- [x] `relecteur-pages-web`, puis commit `feat(atelier-ecrans): apercu du menu` — preuve : commit d0aab2918 ; relecture sans bloquant, 4 points corrigés (menu au changement d'écran, `pointer-events` en page 0, remise à zéro par `chargeCarte`, nombre de tuiles tiré de `pages_menu`), `aria-label` « Dans le menu » ; `controleur-secrets` : rien à signaler

## A4 — Police `mdi-menu.ttf`
Fichiers : créer `outils_docs/scripts_python/outils_pc/genere_police_menu.py`, `data/bureau/tasmota32s3-ecran-debits-pac/mdi-menu.ttf`,
`data/cave/tasmota32s3-ecran/mdi-menu.ttf` ; modifier `outils_docs/schemas/catalogue_ecran.json`,
`outils_docs/ICONES_IMAGES_SOURCES.md`.

`GLYPHES` du script : F058C water, F012A chart-line, F0493 cog, F05D1 scale-balance, F061A chip, F0432 qrcode, F02DC home,
F0127 chart-areaspline, F058F water-pump, F0709 restart. Source : `lib/libesp32_lvgl/LVGL_assets/fonts/Symbols/materialdesignicons-webfont.ttf`.

- [x] Témoin d'abord : `python genere_police_menu.py --verifier` sans TTF rend 1 (police absente) — preuve : sur le dépôt le 2026-12-02, code 1, « police absente » pour les deux dossiers ; banc `test_genere_police_menu.py` d'abord rouge (module absent)
- [x] Écrire le script (`--ecrire` : sous-ensemble des 10 glyphes rangés par la décision 2, même octets dans les deux — preuve : `--ecrire` code 0 le 2026-12-02 à 22:04 (mdi-menu.ttf de 2 216 octets, `cmp` identiques), `--verifier` 0 ; banc `test_genere_police_menu.py` 18 OK, dont « un code en trop dans la police -> 1 », polices vides, ecran.json non objet, refus pendant un build et si la détection rend None
  dossiers ; `--verifier` : 0 si les deux TTF existent, sont identiques et portent exactement les 10 codes rangés, et si chaque
  `icone` des `ecran.json` en mode menu est dans `GLYPHES`) ; `--ecrire` puis `--verifier` = 0 ; témoin : une copie privée
  d'un glyphe rend 1
- [x] Entrée `mdi-menu` du catalogue (`"source": "sd"`, `"taille_libre": true`, `"ecriture": "A:sd/polices/mdi-menu.ttf-<taille>"`, — preuve : entrée écrite par `--ecrire` (`atelier_ecrans_catalogue.genere`), `--verifier` du catalogue 0 ; `test_atelier_ecrans_catalogue.py` VERT (rouge avant : tailles de RobotoCondensed mises à jour au passage) ; `test_atelier_ecrans_polices.py` 24 OK sur deux passes (une troisième coupée par ConnectionAbortedError, voir Améliorations) ; ligne d'`ICONES_IMAGES_SOURCES.md` ; la taille 44 entrera au catalogue en A7, quand `pages.jsonl` l'emploiera (taille libre d'ici là)
  tailles avec 44) ; `test_atelier_ecrans_catalogue.py` et `test_atelier_ecrans_polices.py` verts ; ligne de
  `ICONES_IMAGES_SOURCES.md` (Pictogrammers, Apache 2.0, les 10 noms)
- [x] `relecteur-outils-python`, puis commit `feat(ecrans): police mdi-menu des tuiles du menu` — preuve : commit abe26261d ; relecture sans bloquant, 3 points corrigés avec cas rouge (banc hermétique par `OUTILS_TASMOTA_DOSSIER`, `--verifier` sur police illisible et ecran.json non objet, `ImportError` de fontTools en message) ; `controleur-secrets` : rien à signaler

## A5 — Module commun `data/fs/ecranMenu.be` et son banc
Fichiers : créer `data/fs/ecranMenu.be`, `outils_docs/scripts_python/berry/banc_ecran_menu.be` et `banc_ecran_menu.py`
(même forme que `banc_ecran_systeme.py` : banc, puis témoins par mutants sur une copie du module).

Interfaces produites : `ecranMenu.demarre(enPlus)` (`enPlus` : map état -> liste d'ids de la page 0) ;
`ecranMenu.montre(etat)` ; `ecranMenu.affiche()` ; `ecranMenu.etat()` (map, clé `"etat"` : 0 fermé, 1 ouvert, 2 et plus) ;
`ecranMenu.DELAI = 6000` ; ids `TUILE = 200`, `SYMBOLE = 210`, `NOM = 220`, `VOILE = 230`, `PANNEAU = 231`, `TRAIT = 232`,
`SANDWICH = 233`. La largeur pleine du trait est relevée sur p0b232 dans `demarre`. Touchers sur l'événement « up » seulement.

- [x] Banc écrit d'abord (bouchon HASPmota : objets à attributs, `lvh_page_cur_idx`, `page_show` enregistré, règles — preuve : `banc_ecran_menu.be` (27 vérifications, 7 sections, dont « sans sandwich : aucune règle ») et `banc_ecran_menu.py` (couleurs comparées à la navigation des ecran.json : seul le 7B en a une avant A8 ; témoin de couleur rouge), bouchons `bouchons_berry/ecran_menu/`
  déclenchables, compteur d'écritures ; `ecranFonctions.inactivite` piloté). Cas : « ouverture » (up sur 233 : état 1 ; 230,
  231, 232 et les tuiles visibles) ; « ouvert à 5 900 ms, fermé à 6 000 ms » ; « tuile touchée » (up sur 203 :
  `page_show("p3", 0, 0)` et état 0) ; « trait » (3 000 ms : largeur pleine / 2) ; « tuile active » (page 2 : couleurs
  actif sur 202, 212, 222 seulement) ; « page hors menu » (page 7 : aucune tuile active, pas d'erreur) ; « écrit ce qui
  change seulement » (deux `affiche` de suite : aucune écriture la seconde fois) ; « états en plus » (`demarre({1: [34, 39,
  40], 2: [35, 36, 37, 38]})` : `montre(1)` montre 34, 39, 40 ; `montre(2)` montre 35 à 38 et le voile, cache tuiles et 34) ;
  « confirmation fermée à 6 s » (état 2, 6 000 ms : état 0, 35 à 38 cachés) ; « sandwich menu ouvert » et « voile » (up :
  état 0) ; « sandwich actif » (couleurs actif menu ouvert) ; « down ignoré » ; « couleurs = ecran.json » (constantes du
  module comparées à `navigation.attributs` et `navigation.actif` des deux descriptions, côté Python)
- [x] Lancer le banc : rouge (module absent) — preuve : le 2026-12-03, « module absent : data/fs/ecranMenu.be », `BANC_ECRAN_MENU (enveloppe): ROUGE`, code 1
- [x] Écrire `ecranMenu.be` ; banc vert (`BANC_ECRAN_MENU (enveloppe): VERT`, code 0) — preuve : le 2026-12-03, `BANC_ECRAN_MENU: OK` (27 vérifications), enveloppe VERT, code 0 ; `verifie_berry.py data/fs/ecranMenu.be` : 0 erreur, 0 avertissement de charte
- [x] Témoins par mutants, chacun rouge : délai ignoré ; tuile qui ne ferme pas ; état 2 qui montre les tuiles ; voile — preuve : `banc_ecran_menu.py` le 2026-12-03 (33 vérifications), les 7 mutants du plan rouges, plus 12 : action des tuiles gardée, cache gardé au démarrage, sandwich jamais actif, états en plus ignorés, et après `relecteur-berry` (5 survivants qu'il avait trouvés, chacun avec son cas) menu non fermé au démarrage, trait qui grandit, trait pas remis à pleine largeur, objet absent non gardé, `enPlus` mal formé (log et menu actif), exception de démarrage (log et menu actif)
  jamais montré ; écriture à chaque seconde ; trait figé ; règle posée sur « down »
- [x] `verificateur-solidification` et `relecteur-berry`, puis commit `feat(ecrans): module commun ecranMenu et son banc` — preuve : commit 04a019f10 ; solidification : aucun bloquant (berry.exe -s -c code 0, aucun builtin masqué ; sa remarque sur les règles empilées écartée : `tasmota_class.be::add_rule` appelle `remove_rule` pour le même id) ; `relecteur-berry` : 5 cas manquants ajoutés avec leur mutant, `enPlus` validé avant les actions, largeur 0 traitée comme absente ; `controleur-secrets` : rien à signaler

## A6 — Livraison du module : cenv et manifeste
Fichiers : `platformio_tasmota_cenv.ini`, `outils_docs/schemas/modele_persist.json`.

- [x] `[berry_commun]` : `ecran_menu = data/fs/ecranMenu.be` sous `ecran_systeme` ; — preuve : 2026-12-03, liste ajoutée avec son commentaire, 20 exclusions dans les `custom_files_exclude` qui excluent `${berry_commun.ecran}` (les 2 autres occurrences sont les `custom_berry_solidify` des écrans, laissés tels quels) ; `test_fichiers_berry_ini.py` VERT (Python de PlatformIO) ; `${berry_commun.ecran_menu}` ajouté à
  côté de chaque `${berry_commun.ecran}` des `custom_files_exclude` (20 envs sans écran), jamais dans un
  `custom_berry_solidify`
- [x] Bloc `ecran` du manifeste : `data/fs/ecranMenu.be` dans `fichiers`, — preuve : bloc 21 relu, fichiers `ecranFonctions.be, ecranMenu.be`, exclusions `ecran, ecran_menu`, reste du fichier inchangé (JSON comparé) ; `${berry_commun.ecran_menu}` dans
  `exclude_si_inactif`
- [x] `python outils_docs/scripts_python/outils_pc/verifie_manifeste.py --verifier` : 0 (« ACCORD ») ; — preuve : cenv seul, code 1 (« liste [berry_commun].ecran_menu inconnue du manifeste ») ; avec le bloc, code 0 « ACCORD » ; `test_verifie_manifeste.py` 0 échec ; témoin : sans la
  ligne du bloc, 1
- [x] Commit `chore(ecrans): ecranMenu dans le cenv et le manifeste` — preuve : commit ead7b5da5 (4 fichiers : cenv +23, manifeste 2 lignes, plan, index ; les lignes de l'autre session laissées dans l'arbre) ; `controleur-secrets` lancé avant le commit, aucun bloquant

## A7 — Écran des débits (7B)
Fichiers : `outils_docs/atelier_ecrans/cartes/tasmota32s3-bureau-ecran-debits-pac/ecran.json`, `pages.jsonl` régénéré,
`ecranHaspmota.be`, `autoexec.be` du 7B, `outils_docs/atelier_ecrans/banc_ecran_debits_barre.json` (copie figée, décision 9),
`test_atelier_ecrans_lvgl.py`, `test_atelier_ecrans_systeme.py`, bancs `banc_ecran_debits`, `banc_dalle_memo`,
`banc_demarrage` (références), `build/test_interface_ecran.py`.
Notes d'A5 (`relecteur-berry`) : appeler `ecranMenu.affiche()` en DERNIER (appelé en premier depuis A9, voir Améliorations) dans l'`affiche` de l'interface (sans try dans le
module, une exception couperait le reste) ; `ecranMenu.demarre` après chaque parse des objets (rejoué sur les mêmes objets, il ne
trouve plus d'action) ; vérifier sur la carte la largeur lue sur p0b232 (`t.w`, log DEBUG « trait de N px ») ; le menu se ferme
entre 6 et 7 s (`affiche` à 1 Hz), à dire dans la doc d'A9.

- [x] Copie figée de la description actuelle avant tout changement ; tests LVGL et Système repointés sur elle ; verts — preuve : 2026-12-03, `outils_docs/atelier_ecrans/banc_ecran_debits_barre.json` identique octet pour octet à `ecran.json` (`cmp`) ; `test_atelier_ecrans_lvgl.py` (compilation, fichier à jour, taille sur `BARRE`) code 0 `BANC_ECRANS_LVGL: OK` ; `test_atelier_ecrans_systeme.py` (`DESC` = copie, `REEL` = carte pour `pages.jsonl` et la page du persist, `valide(REEL)` ajouté) « 0 echec(s) : VERT »
- [x] Cas rouges : `banc_ecran_debits` « menu : `ecranMenu.demarre` appelé, plus de `NAV` » et « `navigue` ne connaît que `SAUTS` » ; `banc_demarrage` : `ecranMenu` avant `ecranHaspmota` dans la ligne de l'interface — preuve : 2026-12-03, `banc_ecran_debits.be` avant le code : 6 ECHEC (règles du menu, tuiles relevées, `navigue` sur p0b203, saut « down », tuile Réglages) puis exception sur p0b211 absent ; `banc_demarrage` rouge sur le 7B (compiles + `/ecranMenu.bec`, globales + `.ecranMenu` et les 8 fonctions du module) et sur la cave (sources + `/ecranMenu.be`, livré par le cenv depuis A6, compilé en A8), écarts relus puis `--enregistre`. L'ordre n'est pas visible dans l'instantané (listes triées) : il est lu dans l'autoexec par `verificateur-solidification`. `import ecranMenu` du banc remonté près de `import ecranHaspmota` (juste avant la boucle sur `global.REGLES`, `berry.exe` levait « 'string' value is not callable », cause non trouvée)
- [x] `ecran.json` : `navigation` en mode menu (valeurs de la conception), `icone` des 6 pages du menu, en-tête décalé de 72 px (p0b1, p0b2, p0b3, p0b6 à p0b8, positions de la maquette C2), `click` 0 sur p0b2 et p0b6 ; enregistrement par l'atelier ; `genere_police_menu.py --verifier` = 0 — preuve : 2026-12-03, `atelier_ecrans_ecriture.prevu` puis `ecrit` (garde `build_serie.builds_en_cours_defaut` ; un premier refus « impossible de savoir si un build tourne », rien écrit, puis écrit au second essai) : `ecran.json` et `pages.jsonl` (308 -> 327 lignes), remarque « ecranLvgl.be non régénéré » ; en-tête x 96, 312, 332, 308, 322, 364 ; menu repris de `NAV_MENU` du banc de navigation (tuiles rayon 16, police 26, panneau rayon 20, bord 2 px) ; `genere_police_menu.py --verifier` : « police du menu a jour », code 0
- [x] `ecranHaspmota.be` : `NAV`, la boucle 201..209 de `demarre` et les couleurs de la barre dans `affiche` remplacés par `ecranMenu.demarre({})` et `ecranMenu.affiche()` ; `navigue` sur `SAUTS` seuls ; commentaire d'en-tête des objets à jour ; moins de 500 lignes ; autoexec du 7B (décision 1) — preuve : 2026-12-03, 499 -> 487 lignes ; `import ecranMenu` en tête de `demarre` et d'`affiche` (`import haspmota` d'`affiche` retiré, inutile), `ecranMenu.affiche()` en dernier ; hook `verifie_berry_edition` sans erreur ; autoexec `demarrage.compile(["ecranMenu", "ecranHaspmota", "ecranLvgl"], ...)`
- [x] Bancs verts : `banc_ecran_debits`, `banc_dalle_memo`, `banc_demarrage`, `banc_ecran_systeme`, `banc_page_systeme`, `build/test_interface_ecran.py`, tous les `test_atelier_ecrans_*.py`, `banc_ecran_menu` — preuve : 2026-12-03, code 0 pour `banc_ecran_debits` (enveloppe VERT, 188 OK, mutants « menu non demarre », « menu jamais affiche », « navigue cherche encore dans les tuiles du menu » rouges ; les 2 mutants de la tuile active passés à `banc_ecran_menu`), `banc_dalle_memo`, `banc_demarrage` (VERT après enregistrement), `banc_ecran_menu`, `banc_ecran_systeme`, `banc_page_systeme`, `test_interface_ecran`, et 15 `test_atelier_ecrans_*` (sondes Chrome hors lot) ; décision 9 étendue : `test_atelier_ecrans_web.met_barre` pose la copie figée et son `pages.jsonl` dans la copie du dépôt des bancs `web`, `ecriture` et `ecran` (trois fichiers, mise à l'échelle de la barre) ; catalogue régénéré (`--generer`, tailles 26 et 44 servies). Restent rouges, comme avant le chantier : `test_atelier_ecrans_description` (liste des pages) et `test_atelier_ecrans_ecran` (police 24 -> 12, broche ModBus)
- [x] `verificateur-solidification` et `relecteur-berry`, puis commit `feat(ecran-debits): menu sandwich du 7B` — preuve : commit 3ddee7265 (21 fichiers) ; solidification : aucun bloquant (`berry.exe -s -c` code 0 sur `ecranHaspmota.be` et `ecranMenu.be`, ecranMenu compilé avant l'interface) ; `relecteur-berry` : rien de bloquant, ses deux témoins manquants ajoutés (page 6 et mutants de la tuile active dans `banc_ecran_menu`, « menu en dernier » et son mutant dans `banc_ecran_debits`), mutants d'import dans `banc_dalle_memo`, objets 230 à 236 vérifiés, fermeture à 6 s par l'interface, `CARTE_MODULES_BERRY.md` régénéré, trois commentaires ; enveloppes `banc_ecran_debits`, `banc_dalle_memo`, `banc_ecran_menu`, `banc_demarrage` VERT après ces ajouts ; `controleur-secrets` : rien à signaler

## A8 — Écran de la cave
Fichiers : `outils_docs/atelier_ecrans/cartes/tasmota32s3-cave-ecran/ecran.json`, `pages.jsonl` régénéré,
`ecranCaveHaspmota.be`, `autoexec.be` de la cave, `banc_ecran_cave`, `banc_demarrage` (références).

- [x] Cas rouges : `banc_ecran_cave` « `demande` -> état 2, `annule` -> état 1, `confirme` -> touche 5 puis état 0 » et « `BOUTONS` sans p0b1, p0b30, p0b33 » (comparaison à `ecran.json` gardée) ; `banc_demarrage` : `ecranMenu` avant `ecranCaveHaspmota` — preuve : 2026-12-04, `banc_ecran_cave` avant le code : 20 ECHEC, code 1 (BOUTONS p0b1, p0b30, p0b33 ; NAV, menuEtat, montre, menu, navigue présents ; objets 39, 40, 201 à 233 absents ; règles [21, 0] au lieu de [17, 6] ; tuiles ; demande -> 2, annule -> 1, confirme -> 0 ; confirmation fermée à 6 s) ; inactivité par `lv.disp` du banc, `ecranFonctions.interface` posée le temps du cas ; sections de l'ancien menu remplacées (669 -> 712 lignes) ; `banc_demarrage` rouge sur la cave après l'autoexec (compiles + `/ecranMenu.bec`, globales + `.ecranMenu`, `ecranMenu` et ses 7 fonctions, - `menu`, `montre`, `navigue` ; règles - p0b1, p0b30, p0b33 ; sources - `/ecranMenu.be`), écart relu puis `--enregistre`
- [x] `click` et `hidden` de la description de la cave en booléens (0 et 1 aujourd'hui : 25 erreurs du validateur, la cave ne peut pas être enregistrée par l'atelier ; constat du 2026-12-02 en A2) — preuve : 2026-12-04, validateur 25 -> 0 erreur ; `adjustable` converti aussi (objets 1/91 et 3/12, signalés par le validateur) ; aperçu de la seule conversion : `pages.jsonl` ne change que 23 lignes, des 0/1 devenus false/true, aucun autre écart (le fichier commité sortait bien du générateur) ; HASPmota passe ces trois attributs par `bool()` (`lv_haspmota.be::set_hidden`, `set_click`, `set_adjustable`) ; écrit avec le mode menu, en une écriture de l'atelier
- [x] `ecran.json` : retrait des objets 1 à 4, 30 à 33 et 91 à 94 ; `navigation` en mode menu, `icone` des 4 pages, `court` « Cuve » et « Réglages » ; tuile « Redémarrer » (34 avec symbole 39 en F0709 `#FF5A5A` et nom 40, en 234, 232, 396 × 140, bord 2 px `#D93636`) ; confirmation 35 à 38 aux coordonnées de la conception ; enregistrement par l'atelier ; `genere_police_menu.py --verifier` = 0 — preuve : 2026-12-04, `atelier_ecrans_ecriture.prevu` puis `ecrit` (garde `build_serie.builds_en_cours_defaut`) : `ecran.json` 166 -> 157 lignes, `pages.jsonl` 115 -> 124, remarque « ecranLvgl.be non régénéré » ; `navigation` recopiée du 7B ; icônes F02DC, F0127, F058F, F0493 ; tuiles 201 à 204 générées ; 39 (U+E709) et 40 rangés après 34, `click` false, symbole et nom aux décalages des tuiles générées (y + 16, h 52 ; y + 76, h 36) ; confirmation = maquette `cave2-confirme` + panneau (16, 64) : question y 104, Confirmer 56/194, Annuler 346/194 (262 × 96, police 26, rayon 16), note y 326 ; `genere_police_menu.py --verifier` « police du menu a jour », code 0 ; `banc_ecran_menu` compare désormais aussi la cave aux couleurs d'`ecranMenu` (« d accord »)
- [x] `ecranCaveHaspmota.be` : retrait de `NAV`, `menuEtat`, `montre`, `menu`, `navigue`, de la boucle de couleur d'`affiche` et des entrées p0b1, p0b30, p0b33 de `BOUTONS` ; `ecranMenu.demarre({1: [34, 39, 40], 2: [35, 36, 37, 38]})`, `ecranMenu.affiche()` ; `demande`, `annule`, `confirme` sur `ecranMenu.montre` ; autoexec de la cave (décision 1) — preuve : 2026-12-04, 493 -> 444 lignes ; `demandeRedemarrage`, `annuleRedemarrage` et `confirme` gardent leur nom (actions `demande`, `annule`, `confirme` de `BOUTONS`, `toucher` d'`ecran.json` inchangés) et passent par `ecranMenu.montre(2)`, `(1)`, `(0)` ; `ecranMenu.affiche()` en dernier ; `import ecranMenu` dans chaque fonction qui l'appelle ; `verifie_berry.py` : 0 erreur, 0 avertissement de charte ; autoexec `demarrage.compile(["ecranMenu", "ecranCaveHaspmota"], "modules.ecranCave")` ; 7 mutants de l'interface tous rouges (confirme sans fermeture, annule qui ferme, demande qui montre les tuiles, affiche sans menu, `enPlus` sans confirmation, sans tuile Redémarrer, menu non démarré)
- [x] Bancs verts : `banc_ecran_cave`, `banc_demarrage`, `banc_ecran_menu`, tous les `test_atelier_ecrans_*.py` — preuve : 2026-12-04, code 0 pour `banc_ecran_cave` (126 contrôles), `banc_demarrage` (VERT après enregistrement), `banc_ecran_menu`, `banc_ecran_debits` et `banc_dalle_memo` (enveloppes VERT), et 14 `test_atelier_ecrans_*` (sondes Chrome hors lot) ; restent rouges, avec les mêmes échecs qu'avant le chantier : `test_atelier_ecrans_description` (pages du 7B) et `test_atelier_ecrans_ecran` (police 24 -> 12, broche ModBus) ; `CARTE_MODULES_BERRY.md` régénéré (`ecranMenu` compilé sur la cave)
- [x] `verificateur-solidification` et `relecteur-berry`, puis commit `feat(ecran-cave): menu sandwich de la cave` — preuve : commit c955e4f02 (11 fichiers) ; solidification : aucun bloquant (`berry.exe -s -c` silencieux sur `ecranCaveHaspmota.be`, `ecranMenu.be` et l'autoexec, ecranMenu compilé avant l'interface, livré par le cenv à l'env de la cave, manifeste « ACCORD ») ; `relecteur-berry` : aucun bloquant, 15 de ses mutants tués ; son cas manquant ajouté (sandwich touché pendant la confirmation : `banc_ecran_menu` section 6, 35 vérifications, mutant « sandwich en etat 2 qui rouvre les tuiles » rouge) ; durée de `haspmota.start` (124 lignes, deux polices de plus) à mesurer en A10 ; `controleur-secrets` : rien à signaler

## A9 — Documentation et relecture d'ensemble
- [x] `outils_docs/reference_berry/DEBITS_PAC.md`, `ECRAN_CAVE.md`, `outils_docs/guides_outils/atelier_ecrans.md` (mode menu, clés, police), `outils_docs/ecran_debits_7B/README.md` ; une ligne d'INDEX.md (§ 2) pour `ecranMenu` ; `CARTE_MODULES_BERRY.md` régénéré par son script — preuve : 2026-12-04, puce « Menu sandwich du 7B » de `DEBITS_PAC.md` (tuiles au lieu de barre), menu, confirmation et fichiers d'`ECRAN_CAVE.md`, section « Menu sandwich (mode menu de la navigation) » du guide (clés, panneau de page, objets 201 à 236, `adjustable: false` des décors, LVGL non géré, police et `genere_police_menu.py`, bancs), phrase datée du README des maquettes du 7B et de `menu_sandwich/README.md`, ligne d'INDEX.md § 2 ; commentaire d'en-tête d'`ecranDebitsFonctions.be` (« pied de page tactile » -> menu sandwich, amélioration d'A7 réglée) ; `CARTE_MODULES_BERRY.md` régénéré, déjà à jour depuis A8
- [x] `maintenance/verifie_references_docs.py` : 0 ; `relecteur-docs` — preuve : 2026-12-04, « 91 document(s), 0 defaut(s) », code 0, avant et après corrections ; `relecteur-docs` : 3 corrections et 2 retouches appliquées (sixième tuile au lieu du sixième bouton, pied de page daté, objets 201 à 236, x 96 au lieu d'un décalage de 72 px invérifiable, libellé « Icône (MDI) ») ; `CARTE_DOCUMENTS.md` (barre A17) laissé : document en cours de fusion dans les guides
- [x] Relecture du lot entier par un agent neuf (modèle le plus capable) ; constats importants corrigés avec un cas rouge puis vert ; constats mineurs dans « Améliorations restantes » — preuve : 2026-12-04, agent neuf sur Opus ; 3 constats importants, vérifiés dans les sources puis corrigés. (1) `click: false` laisse l'objet cliquable (désactivé : `lv_obj_pos.c::lv_obj_hit_test` ne teste que `clickable`), les traits du sandwich avalaient un toucher sur trois : `adjustable: false` (`lv_haspmota.be::set_adjustable` -> `set_clickable`) sur les traits 232, 234 à 236 générés et les décors p0b2, p0b6 (7B), 7, 8, 20 (cave), exigé par le validateur ; `test_atelier_ecrans_navigation` 5 KO puis VERT (cas « traits traversables », mutant « obj décoratif en click false seul ») ; `banc_ecran_cave` « décors traversables » rouge puis vert. (2) « Confirmer » posé sur le coin de la tuile « Redémarrer » (double toucher = redémarrage sans relecture) : confirmation remontée (question y 84, boutons y 132 à 228, note y 300 ; tuile en y 232), choix de l'utilisateur du 2026-12-04 ; `banc_ecran_cave` « Confirmer et Annuler hors de la tuile » rouge (true/true) puis vert. (3) Largeur du trait lue à 0 au démarrage (LVGL calcule `coords` au rafraîchissement) : relue à l'ouverture dans `ecranMenu.montre` ; `banc_ecran_menu` rouge puis vert, mutant « largeur jamais relue » rouge, plus 2 mutants qu'il avait vus survivre (décompte menu fermé, garde largeur absente), rouges. Descriptions réécrites par l'atelier (après la fin du build du 7B d'une autre session, qui avait fait refuser la première écriture). Bancs : `banc_ecran_menu`, `banc_ecran_cave` (128 contrôles), `banc_demarrage`, `banc_ecran_debits`, `banc_dalle_memo` VERT ; 14 `test_atelier_ecrans_*` verts, les 2 rouges d'avant le chantier inchangés ; police à jour. Relectures des correctifs : `verificateur-solidification` et `relecteur-outils-python` sans bloquant. 7 constats mineurs dans les Améliorations
- [x] Commit `docs(ecrans): menu sandwich` — preuve : commit c0381d69f (21 fichiers, documentation et trois correctifs de la relecture) ; `controleur-secrets` : rien à signaler

## A10 — Essai sur les deux cartes (avec l'accord de l'utilisateur, à chaque envoi)
- [x] 7B : FS par la page Build (UfsFree et identité de l'image comparés, fichiers absents de l'image supprimés) — preuve : 2026-12-05, détail ci-dessous ; tas noté
  avant et après la première ouverture du menu ; BootCount relu avant et 2 min après le redémarrage (+1 seulement). Preuve :
  page Build événements 4617 à 4967, buildfs + uploadfs « succes » (198,7 s), identité et place contrôlées par
  la page, UfsFree 10860 Ko après ; comparaison carte/image (noms et tailles) : 19 entrées de plus sur la carte, toutes
  légitimes (dossiers, `.settings*`, données de `/json`, fichiers de l'image déplacés au démarrage vers `/json`, `/sd/html`,
  `/sd/js`, `/sd/polices` à taille égale, `partition_wizard.bec` de l'image complète du flash par câble) : rien supprimé ;
  `ecranMenu.etat()` : actif, état 0, erreur nil, 6 tuiles ; tas libre 101 Ko avant et après `ecranMenu.montre(1)` par
  `Br` (largeur du trait lue à 610) ; BootCount 104 (firmware) puis 105, relu à 2 min 11 du redémarrage. Firmware : le
  téléversement d'avant (événement 4614) est noté « échec » par la page, à tort : ELF non relié (aucun C changé depuis le
  2026-12-04 20:40), date de compilation inchangée 2026-12-04T20:16:46 ; la carte a bien redémarré dessus
- [x] 7B : captures `lv.screenshot` fermé, ouvert ; tuile touchée = page changée et menu fermé — preuve : 2026-12-05, détail ci-dessous ;
  fermeture seule à 6 s vue ; glyphes rendus (sinon repli : textes posés par `ecranMenu.demarre`, avec un cas de banc). Preuve :
  captures par `Br` (menu ouvert : `ecranMenu.montre(1)` et `lv.screenshot()` dans le même appel), BMP téléchargé puis effacé
  de la carte : sandwich en haut à gauche, 6 tuiles avec leurs glyphes MDI, tuile « Débits » et sandwich en bleu, trait à
  pleine largeur ; repli inutile. Touchers de l'utilisateur, relevé `Br` toutes les 0,5 s (état, page, inactivité, `p3b23`) :
  ouvert à 35,6 s, fermé seul à 42,6 s (inactivité 7180 ms, relevé au pas de 0,5 s sur une affiche par seconde ; trait vu
  raccourcir par l'utilisateur) ; tuile « Réglages » : page 1 -> 3 et menu fermé (54,0 s) ; tas libre 100 Ko et `erreur` nil
  tout du long. Le BMP du firmware est écrit de haut en bas sous une hauteur positive : image à retourner pour la lire
- [ ] Cave : FS par la page Build, mêmes contrôles ; durée du chargement de `pages.jsonl` relevée dans le journal de démarrage
  (au-delà de 3 s : amélioration « chargement ligne à ligne comme le 7B » ouverte). REPORTÉE le 2026-12-05 (choix de
  l'utilisateur) à l'A9 de `ecran-cave-vues-commandes` : l'écran de la cave n'a jamais été flashé (`192.168.0.48:8080`
  refuse la connexion ; sur .48 répond l'ESP32 de remplacement du serveur), un FS par OTA est impossible avant le flash USB
- [ ] Cave : captures fermé, ouvert, confirmation ; « Annuler » et fermeture à 6 s sans redémarrage du serveur ; un essai
  « Confirmer » seulement avec l'accord de l'utilisateur. REPORTÉE avec la précédente
- [x] 7B : toucher hors du panneau sur le « + » — preuve : 2026-12-05, menu ouvert, le menu se ferme, la page ne réagit pas ;
  relevé `Br` toutes les 0,5 s : menu ouvert sur la page 3 (75,1 s), toucher du « + » `p3b24` par l'utilisateur :
  menu fermé (78,1 s), page 3 gardée, `p3b23` resté à « 60 s » (case scindée le 2026-12-05 après `verificateur-plans`)
- [ ] Cave : toucher hors du panneau, menu ouvert, sur une touche de la page : le menu se ferme, la touche est sans effet.
  REPORTÉE avec les précédentes

## A11 — Retour au plan debits-pac-deux-cartes
- [x] Ce plan clos avec son `## Bilan` — preuve : 2026-12-05, `index_plans.mjs --verifier` code 0 ; (marché, raté, règle
  retenue, cases ouvertes reportées ou abandonnées ; index régénéré) `statut: clos`, section « Bilan » en fin de plan, leçon du jour dans
  `tasks/lessons.md` ; `node .claude/hooks/index_plans.mjs --verifier` code 0
- [x] Ligne de renvoi dans `tasks/plans/debits-pac-deux-cartes.md` (A9d : menu sandwich livré par ce plan) — preuve : ligne
  « Renvoi : la barre de boutons du bas du 7B est remplacée par le menu sandwich… » sous la première case d'A9d ; cases de la
  cave ajoutées à l'A9 de `ecran-cave-vues-commandes`
- [x] Conversation rattachée de nouveau par `/suivi suivre debits-pac-deux-cartes` — preuve : 2026-12-05, sortie de
  `/suivi` : « Cette conversation suit tasks/plans/debits-pac-deux-cartes.md » ; l'utilisateur a demandé de poursuivre ce
  plan (reprise des puissances de l'acquisition, A9d)

## Améliorations restantes
- [ ] [projet] Interface LVGL du 7B en mode menu (hors chantier, décision de l'utilisateur du 2026-12-02)
- [ ] [projet] Deux bancs de l'atelier rouges sans lien avec le menu (vus le 2026-12-02 en A2, encore en A4) :
  `test_atelier_ecrans_description` (liste des pages du 7B à mettre à jour), `test_atelier_ecrans_ecran` (police d'un objet du
  7B, broches ModBus du serveur) ; `test_atelier_ecrans_catalogue` est revenu au vert en A4 (catalogue régénéré)
- [ ] [projet] `test_atelier_ecrans_polices.py` : « corps de plus de 256 Ko refusé hors /polices/ » s'arrête parfois sur
  ConnectionAbortedError (le serveur ferme sans lire le corps, Windows coupe l'envoi) ; vu une fois sur trois le 2026-12-02
- [ ] [projet] Sonde Chrome de l'atelier : KO sans lien avec le menu (vus le 2026-12-02 en A3) ; erreurs console `icone.svg`
  ERR_CONNECTION_REFUSED d'un passage sur deux ; « Appliquer a la carte » et « display.ini de la carte » (broches en conflit) ;
  « apercu : barre dans le pages.jsonl genere » (contrôle d'A17 ; barre du 7B de 693 px sur l'écran 480 x 320 que
  `sonde_ecriture` laisse dans la copie ; un passage sur deux)
- [ ] [projet] Menu sur petit écran (vu le 2026-12-02 en A3) : sur 480 x 320, le sandwich mis à l'échelle fait 30 x 26 px et
  ses trois traits gardent 32 px (`atelier_ecrans_navigation.py::menu`) : ils débordent du bouton. Sans effet sur les deux 7B
- [ ] [projet] `ecranMenu.affiche` relit les 6 tuiles chaque seconde (18 appels à `ecris`, de l'ordre de l'ancienne barre) :
  sortie rapide menu fermé et page inchangée, si la mesure du tas en A10 le justifie (suggestion de `relecteur-berry`, A7)
- [x] [projet] `ecranDebitsFonctions.be` parle encore d'un « pied de page tactile » dans son en-tête (vu en A7) : à reprendre avec la documentation d'A9 — preuve : commentaire corrigé en A9 (« menu sandwich en haut a gauche »)
- [ ] [projet] `berry.exe` des bancs : un `import` tardif dans le corps de `banc_ecran_debits.be` (avant la boucle sur
  `global.REGLES`) lève « 'string' value is not callable », quel que soit le module ; des `print` intercalés le font
  disparaître (vu le 2026-12-03 en A7, import remonté ; cause non trouvée, code des cartes non concerné : imports dans les `def`)
- [x] [projet] `banc_ecran_cave.be` fait 723 lignes (669 avant A8, absent d'`EXCEPTIONS_500_LIGNES.md`) : séparer la partie interface HASPmota (A7) en un banc à part, ou demander l'exception à l'utilisateur — preuve : 2026-12-05, exception datée dans `outils_docs/verification/EXCEPTIONS_500_LIGNES.md`, demandée par l'utilisateur le 2026-12-04 (montage unique du banc) ; 739 lignes après les corrections ci-dessous
- [x] [projet] `genere_police_menu.py --verifier` ne lit que les `icone` des pages : F0709 (symbole 39 de la cave, saisi à la main) retiré de `GLYPHES` passerait, symbole vide ; contrôler aussi le `text` des objets en `mdi-menu` (relecture d'ensemble, A9) — preuve : 2026-12-05, `genere_police_menu.py::verifie` contrôle aussi le `text` des objets en police mdi-menu, quel que soit le mode de navigation ; `test_genere_police_menu.py` « objet en police mdi-menu dont le symbole n'est pas dans GLYPHES » rouge (0 au lieu de 1) puis VERT ; `--verifier` sur le dépôt : 0
- [x] [projet] `ecranMenu.affiche()` appelé en dernier (choix d'A7) : une exception plus haut dans l'`affiche` de l'interface empêche la fermeture à 6 s, et la confirmation de la cave resterait affichée ; à revoir si un essai le montre (A9) — preuve : 2026-12-05, `ecranMenu.affiche()` appelé en premier par `ecranHaspmota_affiche` et `ecranCaveHaspmota_affiche`, `ecranMenu_affiche` dans un try (erreur journalisée, jamais remontée) ; `banc_ecran_debits` et `banc_ecran_cave` « interface qui lève dès sa première écriture, menu ouvert depuis 6 s : menu fermé quand même » rouges puis verts, `banc_ecran_debits` « menu qui lève : exception gardée, tout l'écran réécrit », `banc_ecran_menu` section 9 rouge puis vert ; mutants « menu affiché après la première écriture » (débits) et « exception d'affiche remontée » (menu) rouges ; relecture Berry : erreur d'affiche journalisée une fois par panne (motif `echec` des drivers), cas et mutant rouges
- [x] [projet] `ecranMenu.montre(1)` ne recolore pas les tuiles : menu rouvert moins d'1 s après un changement de page, l'ancienne tuile reste en bleu jusqu'au prochain `affiche` (A9) — preuve : 2026-12-05, coloration extraite dans `ecranMenu_colore`, appelée par `affiche` et par `montre(1)` ; `banc_ecran_menu` « menu rouvert juste après la tuile 203, avant tout affiche » rouge puis vert (le bouchon `haspmota.page_show` change la page affichée, comme HASPmota) ; mutants « montre(1) qui ne recolore pas » et « affiche qui ne colore plus » rouges
- [x] [projet] Menu inactif (`enPlus` mal formé, exception de `demarre`) : tuiles cachées, sandwich sans règle, plus aucun changement de page ; seulement sur erreur journalisée (A9) — preuve : 2026-12-05, `enPlus` mal formé (liste attendue, clé texte, pas une map) : erreur journalisée, `enPlus` vidé, menu actif ; exception de `demarre` : menu laissé inactif (règles en partie posées), signalé par l'erreur, commentaire corrigé, et `touche` ne fait plus rien menu inactif ; `banc_ecran_menu` section 7 rouge (5 cas) puis vert ; mutants « menu rendu inactif », « enPlus mal formé gardé », « enPlus à clé texte accepté », « toucher traité menu inactif » rouges ; relecture Berry : cas « liste de listes », mutant « map non vérifiée » rouge
- [x] [projet] Validateur `_menu` : ne contrôle ni les objets de la page 0 qui chevauchent le panneau, ni la hauteur de tuile minimale (16 + 52 + 8 + 36 = 112 px) ; clés d'`enPlus` en texte acceptées puis jamais montrées (A9) — preuve : 2026-12-05, `atelier_ecrans_description.py::_menu` refuse un objet visible de la page 0 qui chevauche le panneau et une tuile plus basse que 16 + symbole + 8 + nom (`atelier_ecrans_navigation.py::hauteurs`, commune au générateur) ; `test_atelier_ecrans_navigation` 2 KO puis VERT, cas valide (tuile de 112 px, objet caché sur le panneau) ; les deux cartes valides, aussi mises à l'échelle 480 x 320 ; clés d'`enPlus` en texte : case précédente ; les 16 tests de l'atelier identiques à la base relevée avant (2 rouges d'avant le chantier inchangés) ; guide de l'atelier à jour
- [x] [projet] Double toucher après un changement de page par une tuile : sur le 7B, tuile Réglages -> « fenêtre − » (p3b22), tuile Équilibrage -> cases du mémo ; prix de tout voile, l'ancienne barre le payait aussi (A9) — preuve : 2026-12-05, `ecranMenu_ferme` (tuile, voile) garde le voile `GARDE` = 400 ms (timer `ecranMenuVoile`, un seul), `ecranMenu_libere` le cache si le menu est encore fermé ; `banc_ecran_menu` section 3 rouge puis vert, `banc_ecran_debits` « voile gardé 400 ms » ; mutants « voile pas gardé », « timers de garde empilés », « fin de garde qui cache le voile menu rouvert », « voile qui ne ferme plus » rouges ; relecture Berry : `ecranMenu_ferme` sans effet menu inactif, cas et mutant rouges ; références de `banc_demarrage` réenregistrées (3 fonctions de plus) ; non essayé sur la dalle (A10)
- [x] [projet] Mutant « tuiles 1 à 6 seulement » (`for n: 1 .. 9` de `ecranMenu_demarre`) non tué : sans effet sur les deux cartes (6 et 4 tuiles) ; `ecranCaveHaspmota_confirme` ne vérifie pas l'état 2 (un objet caché ne reçoit rien) (A9) — preuve : 2026-12-05, `banc_ecran_menu` « tuile 209 (page 9) relevée, sa règle posée », mutant « tuiles 1 à 6 seulement » rouge ; `ecranCaveHaspmota_confirme` ne pousse la touche 5 qu'à l'état 2, `banc_ecran_cave` « Confirmer hors de la confirmation (états 0 et 1) » rouge (touche 5 poussée deux fois) puis vert

- [ ] [projet] Atelier des écrans, « Capture de la carte » : le BMP de `lv.screenshot()` est écrit de haut en bas sous une
  hauteur positive (`xdrv_52_3_berry_lvgl.ino::lv0_screenshot`), l'`<img>` de la page l'affiche sans le retourner : image
  probablement à l'envers dans le navigateur (vu à l'envers par PIL le 2026-12-05 en A10, page non essayée)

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

## Bilan
- **Marché** : un module commun (`ecranMenu.be`) piloté par la description de l'atelier sert les deux écrans ; les bancs à
  mutants ont tenu les règles du module ; sur le 7B, l'essai a réussi du premier coup (glyphes MDI rendus sans repli,
  fermeture seule à 6 s, tuile, toucher hors du panneau sans effet sur la page, tas stable à 100-101 Ko).
- **Raté** : (1) « `click: false` = traversable », supposé de la conception aux bancs, faux dans LVGL (objet désactivé mais
  cliquable) ; (2) « Confirmer » posé sur la tuile « Redémarrer » ; (3) largeur du trait lue à 0 au démarrage. Les trois
  ont été trouvés par la relecture d'ensemble, aucun par les bancs (bouchons sans toucher ni mise en page). (4) A10 écrite en
  supposant l'écran de la cave en service : il n'avait jamais été flashé, vu seulement au moment de l'envoi. (5) La page
  Build comptait en échec un firmware inchangé (même date de compilation) : corrigé hors de ce plan par une autre session
  (commit 6d58a32d9).
- **Règle retenue** : avant d'appuyer une règle d'écran sur un attribut HASPmota, lire son setter et le chemin LVGL
  (`tasks/lessons.md`, 2026-12-04) ; avant d'écrire une étape d'essai sur une carte, vérifier qu'elle tourne déjà cet env
  (réponse HTTP, plan de la carte) (`tasks/lessons.md`, 2026-12-05).
- **Cases ouvertes** : les deux cases « Cave » d'A10 et la partie cave du toucher hors du panneau, REPORTÉES à l'A9 de
  `ecran-cave-vues-commandes` (premier flash USB de l'écran ; choix de l'utilisateur du 2026-12-05). Améliorations
  `[projet]` : sans plan destinataire, gardées ici.
