---
name: bancs
description: Use after modifying a Berry module of data/fs (modbusFonctions, ledsFonctions, udpFonctions, discoveryFonctions, rangeExtenderFonctions, logFonctions, globalFonctions) or a Python tool of outils_docs/scripts_python (outils_pc/, maintenance/), or when the user asks to "lance les tests", "lance le banc", "vérifie que rien n'est cassé" — tells which test bench covers the modified file, the exact command, how to read green/red, and the traps (PlatformIO Python for pyserial, Berry benches without exit code, never 224.3.0.1:4000, --reel uses the network, test_rs485_pc is NOT a bench).
---

# Bancs de test du fork Tasmota

Quel banc lancer après une modification, comment le lancer, comment lire le résultat.
Commandes **depuis la racine du dépôt**. `P` = `outils_docs/scripts_python`.

## Règles communes (pièges vérifiés)

- **Python des bancs `outils_pc/`** : celui de PlatformIO, `"$USERPROFILE/.platformio/penv/Scripts/python.exe"`
  (abrégé `PYPIO` ci-dessous). Le Python du PATH n'a pas `pyserial` : `pont_serie`, `sniffeur_modbus*`,
  `testeur_udp*` y échouent sur `import serial`. Les bancs `berry/` et `maintenance/` marchent avec `python`.
- **Bancs Python** : code de sortie 0 = vert, 1 = rouge. Lignes `OK`/`KO` par cas, puis selon le banc
  `VERT` / `ROUGE : N echec(s)`, `BANC_SNIFFEUR: OK|ECHEC (...)`, ou `N verifications reussies, N echec(s)`.
- **Bancs Berry** : `berry.exe` ne pose **pas** de code de sortie. Seule la **dernière ligne** compte
  (`BANC_MODBUS: OK|ECHEC`, `BANC_LEDS: OK|ECHEC`, `TEST_DISCOVERY: OK|ECHEC (N tests...)`). Les enveloppes
  `.py` la traduisent en code 0/1 : les préférer quand elles existent.
- **Témoins** : chaque banc contient des cas qui DOIVENT échouer (règle de `tasks/lessons.md`). Un banc
  modifié pour passer au vert sans témoin ne prouve rien.
- **Aucun banc n'ouvre un vrai port COM ni les ports des outils** (7000, 7001, 7100, 7200, 7300, 514) :
  `loop://` et ports tirés au hasard. Ils peuvent tourner pendant que les outils sont ouverts.
- **Pendant un build** : les bancs ne lancent pas PlatformIO, mais le build solidifie `data/fs`. Pour un
  banc Berry pendant un build, passer une **copie complète** de `data/fs` en argument (une copie partielle
  donne `io_error`).
- **Multicast** : ne JAMAIS viser 224.3.0.1:4000 dans un essai (le vrai maître P4 traiterait un faux push).
  Les bancs utilisent un groupe/port de test en TTL 0 : ne pas « corriger » vers la vraie adresse.
- **`P/outils_pc/test_rs485_pc.py` n'est PAS un banc** : c'est l'outil du bus RS485 réel (convertisseur
  CH343, matériel requis). Ne jamais le lancer comme vérification.
- La syntaxe Berry est déjà vérifiée à chaque édition par le hook `verifie_berry_edition` : un banc
  vérifie le **comportement**, pas la syntaxe.

## Fichier modifié → banc à lancer

| Fichier modifié | Banc | Commande |
|---|---|---|
| `data/fs/modbusFonctions.be`, `logFonctions.be`, `globalFonctions.be` | ModBus (Berry) | `python P/berry/banc_test_modbus.py [dossier_sources]` |
| `data/fs/ledsFonctions.be` | LEDs (Berry) | `python P/berry/banc_leds.py [dossier_sources]` |
| `data/fs/controleWeb.be` (`/json`, `/modules`, masquage des clés `mdp*`), `webFonctions.be`, `discoveryFonctions.be::affichePageDiscovery`, `ledsPanelFonctions.be` (`/leds`, `/leds_data`) | accès web (Berry) | `python P/berry/banc_acces_web.py [--sources <dossier>]` (code 0 = vert ; 6 mutants : une garde `check_privileged_access` ou le masquage retirés ; faux `webserver` : ne prouve pas le 401 réel, essais sur carte du plan `acces-web-cartes` A5) |
| `data/fs/diversFonctions.be` (`hiberneDriversInactifs` : veille des drivers inactifs, appelee par `demarrage.prologue()`, LittleFS neuf sans `/json`) | veille des drivers (Berry) | `lib/libesp32/berry/berry.exe P/berry/banc_veille_drivers.be [dossier_sources]` depuis la racine (verdict = dernière ligne `BANC_VEILLE_DRIVERS: OK`) |
| `data/fs/graphiquesFonctions.be`, `historiqueFonctions.be`, `historiqueSeries.be` (séries découvertes, compteurs, route `/graphiques`), `data/sd/js/graphiques.js`, `graphiques_trace.js`, `graphiques_edition.js` (page composable, POST `/graphiques`, graphiques `"moteur": "pages"` de l'atelier : `graphiques_moteur.js`), `data/sd/html/graphiques.html`, `data/sd/css/graphiques.css`, `graphiques.json` du P4 et de la cuve, `data/sd/js/echarts.min.js.gz`, route `/histo?p=direct`, filtre de `data/garage/tasmota32p4-serveur-modbus/controleGarage.be`, bloc `diverses.historique` du persist du P4, bouton Grafana de `data/fs/controleWeb.be` (`boutonGrafana`) | graphiques (Berry + rendu Chrome) | `python P/berry/banc_graphiques.py` (couvre aussi les compositions mixtes et le mode édition des graphiques de l'atelier ; ~2 min 30, ~200 contrôles dont `banc_historique.be` ; `--sans-navigateur` = Berry seul, rendu NON vérifié ; `--garde DOSSIER` garde page et DOM). Copie mutée : `berry.exe P/berry/banc_graphiques.be <sortie> <dossier_sources>` ou `berry.exe P/berry/banc_historique.be <sortie> <dossier_sources>` (copie ENTIÈRE de data/fs) |
| `data/garage/tasmota32p4-serveur-modbus/autoexec.be` et son `_persist.json`, `data/fs/configGlobal.be`, `configDevices.be`, `controleGeneral.be` (dont `surveilleWifi`), `globalFonctions.be` (règles de démarrage, `armeRebootQuotidien`), tout `controleXxx.be` chargé par l'autoexec du P4 | démarrage du P4 (Berry, autoexec ENTIER) | `python P/berry/banc_boot.py [dossier_sources]` (~1,5 s ; 5 cas, un `berry.exe` par cas ; cas 5 = `web_sensor` de `controleGarage.be` sans bloc COUNTER ; `CONNU` = défaut connu non bloquant (`DEFAUTS_CONNUS` en tête du `.be`), `CORRIGE ?` = défaut corrigé, passer son drapeau à `false`) ; copie mutée : copie ENTIÈRE de data/fs en argument |
| `data/fs/demarrage.be` (deroule commun du demarrage, P4.2), l'`autoexec.be` d'une des 6 cartes maintenues (P4, cuve, rideau, cave S3, differentiel, grenier) | equivalence du demarrage (Berry, autoexec ENTIER par carte) | `python P/berry/banc_demarrage.py [--carte <env>] [--sources <copie de data/fs>]` ; carte hors des 6 (generee par l'assistant de persist) : `--dossier <data/...> --env <env> [--cenv <ini>] [--sources <fs>]` (rouge si exception, erreurs ou `return` manquant) (~3 s ; instantane drivers/regles/commandes/crons/minuteries/.bec/globales/erreurs compare a `P/berry/bouchons_berry/demarrage/<env>.txt` ; ecart VOULU : relire le diff puis `--enregistre`) ; pour le P4, lancer AUSSI `banc_boot.py` |
| `data/garage/tasmota32s3-capteurs-cuve-modbus/cuveFonctions.be`, `controleCuve.be` (niveau → mV → hauteur → taux → volume → teinte, `ReglageCuve`/`ReglageAna`, `web_sensor`) | cuve (Berry) | `python P/berry/banc_cuve.py [copie_ENTIERE_du_dossier_de_la_cuve]` (131 contrôles ; `CONNU` = défaut connu non corrigé, liste `DEFAUTS_CONNUS` en tête du `.be` ; bouchons dans `bouchons_berry/cuve/` ; `scale_int` bouchonné par un portage du C du firmware) |
| `P/berry/verifie_berry.py`, `P/berry/charte_logs.py`, `.claude/hooks/verifie_berry_edition.py` | charte des logs + hook (Python) | `python P/berry/test_verifie_berry_charte.py` (~11 s : règles avec témoins, `verifie_berry.py` en vrai, passe sur `data/`, mutants, hook dans un faux dépôt) |
| `data/fs/udpFonctions.be`, `discoveryFonctions.be`, `rangeExtenderFonctions.be` | discovery (Berry) | `lib/libesp32/berry/berry.exe P/berry/test_discovery.be [dossier_sources] [dossier_bouchons]` puis **lire la dernière ligne** |
| `P/build/pre_utilitaires_platformio.py` (`increment_config_holder`) | pré-script (Python, sans PlatformIO) | `python P/build/test_config_holder.py` (fonction extraite par `ast`, faux `env`, faux `user_config_override.h` en dossier temporaire ; `VERT` / code 0) |
| `P/build/pre_utilitaires_platformio.py` (`copy_fs_image`, `remove_backup_data` : copies temporaires du LittleFS) | copie du FS (Python, sans PlatformIO) | `python P/build/test_copie_fs.py` (fonctions extraites par `ast`, faux depot en dossier temporaire ; un puis deux accrochages ; `VERT` / code 0) |
| `P/outils_pc/acces_web.py` | **9 bancs** (commun à toutes les pages) | `test_acces_web.py`, puis `test_annuaire.py`, `test_annuaire_securite.py`, `test_pont_serie_acces.py`, `test_sniffeur_mqtt_acces.py`, `test_syslog_acces.py`, `test_sniffeur_modbus.py`, `test_testeur_udp.py`, et `python P/maintenance/test_synchro_fork_web.py` |
| `P/outils_pc/annuaire_*.py` | annuaire | `PYPIO P/outils_pc/test_annuaire.py`, `test_annuaire_lanceur.py`, `test_annuaire_securite.py` |
| `P/outils_pc/sniffeur_modbus*.py`, `decodeur_modbus.py`, `surveillance_modbus.py`, `emulation_modbus.py`, `debit_modbus.py`, `ecoute_udp.py`, `client_mqtt.py` | sniffeur ModBus | `PYPIO P/outils_pc/test_sniffeur_modbus.py` (tous les groupes, dont un fuzz de 20 000 trames) |
| `P/outils_pc/sniffeur_i2c*.py`, `decodeur_i2c*.py` | sniffeur I2C | `PYPIO P/outils_pc/test_sniffeur_i2c.py` (100 000 lignes incluses, ~15 s), puis la page : `PYPIO P/outils_pc/test_sniffeur_i2c_page_chrome.py` ; firmware `outils_docs/firmware_sniffeur_i2c/src/machine_i2c.h` : `python outils_docs/firmware_sniffeur_i2c/banc/lance_banc.py` |
| `P/outils_pc/sniffeur_mqtt*.py` | sniffeur MQTT | `PYPIO P/outils_pc/test_sniffeur_mqtt_acces.py` |
| `P/outils_pc/syslog_tasmota*.py` | syslog | `PYPIO P/outils_pc/test_syslog_acces.py` |
| `P/outils_pc/pont_serie*.py` | pont série | `PYPIO P/outils_pc/test_pont_serie_acces.py`, et `test_testeur_udp.py` (groupe pont) |
| `P/outils_pc/testeur_udp*.py` | testeur UDP | `PYPIO P/outils_pc/test_testeur_udp.py` (inclut ses 4 sous-groupes `test_testeur_udp_*.py`, non autonomes) |
| `P/maintenance/verifie_references_docs.py`, `P/berry/carte_modules_berry.py`, un document durable (`CLAUDE.md`, `outils_docs/INDEX.md`, `guides_outils/`, `SOLIDIFICATION_BERRY.md`, `PROTOCOLE_MODBUS.md`, skills) | renvois des documents + carte déterministe | `python P/maintenance/test_verifie_references_docs.py` (~1 min ; `--sans-carte` : quelques secondes, sans la double génération de la carte) |
| `P/maintenance/synchro_fork_*.py` | synchro du fork | `python P/maintenance/test_synchro_fork_web.py` ; `--reel` seulement avec l'accord de l'utilisateur |
| `P/outils_pc/build_*.py`, `P/build/cible_build_web.py` | page build (7700) | `PYPIO P/outils_pc/test_build_envs.py`, `test_build_ota_fs.py`, `test_build_progression.py`, `test_build_serie.py`, `test_build_web.py`, `test_build_fichiers.py`, puis les sondes Chrome `test_build_page_chrome.py` et `test_build_page_fichiers_chrome.py` (onglet Fichiers, et arrivée depuis l'atelier : scénario `sonde_atelier`) (`PYTHONIOENCODING=utf-8` si la sortie est redirigée) ; `PYPIO P/build/test_cible_build_web.py` (intermittent : journal de console encore tenu au nettoyage) |
| `P/outils_pc/budget_ram_berry.py`, budgets `puces.*.budget` de `modele_persist.json` | budget de RAM Berry par puce (pages 7800 et 7900, binomes-berry A21) | `PYPIO P/outils_pc/test_budget_ram_berry.py` (témoins : coût neutralisé, table retirée, mesure ignorée), puis les bancs des deux pages ci-dessous. |
| `P/outils_pc/fichiers_berry_*.py`, `P/build/cible_fichiers_berry.py` | page Fichiers Berry par env (7800) | `PYPIO P/outils_pc/test_fichiers_berry_ini.py`, `_etat.py`, `_ecriture.py`, `_creation.py`, `_suppression.py`, `_renommage.py`, `_sauvegarde.py`, `_web.py`, puis la sonde Chrome `test_fichiers_berry_page_chrome.py` (`PYTHONIOENCODING=utf-8`) ; `PYPIO P/build/test_cible_fichiers_berry.py`. Copies temporaires : jamais le vrai dépôt ; sauvegardes sous `OUTILS_TASMOTA_DOSSIER` temporaire, jamais le vrai `%LOCALAPPDATA%` |
| `P/outils_pc/assistant_persist_*.py`, `P/build/cible_assistant_persist.py` | page Assistant persist (7900) | `PYPIO P/outils_pc/test_assistant_persist_modele.py`, `_parc.py`, `_elements.py`, `_generation.py`, `_creation.py`, `_fidelite.py`, `_texte.py`, `_delta.py`, `_modification.py` (lent : plusieurs minutes, rejeu du parc), `_web.py`, puis la sonde Chrome `test_assistant_persist_page_chrome.py` (`PYTHONIOENCODING=utf-8`) ; `PYPIO P/build/test_cible_assistant_persist.py`. Dépôt d'essai temporaire, sauvegardes sous `OUTILS_TASMOTA_DOSSIER` temporaire |
| `P/outils_pc/atelier_graphiques_*.py`, `P/build/cible_atelier_graphiques.py` | page Atelier des graphiques (7950) | `PYPIO P/outils_pc/test_atelier_graphiques_description.py`, `_series.py`, `_conseil.py`, `_ecriture.py`, `_graphiques.py` (destination « Graphiques », composition de la carte), `_televerse.py` (liste et URL du bouton « Téléverser »), `_web.py`, puis la sonde Chrome `test_atelier_graphiques_page_chrome.py` (menu Page, composition carte/dépôt, bouton Téléverser) (`PYTHONIOENCODING=utf-8`) ; `PYPIO P/build/test_cible_atelier_graphiques.py`. Dépôt d'essai temporaire pour l'écriture |
| `data/fs/energieFonctions.be`, `data/sd/{html,css,js}/energie.*` (page `/energie` du différentiel, routes `f=description`/`f=mois`/`f=direct`) | page Énergie (Berry + Chrome + node) | `python P/berry/banc_energie.py` (page d'avant, rendu Chrome), `python P/berry/banc_energie_routes.py` (routes de lecture, Berry + mutants), `python P/berry/banc_energie_description.py` (page pilotée par sa description, rendu Chrome), `bun P/outils_pc/test_energie_rendu.mjs` (ou `node` ; validation JS = Python sur `cas_energie.json`). Les bancs Chrome : jamais pendant un build (garde de build de la règle « Sonde Chrome ») |
| `P/outils_pc/atelier_energie_description.py`, `cas_energie.json`, `atelier_graphiques_energie.py`, `atelier_graphiques_page_energie.py` (destination « Énergie » de l'atelier) | atelier, destination Énergie | `PYPIO P/outils_pc/test_atelier_energie_description.py`, `test_atelier_graphiques_energie.py`, puis la sonde Chrome `test_atelier_energie_page_chrome.py` (`PYTHONIOENCODING=utf-8`, ~1 min, jamais pendant un build ; `--mutant absent\|archive\|mobile\|vol` doit sortir ROUGE) ; avec `energie.js`/`cas_energie.json` modifiés, lancer aussi `bun P/outils_pc/test_energie_rendu.mjs` |
| `data/fs/pagesGraphiques*.be`, `data/sd/js/pages_graphiques*.js`, `data/sd/{html,css}/pages_graphiques.*` | moteur des pages de graphiques (carte) | `python P/berry/banc_pages_graphiques.py` (Berry ; valide `berry/bouchons_berry/pages_graphiques/cas_description.json`, qui doit donner le même verdict que `atelier_graphiques_description.py`), `node P/outils_pc/test_pages_graphiques.mjs`, `PYPIO P/outils_pc/test_pages_graphiques_chrome.py` |
| `data/fs/vrFonctions.be`, `vrReglage.be`, `data/fs/controleVoletRoulants.be` (volets, inclinaison MPU6050, mode réglage des durées) | volets (Berry) | `python P/berry/banc_reglage_volets.py [dossier_sources]` (mode réglage : déroulé, annulation, délai, bouton unique, porte en chronomètre ; code 0 = vert) et `python P/berry/banc_inclinaison.py [dossier_sources]` (`vrFonctions.be`) ; puis `python P/berry/banc_demarrage.py` (modules solidifiés sur les envs à façade) |
| `data/cave/<carte>/controleHumidite.be` (page `/humidite`, `ReglageHumidite`), `controlePompeVideCave.be` (identique sur les deux cartes de la cave) ; `data/garage/<portail>/controlePortail.be` ; `data/bureau/tasmota32s3-serveur-debits-pac/controleDebits.be`, `debitsFonctions.be`, `equilibragePage.be`, `debitsSimulation.be` (simulation des débits, A2b), `debitsWifi.be` (retour sur le point d'accès du 7B, MAISON en secours) ; `debitsVue.be` (vue A de la page d'accueil, identique dans les dossiers de l'acquisition et de l'écran 7B) ; `data/bureau/tasmota32s3-ecran-debits-pac/memo*.be`, `memo.html`, `memo.js` (mémo d'équilibrage du 7B, page `/equilibrage`) | binômes de carte (Berry) | `python P/berry/banc_humidite.py` (les 2 cartes de la cave, mutants), `python P/berry/banc_pompe_cave.py`, `python P/berry/banc_portail_facade.py [--sources <dossier>]`, `python P/berry/banc_debits.py`, `python P/berry/banc_debits_simulation.py`, `python P/berry/banc_debits_wifi.py` (mutants), `python P/berry/banc_debits_vue.py` (identité des deux copies, mutants ; avec `banc_debits.py` et `banc_ecran_debits.py`), `python P/berry/banc_memo.py` (mémo du 7B : moteur et page, mutants ; avec `banc_ecran_debits.py`), `python P/berry/banc_dalle_memo.py` (pages 4 et 7 de la dalle dans `ecranHaspmota.be`, mutants) ; chacun contrôle aussi la cible de log déclarée (`logFonctions.declare`) |
| `data/fs/vrPages.be`, `data/sd/js/volets.js`, `data/sd/{html,css,js}/reglageVolets.*` (façade de l'accueil, page `/volets`) | volets (node + Chrome) | `node P/outils_pc/test_volets.mjs [--js FICHIER]` (fonctions pures de `volets.js`), puis `PYPIO P/outils_pc/test_volets_chrome.py` (dessin, ~20 s) et `PYPIO P/outils_pc/test_reglage_volets_chrome.py` (page de réglage, ~60 s) ; jamais pendant un build, Chrome arrêté en fin de sonde |
| `data/garage/tasmota32p4-serveur-modbus/voletsInterieur.js` et la clé `facade.interieur` de `vrPages.be` (vue intérieure du garage sur l'accueil du P4) | volets (Berry + node + Chrome) | `python P/berry/banc_garage_interieur.py` (vrPages sur le vrai persist du P4, 9 mutants ; code 0 = vert), `node P/outils_pc/test_volets_interieur.mjs [--js FICHIER]` (fonctions pures), puis `PYPIO P/outils_pc/test_volets_interieur_chrome.py [--js-interieur FICHIER]` (bascule, clics, garde `OFF`, ~20 s) ; relancer aussi `test_volets.mjs` si `volets.js` change ; jamais pendant un build, Chrome arrêté en fin de sonde |

Non autonomes (pas de `__main__`, ne pas lancer seuls) : `test_sniffeur_modbus_acces.py` (appelé par
`test_sniffeur_modbus.py`) et les 4 `test_testeur_udp_{acces,grille,muette,pont}.py`.

## Ce qui n'a pas de banc

- Berry : tous les autres `data/fs/*.be`. Seule la syntaxe est vérifiée (hook). Le dire à l'utilisateur
  plutôt que d'annoncer « testé ».
- Pages et aides HTML/JS des outils (`*_web.py`, `*_aide.py`, `*_panneaux.py`, `annuaire_page.py`,
  `testeur_udp_grille_web.py`) : aucun banc n'exécute leur JavaScript. Une page se vérifie dans un vrai
  navigateur (Chrome headless + sonde, ou DevTools pour les pages à flux SSE : voir `tasks/lessons.md`,
  2026-10-16 et 2026-10-17).
- `synchronise_fork_tasmota.py` / `synchronise_upstream_tasmota.py` : seulement par `--dry-run`
  (ou `test_synchro_fork_web.py --reel`, qui les lance en `--dry-run` ; il accède au réseau).
- `corrige_reglages_vscode.py` : se prouve lui-même par `--verifier`.

## Limites à rappeler en rendant un résultat

- `--reel` (synchro du fork) : vrais scripts en `--dry-run`, mais `git fetch upstream` et appels GitHub.
- Un banc vert ne remplace pas l'essai sur carte : les bancs Berry n'ont ni timing réel, ni bus RS485,
  ni ruban, ni bouton ; `test_discovery` n'émet aucun UDP réel.
