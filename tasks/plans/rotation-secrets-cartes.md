---
chantier: rotation-secrets-cartes
titre: Rotation des secrets des cartes publiés sur GitHub, points d'accès et FTP (P0-18, premier temps)
statut: actif
cree: 2026-12-08
maj: 2026-12-10
source: velvet-finding-crane-of-90a9c644-0bb0-4ea7-bcf6-79edad472398.md
objectif: Les mots de passe des points d'accès Range Extender et du FTP des cartes ne sont plus ceux de l'historique public, et aucune carte ne publie plus un mot de passe sur MQTT
famille: build
liens: secrets-hors-depot, acces-web-cartes
---
# Rotation des secrets des cartes : points d'accès et FTP (P0-18, premier temps)

## Contexte

P0-18 du plan unique des Pi (`serveurs-pi/tasks/plans/securite-secrets.md`, A14) : le fork public garde dans son
historique le Wi-Fi de la maison et la valeur commune des points d'accès Range Extender et du FTP des cartes. Seul un
changement des valeurs règle le problème. Décisions de l'utilisateur (08/12) : points d'accès (`PASS_RGX`) et FTP
(`PASS_FTP`) d'abord, Wi-Fi de la maison dans un second temps ; le partage de connexion de l'iPhone (réseau 2 des cartes
du garage, aujourd'hui `PASS_RGX`) prend sa propre macro `PASS_IPHONE` ; `CFG_HOLDER` ne compte plus les valeurs des
secrets (les cartes gardent leurs réglages au flash, les mots de passe passent par commande).

Constats de l'inventaire du 08/12 (lecture seule) :
- Fuite : à chaque démarrage de Berry, `rangeExtenderFonctions::configExtenderByJson` lance `RgxSSId` (et, sur écart,
  `Backlog RgxSSId; RgxPassword`, `RgxAddress; RgxSubnet`) ; toute commande Rgx* répond par `ResponseRgxConfig`, mot de
  passe de l'AP en clair, publié sur `stat/<topic>/RESULT` (14 cartes à RGX ON). `configGlobal` (`Password1/2`) publie
  aussi le Wi-Fi en clair quand un SSID change. Une rotation sans correctif publierait les nouvelles valeurs au broker
  (et dans `logs_mqtt.txt` du Pi du bureau, abonné à `#`).
- Parade lue dans `support_command.ino` : préfixe `_` = pas de publication MQTT, mais `XdrvRulesProcess(0)`, donc la
  capture de `tasmota.cmd` (`tasmota_class.be::cmd` via `exec_rules`) marche encore ; `Password3/4` = index 1/2 avec
  réponse masquée. `boolMute` vaut `diverses.cmdMute` (faux par défaut) : passer `true` en dur pour une commande à secret,
  et jamais par `Backlog` (exécuté plus tard, sans masque).
- `configGlobal` ne pose `Password1/2` que si le SSID change : un mot de passe STA seul se change par commande.
  `rangeExtenderFonctions` compare le mot de passe de l'AP au persist et le repose au démarrage. `RgxPassword`
  reconfigure l'AP à chaud (`RGX_FORCE_CONFIGURE`, pas de redémarrage).
- `PW_FTP` est compilé (`xdrv_50_filesystem.ino`, aucune commande pour le changer) ; FTP OFF dans les 16 persists,
  allumé seulement par `ftp_cartes_session` (mot de passe lu par `ftp_cartes_liste::identifiants`).
- `cfg_holder.py::_fichier_local` prend les lignes entières (valeurs comprises) de `user_config_secrets.h` : changer
  `PASS_RGX` ou `PASS_FTP` ferait monter `CFG_HOLDER` de TOUS les envs.
- Trois paires point d'accès / clients : garage (P4 .43 → cuve, rideau, portail ; réseau 2 = iPhone, donc injoignables
  pendant la bascule), bureau (7B → acquisition ; réseau 2 = MAISON), cave (S3 serveur-rly → S3 écran ; réseau 2 =
  MAISON). Les autres AP (greniers, projecteurs) n'ont pas de client connu.

### Points de vigilance
- Aucune valeur dans un fichier suivi ni dans la conversation (scripts du scratchpad, sortie = noms, longueurs,
  booléens) ; aucune commande Rgx* sans `_` lancée par Claude sur une carte (leçons du 28/11 et du 30/11).
- Nouvelle valeur `PASS_RGX` : alphanumérique, longueur ≤ l'ancienne (réserve de textes du P4 pleine le 02/12), ≥ 8.
- `PASS_RGX` ne change dans le fichier local qu'à A5 : avant, toute image de FS envoyée par une session pousserait la
  nouvelle valeur d'AP au démarrage et couperait les clients.
- RLY-CAVE et cartes de la cave : rien avant la fin de l'observation Node-RED 4.1 (09/12 vers 11:00) et l'accord de
  serveurs-pi-b1 ; `Power0` avant et après ; jamais `/cs?c2=0`.
- Fichiers des débits (7B, acquisition) : prévenir la session des débits avant d'y toucher ou de flasher.
- Chaque flash, chaque envoi de FS, chaque commande à une carte : accord de l'utilisateur, carte par carte.
- Le préfixe `_` ne coupe que MQTT : le corps HTTP de `/cm` porte encore le bloc Rgx (mot de passe compris). Jamais de
  `RgxPassword` à la main : le mot de passe d'un AP change par le persist rafraîchi, appliqué en muet par le code de A1.
  Les mots de passe STA (`_Password3/4`) partent d'un script du scratchpad qui lit la valeur par `secrets_locaux`, jette
  le corps de la réponse et n'imprime que le code HTTP.
- Limite connue : les firmwares de A4 ont l'ancienne `PASS_RGX` comme valeur compilée ; une remise à zéro des réglages
  d'un esclave avant le build suivant A5 lui rendrait l'ancien mot de passe (perdu derrière le NAPT). Le premier build
  après A5 corrige.
- `ftp_cartes_liste::identifiants` relit le fichier local à chaque appel : dès que `PASS_FTP` change, le FTP vers une
  carte pas encore reflashée échoue (530), d'où le repli sur `PASS_FTP_ANCIEN` (A3).

## A1 — Plus aucun secret publié par les commandes Berry (data/fs)
- [x] Essai réel sans flash, avec accord, sur une carte sans enjeu : `Br print(tasmota.cmd('_Topic', true) != nil)` en écoutant `stat/<topic>/#` ; attendu `true` et aucun `RESULT` `Topic` (le faux `tasmota` du banc ne prouve pas cette capture) — preuve : 08/12, projecteur LED du jardin (192.168.0.41, identifié par `Status` : Topic `jardin/projecteur_led`), script `essai_prefixe.py` du scratchpad, écoute seule de `stat/jardin/projecteur_led/#` : témoin `Br tasmota.cmd('Topic', true)` → Berry reçoit `{'Topic': 'jardin/projecteur_led'}` ET un `RESULT` `{"Topic":…}` part sur MQTT ; essai `Br tasmota.cmd('_Topic', true)` → Berry reçoit la même réponse, aucun `RESULT` `Topic` (seule la réponse de `Br` elle-même) ; aucune écriture sur la carte
- [x] Lecture : liste des `tasmota.cmd` de `data/` qui portent ou renvoient un secret (Rgx*, `Password`, `SSId` + `Password`, `testeParam("RgxNAPT")` et autres Rgx passés par `configGlobal::testeParam`) ; réponse de `RgxNAPT`, `RgxState`, `RgxPort` relue dans `xdrv_58` (bloc entier ou non) — preuve : grep du 08/12 : 14 `tasmota.cmd` Rgx/SSId/Password dans `data/fs` ; seules `RgxSSId`, `RgxPassword`, `RgxAddress`/`RgxSubnet` (`CmndRgxAddresses`) renvoient `ResponseRgxConfig` (`xdrv_58_range_extender.ino`) ; `RgxNAPT`, `RgxState` (état seul), `RgxPort` (« OK … »), `RgxClients` (liste) sans mot de passe, donc inchangés ; envoyées par `rangeExtenderFonctions::configExtenderByJson` (lecture à chaque démarrage, écritures sur écart) et `configGlobal` (Wi-Fi) ; capture de `tasmota.cmd` avec `_` lue : `support_command.ino` (`no_mqtt_response` → `XdrvRulesProcess(0)`), `xdrv_interface.ino::XdrvRulesProcess` → `FUNC_RULES_PROCESS` → `callBerryRule` → `tasmota_class.be::exec_rules` (enregistre `cmd_res`)
- [x] Témoins d'abord, rouges sur le code actuel : banc Berry à faux `tasmota` qui enregistre (commande, mute) : aucune commande Rgx* ou `Password` sans `_`, aucune non muette, aucun `Backlog` portant un mot de passe, `Password3/4` à la place de `Password1/2` ; chemins couverts : `configExtenderByJson`, `RgxPort` envoyé à chaque ImAlive (`udpFonctions`, source probable des publications répétées du 02/12) et au `System#Boot`, `configGlobal` — preuve : `outils_docs/scripts_python/berry/banc_commandes_secretes.be` sur les sources du commit 86e30de26 (`git cat-file`) : `BANC_COMMANDES_SECRETES: ECHEC (13)` ; `RgxPort` non couvert (sa réponse ne porte pas le bloc, lu dans `CmndRgxPort`)
- [x] `rangeExtenderFonctions::configExtenderByJson` : `_RgxSSId` en lecture, `_RgxSSId <ssid>` puis `_RgxPassword <mdp>` en deux appels muets (`true`), idem `RgxAddress`/`RgxSubnet` ; les autres Rgx* qui renvoient le bloc, préfixés `_` — preuve : `_RgxSSId` lu en muet, `_RgxSSId`/`_RgxPassword` puis `_RgxAddress`/`_RgxSubnet` en appels muets séparés (script `applique_rot_a1.py` du scratchpad, compte de builds 0) ; banc OK
- [x] `configGlobal` (SSID et mot de passe des réseaux 1 et 2) : `_SSId<n>` puis `_Password<n+2>` en appels muets, sans `Backlog` ; `AP 1` gardé — preuve : nouvelle `configGlobal::regleReseauxWifi(data)` appelée par `configGlobalByJson` à la place des deux `Backlog` (`_SSId<n>`, `_Password<n+2>` muets, `AP 1` gardé) ; banc OK
- [x] Bancs verts, mutants rouges (préfixe retiré, mute retiré, `Backlog` remis) ; `banc_boot`, `banc_demarrage`, `banc_acces_web` verts ; `verifie_berry` 0 erreur ; `mesure_binomes --verifier` ; `verificateur-solidification`, `relecteur-berry` ; commit à part — preuve : `banc_commandes_secretes.py` VERT, 10 mutants rouges (dont `Password` non muet, `Backlog` en majuscules) ; balayage statique de toutes les lignes de code de `data/` (casse ignorée, dossiers des cartes compris), témoin ECHEC (13) sur HEAD ; `BANC_BOOT: OK` (faux firmware : préfixe `_` traité comme Tasmota) ; `banc_demarrage` VERT sur les 10 cartes, `TEST_DISCOVERY: OK (340 tests)`, `banc_acces_web` VERT (relecteur-berry) ; `verifie_berry` 0 erreur ; blocs TAILLE réécrits (`mesure_binomes --ecrire`, hors build) ; verificateur-solidification et relecteur-berry (Opus) sans bloquant ; banc déclaré dans la skill `bancs`

## A2 — CFG_HOLDER ne compte plus les valeurs des secrets
- [x] Témoins dans `test_cfg_holder.py`, rouges sur le code actuel : valeur d'une macro citée changée → pas d'incrément ; commentaire du fichier local changé → pas d'incrément ; macro citée ajoutée ou retirée → incrément ; état enregistré avec l'ancienne formule et fichiers inchangés → pas d'incrément et état réécrit (migration) — preuve : sur l'ancien `cfg_holder.py` : 3 KO visés (valeur changée, commentaire ajouté, état d'avant réécrit) ; les états des autres envs gardés par `pose_etat`
- [x] `cfg_holder.py::_fichier_local` : noms triés des `#define PASS_X` cités par le `.h`, sans valeur ; ancienne formule gardée pour la seule migration dans `doit_incrementer` — preuve : `_lignes_locales` (filtre des macros non citées, inchangé), `_fichier_local(chemin_h, v1=False)` = noms triés, `empreinte`/`_empreinte_commune` avec `v1`, reprise dans `doit_incrementer` (ancien état commun aussi) ; `test_cfg_holder.py` VERT, 18 mutants tués dont « valeurs des mots de passe recomptées » et « état d'avant non repris »
- [x] Contrôle sur les vrais fichiers AVANT tout changement de valeur : `doit_incrementer` faux pour chaque env (sortie booléens) ; banc vert, mutants (valeur recomptée, migration retirée) tués ; `relecteur-outils-python` ; commit à part, sessions Tasmota prévenues — CONSTAT du 08/12 (script `controle_cfg_holder.py` du scratchpad, lecture seule) : les 25 envs de l'état (écrit le 05/12 11:56) ne retrouvent leur empreinte ni au nouveau format ni à l'ancien, ET avec le `cfg_holder.py` du commit : le prochain build firmware de chaque carte monterait déjà `CFG_HOLDER`. Cause : 9638fdfe3 (07/12, cave) a ajouté la macro de secours `PASS_WIFI_CAVE_GATEWAY` à la partie commune du `.h` et une macro citée au fichier local ; dernier build sans increment : P4 le 06/12 16:38. décision de l'utilisateur (08/12) : reprendre l'état sans increment ; fait par `reprise_cfg_holder.py` du scratchpad hors build (defines du cenv comme le pré-script, copie `cfg_holder.json.avant-reprise-20261208`) : 25 envs enregistrés, chacun relu égal à son empreinte actuelle ; relecteur-outils-python sans bloquant ; commit 5562b37fc ; sessions Tasmota prévenues le 08/12 (tasmota-2b, -ec, -84, -00, débits)

## A3 — PASS_IPHONE et nouveau PASS_FTP (fichier local, persists du garage)
- [x] Longueurs des valeurs actuelles relevées (script : nom, longueur) ; anciennes valeurs recopiées dans le fichier local sous `PASS_RGX_ANCIEN`, `PASS_FTP_ANCIEN` (non citées : hors empreinte), jusqu'à la clôture ; `controleur-secrets` et `preparateur-push` essayés : s'ils rendent STOP à cause d'elles (« déjà publique »), elles vont dans un fichier ignoré à part — preuve : longueurs relevées par `rotation_a3.py` (sortie : noms et longueurs, non recopiées ici : dépôt public) ; `PASS_FTP_ANCIEN`, `PASS_RGX_ANCIEN` dans le fichier local ; controleur-secrets du 08/12 : « NON publique » pour les 9 macros (`--public` compare l'arbre, pas l'historique), aucun STOP possible au push tant qu'aucune ancienne valeur n'est recopiée dans un fichier suivi
- [x] `ftp_cartes_session` : sur refus 530 avec `PASS_FTP`, un essai avec `PASS_FTP_ANCIEN` s'il est défini ; cas au banc `test_ftp_cartes_session.py` (faux FTP à l'ancien mot de passe : témoin rouge avant), mutant ; `relecteur-outils-python` — preuve : `ftp_cartes_liste::FtpRepli` (sous-classe de `ftplib.FTP`, fabrique par défaut de `ftp_cartes_session.Session` : le fichier reste à 496 lignes) : login refusé → un essai sur une nouvelle connexion avec `PASS_FTP_ANCIEN` ; `test_ftp_cartes_session.py` « ECHECS : aucun », `cas_ancien_mot_de_passe` (repli, reconnexion, les deux refusés sans mot de passe affiché et FTP éteint, ancien non lu si le nouveau passe), banc hermétique (`ancien` injecté) ; témoin TypeError sur l'ancien code ; mutant « repli retiré » tué sur une copie (2 KO) ; relecteur-outils-python sans bloquant (première forme, 508 lignes, d'où la sous-classe)
- [x] `PASS_FTP` nouveau et `PASS_IPHONE` nouveau dans `tasmota/user_config_secrets.h` (script, sortie = noms et longueurs) ; `doit_incrementer` toujours faux partout ; puis `PASS_IPHONE` dans `secrets_locaux.MACROS` et le gabarit `user_config_secrets_sample.h` ; `test_secrets_locaux.py` vert — preuve : script `rotation_a3.py` du scratchpad hors build (08/12) : `PASS_FTP` changé (plus long), `PASS_IPHONE` neuf (pas plus long que l'ancien `PASS_RGX` : réserve de textes du P4), `PASS_FTP_ANCIEN` et `PASS_RGX_ANCIEN` gardés, `PASS_RGX` inchangé (contrôles du script) ; `doit_incrementer` sur une copie de l'état : 25 envs « inchangé » ; `PASS_IPHONE` dans `secrets_locaux.MACROS`, le gabarit et `test_secrets_locaux.py` (VERT) ; `manquantes('.')` = []
- [x] `reseau2.mdpWifi` = `@secret:PASS_IPHONE` dans les 5 persists du garage (script textuel, sortie = comptes) ; `test_image_secrets.py` vert ; `verifie_manifeste.py --verifier` code 0 ; inerte sur carte (SSID inchangé) — preuve : script `persist_iphone.py` du scratchpad, hors build (attendu la fin d'un build d'une autre session) : 5 persists modifiés (portail ESP32 et S3, P4, cuve, rideau ; ceux dont `reseau2` = « iPhone de Frederic »), une ligne chacun, `reseau1` relu inchangé ; `test_image_secrets.py` VERT (Python de PlatformIO) ; `verifie_manifeste.py --verifier` code 0 (ACCORD)

## A4 — Campagne de firmware carte par carte (correctif A1, nouveau PW_FTP, P2-10)
Décision de l'utilisateur du 10/12 : à partir du 7B, compilation seule par la page Build, sans téléversement (cartes déconnectées sauf le P4) ; contrôle de l'image à la place des essais sur carte (`verifie_image.py` du dossier de travail : image neuve, chaînes `_RgxPassword ` et `_Password` du correctif A1, nouveau `PW_FTP` présent ; l'ancien n'est pas jugeable, il vaut `PASS_RGX` encore en service jusqu'à A5)
- [x] Avant chaque carte : accord de l'utilisateur ; `CFG_HOLDER` inchangé (`doit_incrementer` faux pour l'env) ; aucun build d'une autre session ; firmware par la page Build (:7700) ; `Power0` avant et après pour une carte à relais — preuve : `controle_cfg_holder.py` « nouveau » pour les 11 envs avant leur build ; accord de l'utilisateur carte par carte (09 et 10/12) ; tout par la page Build ; relais relevés avant et après
- [x] Après chaque carte : écoute MQTT de 3 min autour d'un `BrRestart` (script : topic et clés seulement) : aucun `RESULT` portant une clé `Password` ; FTP essayé par `ftp_cartes_session` avec le nouveau mot de passe, puis `UfsFTP 0` relu — preuve : fait sur les 4 cartes téléversées (.41, .50, .49, acquisition : aucune clé ni valeur secrète, FTP non compilé ou non joignable) ; pour les 7 compilées seulement, contrôle de l'image à la place (décision du 10/12)
- [x] Projecteurs du jardin, interrupteur énergie, greniers (à leur alimentation) — preuve : comptes rendus ci-dessous (.41, .50, .49) ; greniers sautés, décision de l'utilisateur du 10/12
  - projecteur LED (.41) fait le 09/12 : 16.0.0.5 → 16.0.0.7 par la page Build (OTA, 58 min de compilation, CPU saturé) ; `BootCount` 20 et `SaveCount` 110 conservés (réglages gardés) ; `POWER1` OFF avant et après ; 180 s de MQTT autour de `BrRestart` : 61 messages, aucune clé pass/pwd/mdp, aucune valeur du fichier local ; FTP non compilé sur cet ESP32 sans PSRAM (`UfsFTP` → `Unknown`, `#undef USE_FTP` du `.h`) : PW_FTP sans objet pour lui
  - projecteur du barbecue (.50) fait le 09/12 : 16.0.0.5 → 16.0.0.7 ; premier envoi à 08:10 resté en safeboot 13.2.0 (carte injoignable plusieurs heures, la page abandonne la bascule après 90 s), firmware renvoyé à 19:50 par la page Build (téléversement seul, carte reconnue en safeboot) ; `BootCount` 12 et `SaveCount` 46, topic et nom gardés ; `POWER1` OFF avant et après ; 180 s de MQTT autour de `BrRestart` : 61 messages, aucune clé pass/pwd/mdp, aucune valeur du fichier local ; FTP non compilé (`UfsFTP` → `Unknown`)
  - interrupteur énergie (.49, `bureau/pc`) fait le 09/12 : 16.0.0.2 → 16.0.0.7 (build 22:14, 1 h 29 de compilation, CPU saturé ; 3 refus 409 de la page avant, détection des builds trop lente) ; `BootCount` 11, `SaveCount` 119, `CfgHolder` 1610 conservés ; `POWER1` ON avant et après le flash ; contrôles du 10/12 : `BrRestart` sous écoute MQTT, 55 messages en 180 s, aucune clé pass/pwd/mdp, aucune valeur secrète ; `UfsFTP` Unknown (FTP non compilé : `#undef USE_FTP` de la section `FIRMWARE_ESP32_BUREAU_INTERRUPTEUR_ENERGIE`) ; relais identique avant et après les contrôles
- [x] Paire du bureau : acquisition puis 7B (session des débits prévenue) — preuve : acquisition téléversée et contrôlée, 7B compilé sans téléversement (comptes rendus ci-dessous)
  - acquisition (`tasmota32s3-bureau-serveur-debits-pac`, par la redirection 192.168.0.51:8080) faite le 10/12 : build du 29/11 → 16.0.0.7 build 2026-12-10T05:53:42 ; premier essai en échec avant téléversement (`uv pip install` d'esptool au-delà de 60 s, CPU saturé, puis `setup_python_env` à None), deuxième essai réussi (46 min) ; `BootCount` 25 → 26, `SaveCount` 206 → 207, `CfgHolder` 1615 conservés ; `Power0` `{}` avant et après ; contrôles : `BrRestart` sous écoute MQTT, 62 messages en 180 s, aucune clé pass/pwd/mdp, aucune valeur secrète ; FTP non essayé (le 7B ne redirige que le port 8080), `UfsFTP` 0 relu
  - 7B (`tasmota32s3-bureau-ecran-debits-pac`) compilé le 10/12 sans téléversement (51 min, image de 07:17) : correctif A1 présent, nouveau `PW_FTP` présent ; `CFG_HOLDER` « nouveau » (pas d'incrément) ; la carte garde son firmware du 06/12 jusqu'à un téléversement
- [x] Paire de la cave : après le 09/12 11:00 et l'accord de serveurs-pi-b1 — preuve : S3 serveur-rly et S3 écran compilés sans téléversement (décision du 10/12, rien envoyé aux cartes, donc sans accord de serveurs-pi-b1 à demander)
  - S3 serveur-rly (`tasmota32s3-cave-serveur-rly`) compilé le 10/12 sans téléversement (1 h 23, image de 08:48) : correctif A1 présent, nouveau `PW_FTP` présent ; `CFG_HOLDER` « nouveau »
  - S3 écran (`tasmota32s3-cave-ecran`) compilé le 10/12 sans téléversement (42 min, image de 09:32) : correctif A1 présent, nouveau `PW_FTP` présent ; `CFG_HOLDER` « nouveau »
- [x] Garage : P4 (.43) puis cuve, rideau, portail en service — preuve : P4, cuve, rideau, portail ESP32 compilés sans téléversement (comptes rendus ci-dessous)
  - cuve (`tasmota32s3-garage-capteurs-cuve-modbus`) compilée le 10/12 sans téléversement (1 h 17, image de 10:51) : correctif A1 présent, nouveau `PW_FTP` présent ; `CFG_HOLDER` « nouveau »
  - rideau (`tasmota32s3-garage-rideau-garage-modbus`) compilé le 10/12 sans téléversement (1 h 18, image de 12:10) : correctif A1 présent, nouveau `PW_FTP` présent ; `CFG_HOLDER` « nouveau »
  - portail ESP32 (`tasmota32-garage-portail-jardin-modbus`) compilé le 10/12 sans téléversement (27 min, image de 12:39) : correctif A1 présent ; FTP non compilé (`#undef USE_FTP` de la section `FIRMWARE_ESP32_GARAGE_PORTAIL_JARDIN_MODBUS`, nouveau `PW_FTP` absent de l'image) ; `CFG_HOLDER` « nouveau »
  - P4 (`tasmota32p4-garage-serveur-modbus`) compilé le 10/12 sans téléversement (32 min, image de 13:13) : correctif A1 présent, nouveau `PW_FTP` présent ; `CFG_HOLDER` « nouveau »

## A5 — Bascule de PASS_RGX, paire par paire
- [ ] Préalables : toutes les cartes de la paire sous le firmware de A4 (preuve A4) ; niveaux de log `SysLog`, `MqttLog`, `WebLog`, `SerialLog` (`Status 3`, nombres seuls) sous `debug` sur ces cartes, sinon baissés pendant la bascule ; nouvelle valeur `PASS_RGX` générée (longueur ≤ ancienne) dans le fichier local
- [ ] Décision de l'utilisateur pour les AP qui ne servent à rien (esclaves du garage, acquisition, écran de la cave, greniers, projecteurs) : `rangeExtender.activation` OFF ou rotation
- [ ] Bureau : acquisition `_Password3 <nouveau>` par le script (elle se replie sur MAISON) ; persist du 7B rafraîchi (procédure : supprimer persist et autoexec, redémarrer, renvoyer, relire) : AP posé en muet au démarrage ; acquisition redémarrée, revenue sur l'AP du 7B (`Status 11` : SSId seul) ; débits reçus par le 7B
- [ ] Cave : même ordre, S3 écran puis S3 serveur-rly ; `Power0` avant et après ; accord de serveurs-pi-b1
- [ ] Garage : `SSId2` du P4 relu ; esclaves par les redirections du P4 (:8081 à :8083) et P4 lui-même : `_Password4 <PASS_IPHONE>` (réseau 2 = iPhone), esclaves aussi `_Password3 <nouveau>` (injoignables ensuite) ; l'utilisateur pose alors `PASS_IPHONE` dans le partage de l'iPhone (il la lit lui-même dans le fichier local) ; persist du P4 rafraîchi ; retour des esclaves (`RgxClients` du P4, LWT `Online`, chien de garde ModBus sans « muet ») ; repli si un esclave ne revient pas : console série sur place
- [ ] Persist rafraîchi (même procédure) sur chaque autre carte à RGX ON gardée, esclaves compris : sans ça, `configExtenderByJson` remet l'ancienne valeur d'AP au démarrage

## A6 — Vérification, clôture, retour
- [ ] Anciennes valeurs refusées : l'utilisateur essaie depuis son téléphone un AP avec l'ancien mot de passe (refus) puis le nouveau ; FTP d'une carte : ancien refusé, nouveau accepté (`ftplib`, sortie = codes)
  - Moitié FTP faite le 10/12 sur le P4 (.43), téléversé ce jour par la page Build (accord de l'utilisateur, `CFG_HOLDER` inchangé, 26 relais identiques avant et après, build du 10/12) : ancien mot de passe refusé (530), nouveau accepté (session neuve, racine lue, `UfsFTP` relu à 0) ; écoute MQTT de 180 s autour d'un `BrRestart` : 141 messages, aucune valeur secrète, seule clé « pass » = `I2SConfig.Rx.LowpassAlpha` (faux positif). Juste après un refus, Tasmota refuse une reconnexion immédiate : essayer le nouveau dans une session à part. Reste la moitié AP, après A5
- [ ] `garde_lecture.py --public origin/development` : `PASS_RGX`, `PASS_FTP`, `PASS_IPHONE` « NON publique » ; puis `PASS_*_ANCIEN` retirés du fichier local et `tasmota/user_config_override.h.bak` supprimé (accord)
- [x] Règle « commande à secret = `_` + mute » écrite dans la skill `tasmota-berry` ; leçon dans `tasks/lessons.md` ; `controleur-secrets` avant chaque commit, `preparateur-push` avant un push — preuve : règle 5 de `~/.claude/skills/tasmota-berry/SKILL.md` (hors dépôt, 10/12) ; leçon [2026-12-10] « configExtenderByJson et configGlobal lancaient… » de `tasks/lessons.md` ; `controleur-secrets` lancé avant chaque commit du plan (c42d7fc25 et suivant)
- [ ] Retour à serveurs-pi-b1 (A14 de `securite-secrets` : RGX et FTP faits, Wi-Fi de la maison restant ; purge de `logs_mqtt.txt` côté Pi)

## Améliorations restantes
- [ ] [projet] Téléverser les 7 firmwares compilés le 10/12 (7B, cave S3 serveur-rly et écran, P4 fait le 10/12, cuve, rideau, portail ESP32) quand les cartes seront reconnectées, puis `BrRestart` sous écoute MQTT et essai FTP ; préalable de A5 (« toutes les cartes de la paire sous le firmware de A4 ») : A5 attend ces téléversements
- [ ] [projet] Une autre macro du fichier local est touchée par la rotation (relevé du 10/12, noms seuls ; laquelle : mémoire locale `project_secrets_wifi_publics.md`, pas dans le dépôt public) ; à traiter avec A5 ou le second temps
- [ ] [projet] Greniers sautés en A4 (10/12) : ancien firmware, donc `configExtenderByJson` y publie encore le mot de passe de l'AP sur MQTT au démarrage de Berry ; en A5, ne pas leur envoyer de persist à la nouvelle `PASS_RGX` avant leur flash (ou `rangeExtender.activation` OFF)
- [ ] [conversation] Second temps de P0-18 : Wi-Fi de la maison (`PASS_WIFI_MAISON`), fenêtre choisie par l'utilisateur ; même mécanique (`_Password3` sur toutes les cartes, puis Freebox, Pi de la cave, appareils)
- [ ] [projet] `.h` : `STA_PASS2` des 4 sections d'esclaves vers `PASS_IPHONE`, et écart du P4 (`.h` MAISON, persist iPhone), au prochain changement voulu de `CFG_HOLDER`
- [x] [projet] Contrôle mécanique dans `verifie_berry` : `tasmota.cmd` Rgx* ou `Password1/2` sans `_` = avertissement — preuve : règle `commande-secret` de `charte_logs.py::commande_secret` (10/12) ; `test_verifie_berry_charte.py` code 0, 10 témoins rouges avant, 3 mutants de la règle et 3 familles de mutants du vrai code (`_` retiré, `true` → `boolMute`, `Password1`) signalés ; passe sur `data/` : 0 `commande-secret`
- [ ] [projet] ESP8266 sans Berry à `USE_FTP` (TV du salon, lumière de la porte de la cave) : ancien `PW_FTP` jusqu'à leur prochain flash

## Vérification

- Bancs : témoins rouges avant, verts après, mutants (Berry pour A1, `test_cfg_holder.py` pour A2).
- Sur chaque carte flashée : écoute MQTT sans aucune clé `Password`, FTP au nouveau mot de passe, `CFG_HOLDER` inchangé
  (réglages gardés : `Status 2`/pages métier de la carte comme avant).
- Après chaque bascule de paire : clients revenus sur leur AP, données métier reçues (débits, ModBus, écran de la cave).
- `garde_lecture.py --public origin/development` : aucune valeur en service « déjà publique », hors Wi-Fi de la maison.
