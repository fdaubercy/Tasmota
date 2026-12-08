---
chantier: acces-web-cartes
titre: Accès web des cartes protégé par mot de passe (P1-30)
statut: clos
cree: 2026-12-06
maj: 2026-12-07
source: velvet-finding-crane-of-90a9c644-0bb0-4ea7-bcf6-79edad472398.md
objectif: Plus aucune page ni route d'une carte Berry ne répond sans identifiants, /json ne renvoie jamais un mot de passe, et tous les outils du PC s'authentifient
famille: build
liens: secrets-hors-depot
---
# Accès web des cartes protégé par mot de passe (P1-30)

## Contexte

Dossier confié le 06/12 par la session serveurs-pi-67, à la demande de l'utilisateur (point P1-30 de son plan des Pi ;
inventaire `serveurs-pi/audits/2026-12-05/p1-30/clients-http-48-43.md`). Constat du 05/12 : sans identifiants,
`GET /json` renvoie tout le persist d'une carte (mots de passe Wi-Fi, MQTT, FTP, point d'accès), et `/json?commande=`
exécute n'importe quelle commande Tasmota (`controleWeb::envoiJson` → `webFonctions::traiteCommandeHTTP` →
`tasmota.cmd`). Les routes Berry (`webserver.on`) ne sont protégées que si elles appellent
`webserver.check_privileged_access()`, qui renvoie vrai tant qu'aucun `WebPassword` n'est posé (contrôle du Referer
désactivé par `SetOption128`, `configGlobal.be`).

Décisions de l'utilisateur (06/12) : les 16 cartes qui chargent `controleWeb` (pas seulement .48 et .43) ; un seul mot de
passe `PASS_WEB` pour toutes, dans le fichier local non suivi `tasmota/user_config_secrets.h`.

Choix de ce plan :
- Mot de passe posé par le Berry au démarrage depuis le persist (`serveur.web.mdp` = `@secret:PASS_WEB`, substitué
  dans l'image du FS comme le Wi-Fi), PAS par `WEB_PASSWORD` dans `user_config_override.h` : toucher la partie commune
  du `.h` incrémenterait `CFG_HOLDER` de toutes les cartes (réglages remis à zéro, piège `/.settings.lkg`), et
  `WEB_PASSWORD` ne s'applique qu'aux réglages par défaut.
- Utilisateur `admin` (fixe dans Tasmota). Le rideau, qui lit `Status 10` sur le P4, utilise le même `PASS_WEB` lu dans
  son propre persist (`webclient.set_auth`, présent dans `xdrv_52_3_berry_webclient.ino::wc_set_auth`).
- `/json` masque toute clé `mdp*` (« *** ») ; la page des paramètres (`jsParamServeur.js` relit puis renvoie ces champs)
  garde l'ancienne valeur quand elle reçoit « *** ».
- Ordre : protection inerte d'abord (code des cartes et des outils), mot de passe en dernier, carte par carte.

### Points de vigilance

- Aucune valeur dans un fichier suivi, ni dans la conversation : la valeur est générée par un script du scratchpad,
  sortie = nom et longueur. L'utilisateur la lit lui-même pour son navigateur.
- Ajouter `PASS_WEB` à `secrets_locaux.MACROS` fait refuser tout build tant que le fichier local ne l'a pas : fichier local
  AVANT la liste ; sessions Tasmota prévenues (ListAgents, SendMessage).
- `tasmota.cmd("WebPassword …")` passe par `ExecuteCommand`, qui journalise la donnée au niveau debug : relire
  `support_command.ino` et le profil de logs des cartes avant d'écrire, comme pour le Wi-Fi (`configGlobal.be`).
- RLY-CAVE (.48) : coordination avec serveurs-pi-b1 pendant les 72 h d'observation de Node-RED 4.1 sur le Pi de la cave
  (flux qui pilote ses relais) ; `Power0` relevé avant et après chaque action ; jamais `/cs?c2=0`.
- Secours si une carte refuse un outil : `cmnd/<topic>/WebPassword` par MQTT (non touché par le mot de passe web) ou
  la console série.
- Les agents Opus sont limités jusqu'à 13:00 le 06/12 : relectures sur Sonnet avant, ou après la remise à zéro.

## A1 — Routes Berry protégées et /json sans mot de passe (data/fs)
- [x] Lecture : chemin d'écriture de `modifParam` (`webFonctions::traiteCommandeHTTP` et suite), envoi par morceaux (`controleWeb::envoieCle`, `envoieValeur`), routes `/modules`, `/discovery` (`controleDiscovery.be`), `/leds`, `/leds_data` (`ledsPanelFonctions.be`) ; liste confirmée par grep de `webserver.on(` dans `data/` — preuve : 30 `webserver.on(` dans 19 fichiers de `data/` (relecteur-berry, grep), seules `/modules`, `/json`, `/discovery`, `/leds`, `/leds_data` n'ont pas de garde (`memoPage::route` sert sans Referer une page de relais sans donnée, voulu) ; `modifParam` n'écrit RIEN sur la carte (`webFonctions::traiteCommandeHTTP` ne fait qu'un log, aucun code ne lit le corps `json=`) : pas de conservation « *** » à coder ; clés secrètes des 17 persists : `mdp` et `mdpWifi` seulement (noms listés par script, sans valeur) ; deux clients HTTP entre cartes en plus du rideau, ajoutés à A4
- [x] Témoins d'abord, rouges sur le code actuel : banc Berry à faux `webserver` (accès refusé : aucune réponse ni commande sur les 6 routes ; accès permis : aucune valeur `mdp*` dans `/json`, « *** » à la place) — preuve : `outils_docs/scripts_python/berry/banc_acces_web.be` sur data/fs du 06/12 : `BANC_ACCES_WEB: ECHEC (12)` (6 routes servies sans accès, dont `/json?commande=Topic` exécutée ; 5 mots de passe factices renvoyés par `/json`), les 6 « repond » en accès permis verts ; lanceur à mutants `banc_acces_web.py`
- [x] `if (!webserver.check_privileged_access())    return nil    end` en tête de chaque route ouverte (modèle : `vrPages::route`) — preuve : `controleWeb::envoiJson`, `controleWeb::affichePageParametres`, `discoveryFonctions::affichePageDiscovery`, `ledsPanelFonctions::envoiePage`, `ledsPanelFonctions::envoieDonnees` (diff du 06/12, appliqué hors build) ; sans effet sur carte tant qu'aucun `WebPassword` n'est posé (`apiHTTP` ON dans les 16 persists)
- [x] Masquage des clés `mdp*` à l'envoi (`controleWeb::envoieValeur`, valeur vide gardée vide) ; rien côté écriture (`modifParam` n'écrit pas) — preuve : banc vert sur `/json` et `/json?module=serveur` (aucun `SECRET_`, « *** » sur les 4 mots de passe non vides, vide gardé, persist en RAM intact) ; 80 clés `mdp*` dans les 16 persists, aucune sous une liste (relecteur-berry). Limite : la réponse `Succes` de `/json?commande=` n'est pas masquée (même exposition que `/cm`, derrière la même authentification)
- [x] Bancs verts, mutants rouges (garde retirée, masquage retiré) ; `banc_boot`, `banc_demarrage`, `test_discovery` verts ; `verificateur-solidification`, `relecteur-berry`, `relecteur-pages-web` si un JS change — preuve : `banc_acces_web.py` VERT, 6 mutants « banc rouge » ; `BANC_BOOT: OK`, `banc_demarrage` VERT, `TEST_DISCOVERY: OK (340 tests)`, `banc_garage_interieur` VERT, `BANC_MODBUS: OK`, `BANC_LEDS: OK` ; `verifie_berry` 0 erreur ; `mesure_binomes --verifier` à jour ; verificateur-solidification non bloquant (compilation stricte des 4 fichiers), relecteur-berry prêt ; aucun JS changé ; solidification réelle prouvée seulement par la page Build

## A2 — Mot de passe PASS_WEB, persist et application sur la carte
- [x] AVANT `PASS_WEB` : `build/cfg_holder.py::_fichier_local` ne compte que les `#define PASS_X` que le `.h` cite (lu le 06/12 : tout le fichier local entre dans l'empreinte de CHAQUE env, une macro de plus ferait monter `CFG_HOLDER` de toutes les cartes, réglages remis à zéro) ; contrôle : ancien et nouveau `_fichier_local` égaux sur les vrais fichiers, macro factice hors `.h` sans effet (sortie booléens) ; `test_cfg_holder.py` (`H` cite `PASS_RGX`, cas `PASS_WEB` sans incrément, mutant filtre retiré) ; aucun build pendant l'édition, session des débits prévenue ; commit à part — preuve : commit 492728d11 ; contrôle du 06/12 : `_fichier_local`, `empreinte` et `_empreinte_commune` égaux ancien/nouveau sur les vrais fichiers, macro factice d'une ligne sans effet ; `test_cfg_holder.py` VERT, mutant « macro hors .h comptee » tué ; relecteur-outils-python sans bloquant
- [x] `tasmota/user_config_secrets.h` : `PASS_WEB` généré (alphanumérique, 20 caractères) par un script du scratchpad, sortie = nom et longueur ; gabarit `user_config_secrets_sample.h` (vide) ; puis `PASS_WEB` dans `build/secrets_locaux.py::MACROS` ; `test_secrets_locaux.py` vert — preuve : script `genere_pass_web.py` du 06/12 hors build : « PASS_WEB ajoute, longueur 20 », empreintes `cfg_holder` des 20 sections du `.h` identiques avant/après ; `secrets_locaux.manquantes('.')` = [] ; `test_secrets_locaux.py` VERT (fichier factice complété de `PASS_WEB`)
- [x] `garde_lecture.py --cherche-valeurs` cherche aussi `PASS_WEB` (`test_garde_lecture.py` vert) ; agents `controleur-secrets`, `preparateur-push` à jour si leur liste nomme les macros — preuve : sans changement, `garde_lecture` lit tous les `#define` du fichier local (`--public origin/development` : `PASS_WEB (20 car.) : NON publique`) ; `test_garde_lecture.py` VERT (11 mutants tués) ; les deux agents ne nomment aucune macro (grep vide)
- [ ] `serveur.web.mdp` = `@secret:PASS_WEB` dans les 16 `_persist.json` (script, sortie = comptes) et dans le socle de `outils_docs/schemas/modele_persist.json` ; `test_image_secrets.py` vert ; `verifie_manifeste.py --verifier` code 0. DÉPLACÉ EN A5, carte par carte (décidé le 06/12) : une clé écrite maintenant serait activée par le prochain envoi de FS de n'importe quelle session, avant A3, et la page Build perdrait la carte. Script prêt (scratchpad `persist_web.py`, insertion textuelle après `apiHTTP`, relecture json : 16 cartes qui chargent `controleWeb`, 16 insertions contrôlées, diagnostic du 06/12). ABANDONNÉE avec le plan le 07/12, jamais appliquée — vérifié le 08/12 : 0 des 17 fichiers (16 `_persist.json` de `data/` et `modele_persist.json`) n'a `serveur.web`, 0 occurrence de `PASS_WEB` (script du scratchpad `compte_web.py`, sortie = comptes)
- [x] `configGlobal.be` : au démarrage, `WebPassword` posé depuis `serveur.web.mdp` (vide = rien ; « @secret: » = erreur journalisée, rien posé), sans log de la valeur ; idempotent (même valeur : pas d'écriture des réglages, à vérifier dans `settings.ino` avant d'écrire) ; banc avec témoin. Lu le 06/12 : `WebPassword2 <v>` répond par des astérisques (`xdrv_01_9_webserver.ino::CmndWebPassword`), `tasmota.cmd(c, true)` abaisse le niveau de log pendant l'appel (le `CMD: ... Data '<v>'` de niveau debug de `support_command.ino` ne sort pas), jamais par `Backlog` (exécuté plus tard, sans ce masque) ; `SettingsSave` n'écrit la flash que si le CRC change (`settings.ino`), donc reposer la même valeur à chaque démarrage n'écrit rien ; la valeur ne se relit pas (`WebPassword` rend des astérisques) : pas de `testeParam` — preuve : `configGlobal::motDePasseWeb`, appelé par `configGlobalByJson` sur `data.find("web")` ; témoin `banc_acces_web.be` ECHEC (9) avant, OK après ; 4 mutants rouges (marqueur posé, commande non muette, valeur journalisée, appel retiré) ; `banc_boot` OK, `banc_demarrage` VERT, `verifie_berry` 0 erreur, bloc TAILLE à jour. Inerte tant qu'aucun persist n'a `serveur.web`. Commité par une autre session (3082276bf, 06/12 19:45, poussé) avant la fin de la relecture ; corrigé le 07/12 après relecteur-berry : la séquence du marqueur suivie de deux-points était dans le `.be` (refus par `image_secrets.py::remplace_dans_factory`, qui peut supprimer le factory.bin, par `build_ota_fs`, `ftp_cartes_session`, `ota-files-uploader`) ; erreur sur un mauvais type ; message « commande envoyée » ; appel en tête de `configGlobalByJson` sur `serveur.find("web")` ; banc 12 mutants

## A3 — Outils du PC : authentification basique
- [x] `outils_pc/build_ota_http.py` (`_get`, `_poste`, `_commande`) : en-tête `Authorization: Basic` (`admin`, `PASS_WEB` lu par `secrets_locaux`) quand la macro est définie, jamais journalisé ni renvoyé à une page ; banc sur une fausse carte qui exige l'authentification (témoin sans en-tête : 401) — preuve : `build_ota_http::_entetes` (seulement vers une adresse locale : IP privée ou de bouclage, nom `.local`), `::entetes_url`, `_poste` envoie tous les en-têtes ; `build_ota_http::requete` met `Authorization` en en-tête non redirigé (urllib recopiait sinon le mot de passe vers l'adresse d'une redirection, relecteur-outils-python du 07/12 ; cas et mutant au banc) ; `build_ota_carte_simulee.Carte.mdp_web` ; `test_build_ota_http.py` VERT (témoin 401, bon et mauvais mot de passe, POST, IP publique sans mot de passe, 5 mutants tués) ; coût mesuré 1,8 ms par requête
- [x] Clients directs de l'inventaire (`build_sauvegarde` `/dl` `/rs`, `build_drvset`, `ftp_cartes_session`, ateliers graphiques, énergie, écrans, visuels, `pont_http`, `mesures_mqtt_a1`, `etiquettes_qr_suivi`, `cartes_simulees`, `sniffeur_i2c_carte`) : passés par `build_ota_http` ou par sa fonction d'en-tête ; liste confirmée par grep de `urlopen`/`http.client` ; bancs de chaque fichier verts — preuve : grep du 07/12 (`urlopen`, `Request(`, `HTTPConnection(`, `build_opener`) : 7 clients directs passés par `build_ota_http.requete` (`atelier_visuels_web_routes`, `etiquettes_qr_suivi`, `essai_charge_debits`, `cartes_simulees::lit_p4`, `mesures_mqtt_a1`, `plan_maison_web::lit_url`, `pont_http::_console`) ; les autres (`build_sauvegarde`, `build_drvset`, `ftp_cartes_session`, ateliers graphiques, écrans, `sniffeur_i2c_carte`) passent déjà par `build_ota_http._get`/`_poste`/`_commande` ; bancs VERTS : test_build_ota_fs (2 passes, PlatformIO Python ; `maitre_lent` à 0,3 s rate parfois sous charge, aussi avec l'ancien en-tête), test_build_drvset, test_build_sauvegarde, test_tapp_envoi, test_autoexec_envoi, test_assistant_persist_autoexec, test_atelier_graphiques_graphiques, test_atelier_destinations_bout_en_bout, test_atelier_visuels_web, test_cartes_simulees_web, test_etiquettes_qr_suivi, test_plan_maison_web, test_pont_http ; test_cartes_simulees ROUGE sur le seul cas « décor » (attend `pergola`, le persist du rideau porte `finition`), sans lien avec `lit_p4`
- [ ] `relecteur-outils-python` ; serveurs d'outils (7700, 7450, ateliers) relancés avec l'accord des sessions qui s'en servent (relance nécessaire seulement avant la première carte protégée : un serveur lancé garde l'ancien `build_ota_http` en mémoire). Relecture FAITE le 07/12 avant le commit b8fe9b84d (en-tête non redirigé, cité dans le message du commit) ; relance des serveurs ABANDONNÉE avec le plan : aucune carte ne sera protégée, un serveur ancien ou neuf marche pareil (une carte sans `WebPassword` ignore l'en-tête), et relancer 7700 ou 7450 couperait les sessions qui s'en servent

## A4 — Clients HTTP entre cartes (rideau, débits)
- [x] `controleRideau::positionMaitre` : `cl.set_auth("admin", <serveur.web.mdp>)` ; `banc_rideau_facade.be` mis à jour, témoin rouge sans en-tête — preuve : commit a4f370d95 ; `set_auth` après `begin` (`HttpClientLight::begin` ne remet pas l'autorisation à zéro, lu dans `HttpClientLight.cpp::clear`) ; rien envoyé si `mdp` absent, vide, d'un autre type ou marqueur non substitué ; faux maître qui rend 401 sans les bons identifiants : témoin ECHEC (2) sur l'ancien code, VERT après, 14 mutants rouges dont 3 nouveaux ; relecteur-berry (Opus) et verificateur-solidification (`berry.exe -s -c` silencieux, `serveur` dans `globs`) sans bloquant ; controleur-secrets sans bloquant
- [x] `ecranDebitsAcquisition::envoie` (7B vers l'acquisition, `/cm?cmnd=ReglageDebits`) et `debitsWifi::ecranPret` (acquisition vers le 7B, `/cm?cmnd=RgxState`) : même `set_auth` ; bancs des débits verts ; fichiers de la session des débits : la prévenir avant — preuve : commit a4f370d95 (session des débits prévenue le 07/12, accord reçu) ; témoins ECHEC sur l'ancien code (`banc_debits_wifi` 2, `banc_ecran_debits` 1), VERTS après : `banc_debits_wifi.py` enveloppe VERT, `banc_ecran_debits.py` 259 vérifications et enveloppe VERT ; 3 mutants rouges par banc. Relecteur-berry : `webclient()` n'apparaît que 4 fois dans `data/`, le 4e (`controleCoprocesseur::lisEnTete`) vise une URL d'OTA, pas une carte

## A5 — Déploiement carte par carte (accord de l'utilisateur pour chaque carte)
- [ ] Avant chaque carte : le texte de `WebPassword` tient-il dans la réserve des réglages (`text_pool`, 699 octets) ? Sinon `SettingsUpdateText` échoue (« CFG: Text overflow » au niveau 2, avalé par la commande muette) et la carte reste ouverte sans un mot ; le P4 (.43) avait sa réserve pleine le 02/12 (`tasks/lessons.md`, `tasks/plans/rgx-ethernet-uplink.md`). Seule preuve : 401 sans identifiants après le redémarrage (relecteur-berry, 07/12)
- [ ] Avant toute carte : demander à serveurs-pi-b1 si un flux Node-RED déployé (cave .20, bureau .5) interroge une carte en HTTP (nœud `http request` vers 192.168.0.x) ; l'inventaire du 05/12 ne l'a pas vérifié (« Non vérifié ») et un mot de passe couperait ce flux
- [ ] RLY-CAVE (.48), après accord de serveurs-pi-b1 : firmware par la page Build (`CFG_HOLDER` inchangé lu), puis FS ; `Power0` avant et après
- [ ] Contrôle .48 sans identifiants : `/cm?cmnd=Topic`, `/json?commande=Topic`, `/json`, `/` rendent 401 (codes HTTP seuls) ; avec identifiants : `Status 2` par la page Build, page dans Chrome
- [ ] P4 (.43) : idem, plus les envois vers cuve, rideau et portail par le maître (:8081 à :8083) et la position du rideau lue
- [ ] Autres cartes en service, une par une ; cartes en sommeil (greniers) à leur prochain flash

## A6 — Documents, commits, retour
- [ ] `CLAUDE.md` § Commits (fichiers à secrets), une ligne dans `outils_docs/INDEX.md`, `outils_docs/environnement/NOUVEAU_POSTE.md` (`PASS_WEB`) ; `verifie_references_docs.py` code 0
- [ ] `controleur-secrets` avant chaque commit ; `preparateur-push` et accord avant un push
- [ ] Retour à serveurs-pi-67 : hashs, codes HTTP des contrôles, ce qui reste ; s'il est hors ligne, `serveurs-pi/audits/2026-12-06/retour-tasmota.md` sans valeur

## Améliorations restantes
- [ ] [conversation] Flash des deux greniers, accordé le 06/12 : en attente de leur alimentation par l'utilisateur
- [ ] [projet] Cartes ESP8266 sans Berry (TV .42, .45) : `/cm` ouvert sans mot de passe ; `WebPassword` à décider
- [ ] [projet] Dossier serveurs-pi du 06/12, après P1-30 : P2-10 (relevés ModBus), P0-18 (rotation), P1-10 (ClientId), constats
- [ ] [projet] Correctif de la boucle `/.settings.lkg` après un changement de `CFG_HOLDER`
- [ ] [projet] CSRF après A2 : avec `apiHTTP` ON (Referer non contrôlé), le navigateur renvoie l'authentification en cache sur un `GET /json?commande=` venu d'un autre site ; parade = commandes de `data/sd/js/main.js` en POST (relecteur-berry, 06/12), à décider
- [ ] [projet] En-tête de `controleWeb.be` (accès cross-origin par Apache) périmé depuis la garde : à réécrire au prochain passage dans le fichier
- [ ] [projet] `build/ota-files-uploader.py` : son `_entetes` n'envoie que le Referer ; inactif (ses trois `post:` sont commentés dans `platformio_tasmota_cenv.ini`, lu le 07/12) ; s'il est rebranché, le faire passer par `build_ota_http.requete`

## Vérification

- Bancs Berry (témoins rouges avant, verts après, mutants) et Python (fausse carte à authentification basique).
- Sur chaque carte déployée, sans identifiants : 401 sur `/cm?cmnd=Topic`, `/json?commande=Topic`, `/json`, `/` ; avec
  identifiants : `Status 2` par la page Build, envoi d'un fichier par l'onglet Fichiers, page d'accueil dans Chrome.
- `garde_lecture.py --public HEAD` : `PASS_WEB` « NON publique ».

## Bilan

Plan ABANDONNÉ le 07/12 par décision de l'utilisateur (« abandonne l'idée des mots de passe pour accéder aux modules
tasmota »), avant A5 : aucun `WebPassword` posé, aucun persist n'a `serveur.web.mdp`, aucune carte touchée. Sessions
prévenues le 07/12. Ne pas rouvrir sans demande explicite.

Ce qui reste dans le code, inerte sans mot de passe : gardes `check_privileged_access` des routes Berry et masquage des
clés `mdp*` de `/json` (064e987ca), `configGlobal::motDePasseWeb` (sans effet sans `serveur.web`), cfg_holder limité aux
macros citées (492728d11), en-tête Basic des outils PC (b8fe9b84d, envoyé seulement si `PASS_WEB` est défini), `set_auth`
des clients entre cartes (a4f370d95) retiré le 07/12 à la demande de l'utilisateur, d'abord du rideau et de `debitsWifi`
(`ecranDebitsAcquisition.be` et `banc_ecran_debits` attendent la fin de l'A6j de la session des débits). `PASS_WEB` reste dans `secrets_locaux.MACROS` : un build exige la macro dans le
fichier local. Retrait possible sur demande.

Cases ouvertes, toutes abandonnées avec le plan (aucun plan destinataire) : A2 clé `serveur.web.mdp` des persists
(vérifié absente le 08/12), A3 relance des serveurs d'outils (inutile sans carte protégée), A5 déploiement, A6 documents
et retour à serveurs-pi-67 (prévenu le 07/12).

Ce qui a raté : la séquence du marqueur de secret écrite dans `configGlobal.be` et poussée par une autre session avant
relecture (corrigée en b06fa106a, leçon du 07/12).
