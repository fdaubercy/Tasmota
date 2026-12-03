---
chantier: secrets-hors-depot
titre: Secrets hors des fichiers suivis du fork public
statut: clos
cree: 2026-12-02
maj: 2026-12-03
source: velvet-finding-crane-of-90a9c644-0bb0-4ea7-bcf6-79edad472398.md
objectif: Plus aucun mot de passe en clair dans un fichier suivi du fork ; les valeurs vivent dans un fichier local ignore, lu par le firmware, les envois de persist et les outils PC
famille: build
---
# Secrets hors des fichiers suivis du fork public

## Contexte

Demande de l'utilisateur transmise par la session serveurs-pi-6b le 2026-12-02 (étape « Outils PC et dépôt Tasmota »
de P0-13, prérequis de P0-18). Décision de l'utilisateur du 2026-12-01 (point S1 de l'audit du 2026-09-29) :
1. aucune nouvelle valeur secrète dans un fichier suivi du fork ;
2. les secrets sortent des fichiers suivis : un fichier local ignoré, inclus par `user_config_override.h` avec repli
   s'il est absent, et des marqueurs `@secret:<clé>` dans les `_persist.json`, substitués quand le fichier part vers
   une carte ou dans une image ;
3. les defines générés pour Berry ne contiennent plus de secret, les outils PC lisent le fichier local ;
4. pas de réécriture de l'historique, aucune rotation ici (rotation = P0-18, après ce plan).

Le 2026-12-01 à 22:11, le compte MQTT `fdaubercy` du broker 192.168.0.5 a reçu un nouveau mot de passe, qui n'existe
que dans `../serveurs-pi/secrets/mqtt-comptes.txt` (clé `fdaubercy=`). Les outils PC qui lisent `MQTT_PASS` n'ont plus
le broker. Leçon du 2026-11-07 : pas de modification de l'override ni des persist sans accord explicite ; la validation
de ce plan vaut cet accord, pour ce qui y est décrit. `/graphify` ne s'applique pas à ce dépôt (CLAUDE.md du dépôt).

### Constats (exploration du 2026-12-02, aucune valeur affichée)

- `tasmota/user_config_override.h` : 34 lignes secrètes, 2 vraies valeurs.
  - A = Wi-Fi de la maison : `STA_PASS1/2` de SECTION1 et des sections des écrans (débits, cave).
  - B = valeur commune : `MQTT_PASS` (ancienne valeur), `PW_FTP`, les 16 `WIFI_RGX_PASSWORD` (repli `#ifndef` de
    POST_PROCESS compris) et les `STA_PASS1/2` des esclaves, qui se connectent au point d'accès du maître.
  - 15 commentaires `// Backlog RgxSSID … RgxPassword …` portent l'exemple public de l'amont : faux positif qui pollue
    `--cherche-valeurs`.
- Defines Berry : écrits au chargement par `pio-tools/dump-defines.py` puis `gen-berry-defines.py` (amont, `post:` de
  `platformio_tasmota32.ini:54-55`), sans filtre. Ignorés (`.gitignore:88-89`) mais encore suivis ; l'amont ne les
  suit pas. Aucun `.be` ne lit ces noms. `post_lto_parallele.py` (fork) est chargé après eux.
- `__has_include` est déjà utilisé sans garde (`tasmota.ino:21`) ; gcc 15.3 pour ESP32 et ESP8266.
- `build/cfg_holder.py::empreinte` ne hache que le `.h` (état dans `%LOCALAPPDATA%`, hors dépôt).
- Persist : 16 `data/<lieu>/<carte>/_persist.json`, 5 chemins secrets chacun : `serveur.wifi.reseau1.mdpWifi`,
  `serveur.wifi.reseau2.mdpWifi`, `serveur.mqtt.mdp`, `serveur.rangeExtender.AP.mdp`, `serveur.serveurFTP.mdp`.
  Le Berry n'applique que le Wi-Fi (`configGlobal.be`) et le point d'accès (`rangeExtenderFonctions.be`) : un marqueur
  arrivé sur une carte deviendrait son mot de passe Wi-Fi. `autoexec.bat` : seul celui de
  `data/bureau/tasmota32-interrupteur-energie` porte deux lignes commentées avec mot de passe.
  Les 3 `config_decodee.json` (ESP8266) sont déjà masqués (`***`) : hors chantier.
- Chemins d'envoi : l'image `littlefs.bin` est construite depuis `data/<lieu>/<carte>` (`PROJECT_DATA_DIR`) ; une
  post-action l'édite déjà (`build/interface_ecran.py::retire_exclus`, `retire_de_image`, littlefs-python). La page
  Build et l'envoi MQTT envoient le contenu de l'image extraite (`build_serie.py`, `build_fichiers.py`,
  `build_ota_fs.envoie_fs_ota`, `build_ota_mqtt.envoie_fs_mqtt`). Contournements : `autoexec_envoi.py` (lit
  `autoexec.bat` sur disque), `ftp_cartes_session.Session.envoie` (octets du navigateur),
  `build/ota-files-uploader.py` (inactif), `testeur_udp.lit_wifi_persist`.
- Outils PC : `outils_pc/sniffeur_mqtt.py::lit_config_broker` est le lecteur commun du broker ;
  `ftp_cartes_liste.identifiants` lit `PW_FTP` ; l'assistant persist (7900) prend ses mots de passe dans les persist
  du parc (`assistant_persist_parc.secrets`) et ÉCRIT des valeurs en clair dans les persist créés ou modifiés et dans
  les sections du `.h` (gabarits `{{@wifi1}}`, `{{@wifi2}}`, `{{@ap}}` de `modele_persist.json`).
- `.claude/hooks/garde_lecture.py` : `est_protege` ignore un nouveau fichier ; `valeurs_depot` ne lit que les fichiers
  protégés SUIVIS, donc `--cherche-valeurs` et `--public` sortiraient en code 2 après le chantier.
- `commands/commite.md`, `agents/controleur-secrets.md` et `preparateur-push.md` tolèrent les mots de passe « déjà
  publics » de l'override et des defines.

### Décisions (réponses de l'utilisateur du 2026-12-02 et choix de ce plan)

- Fichier local unique `tasmota/user_config_secrets.h`, ignoré, gabarit suivi `tasmota/user_config_secrets_sample.h`
  aux valeurs vides. Une macro par USAGE, même si deux usages partagent aujourd'hui une valeur (P0-18 les séparera) :
  `PASS_WIFI_MAISON`, `PASS_MQTT`, `PASS_FTP`, `PASS_RGX` (point d'accès des maîtres, donc Wi-Fi des esclaves). Les
  noms contiennent `PASS` : `garde_lecture.NOM_DEFINE` les détecte. Un `.h` : le firmware l'inclut tel quel et les
  outils lisent déjà des `#define`.
- Marqueur des persist : `@secret:<macro>` (ex. `@secret:PASS_RGX`). Un seul vocabulaire, sans ambiguïté de rôle
  (le `wifi1` d'un esclave est le point d'accès de son maître).
- Fichier absent : le `.h` compile avec des macros vides et un `#warning` ; le pré-script du fork refuse de construire
  un firmware (fichier absent ou macro vide). Choix de l'utilisateur.
- Defines Berry : plus suivis (`git rm --cached`) et filtrés par un script `post:` du fork. Choix de l'utilisateur.
- Fichier local rempli par script (A et B depuis le `.h` actuel, `PASS_MQTT` depuis serveurs-pi), sortie limitée à
  noms et longueurs. Choix de l'utilisateur.
- Un seul module de résolution, `outils_docs/scripts_python/build/secrets_locaux.py`, importé par les outils PC par
  `sys.path` explicite (exception documentée, comme `outils_pc/autoexec_gardes.py`).
- Substitution dans l'IMAGE (post-action de `littlefs.bin`), jamais dans `data/` : un build interrompu ne laisse aucune
  valeur dans un fichier suivi.
- L'assistant persist ne manipule plus aucune valeur : il écrit des marqueurs dans les persist et des macros dans le
  `.h`.
- Boucle `/.settings.lkg` : plan séparé (choix de l'utilisateur).
- `CFG_HOLDER` : ré-étalonnage, sans incrément (choix de l'utilisateur, 2026-12-02). Le changement de texte du `.h`
  (et l'entrée du fichier local dans l'empreinte) incrémenterait `CFG_HOLDER` pour TOUTES les cartes : remise à zéro
  de leurs réglages faits à l'exécution, et sur le serveur du garage (.43) `NtpServer3` rétabli, réserve de textes de
  nouveau pleine, broker perdu. Une fois l'équivalence prouvée (seul `MQTT_PASS` change, et les cartes l'ont déjà),
  `cfg_holder.json` (`%LOCALAPPDATA%`, hors dépôt) reçoit la nouvelle empreinte de chaque env qui était à jour (et la
  clé commune `h` si elle l'était) ; un env qui attendait déjà un incrément le garde.

### Points de vigilance

- Fenêtre critique du `.h` : entre l'édition du `.h` et le ré-étalonnage, le build d'un env par une autre session
  l'incrémenterait. Édition, extension de l'empreinte et ré-étalonnage s'enchaînent sans pause, sessions Tasmota
  prévenues de ne pas compiler pendant ce temps, absence de build vérifiée juste avant.
- Ordre obligatoire : substitution dans l'image et refus des marqueurs à l'envoi AVANT la conversion des persist ;
  include et fichier local AVANT le remplacement des littéraux. D'autres sessions compilent sur le même arbre.
- `user_config_override.h` est réécrit par `cfg_holder.py` à chaque build et modifié par d'autres sessions ; deux
  persist ont des modifications non commitées d'autres sessions (écran des débits, écran de la cave). Aucune édition
  pendant un build (`garde_build.builds_en_cours()`) ; sessions Tasmota prévenues avant ; un commit qui embarque leurs
  modifications en cours les nomme, après leur accord.
- Aucune valeur affichée : scripts qui ne sortent que noms, lignes, longueurs et comptes ; fichiers à secrets lus par
  `garde_lecture.py --lire`. Les scripts qui ouvrent le `.h`, le fichier local ou les persist sont écrits dans le
  scratchpad et lancés par leur chemin (`python <fichier>`) : `garde_lecture::garde_segment` n'inspecte que le code
  Python en ligne (`-c`, heredoc), qu'il refuse s'il cite un fichier protégé et imprime. Jamais l'outil Edit sur une
  ligne secrète : son `old_string` recopierait la valeur dans la conversation. Aucune copie d'un fichier à secrets sur
  disque sous un nom que `est_protege` ne couvre pas.
- Les serveurs d'outils (7700, 7450, 7800, 7900) gardent leur code en mémoire : les refus de marqueurs et le nouvel
  assistant ne valent qu'après leur relance. Un `pio run` déjà lancé a chargé l'ancien pré-script, sans post-action
  sur l'image. Avant la conversion des persist : serveurs relancés (accord des sessions qui s'en servent) et absence
  de build vérifiée.
- `--public` ne cherche que dans l'arbre d'une révision : A et B restent publics dans l'historique ET en service
  jusqu'à P0-18. « NON publique » ne veut pas dire « non exposée » : le dire dans le retour à serveurs-pi-6b.
- Fichiers du mod suivi-plan modifiés par serveurs-pi-6b (`suivi-plan.mjs`, `suivi-plan.test.ts`,
  `.claude-plugin/plugin.json`) : jamais dans les commits de ce plan.

## A1 — Fichier local, module commun et repli du firmware
- [x] Sessions Tasmota actives prévenues (ListAgents, SendMessage) ; aucun build en cours avant chaque édition de `user_config_override.h` — preuve : 02/12, 3 sessions prévenues et leurs réponses lues (Rgx : build du P4 retenu ; TasMesh et débits : rien) ; une seule édition du `.h`, faite pendant la fenêtre
- [x] `.gitignore` : `tasmota/user_config_secrets.h` ajouté, `git check-ignore -v` le confirme — preuve : 02/12, `git check-ignore -v` -> `.gitignore:93:tasmota/user_config_secrets.h` ; le gabarit n'est pas ignoré
- [x] `tasmota/user_config_secrets_sample.h` (suivi) : les 4 macros vides, mode d'emploi en tête — preuve : fichier créé le 02/12 (PASS_WIFI_MAISON, PASS_MQTT, PASS_FTP, PASS_RGX à "")
- [x] `tasmota/user_config_secrets.h` écrit par un script du scratchpad (A, B depuis le `.h` actuel, `PASS_MQTT` depuis serveurs-pi), sortie = noms et longueurs — preuve : 02/12, `cree_secrets_locaux.py` : 34 defines lus, STA_PASS 6 en A et 10 en RGX, FTP = RGX, PASS_MQTT 24 car. différent de l'ancien MQTT_PASS, 4 macros relues non vides ; fichier ignoré (absent de `git status`)
- [x] `build/secrets_locaux.py` : `valeurs(racine)` (macros `PASS_*` du fichier local, dict vide s'il manque), `substitue(texte, valeurs)` -> (texte, marqueurs non résolus), `resout(nom)` (nom `PASS_*` ou `@secret:PASS_*`, erreur sans valeur) ; banc `build/test_secrets_locaux.py` sur fichier factice, témoin (marqueur inconnu signalé) et mutant — preuve : 02/12, `test_secrets_locaux.py` VERT, 17 cas et 8 mutants tués, code 0 ; fichier local du dépôt : 4 macros, aucune manquante
- [x] `build/pre_utilitaires_platformio.py` : refus de construire un firmware (`cfg_holder.construit_firmware`) si le fichier local manque ou si une macro est vide, message sans valeur ; banc avec témoin (fichier complet : pas de refus) et cas refusés (posé APRÈS le fichier local, sinon il bloquerait les builds des autres sessions) — preuve : 02/12, `secrets_locaux.message_refus` appelé avant `doit_incrementer` ; `test_secrets_locaux.py` VERT (refus nommé sans valeur, témoin complet sans refus, branchement du pré-script, mutant « aucun refus » tué)
- [x] Fenêtre critique, d'un seul tenant (sessions prévenues, absence de build vérifiée juste avant) : — preuve : 02/12 22:04-22:15, ouverte après la fin du build de la cuve (`builds_en_cours_defaut()` = []), messages « ouverte » puis « fermée » aux 3 sessions Tasmota
  - [x] Relevé de `cfg_holder.json` : envs à jour (empreinte stockée = empreinte du `.h` actuel avec leurs defines) et état de la clé `h` ; sortie = noms d'envs — preuve : `fenetre_cfg_holder.py releve` : 25 envs, 8 à jour, clé `h` non à jour ; `diagnostic_cfg_holder.py` : les 17 autres datent de la version du 22/11 (`46eaf31d2`) ou plus ancienne, incrément déjà en attente
  - [x] `build/cfg_holder.py::empreinte` : le contenu du fichier local entre dans l'empreinte ; `build/test_cfg_holder.py` étendu (une valeur changée dans le fichier local change l'empreinte) et vert — preuve : `cfg_holder::_fichier_local` dans `empreinte` et `_empreinte_commune` ; `test_cfg_holder.py` VERT, mutants « fichier local hors empreinte » et « hors ancien état commun » tués
  - [x] Un seul script édite `user_config_override.h` : bloc `#if __has_include("user_config_secrets.h")` / `#include` / `#else` / `#warning` et les 4 macros vides / `#endif` juste après la garde ; les 34 littéraux remplacés par la macro de leur usage (`STA_PASS` A -> `PASS_WIFI_MAISON`, `MQTT_PASS` -> `PASS_MQTT`, `PW_FTP` -> `PASS_FTP`, `WIFI_RGX_PASSWORD` et `STA_PASS` B -> `PASS_RGX`) ; les 15 commentaires d'exemple `RgxPassword` -> `<mdp>` ; puis contrôle d'équivalence en mémoire contre la copie de travail d'avant l'édition (pas `HEAD` : le `.h` porte des modifications non commitées), chaque ligne résolue égale l'ancien littéral sauf `MQTT_PASS` ; sortie = comptes — preuve : `edite_override.py` : 34 defines (33 égaux, `MQTT_PASS` changé), 15 commentaires, 0 ligne secrète restante, 19 sections, bloc après la ligne 27 ; `git diff --stat` 62+/49-
  - [x] `garde_lecture` ne trouve plus aucune ligne secrète dans le `.h` ; lecteurs du vrai fichier édité : nombre de `cfg_holder.sections()` inchangé, `autoexec_gardes.etat` rend un résultat sur un env (contrôle de `ftp_cartes_liste.identifiants` reporté en A4 : `PW_FTP` vaut une macro, vide tant qu'A4 ne la résout pas) — preuve : `garde_lecture.lignes_secretes` = 0 (les 26 `***` du fichier brut sont des bandeaux de commentaires), 19 sections, `autoexec_gardes.etat` (Python de PlatformIO) rend une fonction pour le P4
  - [x] Ré-étalonnage : nouvelle empreinte posée pour les envs relevés à jour (et `h` s'il l'était) ; preuve : `cfg_holder.doit_incrementer` rend « non » pour chacun d'eux — preuve : `fenetre_cfg_holder.py recale` : 8 envs ré-étalonnés, `doit_incrementer` encore vrai pour aucun ; copie d'avant dans le scratchpad (`cfg_holder_avant.json`)

## A2 — Defines Berry sans secret
- [x] `git rm --cached tasmota/tasmota_defines_for_berry.be tasmota/tasmota_defines_for_berry.h` — preuve : commit 61fa7b4d9 (2 fichiers en D, restés sur disque et ignorés)
- [x] `build/post_secrets.py` (au lieu de `post_defines_sans_secrets.py` : un seul script `post:` du fork pour A2 et A3) : `secrets_locaux.nettoie_defines` retire des deux fichiers générés toute ligne qui cite une macro du fichier local ou l'une de ses valeurs ; chargé en `post:` après `${esp32_defaults.extra_scripts}` dans les deux sections de `platformio_override.ini` — preuve : `test_image_secrets.py` VERT (contrôle du câblage des 2 sections, témoin rouge si une section le perd), 2026-12-02
- [x] Banc du filtre (dans `build/test_secrets_locaux.py`) : ligne `PASS_RGX` filtrée, autres lignes intactes, second passage sans effet ; mutants rouges — preuve : `test_secrets_locaux.py` VERT, code 0, 2026-12-02
- [x] ESP8266 (`env:tasmota-base-1M` du cenv, sans pré-script du fork) : `post_secrets.py` y est chargé et refait le refus d'un firmware sans fichier local — preuve : `test_secrets_locaux.py` VERT, témoin rouge avant le câblage du cenv, 2026-12-02

## A3 — Persist et autoexec : marqueurs, substitution dans l'image, refus à l'envoi
- [x] `build/image_secrets.py` : post-action de `littlefs.bin` sur le modèle de `interface_ecran.retire_de_image` ; substitue les marqueurs de `/_persist.json` et `/autoexec.bat` de l'image ; un marqueur sans valeur = `env.Exit(1)`, noms seuls ; enregistrée après `retire_exclus` dans `pre_utilitaires_platformio.py`, avec `env.Depends(littlefs.bin, user_config_secrets.h)` (sinon une image non reconstruite repartirait avec l'ancien mot de passe après la rotation P0-18) ; banc sur une petite image (littlefs-python), témoin et mutant — preuve : `test_image_secrets.py` VERT (Python de PlatformIO), code 0, 2026-12-02
- [x] Chaque producteur de l'image passe par la substitution : `buildfs`/`uploadfs` (DataToBin, post-action ci-dessus) et `post_esp32.py::esp32_create_combined_bin` (image construite depuis `custom_files_upload`, qui inclut `data/<lieu>/<carte>` des 16 cartes, puis fusionnée dans `factory.bin`) : `image_secrets.apres_factory`, post-action de `firmware.bin` enregistrée par `post_secrets.py` après l'amont, substitue `littlefs.bin` puis remplace l'image dans `factory.bin` — preuve : `test_image_secrets.py` VERT (cas factory, montage `name_max=255`), 2026-12-02
- [x] Refus de tout fichier contenant `@secret:` dans `build_ota_fs._inventaire` (donc `envoie_fs_ota` et `build_ota_mqtt.envoie_fs_mqtt`), `ftp_cartes_session.Session.envoie`, `build/ota-files-uploader.py::_televerser_fichier` et `autoexec_envoi._envoie` (refus et non substitution : l'autoexec ne porte que `<mdp>`, et une valeur substituée apparaîtrait dans l'écart affiché par la page) — preuve : VERT, code 0, le 2026-12-02 : `test_build_ota_fs.py` (`test_ota_fs_marqueur_refuse`), `test_build_ota_mqtt.py`, `test_ftp_cartes_session.py` (`cas_marqueur_secret`), `test_autoexec_envoi.py` (cas et mutant « marqueur @secret: accepte ») ; `ota-files-uploader.py` (inactif) sans banc
- [x] Relecture `relecteur-outils-python` (03/12) et corrections : BLOQUANT `pio-tools/name-firmware.py::bin_map_copy` copie le factory.bin vers `build_output/firmware/` AVANT `apres_factory` (copie du P4 vérifiée par script : sans l'image substituée ; c'est celle de `factory_flash`) -> `image_secrets.apres_factory` met la copie à jour (« remplace ») ou la supprime ; écritures atomiques (`.tmp` + `os.replace`) ; toute exception supprime images et copie puis arrête le build ; `ota-files-uploader.py::_televerser_fichier` : lecture dans le `try` — preuve : `test_image_secrets.py` VERT, 14 mutants tués dont « copie build_output oubliée », « copie à marqueurs gardée », « exception : images laissées ». Non retenu : nettoyage des defines après la cible `dump_defines` (fichiers ignorés et plus suivis après A2), parcours de toute l'image, seuil de 4 caractères dans `nettoie_defines` (valeurs actuelles longues)
- [x] Serveurs d'outils 7700, 7450, 7800, 7900 relancés (accord des sessions qui s'en servent), nouveau code chargé (heure de démarrage), aucun build en cours juste avant la conversion — fait autrement le 03/12 : seule la page Build (7700) tournait (lancée le 02/12 21:36, ancien code) ; relancée par l'annuaire à 03:35:05 (accord des sessions Rgx et débits), après la conversion des persist (faite à 01:37 ; entre les deux, la page n'a lancé que des compilations, aucun envoi de FS) ; 7450, 7800, 7900 étaient arrêtés et chargeront le nouveau code à leur lancement
- [x] Conversion des 16 persist par script : chaque valeur secrète remplacée sur place (format gardé) par `@secret:<macro>` selon le chemin et la valeur (`mqtt.mdp` -> `PASS_MQTT`, `serveurFTP.mdp` -> `PASS_FTP`, `AP.mdp` -> `PASS_RGX`, `mdpWifi` A -> `PASS_WIFI_MAISON`, B -> `PASS_RGX`) ; valeur vide gardée ; toute autre valeur arrête le script (fichier et chemin, sans valeur) pour décider d'une macro avec l'utilisateur ; sortie = comptes par fichier — preuve : 03/12, 16 fichiers, 80 valeurs (`git diff --stat -- data/` : 82 lignes avec l'autoexec), contrôle d'équivalence par fichier (marqueurs résolus = anciennes valeurs sauf `mqtt.mdp`), relance : 0 à convertir ; fins de ligne gardées (`git ls-files --eol`)
- [x] `data/bureau/tasmota32-interrupteur-energie/autoexec.bat` : les 2 lignes commentées `Password1` / `MqttPassword` portent `<mdp>` — preuve : script du 03/12 (lignes 11 et 39), relance sans effet
- [x] `buildfs` d'un env ESP32 par la page Build (:7700, env choisi avec l'utilisateur le 03/12 : `tasmota32-garage-portail-jardin-modbus`) : image extraite (`build_ota_fs.extrait_image`) sans aucun `@secret:`, les 5 chemins égaux aux valeurs du fichier local (comparaison par script, sortie = vrai/faux) ; ~~un second `buildfs` après l'ajout d'une ligne de commentaire au seul fichier local reconstruit l'image~~ remplacé par le contrôle du banc `test_image_secrets.py` (Depends posé, chemins absolus), décision de l'utilisateur du 03/12 : le fichier local entre dans l'empreinte de CFG_HOLDER, même un commentaire ferait recharger les défauts de toutes les cartes ; la vraie preuve viendra avec la rotation P0-18 — preuve : 03/12 03:12, journal `20261203-031246-tasmota32-garage-portail-jardin-modbus-buildfs.log` : « ✔ Mots de passe des cartes substitues dans l'image du FS : _persist.json », SUCCESS 2 min 38 ; image contrôlée par script : 29 fichiers, aucun avec un marqueur, 5 mots de passe égaux au fichier local

## A4 — Outils PC sur le fichier local
- [x] `sniffeur_mqtt.py::lit_config_broker` : `MQTT_PASS` défini par une macro résolu par `secrets_locaux` ; ses appelants (`build_ota_mqtt`, `build_sauvegarde`, `mesures_mqtt_a1`, `sniffeur_i2c_carte`, `ecoute_udp`) en héritent — preuve : `test_sniffeur_mqtt_acces.py` VERT (macro résolue, macro sans fichier local, témoin littéral), 03/12
- [x] `ftp_cartes_liste.py::identifiants` : `PW_FTP` résolu de même ; `test_ftp_cartes_liste.py` vert — preuve : VERT code 0 le 03/12 ; son cas réel « identifiants du P4 trouvés » était rouge avant la correction
- [x] `testeur_udp.py::lit_wifi_persist` : marqueur résolu ; `test_testeur_udp.py` vert — preuve : 245 vérifications, code 0 (Python de PlatformIO), 03/12 ; un premier passage avait un échec aléatoire du groupe http (WinError 10053)
- [x] Assistant persist : `assistant_persist_parc.secrets` rend des noms de macro (point d'accès d'un maître -> `PASS_RGX`, réseau de la maison -> `PASS_WIFI_MAISON`, réseau inconnu = refus) ; `assistant_persist_generation` écrit `@secret:<macro>` dans le persist ; `assistant_persist_creation` et les gabarits `.h` de `modele_persist.json` écrivent la macro sans guillemets ; plus aucune valeur lue ni écrite — fait le 03/12 plus court : `secrets()` garde sa règle (valeur unique par réseau ou clé) mais n'accepte que des marqueurs `@secret:PASS_*` et refuse un parc en clair ; `_remplit` écrit la macro nue ; 9 gabarits `{{@wifi1}}`, `{{@wifi2}}`, `{{@ap}}` de `modele_persist.json` sans guillemets — preuve : `test_assistant_persist_parc.py` (marqueurs du parc, parc en clair refusé) et `_modification` (macro nue dans le .h) verts sur ces cas
- [x] Bancs de l'assistant mis à jour (« le persist écrit porte les marqueurs ») et verts : `test_assistant_persist_modele`, `_parc`, `_generation`, `_creation`, `_modification`, `_web`, `_fidelite` — preuve (03/12) : `_creation` et `_modification` VERT ; `_parc`, `_modele`, `_generation`, `_elements`, `_web` gardent EXACTEMENT les échecs de `HEAD` (ad97460bc relancé dans un worktree : ids 0 à 4, couverture du modèle, alexa, I2C, adresse en dur) ; `_fidelite` 15 KO contre 18 sur `HEAD`, aucun nouveau : écarts antérieurs au chantier, hors de son périmètre
- [x] Preuve : un client construit par `lit_config_broker` se connecte au broker 192.168.0.5 (abonnement seul, code de retour affiché, jamais le mot de passe) — preuve : 03/12, `build_ota_mqtt.client_par_defaut()` : MQTT_PASS résolu, CONNACK 0, abonnement `tele/+/LWT` envoyé

## A5 — Garde des secrets, agents et documentation
- [x] `garde_lecture.py` : `est_protege` et `PROTEGE_RE` couvrent `user_config_secrets.h` ; `valeurs_depot` prend aussi les valeurs du fichier local ; `test_garde_lecture.py` étendu (lecture brute refusée, valeur du fichier local trouvée dans un fichier suivi) — preuve : `test_garde_lecture.py` VERT, 67 cas, 9 mutants tués dont « fichier local ignoré » et « fichier local non protégé » (03/12) ; sur le dépôt : `--cherche-valeurs --diff` code 0 (3 valeurs cherchées), `data/`, `tasmota/`, schémas : seule trouvaille `tasmota/user_config_override.h.bak` (25/10, ignoré par `*.bak`, non suivi)
- [x] `agents/controleur-secrets.md`, `agents/preparateur-push.md`, `commands/commite.md` : plus d'exception « déjà publique » ; toute valeur du fichier local dans un fichier suivi = STOP ; defines Berry et fichier local jamais ajoutés — fait le 03/12 : fichier local dans la liste des fichiers à secrets ; exception des defines remplacée par « fichier local ou defines dans l'index = bloquant », littéral de mot de passe dans le `.h` ou un persist = bloquant ; les règles `--cherche-valeurs` / `--public` existantes couvrent le reste dès que `garde_lecture` lit le fichier local
- [x] `CLAUDE.md` § Commits (liste des fichiers à secrets), `outils_docs/environnement/NOUVEAU_POSTE.md` (recréer le fichier local), une ligne dans `outils_docs/INDEX.md` ; `maintenance/verifie_references_docs.py` code 0 — fait le 03/12 (§ Commits, NOUVEAU_POSTE §6, ligne « Mots de passe des cartes » de l'INDEX) ; preuve : `verifie_references_docs.py` code 0, 0 défaut sur 91 documents

## A6 — Compilations, commit, push et retour à serveurs-pi-6b
- [x] Compilation d'un env ESP32 et d'un env ESP8266 par la page Build (:7700, envs choisis avec l'utilisateur, hors build d'une autre session ; ESP32 = build du P4 par la session Rgx le 03/12, journal `20261203-020314-tasmota32p4-garage-serveur-modbus-compiler.log` : « ✔ Defines Berry : mots de passe retires (… .h : 9, .be : 9) » et « ✔ Mots de passe des cartes substitues dans littlefs.bin (_persist.json) ; factory.bin : remplace », aucune ligne ✗ ; image contrôlée par script : 5 mots de passe substitués, factory.bin contient l'image, aucun fichier de l'image avec un marqueur (5 marqueurs restent dans des blocs libres de l'ancienne version, copie sur écriture de LittleFS : pas des secrets) ; ESP8266 choisi : `tasmota-jardin-pompe-piscine`) ; defines Berry de l'ESP32 sans macro `PASS_*` ni valeur du fichier local (`garde_lecture.py --cherche-valeurs` sur les deux fichiers) ; un second build du même env reprend la solidification du cache (`gen-berry-structures` hache le `.be` avant le filtre) — preuve complémentaire (03/12) : ESP8266 `tasmota-jardin-pompe-piscine` SUCCESS 8 min 49 (journal `20261203-031734-…-compiler.log`, sans le #warning du fichier absent), firmware avec PASS_MQTT et PASS_WIFI_MAISON (vrai/faux), aucune macro non développée ; defines Berry sans macro ni valeur du fichier local (script, faux/faux) ; second build du P4 (OTA de 02:52, journal `…-upload.log`) : 6 solidifications « cached, skipped », defines filtrés, image substituée
- [x] Message aux sessions Tasmota, avant et après le commit : plus aucun littéral secret dans le `.h` (macros `PASS_*` seulement), defines Berry plus suivis (jamais `git add -f`), marqueurs `@secret:` dans les persist — avant : fait le 03/12 (sessions Rgx et débits, accords reçus) ; après : fait (session des débits ; la session Rgx était fermée)
- [x] Agent `controleur-secrets` lancé seul, rapport lu, puis commits au message suivant (`git commit -- <chemins>`, relecture de `git show --stat HEAD`) — preuve : 03/12, rapport RAS sur les 3 commits (62 fichiers, pptx et plage non poussée parcourus, nouveau mot de passe MQTT absent partout) ; `--cherche-valeurs --cached` code 0 avant chaque commit ; commits 61fa7b4d9 (defines), 6c8d9b2be (code et données, 51 fichiers), puis documents
- [x] `garde_lecture.py --public HEAD` : chaque valeur du fichier local « NON publique » dans l'arbre commité — preuve : 03/12, HEAD 463eec032, code 0, les 4 valeurs « NON publique »
- [x] Agent `preparateur-push`, verdict lu, push `<sha>:development` — preuve : verdict « on peut pousser » jusqu'à 463eec032 (e08c59f3f de la session Rgx, apparu pendant le contrôle, laissé hors du push), `git push origin 463eec032…:development` : 8022bf2ff..463eec032, avec les 4 commits de la session des débits (accord reçu)
- [x] `garde_lecture.py --public origin/development` : aucune valeur en service publique dans l'arbre publié — preuve : après le push, code 0, les 4 valeurs « NON publique »
- [x] Message à serveurs-pi-6b : hash, sortie de `--public origin/development`, preuve de connexion MQTT, et rappel que A et B restent dans l'historique public et en service jusqu'à P0-18 — envoyé le 03/12 à serveurs-pi-cd (6b n'est plus en ligne) : hash, sortie de `--public`, CONNACK 0, rappel historique et P0-18

## Améliorations restantes
- [ ] [projet] Correctif de la boucle `/.settings.lkg` (`settings.ino` SettingsLoad : LKG acceptée seulement si son `cfg_holder` égale `CFG_HOLDER`), plan séparé ; d'ici là, prochain flash de chaque carte avec le système de fichiers
- [ ] [projet] Garde côté carte : `configGlobal.be` et `rangeExtenderFonctions.be` refusent un mot de passe qui commence par `@secret:` (log `erreur`), à décider avec l'utilisateur (modules de `data/fs` solidifiés)
- [ ] [projet] Premier envoi réel du système de fichiers substitué sur une carte facile à récupérer, avec accord
- [ ] [projet] Rotation P0-18 (plan serveurs-pi) : Wi-Fi, point d'accès, FTP ; séparer `PASS_RGX` par maître si voulu
- [ ] [projet] Partage de connexion « iPhone de Frederic » (`reseau2` des 5 cartes du garage) : sa valeur est B, il a reçu `PASS_RGX` ; à la rotation P0-18 il suivrait à tort le point d'accès ; décision de l'utilisateur du 03/12 : garder `PASS_RGX` jusqu'à P0-18, séparer à la rotation
- [ ] [projet] Valeurs A et B toujours dans l'historique public jusqu'à la rotation (pas de réécriture, décision du 2026-12-01)
- [ ] [projet] Autres données personnelles publiques de l'override : `LATITUDE`/`LONGITUDE`, SSID d'un partage de téléphone ; à décider
- [ ] [projet] ECRAN-DEBITS-PAC (.51) : publie le mot de passe de son point d'accès dans `stat/chauffage/pac/ecran/RESULT` (constat P0-14) et redémarre en boucle (BootCount 100) ; côté carte
- [ ] [projet] SERVEUR-GARAGE (.43) : réserve de textes de réglage pleine (`NtpServer3` vidé pour le mot de passe MQTT)

## Vérification

- Bancs (skill `bancs` pour la commande exacte, code de sortie lu) : `build/test_secrets_locaux.py`,
  `build/test_cfg_holder.py`, banc du pré-script, `build/test_post_defines_sans_secrets.py`, banc de
  `image_secrets.py`, `build/test_data_dir.py`, `build/test_copie_fs.py`, `.claude/hooks/test_garde_lecture.py`, bancs
  de l'assistant persist, `test_ftp_cartes_liste.py`, `test_autoexec_envoi.py`, `test_testeur_udp.py`, bancs des
  fichiers `build_ota_*` touchés. Chaque nouvelle garde a un témoin qui doit échouer sans elle.
- Équivalence du `.h` : script qui compare valeur résolue et ancien littéral, ligne par ligne (sortie = comptes).
- Compilations ESP32 et ESP8266 par la page Build, puis `buildfs` et contrôle de l'image extraite.
- Connexion MQTT d'un outil PC au broker 192.168.0.5.
- `garde_lecture.py --public HEAD`, puis `--public origin/development` après le push : toutes les valeurs du
  fichier local « NON publique ».
- Relectures : `relecteur-outils-python` sur les `.py` touchés, `relecteur-docs` sur les documents ; pas de `.be`
  modifié, donc ni `verificateur-solidification` ni `relecteur-berry`.

## Bilan

**Ce qui a marché.**
- Ordre tenu : substitution dans l'image et refus à l'envoi posés et testés AVANT la conversion des persist ;
  include et fichier local AVANT le remplacement des littéraux.
- Ré-étalonnage de `cfg_holder.json` : aucun incrément de CFG_HOLDER causé par le chantier.
- Contrôles d'équivalence par script, sans jamais afficher une valeur.
- Bancs à témoin et mutants (dont 14 mutants pour `image_secrets`).
- Preuves réelles sur trois chemins : build du P4 (post_esp32), `buildfs` du portail (DataToBin) et ESP8266.
- La relecture `relecteur-outils-python` a trouvé un vrai bloquant.
- Coordination des sessions par messages (fenêtres sans build, accords de push).

**Ce qui a raté.**
1. Le build du P4 de la session Rgx a tourné après la conversion du `.h` mais AVANT le câblage de `post_secrets.py`.
   Les defines Berry de l'arbre ont recopié le nouveau mot de passe MQTT. La session des débits l'a signalé, et le
   nettoyage a eu lieu avant tout commit. Rien n'est parti.
2. Les producteurs d'image ont été trouvés par morceaux :
   - le factory de `post_esp32` tard, après qu'un sous-agent eut affirmé à tort que `custom_files_upload` ne
     contenait pas de persist ;
   - la copie `build_output` de `name-firmware.py` seulement à la relecture ;
   - les envs ESP8266 sans pré-script du fork en cours de route.
3. J'ai répondu « OTA du P4 sans risque MQTT » sans croiser le constat de ce même plan sur le .43 (réserve de textes
   pleine). Corrigé après relecture par le conseiller ; leçon du 2026-12-02.
4. L'étape « second buildfs après un commentaire dans le fichier local » était mal conçue : ce fichier entre dans
   l'empreinte de CFG_HOLDER. Elle a été remplacée par le banc (décision de l'utilisateur).

**Règle retenue** (remontée dans `tasks/lessons.md`, 2026-12-03) :
- un fichier généré qui recopie des macros (defines Berry) est filtré AVANT le premier build qui suit
  l'introduction d'un secret ;
- les producteurs d'un artefact se trouvent en lisant TOUTES les post-actions de `firmware.bin` dans l'ordre de
  chargement des scripts, amont compris (`post_esp32.py`, puis `name-firmware.py`, puis le fork), jamais d'après
  un résumé.

**Cases ouvertes.** Toutes reportées, aucune abandonnée :
- vers le plan P0-18 (dépôt serveurs-pi) : la rotation, le partage « iPhone de Frederic », les valeurs A et B de
  l'historique ;
- vers le plan `debits-pac-deux-cartes` : le .51 qui publie le mot de passe de son point d'accès ;
- sans plan destinataire : le correctif `/.settings.lkg`, la garde côté carte, le premier envoi réel d'un FS
  substitué, les données personnelles de l'override, la réserve de textes du .43.
- Transitoire, sans case : la copie `build_output/firmware/tasmota32p4-garage-serveur-modbus.factory.bin` reste
  non substituée tant que le P4 n'est pas recompilé (ne pas la flasher). `tasmota/user_config_override.h.bak`
  (local, ignoré) porte encore A et B en clair.
