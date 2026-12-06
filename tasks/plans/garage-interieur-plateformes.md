---
chantier: garage-interieur-plateformes
titre: Vue intérieure du garage et plateformes motorisées
objectif: Montrer l'intérieur du garage sur l'accueil du P4 (porte, deux plateformes, LED, caméra, projecteur) et commander les plateformes, pilotées par une carte esclave dédiée en mode 1 reliée par le ModBus du garage
statut: actif
cree: 2026-11-29
maj: 2026-12-05
famille: graphiques-ecrans
parent: facade-garage-capteurs
liens: facade-garage-portail-commande, visuel-reglage-volets, rgx-ethernet-uplink, modbus-garage
spec: 2026-11-29-garage-interieur-plateformes-design.md
---
# Vue intérieure du garage et plateformes motorisées

> Pour l'exécutant : skill `superpowers:subagent-driven-development` (recommandé) ou `superpowers:executing-plans`, action
> par action. Une case se coche seulement après vérification, avec ` — preuve : …`. La conception est la référence :
> `docs/superpowers/specs/2026-11-29-garage-interieur-plateformes-design.md` (lire § 3 à § 7 avant chaque action).

## Contexte

But : sur l'accueil du P4 du garage, une bascule Extérieur / Intérieur dans le cadre de la façade. L'intérieur est une
coupe à l'échelle (maquette validée `outils_docs/volets_visuels/maquette_garage_interieur.html`) qui montre et commande
la porte, deux plateformes de rangement, leur carré LED, la caméra et le projecteur.

Architecture : le dessin intérieur est un fichier JS propre au P4, posé après `volets.js`, qui lit l'état de la façade
déjà animée (`window.Volets.facade`) et la même réponse `GET /volets?f=capteurs`. Les plateformes sont des Shutters en
mode 1 sur une carte esclave Waveshare ESP32-S3-ETH-8DI-8RO (id ModBus 5). Elle pousse au P4 ses positions codées en
analogiques (type 4704) et reçoit des ordres de volet par un nouveau registre (0x06, base 0x7000). Côté P4, la logique des
plateformes vit dans `garageFonctions.be` (non solidifié, propre au P4), branchée sur `vrPages.be` par
`global.interieurGarage` : les greniers, qui embarquent `vrPages.be`, ne reçoivent rien de plus.

Outils : Berry (Tasmota), JS sans dépendance, bancs `berry.exe` + enveloppes Python, node pour le JS, sondes Chrome.

Ordre : A0 (essai du point d'accès, avant tout achat) puis A1 (vue sur le P4 avec l'existant), A2 (carte seule), A3
(liaison et clics), A4 (documents et clôture). Chaque action se flashe et s'essaie seule.

### Décisions prises par ce plan (la conception les laissait au constructeur)

- Base du registre d'ordre : `0x7000` (28672), hors des plages de type (composant × 32). Ordres : 1 monter, 2 descendre,
  0 arrêter ; valeurs `[code, 0]` ; plateformes 1 à 32 (`0x7000 + n - 1`).
- Fichier du dessin : `data/garage/tasmota32p4-serveur-modbus/voletsInterieur.js`, servi à la racine du FS
  (`/voletsInterieur.js`) par `custom_files_upload` de l'env du P4 : aucune liste du cenv à toucher.
- État d'une plateforme renvoyé au navigateur : `"etat": "valide" | "inconnue" | "muet"` (trois valeurs, pas deux :
  la page doit savoir si la montée de recalage est permise). `inconnue` = l'esclave répond la sentinelle ; `muet` =
  `etatConstate` `inconnu` ou `constateA` plus vieux que 90 s.
- Repère « en mouvement » de l'esclave : fichier `/plateformesEnCourse.json` (`{"1": true, "2": false}`), écrit au départ
  et à l'arrêt d'une course ; le persist n'est pas réécrit.
- Source de la position : règle Berry `Shutter<n>` sur le rapport de `xdrv_27_esp32_shutter.ino::ShutterReportPosition`
  (`Position`, `Direction`, `Target`, chaque seconde pendant la course). Sens : `Direction` 0 → 0 ; `Target > Position`
  → 1 (montée) ; sinon 2. `Target` et `Position` sont inversés ensemble par `ShutterInvert`, `Direction` ne l'est pas.
- Clic sur une plateforme arrêtée : `p > 50` → descendre, sinon monter (même seuil que `volets.js::ordreClic`).
- Anti-rejeu chez l'esclave : un ordre identique (même `n`, même code) reçu moins de 3 s après le précédent est ignoré.
  La file du maître renvoie une écriture dont l'accusé s'est perdu (`MAX_TENTATIVES` = 3) : sans ce garde, un « monter »
  rejoué ferait repartir une plateforme arrêtée entre-temps au bouton mural.
- Refus d'un ordre par l'esclave : accusé envoyé quand même (même trame) et `erreur` au journal de l'esclave, comme le
  ruban non géré (`modbusFonctions::executeCmdModbus`, codes 0x04 et 0x05). Sans accusé, le P4 marquerait l'esclave muet.
- L'arrêt passe par la file normale : les écritures y passent déjà devant toutes les lectures
  (`modbusFonctions::placeEnFile`). Le délai réel est mesuré en A3 ; passer en tête absolue n'est fait que si la mesure
  dépasse 2 s.

### Contraintes globales (copie de la conception)

- Mode des Shutters du P4 inchangé (3) ; aucun changement de comportement de la façade, du rideau, du portail.
- Aucun pourcentage sur l'image ; pas d'ordre « aller à x % » ; pas de voile de nuit sur l'intérieur.
- Arrêt jamais refusé, sans confirmation ; mouvement refusé si l'esclave est muet ; descente refusée si la position est
  inconnue, montée permise ; aucun renvoi automatique d'un ordre de mouvement (règle d'état de PROTOCOLE_MODBUS § 9).
- Confirmation d'une plateforme : « Vérifiez que rien ni personne n'est sous la plateforme ».
- Persists, `user_config_override.h`, defines Berry : lus par `python .claude/hooks/garde_lecture.py --lire`, modifiés
  seulement avec l'accord de l'utilisateur. Changer le persist d'une carte : supprimer persist et autoexec, redémarrer,
  renvoyer, relire.
- Builds par la page Build (:7700), jamais en parallèle d'un build de l'utilisateur ; tester l'absence de pio/scons dans
  la commande qui lance une sonde ou un banc lourd.
- Charte des logs Berry (CLAUDE.md) pour tout `.be` ajouté ou modifié ; aucune variable nommée comme un builtin.
- Aucun ordre réel aux plateformes, au rideau, au portail sans accord explicite ; jamais de push vers 224.3.0.1:4000
  depuis un banc.
- Avant commit : `controleur-secrets` (et `verificateur-solidification` + `relecteur-berry` si un `.be` de `data/`),
  commit dans un appel suivant, `git commit -- <chemins>`.

### Points de vigilance (non couverts par la conception, chacun a son test)

1. Ordre de mouvement rejoué par la file après un accusé perdu, plateforme arrêtée entre-temps au mur : elle ne doit pas
   repartir. Test : A3, `banc_plateformes` (anti-rejeu 3 s).
2. Esclave débranché pendant une course : la page passe « muet » en 90 s au plus, et le clic d'arrêt part quand même.
   Test : A3, `banc_garage_interieur` (`constateA` vieux, `commandePlateforme(n, "arret")` enfilé).
3. Coupure de courant en pleine course : « inconnue » jusqu'à une montée complète ; redémarrage normal : position valide.
   Test : A3, `banc_plateformes` (repère présent ou absent au démarrage).
4. Accusé 0x06 du registre 0x7000 reçu par le P4 : ignoré sans `erreur` au journal et sans toucher un relais. Test : A3,
   `banc_test_modbus.be` (nouvelle section).
5. Navigateur resté sur « Intérieur » alors que `interieur.activation` passe à `OFF` : la façade s'affiche, sans erreur
   en console. Test : A1, `test_volets_interieur_chrome.py`.

### Fichiers

| Fichier | Rôle | Action |
|---|---|---|
| `tasmota/tasmota_xdrv_driver/xdrv_58_range_extender.ino` | maximum de clients du point d'accès | A0 |
| `tasmota/user_config_override.h` | `RGX_MAX_CLIENTS` du P4 | A0 |
| `data/garage/tasmota32p4-serveur-modbus/voletsInterieur.js` (nouveau) | dessin intérieur, clics | A1 |
| `data/sd/js/volets.js` | expose `window.Volets.facade` et `svg.lecture` (2 lignes) | A1 |
| `data/fs/vrPages.be` | `interieur` dans `facade()`, chargement du JS, `led`, crochets plateformes | A1 |
| `data/garage/tasmota32p4-serveur-modbus/_persist.json` | `facade.interieur` (A1), fiche, analogiques, relais 27, `facade.led` (A3) | A1, A3 |
| `outils_docs/schemas/modele_persist.json` | clés `facade.interieur`, `facade.led`, nouvel env | A1, A2, A3 |
| `outils_docs/scripts_python/outils_pc/test_volets_interieur.mjs` (nouveau) | banc node du dessin | A1 |
| `outils_docs/scripts_python/outils_pc/test_volets_interieur_chrome.py` (nouveau) | sonde Chrome, importe `test_volets_chrome.py` | A1 |
| `outils_docs/scripts_python/berry/banc_garage_interieur.{be,py}` (nouveaux) | routes de `vrPages.be`, fonctions du P4 | A1, A3 |
| `data/garage/tasmota32s3-plateformes-garage-modbus/` (nouveau) | `_persist.json`, `autoexec.be`, `tca9554.dat`, `controlePlateformes.be` | A2, A3 |
| `platformio_tasmota_cenv.ini`, `platformio_override.ini` | env `tasmota32s3-garage-plateformes-garage-modbus` | A2 |
| `tasmota/user_config_override.h` | define `FIRMWARE_ESP32S3_PLATEFORMES_GARAGE_MODBUS` | A2 |
| `data/fs/modbusFonctions.be` | constante `ORDRE_VOLET`, renvoi vers l'esclave des plateformes | A3 |
| `data/garage/tasmota32p4-serveur-modbus/garageFonctions.be`, `controleGarage.be` | positions, ordres, crochet global | A3 |
| `outils_docs/scripts_python/berry/banc_plateformes.{be,py}` (nouveaux) | `controlePlateformes.be` | A3 |
| `outils_docs/scripts_python/outils_pc/decodeur_modbus.py` | nom du registre 0x7000 | A3 |

### Interfaces partagées entre actions

```
# Navigateur <- P4 : GET /volets?f=capteurs, ajouts
"led": "ON" | "OFF"                                    (absent si facade.led non déclarée)
"plateformes": [{"p": 0..100 | null, "sens": 0|1|2, "etat": "valide"|"inconnue"|"muet"}, ...]   (absent sans crochet)

# Navigateur -> P4 : POST /volets
action=led&etat=ON|OFF                       -> vrPages.commandeAppareil("led", etat)
action=plateforme&id=<n>&ordre=monte|descend|arret -> global.interieurGarage.commandePlateforme(n, ordre)
reponse {"ok": bool, "message": str, "etat": ...} ; 400 si refus

# P4 (garageFonctions, enregistre par CONTROLE_GARAGE.init : global.interieurGarage = garageFonctions)
garageFonctions.decodePosition(v) -> [p, sens] | nil        # nil : sentinelle, nil, p hors 0..100, sens hors 0..2
garageFonctions.etatPlateformes() -> list de map (format ci-dessus)
garageFonctions.commandePlateforme(n, ordre) -> [ok, message]

# Esclave (controlePlateformes, instance dans global.controlePlateformes)
controlePlateformes.code(p, sens) -> int                    # p + 1000 * sens
CONTROLE_PLATEFORMES.ordreVolet(n, code) -> bool            # appelee par modbusFonctions.ordreVolet
modbusFonctions.ORDRE_VOLET = 0x7000
```

## A0 — Essai du plafond de clients du point d'accès du P4 (avant d'acheter la carte)

Fichiers : `xdrv_58_range_extender.ino`, `tasmota/user_config_override.h`, `MODIFICATIONS_FIRMWARE.md`.

- [x] Lire `tasks/plans/rgx-ethernet-uplink.md` (même fichier amont, PR en préparation) et écrire ici, en une ligne, si le changement se pose sur `development` ou attend la branche de ce plan — preuve : posé sur `development` du fork. Le PR 1 vit dans le worktree `../Tasmota-pr-rgx` issu de `upstream/development` (plan rgx-ethernet-uplink, Contexte et A1) ; le `development` du fork porte déjà ses propres écarts de ce fichier (d96d95ca1, 5aca5ec9c, b85e8bcf6) ; aucune ligne du PR n'est touchée
- [ ] Témoin avant changement : P4 actuel (maximum 4), trois esclaves en ligne, connecter deux stations de plus
  (téléphone, PC) ; la cinquième doit être refusée. Sinon le test ne prouve rien : noter ce qui a été vu et arrêter
  — abandonnée le 05/12, décision de l'utilisateur (« essai direct sans témoin ») : le P4 tourne avec le maximum à 6
  depuis l'OTA du 03/12 (case suivante), un témoin à 4 demanderait de reflasher l'ancien firmware
- [x] Dans `xdrv_58_range_extender.ino` : `#ifndef RGX_MAX_CLIENTS` / `#define RGX_MAX_CLIENTS 4` / `#endif`, et l'appel `WiFi.softAP(ssid, mdp, 1, 0, RGX_MAX_CLIENTS)` (canal 1 et SSID visible : défauts actuels d'Arduino, inchangés) — preuve : 29/11, `git diff` du fichier : define lignes 64 à 67, appel ligne 492 (seul `softAP` du fichier, commun à l'ESP32 et à l'ESP8266) ; signatures lues : `WiFiAP.h` (ESP32, `max_connection` en 5e argument) et `ESP8266WiFiAP.h` (idem). Compilation prouvée au build (étape suivante)
- [x] Accord de l'utilisateur, puis `#define RGX_MAX_CLIENTS 6` dans la section `FIRMWARE_ESP32P4_GARAGE_SERVEUR_MODBUS` de `user_config_override.h` (édition par l'outil Edit, sans afficher le fichier : `garde_lecture.py --lire --lignes`) — preuve : accord du 29/11 (« Oui, valeur 6 ») ; Grep `RGX_MAX_CLIENTS` : `user_config_override.h:2573`, dans la section qui commence ligne 2551, après `WIFI_NO_SLEEP` (le SSID du P4 figure aussi dans la section du S3 : ancre propre au P4) ; aucune autre définition hors de `xdrv_58`
- [x] Build du P4 par la page Build (:7700), flash avec l'accord de l'utilisateur — preuve : fait par la session Rgx
  (plan `rgx-ethernet-uplink`, essai ESP32-P4, demande « fais le test p4 ») : OTA du firmware par la page Build, série
  terminée le 03/12 à 03:07:53 (SUCCESS, code 0), `BuildDateTime` de la carte 03/12 02:16:19, donc compilé après le
  define (f37f6d987, 29/11) et le code de `xdrv_58` (20119d4d7, 02/12 02:09) ; `git log -S RGX_MAX_CLIENTS` : aucun
  commit ne l'a retiré depuis, `grep -c "define RGX_MAX_CLIENTS"` du `.h` : 1. Ce build réussi prouve aussi la
  compilation du 5e argument sur ESP32-P4
- [ ] Essai : trois esclaves et deux stations de plus ; la cinquième obtient une IP et joint la page du P4 — preuve
  attendue : IP de la station, journal du P4. Échec (le C6 en 2.6.6 ignore le maximum) : arrêter le plan, rendre la
  décision à l'utilisateur (repli : l'Ethernet de la carte des plateformes). 05/12, décision de l'utilisateur : essai
  direct, sans témoin ; l'AP n'avait aucun client le 03/12 (cuve et rideau absents), donc cinq stations quelconques.
  Limite : une cinquième station acceptée prouve la capacité utile, pas que le C6 applique `RGX_MAX_CLIENTS`
- [x] Entrée datée dans `MODIFICATIONS_FIRMWARE.md` (fichier, define, comment le retrouver) — preuve : section
  « Nombre de clients du point d'accès du Range Extender (2026-11-29) » de `outils_docs/reference_berry/MODIFICATIONS_FIRMWARE.md`,
  ligne de l'amont relue par `git show upstream/development:` (appel sans 5e argument) ; `verifie_references_docs.py` : 0 défaut
- [ ] Commit : `controleur-secrets`, puis `git commit -- tasmota/tasmota_xdrv_driver/xdrv_58_range_extender.ino
  tasmota/user_config_override.h outils_docs/reference_berry/MODIFICATIONS_FIRMWARE.md tasks/plans/garage-interieur-plateformes.md`
  — en partie fait (constat du 03/12, `git log -S RGX_MAX_CLIENTS`) : define du `.h` dans f37f6d987 (29/11), code de
  `xdrv_58` dans 20119d4d7 (02/12, session Rgx), tous deux sur `origin/development` ; restent l'entrée de
  `MODIFICATIONS_FIRMWARE.md` (aucune mention de `RGX_MAX_CLIENTS`) et ce plan

## A1 — Vue intérieure sur le P4 avec l'existant (plateformes et LED grisées)

Fichiers : `voletsInterieur.js` (nouveau), `volets.js`, `vrPages.be`, persist du P4, `modele_persist.json`, bancs.
Le dessin reprend les fonctions de la maquette (`decor`, `organes`, `z900`, `velo`, `surRail`, cotes lues dans
`VOLETS.interieur` au lieu des constantes `COTES`). API exposée : `window.VoletsInterieur = {surRail, poursuitPf,
ordrePlateforme, ordreLed, demarre}`.

- [x] Banc node `test_volets_interieur.mjs` — preuve : 05/12, `outils_docs/scripts_python/outils_pc/test_volets_interieur.mjs`,
  27 vérifications (tous les cas ci-dessous, plus hachures et LED), charge `volets.js` puis la vue comme la page.
  Modèle `test_volets.mjs` (`vm`, DOM minimal, `--js` pour un témoin), échoue faute de fichier. Écart à l'API prévue :
  `surRail(s, g)` prend la géométrie `g = geometrie(interieur)` (cotes du persist), et `dessine`, `pose` sont exposés
  pour le dessin sur DOM minimal. Cas à écrire :
  - `surRail(0)` = bas du rail vertical ; `surRail(LV + LA)` = début du rail horizontal ; continuité à ±1 u aux deux raccords ;
  - `poursuitPf(20, 80, 1000, 40, 40)` = 22,5 (100 % en 40 s) ; jamais au-delà de la cible ; bornée à [0, 100] ;
  - `ordrePlateforme({p: 30, sens: 0, etat: "valide"}, false)` → `{ordre: "monte", confirme: true}` ; `p: 70` →
    `descend` ; `sens: 1` ou en mouvement → `{ordre: "arret", confirme: false}` ; `etat: "inconnue"` → `monte` avec un texte
    qui dit le recalage ; `etat: "muet"` et arrêtée → `null` ; `etat: "muet"` et en mouvement → `arret` ;
  - texte de confirmation d'un mouvement contient « Vérifiez que rien ni personne n'est sous la plateforme » ;
  - sans `plateformes` dans la réponse : plateformes dessinées grisées, titre « non raccordée » ;
  - aucun texte en `%` dans le SVG produit (règle du 2026-11-15)
- [x] `node outils_docs/scripts_python/outils_pc/test_volets_interieur.mjs` → code 1 (fichier absent) — preuve : 05/12,
  « KO chargement de …voletsInterieur.js : ENOENT », code 1
- [x] Écrire `voletsInterieur.js` — preuve : `data/garage/tasmota32p4-serveur-modbus/voletsInterieur.js`, 377 lignes,
  `grep -c '</\|<!'` = 0, `node --check` sans erreur, posé dans `data/` après `builds_en_cours_defaut()` = `[]`.
  IIFE, seule globale `window.VoletsInterieur`, aucun `</` ni `<!` dans le texte, moins de 500 lignes ; bouton
  Extérieur / Intérieur du style de Auto / Jour / Nuit (« Intérieur » en haut à gauche de la façade, « Extérieur » sur
  la coupe), retenu en `localStorage` (`volets_vue`, défaut `exterieur`) ; porte = `dessinee` du VR1 lue sur
  `window.Volets.facade.volets` ; fins de course, caméra, projecteur, LED, plateformes lus sur
  `window.Volets.facade.lecture.j` ; clic porte par `window.Volets.ordreClic` et l'action `volet` ; clics caméra,
  projecteur, LED par les actions `camera`, `lampe`, `led` (délégation sur le SVG)
- [x] Dans `volets.js` — preuve : `git diff --stat` de `data/sd/js/volets.js` : 2 insertions, 1 suppression (script du
  scratchpad, hors build) ; `svg.lecture = lecture;` dans `demarre`, et `window.Volets.facade = demarre(window.VOLETS);`
  à l'appel final (rien d'autre ; exception des 500 lignes déjà accordée)
- [x] Bancs node verts et témoin rouge — preuve : 05/12, `test_volets_interieur.mjs` « 0 echec(s) sur 27 », code 0 ;
  mutants sur copie (`--js`), tous code 1 : muet accepté, non raccordée non grisée, hachures toujours, arrêt ignoré si
  le dessin bouge, seuil 50 ; `test_volets.mjs` « 0 echec(s) sur 185 », code 0 (façade inchangée). Prévu : code 0 ;
  témoin `--js` sur une copie où `ordrePlateforme` ne refuse plus le muet → code 1 ; `test_volets.mjs` → code 0
- [x] Banc Berry `banc_garage_interieur.be` + enveloppe `.py` — preuve : 05/12, `outils_docs/scripts_python/berry/banc_garage_interieur.be`
  et `.py`, 25 cas, 5 mutants (les 3 prévus, plus « voletsInterieur.js envoyé même OFF » et « led au féminin ») ; vrais
  `vrFonctions.be` et `vrReglage.be` ; le cas « interieur tel que le persist le donne » ne joue qu'une fois la clé posée.
  Avec mutants (modèle `banc_portail_facade`), sur le vrai
  `vrPages.be` et le vrai persist du P4 lu en mémoire. Cas :
  - `facade()` porte `interieur` tel que le persist le donne, `nil` sans clé ;
  - `accueil()` envoie `/voletsInterieur.js` après `/sd/js/volets.js` seulement si `interieur.activation` = `ON` ;
  - `GET /volets?f=capteurs` : `led` présent seulement si `facade.led` déclarée ; `plateformes` présent seulement si
    `global.interieurGarage` existe (bouchon qui rend une liste fixe) ;
  - `POST action=led` : `commandeAppareil("led", "ON")` → `set_power(26, true)` pour le relais 27, message « … allumé » ;
  - `POST action=plateforme` sans crochet → 400 « Plateformes non déclarées » ; avec crochet → appel `(n, ordre)` relayé ;
  - les deux routes refusent sans `check_privileged_access`.
  Mutants : `interieur` jamais chargé ; `led` ignorée ; crochet appelé même absent
- [x] `python outils_docs/scripts_python/berry/banc_garage_interieur.py` → rouge sur `vrPages.be` actuel — preuve : 05/12,
  « ECHEC interieur pose en memoire », « ECHEC interieur ON : volets.js puis voletsInterieur.js », puis `key_error: led`, ROUGE
- [x] `vrPages.be` — preuve : `git diff --stat` 35 insertions, 9 suppressions (script du scratchpad, hors build, fins de ligne
  gardées) ; `verifie_berry.py data/fs/vrPages.be` : 0 erreur, 0 avertissement de charte ; `/voletsInterieur.js` envoyé
  dans son propre `<script>` (une erreur de l'un n'arrête pas l'autre). Prévu : `"interieur": f.find("interieur")` dans
  `facade()` ; lecture de `/voletsInterieur.js` dans
  `accueil()` si actif ; `led` dans `f=capteurs` ; `cle != "camera"` pour le genre du message de `commandeAppareil` et
  « Carré LED » dans le message de non-déclaration ; actions `led` (avec `camera`, `lampe`) et `plateforme` dans `ordre()`,
  le crochet lu par `import global` puis `global.interieurGarage` ; mise à jour de l'en-tête du module
- [x] Bancs Berry verts — preuve : 05/12, `banc_garage_interieur.py` VERT code 0, 5 mutants rouges ;
  `banc_rideau_facade.py` VERT, `banc_portail_facade.py` VERT, `banc_reglage_volets.py` BANC_REGLAGE_VOLETS: OK, codes 0.
  Prévu : `banc_garage_interieur.py` → code 0, chaque mutant rouge ; `banc_rideau_facade.py`, `banc_portail_facade.py`,
  `banc_reglage_volets.py` → code 0
- [x] Sonde `test_volets_interieur_chrome.py` — preuve : 05/12, `outils_docs/scripts_python/outils_pc/test_volets_interieur_chrome.py`,
  23 vérifications : les scénarios ci-dessous, plus fin de course lue, plateforme lue puis clic (`action=plateforme`, `id` 1,
  « descend »), plateforme non raccordée (aucun POST, message), aucun pourcentage. Elle a trouvé un vrai défaut que le banc
  node ne voyait pas (`svg.id` est l'attribut du DOM : état rangé dans `svg.vi`). Importe le client et le serveur de
  `test_volets_chrome.py`, même dossier ;
  Chrome `sonde_interieur_*` tué en fin de sonde). Scénarios :
  - bascule vers Intérieur puis rechargement : la vue reste « Intérieur » ;
  - `interieur.activation` `OFF` avec `volets_vue` = `interieur` : façade affichée, console sans erreur (vigilance 5) ;
  - clic porte → confirmation → `POST action=volet` reçu par le faux serveur ;
  - clic caméra → `action=camera` ;
  - plateformes grisées sans `plateformes` ;
  - mesure (pas lecture du HTML) : SVG dans le cadre de la façade, largeur à ±2 px de celle de la façade.
  Témoin : `voletsInterieur.js` sans le garde `OFF` → scénario 2 rouge
- [x] Sonde lancée (aucun pio/scons dans la même commande, abandon sinon) → verte ; témoin rouge ; Chrome arrêtés — preuve :
  05/12, `builds_en_cours_defaut()` = `[]` dans la commande, VERT code 0 ; témoin `--js-interieur` sans le garde
  `activation` : « KO interieur OFF : façade affichée, aucune coupe », code 1 ; 0 Chrome `sonde_interieur_*` restant ;
  mesure : coupe 330 px contre 330 px pour la façade (hauteur 86 px dans la colonne de 340 px de l'accueil : à montrer
  à l'utilisateur)
- [x] Persist du P4 (accord de l'utilisateur) : `drivers.voletRoulants.facade.interieur` = cotes de la conception § 5.2 — preuve : 05/12, `_persist.json` du P4 (cotes estimées, accord du 05/12), modèle : `interieur.activation` `OFF` au socle et au bloc `voletRoulants` ; `banc_garage_interieur.py` VERT avec « interieur tel que le persist du P4 le donne », 9 mutants rouges
  (`activation` `ON`, `longueur` 10, `hauteur` 2.30, `porte`, `poutres`, `plateformes` avec `x0`, `x1`, `bas`, sans
  `source`) ; entrée correspondante dans `outils_docs/schemas/modele_persist.json`. Les cotes, propres au garage, restent
  hors du modèle (comme `camera` et `lampe`) : `ecarts()` les sort en « nouvelles » (30 au lieu de 24), la page 7900 les
  fusionnera ; bancs de l'assistant (`_modele`, `_fidelite`, `_parc`, `_generation`) déjà rouges avant, échecs identiques
  après ; `banc_rideau_facade`, `banc_portail_facade`, `banc_reglage_volets` codes 0
- [x] Relectures (sur Sonnet, Opus limité jusqu'au 6/12, choix de l'utilisateur du 05/12) — preuve : 05/12,
  `verificateur-solidification` : solidifiable (compilation stricte `-s -c`, vrPages dans `custom_berry_solidify` du P4 et
  des deux greniers) ; `relecteur-berry` : un crochet qui lève perdait toute la réponse `f=capteurs` -> `try`, une ligne
  d'erreur par panne (drapeau dans `vrFonctions.etat()`), ordre filtré (`monte`, `descend`, `arret`), `str(r[1])` ;
  `relecteur-pages-web` : lecture en échec confondue avec « non raccordée » (arrêt refusé) -> `pf` undefined = arrêt seul ;
  LED grisée « non raccordé » ; compte de `volets.js` dans `EXCEPTIONS_500_LIGNES.md` (975). Après corrections :
  `test_volets_interieur.mjs` 32 vérifications, code 0, 4 mutants de plus rouges ; `banc_garage_interieur.py` VERT,
  9 mutants rouges ; sonde VERT 27, témoin rouge, 0 Chrome ; `banc_rideau_facade`, `banc_portail_facade`,
  `banc_reglage_volets` codes 0. Laissé pour la suite : libellés « Rue », « Fond », « 1 m » illisibles à 330 px, bouton
  « Extérieur » contre le débord du toit, ordre relu après la confirmation (A3). Prévu : `verificateur-solidification` et
  `relecteur-berry` sur `vrPages.be` ; `relecteur-pages-web` sur les deux JS et la sonde
- [ ] Build du P4 et des deux greniers (`vrPages.be` y est solidifié) par la page Build, l'un après l'autre ; flash et
  envoi du FS avec l'accord de l'utilisateur ; vérifier `/voletsInterieur.js` présent sur le P4 (navigateur FTP :7450).
  Fait le 05/12 : série de la page Build (compiler + buildfs), code 0 pour les 6 lancements, `vrPages` solidifié et
  `substitue_secrets` passé sur les trois ; firmwares `build_output/firmware/` (P4 11:25, RDC 11:53, étage 2 13:43).
  `CFG_HOLDER` : P4 et RDC inchangés, étage 2 incrémenté (1610 -> 1611 : réglages remis à zéro à son prochain flash).
  Cause de l'incrément : 1610 posé le 12/11 (c0b3df662), `.h` modifié depuis sans build de cet env (incrément en attente
  avant le chantier des secrets, laissé tel quel par la décision du 02/12). Image du FS du P4 (`buildfs` seul, 13:54,
  `.pio/build` ayant été purgé par le build suivant) : 50 fichiers, `/voletsInterieur.js` identique à `data/`,
  `facade.interieur` dans le persist de l'image, 0 `@secret:` restant, `vrPages.be` absent (solidifié).
  Reste : flash des trois cartes et envoi du FS du P4, avec l'accord de l'utilisateur.
  05/12 15:45, accord donné pour le P4 (flash et FS), puis suspendu : ces firmwares embarquent la modification non
  commitée de la session des débits dans `xdrv_52_1`, `_3`, `_9` (échéance Berry gardée à travers une callback imbriquée,
  issue amont 25371) ; avec elle tout l'autoexec du P4 doit tenir en 4 s, sans aucun `tasmota.yield()` dans
  `demarrage.be` ni dans son autoexec. Choix de l'utilisateur : demander d'abord à cette session (essai sur carte, commit
  ou retrait), puis recompiler le P4 (`.pio/build` purgé à 14:54) et flasher.
  Réponse : modification d'aucune session en cours, c'est la PR amont 25377 (s-hadinger, fusionnée le 04/12 22:02),
  appliquée en local le 04/12 ; l'utilisateur a choisi de flasher sous surveillance. P4 fait le 05/12 : build 18:47
  (`CFG_HOLDER` inchangé), OTA du firmware (`BuildDateTime` 2026-12-05T18:03:16, `BootCount` 19, `CfgHolder` 1611,
  « Successfully loaded 'autoexec.be' » au syslog, aucune erreur Berry : l'autoexec tient dans les 4 s), envoi du FS par
  la page (12 fichiers, persist relu, `interieur` identique, MQTT connecté ; écarts du persist relu = valeurs d'exécution et
  clés Alexa du dépôt que la carte n'avait pas). Panne trouvée le 06/12 : `/voletsInterieur.js` absent de la racine, rangé
  dans `/sd/js` au démarrage par `gestionFileFolder::listeEtRepartitLesFichiers` ; `vrPages.be` le lisait à la racine,
  vue intérieure jamais affichée. Corrigé (`/sd/js/voletsInterieur.js`, garde et mutant dans `banc_garage_interieur`),
  reflash du P4 décidé par l'utilisateur le 06/12 ; `verificateur-solidification` « solidifiable » ; build et OTA par la
  page (06:21 à 06:48, `CFG_HOLDER` inchangé) : `BuildDateTime` 2026-12-06T06:38:32, `BootCount` 22, `CfgHolder` 1611,
  modules ModBus repartis au syslog ; page d'accueil du vrai P4 relue par une sonde Chrome en lecture seule (aucun clic
  sur un organe) : coupe et bouton « Intérieur » présents, bascule, plateforme 1 et LED « non raccordée » (la carte ne
  répond ni `plateformes` ni `led`), aucune erreur de console ; une première lecture `?f=capteurs` perdue pendant le
  chargement de la page (126 Ko) a affiché « lecture impossible », rattrapée à la lecture suivante. Greniers : pas encore flashés (chemin sans effet chez eux, pas de clé
  `interieur`). Vu au passage, sans lien avec le flash : `discoveryFonctions::changementEtatDemarrage` lève `index_error`
  sur la réponse à `State` (boucle `for cle: value.keys() value = value[cle] end`, déjà corrigée dans `globalFonctions`).
  Corrigé le 06/12 à la demande de l'utilisateur, avec la seconde erreur vue au syslog du P4 à chaque démarrage
  (`key_error idModBus` après « esclave ID=4 muet ») : `modBus_TasmotaSlaveModBus::passeInconnu` passait à
  `demandeLecture` les relais 21 et 23 du portail (OFF, sans `idModBus`) ; même filtre que `releveEsclaves` désormais.
  Cas témoins rouges avant, verts après (`test_discovery.be` m, `banc_test_modbus.be` 19 bis) ; `banc_boot`,
  `banc_demarrage` verts ; `verificateur-solidification` « solidifiable ». Effet sur carte au prochain flash. Flash des
  greniers accordé le 06/12 ; les deux cartes étaient hors ligne à 07:22 (prise TV coupée la nuit, étage 2 en sommeil)
- [ ] Sur le P4 réel : bascule, porte qui suit le rideau réel, fins de course, caméra et projecteur commandés par clic
  (accord de l'utilisateur pour chaque ordre) ; façades des greniers inchangées
- [x] Entrée datée au journal de `outils_docs/visuels_accueil/CONSIGNES_VISUELS.md` : cônes de l'intérieur affichés dès — preuve : 05/12, entrée « 2026-12-05 : vue interieure du garage » du journal des affinements ; cônes dessinés sur `E.camera`, `E.lampe`, `E.led` == `ON` sans voile (`voletsInterieur.js::organes`, en-tête « pas de voile de nuit »)
  que l'appareil est allumé, sans voile de nuit (raison : validé sur la maquette le 2026-11-29)
- [x] Commit (agents ci-dessus, puis `controleur-secrets`) : fichiers de cette action, maquette et conception comprises — preuve : 05/12, beb58d503 (code, bancs, sonde), 4ce9ce506 (persist et modèle), 3fa104425 (builds, skill `bancs`, consignes) ; maquette et conception dans 24254df24 ; `controleur-secrets` (Sonnet) « on peut commiter », plage `6d58a32d9..4ce9ce506` et diff comprises
  ; commits locaux, non poussés (14 commits en attente sur `origin/development` le 05/12, dont 10 d'autres chantiers :
  écrans, tasmesh, build)

## A2 — La carte des plateformes, réglée seule

Fichiers : dossier `data/garage/tasmota32s3-plateformes-garage-modbus/`, cenv, override, `modele_persist.json`, bouchon
de `banc_demarrage`. Modèles : env `tasmota32s3-garage-rideau-garage-modbus` (esclave ModBus du garage, client du point
d'accès), dossier `data/rdc/tasmota32s3-grenier` (même carte, TCA9554, Shutters en mode 1). Sans `controlePlateformes.be`
(A3).

- [ ] Section `[env:tasmota32s3-garage-plateformes-garage-modbus]` dans `platformio_tasmota_cenv.ini`, copiée du rideau :
  define `FIRMWARE_ESP32S3_PLATEFORMES_GARAGE_MODBUS`, ce que `tasmota32s3-rdc-grenier` a pour le TCA9554,
  `vrFonctions.be` et `controleVoletRoulants.be` solidifiés et retirés de l'exclusion, `volets_pages` envoyée ;
  `custom_files_upload` = le nouveau dossier ; entrée dans `platformio_override.ini` comme les autres envs du garage
- [ ] Section du define dans `user_config_override.h` (accord, `garde_lecture.py`), copiée de celle du rideau : IP fixe
  sur le réseau du point d'accès du P4, nom d'hôte, sans valeur secrète affichée
- [ ] `_persist.json` (accord ; copie scriptée du persist du rideau, sans rien afficher, puis écarts) : ids 5
  (`drivers.ModBus.id`, `serveur.udp.id`, `serveur.rangeExtender.id`) ; `voieCommandes` `UDP` ; module `plateformes`
  (relais 1 à 5 type 224 `virtuel` `I2C_TCA9554`, boutons DI1 à DI4 type 32) ; `drivers.voletRoulants` : `mode` 1, VR1
  `relais1` 1, VR2 `relais1` 3, boutons `up`/`down` ; `facade.activation` `ON` sans bloc `facade` par volet (page de
  réglage sans dessin) ; `tca9554.dat` copié du grenier du RDC
- [ ] `autoexec.be` copié du rideau, liste de modules adaptée (sans `controleRideau`) ; bouchon
  `bouchons_berry/demarrage/<env>.txt` ; `python outils_docs/scripts_python/berry/banc_demarrage.py` sur le nouvel env → code 0
- [ ] `python outils_docs/scripts_python/outils_pc/verifie_manifeste.py --verifier` → code 0 ;
  `outils_pc/budget_ram_berry.py` pour la puce → sous le budget ; entrée de l'env dans `modele_persist.json`
- [ ] `verificateur-solidification` (nouvel env), puis build par la page Build ; flash par câble avec l'utilisateur
- [ ] Carte posée, moteurs **non** raccordés : `Interlock` lu (`1,2 3,4`, `ON`) ; appui simultané sur DI1 et DI2 : jamais
  deux relais fermés (LED des relais) ; changement de sens en course : coupure puis inversion
- [ ] L'utilisateur retire l'inverseur mural 230 V, raccorde les moteurs aux contacts NO, les poussoirs à DI1 à DI4, le
  carré LED au relais 5 ; essai de chaque poussoir, plateforme 1 seule, avec l'utilisateur présent
- [ ] Durées mesurées par la page « Réglage des volets » (port 8084 du P4 : `RgxPort tcp 8084 <ip> 80`, entrée de
  redirection dans le persist du P4 comme pour le rideau) ; si la page refuse sans bloc `facade` par volet, durées
  chronométrées et posées par le persist ; `inverse` réglé pour que 100 % = rangée en haut ; valeurs recopiées dans le
  persist du dépôt
- [ ] Commit (`verificateur-solidification`, `relecteur-berry`, `controleur-secrets`) : env, dossier, override,
  `user_config_override.h`, `modele_persist.json`, bouchon

## A3 — Liaison ModBus et clics des plateformes et de la LED

Fichiers : `controlePlateformes.be` (nouveau, dossier de l'esclave), `modbusFonctions.be`, `garageFonctions.be`,
`controleGarage.be`, persist du P4 et de l'esclave, `decodeur_modbus.py`, bancs.

- [ ] Banc `banc_plateformes.be` + `.py` avec mutants, sur le vrai `controlePlateformes.be`, `tasmota.cmd`,
  `modbusFonctions` et le FS bouchonnés. Cas :
  - `code(37, 2)` = 2037, `code(100, 0)` = 100 ;
  - rapport `{"Position": 40, "Direction": 1, "Target": 100}` → sens 1 ; `Target` 0 → sens 2 ; `Direction` 0 → sens 0 ;
  - pendant une course, au plus un `pousseEtat` par seconde, au registre `4704 + n - 1`, une valeur ; arrêtée : un toutes les 10 s ;
  - `ordreVolet(1, 1)` → `vrFonctions.commandeSens(1, "ouvre")` ; `(1, 2)` → `"ferme"` ; `(1, 0)` → `ShutterStop1` ;
    `(3, 1)` et `(1, 7)` → `false` et une `erreur` ;
  - anti-rejeu : `ordreVolet(1, 1)` deux fois à 1 s → une seule commande ; à 4 s → deux (vigilance 1) ;
  - départ de course → `/plateformesEnCourse.json` `{"1": true}` ; arrêt → `false` ; une écriture par transition ;
  - démarrage avec repère `true` → sentinelle publiée ; rapport `Position` 100, `Direction` 0 → repère effacé, valeur
    `100` publiée ; démarrage sans repère → position du Shutter publiée (vigilance 3).
  Mutants : anti-rejeu retiré ; repère ignoré au démarrage ; sens tiré de `Direction` seule
- [ ] `banc_plateformes.py` → code 1 (module absent)
- [ ] Écrire `controlePlateformes.be` (modèle `controlePortail.be` : module, classe `CONTROLE_PLATEFORMES : Driver`,
  instance dans `global.controlePlateformes`, globale déclarée par `var`) : règles `Shutter1` et `Shutter2`,
  `every_second` pour le rythme, `declareMesure(4704 + n - 1, 30000)` à l'init, publication sur le modèle de
  `debitsFonctions::publieModbus` (`value` de l'analogique, `noteMesure`, `pousseEtat`) ; analogiques type 4704 ids 1 et 2
  ajoutés au module `plateformes` du persist de l'esclave ; `chargeFichier("controlePlateformes", "modules.plateformes")`
  dans son `autoexec.be`
- [ ] `banc_plateformes.py` → code 0, chaque mutant rouge
- [ ] `banc_test_modbus.be`, nouvelle section : trame 0x06 au registre `0x7000` sur l'esclave → `ordreVolet(1, code)` du
  bouchon appelé, accusé = même trame, aucun `Power` ; registre `0x7000 + 31` → `n` = 32 ; sans `global.controlePlateformes`
  → accusé et `erreur` ; côté maître, accusé 0x06 de `0x7000` reçu → aucun relais touché, aucune `erreur` (vigilance 4).
  Témoins des trames existantes inchangés. → rouge
- [ ] `modbusFonctions.be` : `modbusFonctions.ORDRE_VOLET = 0x7000` ; dans `executeCmdModbus` (0x06), après `var ruban`,
  une ligne : `if (sa >= modbusFonctions.ORDRE_VOLET && sa < modbusFonctions.ORDRE_VOLET + 32)
  modbusFonctions.ordreVolet(paramMSG, sa)  return  end` ; `modbusFonctions_ordreVolet(paramMSG, sa)` : appelle
  `global.controlePlateformes.ordreVolet(sa - ORDRE_VOLET + 1, Values[0])` s'il existe, `erreur` sinon ou si refusé, accusé
  dans tous les cas. Côté maître, si `modBus_TasmotaSlaveModBus.be::recupereReponseModBus` journalise l'accusé en erreur,
  l'ignorer pour cette plage (une ligne)
- [ ] `python outils_docs/scripts_python/berry/banc_test_modbus.py` → code 0 (toutes sections)
- [ ] Banc `banc_garage_interieur.be`, cas du P4 (vrai `garageFonctions.be`, persist du P4 avec les ajouts ci-dessous en
  mémoire) :
  - `decodePosition(2037)` = `[37, 2]` ; `0x7FFFFFFF`, `nil`, `3101`, `150` → `nil` ;
  - `etatPlateformes()` : `etatConstate` `valide` et frais → `valide` ; `defaillant` → `inconnue`, `p` `null` ;
    `inconnu` ou `constateA` à plus de 90 s → `muet` (vigilance 2) ;
  - `commandePlateforme(1, "monte")` → trame `{"DeviceAddress": 5, "FunctionCode": 6, "StartAddress": 28672, "Values":
    [1, 0]}` passée à `envoiMsgModbus(…, "Commande", 5)` ; `descend` si `inconnue` → refus ; `monte` si `inconnue` → envoyé ;
    `monte` si `muet` → refus ; `arret` si `muet` → envoyé ; ordre inconnu, `n` hors liste → refus.
  Mutants : `muet` laisse passer `monte` ; `arret` refusé si `muet` ; périmé jamais `muet`. → rouge
- [ ] `garageFonctions.be` : `decodePosition`, `etatPlateformes`, `commandePlateforme` (id de l'esclave lu dans la fiche
  `drivers.ModBus.environnement.TasmotaSlaveModBus.<suffixe du virtuel>` ; fraîcheur comme
  `ecranDebitsFonctions::valeur`) ; `controleGarage.be` : `import global` et `global.interieurGarage = garageFonctions`
  dans `init`. `banc_garage_interieur.py` → code 0, chaque mutant rouge
- [ ] `voletsInterieur.js` : plateformes et LED lues dans la réponse, `POST action=plateforme`, poursuite par `poursuitPf`
  avec `tempsMontee`/`tempsDescente` de `interieur.plateformes[n]` ; nouveaux cas du banc node (réponse avec
  `plateformes`, clic → bon `ordre`) et scénario Chrome (clic plateforme → confirmation → `POST` reçu ; `muet` → alerte,
  aucun `POST`) → verts, témoins rouges
- [ ] Persist du P4 (accord) : fiche `TasmotaSlaveModBus4` `{"activation": "ON", "name": "Plateformes Garage ModBus",
  "id": 5}` ; deux analogiques `{"type": 4704, "virtuel": "ModBus_TasmotaSlaveModBus4", "idModBus": 1 | 2, "value": 0}`
  dans `modules.garage.environnement.analogiques` ; relais 27 `{"type": 224, "virtuel": "ModBus_TasmotaSlaveModBus4",
  "idModBus": 5, "nom": "Carré LED"}` ; `facade.led` `{"module": "garage", "id": 27}` ; `source` `{"virtuel":
  "ModBus_TasmotaSlaveModBus4", "idModBus": n}` et durées dans `interieur.plateformes[n]` ; plateforme 2 sans `source`
  (grisée jusqu'à sa pose) ; `modele_persist.json` à jour
- [ ] `decodeur_modbus.py` : registres `0x7000` à `0x701F` nommés « ordre de volet n » ; son banc → vert
- [ ] Agents `verificateur-solidification` (modbusFonctions sur tous ses envs), `relecteur-berry`, `relecteur-pages-web` ;
  `mesure_binomes.py --verifier` et `budget_ram_berry.py` pour le P4, l'esclave et l'ESP32 du portail → sous le budget
- [ ] Build du P4 et de l'esclave par la page Build, l'un après l'autre (les autres envs ModBus gardent l'ancien
  `modbusFonctions` : sans effet pour eux, recompilés à leur prochain build) ; flash avec l'utilisateur
- [ ] Sur carte, utilisateur présent, accord pour chaque ordre :
  - montée, descente, arrêt par clic ;
  - arrêt au bouton mural pendant un ordre de la page ;
  - délai clic d'arrêt → relais ouvert mesuré (au-delà de 2 s : passage en tête de file à décider avec l'utilisateur) ;
  - esclave débranché → plateformes « muet » en 90 s au plus ;
  - LED allumée et éteinte ;
  - durées réelles contre la poursuite du dessin.
- [ ] Commit (agents, puis `controleur-secrets`) : modules, bancs, persists, décodeur

## A4 — Documents et clôture

- [ ] `PROTOCOLE_MODBUS.md` : registre d'ordre `0x7000` (valeurs, accusé, refus, anti-rejeu, aucun renvoi d'état) et
  positions codées `p + 1000 × sens` en 4704 de l'esclave 5 ; id 5 dans la liste des esclaves
- [ ] `VOLETS_FACADE.md` : vue intérieure, clés `facade.interieur` et `facade.led`, actions `led` et `plateforme`
- [ ] Une ligne dans `outils_docs/INDEX.md` (§ 2, référence des volets) ; `maintenance/verifie_references_docs.py` → code 0 ;
  agent `relecteur-docs`
- [ ] Mémoire `project_statut_cartes.md` : carte des plateformes en service, id 5
- [ ] `verificateur-plans` sur ce plan ; `## Bilan` écrit, `statut: clos`

## Améliorations restantes

- [ ] [projet] Plateforme 2 : pose, `source` ajoutée au persist du P4, essais de A3 refaits pour elle
- [ ] [projet] Cotes réelles mesurées par l'utilisateur (poutres, porte, fin du rail) recopiées dans `facade.interieur`
- [ ] [projet] Proposer en amont le maximum de clients du point d'accès (skill `poste-message-github`, après « oui »)

## Vérification

Bancs à relancer à chaque action qui touche leurs fichiers : `test_volets.mjs`, `test_volets_interieur.mjs`,
`test_volets_chrome.py`, `test_volets_interieur_chrome.py`, `banc_garage_interieur.py`, `banc_plateformes.py`,
`banc_test_modbus.py`, `banc_rideau_facade.py`, `banc_portail_facade.py`, `banc_reglage_volets.py`, `banc_demarrage.py`,
`verifie_manifeste.py --verifier`. Un vert se lit avec son témoin rouge à côté.
