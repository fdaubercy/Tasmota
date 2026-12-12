---
chantier: debits-pac-deux-cartes
titre: Débits de la PAC sur deux cartes, acquisition esclave et écran 7B maître, liaison RS485 et push UDP
objectif: Mettre en service les 6 débits de la nourrice sur deux ESP32-S3 (acquisition esclave id 1, écran Waveshare 7B maître id 0, reliés par RS485 et push UDP), puis poser et étalonner les capteurs
statut: actif
cree: 2026-11-28
maj: 2026-12-12
famille: debits-energie
liens: debitmetres-chauffage, debits-deux-cartes, atelier-ecrans, historique-debits, equilibrage-par-la-carte, ecran-cave-vues-commandes, envs-grenier-rdc-sonoff-cave
spec: 2026-11-09-debits-deux-cartes-design.md, 2026-11-29-debits-vue-a-design.md, 2026-11-30-memo-equilibrage-design.md
---
# Débits de la PAC sur deux cartes

## Contexte
**Fusion du 2026-11-28** (demande de l'utilisateur). Ce plan remplace deux plans, clos le même jour :
- `tasks/plans/debitmetres-chauffage.md` (conversation « ESP32s3 acquisition debits ») : mesure des 6 débits, une carte ;
- `tasks/plans/debits-deux-cartes.md` (conversation « 2 ESP32-S3 Affichage + mesure ») : passage à deux cartes.

Depuis le 2026-11-09, le second plan réalisait l'action A8 du premier, et le premier attendait sa clôture pour reprendre
ses essais sur carte. Les deux plans suivaient donc le même matériel et les mêmes essais, et certaines étapes
existaient en double. Ce plan reprend toutes les étapes encore ouvertes ; les preuves des étapes faites restent dans
les deux plans clos.

Référence : conception `docs/superpowers/specs/2026-11-09-debits-deux-cartes-design.md` (décisions § 2, protocole § 5,
persists § 7) ; analyse `outils_docs/historique/ANALYSE_DEBITMETRES_CHAUFFAGE_2026-11-08.md` (§ 6 ter limites,
§ 7 quinquies liaisons) ; mode d'emploi `outils_docs/reference_berry/DEBITS_PAC.md` ; fiche du 7B
`outils_docs/Schémas de branchement - Attribution des PINS des modules/bureau/tasmota32s3-ecran-debits-pac/WAVESHARE_ESP32-S3-Touch-LCD-7B.md`.

### Ce qui est acquis (code écrit, bancs verts, rien d'essayé sur carte)
- **Acquisition** `tasmota32s3-bureau-serveur-debits-pac` (`data/bureau/tasmota32s3-serveur-debits-pac`), carte Waveshare
  ESP32-S3-ETH-8DI-8RO depuis le 2026-11-29 (A1) : 2 `FlowRateMeter` (GPIO 4-5) + 4 `Counter` (GPIO 6 à 9, entrées DI1 à DI6), débit calculé en Berry sur une fenêtre de 10 s, « < 1 » sous 1 L/min,
  capteur muet après 10 min, `ReglageDebits`, bloc `DEBITS` du JSON SENSOR ; 7 registres 4704 à 4710 (débits en
  centièmes de L/min + mot d'états, bit 12 toujours à 1) et push UDP à chaque fin de fenêtre ; esclave ModBus id 1,
  Range Extender ON id 1 derrière l'écran, `timerRebootSansWifi` 0, sans écran ni LVGL. Preuves : A3 à A5 de
  `debitmetres-chauffage`, A1 et A3 de `debits-deux-cartes`.
- **Code ModBus partagé** : lecture groupée de l'esclave (`modbusFonctions.be::modbusFonctions_sertGroupe`), lecture
  groupée et éclatement chez le maître (`modBus_TasmotaSlaveModBus.be::demandeGroupee`, `::eclateGroupe`),
  `ReglageModbus lectureGroupee|periodeReleve` ; garage inchangé sans les clés neuves. `banc_test_modbus.py` 386 PASS.
  Preuves : A1, A2 et A5 de `debits-deux-cartes`.
- **Écran** `tasmota32s3-bureau-ecran-debits-pac` (`data/bureau/tasmota32s3-ecran-debits-pac`, 192.168.0.51) sur le
  Waveshare ESP32-S3-Touch-LCD-7B acheté le 2026-11-10 : RS485 intégré (RX 16 / TX 15), maître ModBus et Range
  Extender id 0 (point d'accès `SERVEUR-DEBITS-PAC-GATEWAY` + NAPT), relevé groupé toutes les 10 s, pilote de
  l'expandeur dans `preinit.be`, veille et luminosité (`ecranFonctions`, solidifié dans `berry_commun.ecran`), pages A
  et D + Réglages en HASPmota, `ecranLvgl.be` généré par l'atelier des écrans, choix de l'interface à la compilation
  (`custom_interface_ecran`), polices Roboto Condensed TTF sous `/sd/polices`. Preuves : A4 et A8 de `debits-deux-cartes`.

### Décisions des 2026-11-28 et 2026-11-29 (évaluation demandée par l'utilisateur)
**Maître = l'écran (id 0) pour les trois rôles, acquisition = esclave id 1** : conception du 2026-11-09 confirmée
deux fois, la seconde après le choix de la Waveshare (antenne Wi-Fi externe et Ethernet, que le 7B n'a pas).
- Les trois rôles ne se séparent pas (rappel de l'utilisateur du 2026-11-29, vérifié dans le code) : id 0 = maître
  partout. `controleRangeExtender.be::init` recopie l'id du Range Extender dans l'id ModBus et l'id UDP,
  `controleModbus.be` aligne l'id UDP sur l'id ModBus, et `udpFonctions.be` (réponse à `ImAlive`, heure, `ipMaitre`)
  et `discoveryFonctions.be` (fiche, port 8080 + id − 1) lisent `udp.id == 0` comme rôle maître. Le maître va à la box
  et porte le point d'accès.
- Écran maître : les données suivent le sens ModBus (l'esclave produit, le maître relit) ; tout est écrit et testé.
  Limite acceptée : quand l'écran redémarre (OTA, plantage LVGL), l'acquisition perd le Wi-Fi le temps du redémarrage ;
  elle continue de compter et le relevé RS485 reprend seul, mais sa page d'équilibrage et son MQTT sont coupés
  pendant ce temps. Elle est aussi derrière le NAPT (pièges connus : multicast muet vers le PC, MqttLog). L'antenne
  externe et l'Ethernet de la Waveshare ne servent pas ; le lien avec la box passe par l'antenne intégrée du 7B.
- Acquisition maître, écartée pour son coût : le ModBus du dépôt ne fait pas passer de valeurs du maître vers un
  esclave (l'esclave n'accepte en écriture que relais et LED). La cave, où un 7B est esclave d'une Waveshare 8DI-8RO,
  affiche par MQTT (`data/cave/tasmota32s3-ecran/controleEcranCave.be`, conception
  `docs/superpowers/specs/2026-11-12-ecran-cave-vues-commandes-design.md`) : ce serait le modèle, avec le broker du Pi
  requis, et la lecture groupée et le push des débits ne serviraient plus.
- Critère de retour sur cette décision : essai de stabilité du 7B avec point d'accès + NAPT + LVGL (A4).

**Liaison = RS485 + push UDP** (câble et sans-fil sont possibles à la nourrice) :
- RS485 : le relevé du maître fait foi, sans dépendre du Wi-Fi ; push UDP par le point d'accès de l'écran : écran à
  jour 2 s au plus après la fin d'une fenêtre. Les deux voies remplissent les mêmes entrées.
- Sans câble à la pose : relevé et push par l'UDP du point d'accès ; la voie de commande de l'esclave passe en UDP
  (une seule voie par esclave, `modbusFonctions.be::voieDe`, aucune bascule automatique), voir A5.
- MQTT écarté comme liaison entre les cartes : il dépend du broker du Pi et de la box, il faudrait écrire un
  abonnement Berry côté écran, et MqttLog a déjà fait planter des esclaves derrière le NAPT. Il reste la voie de
  publication vers le Pi.
- TasMesh impossible entre deux ESP32 : un ESP32 n'y est que broker (`xdrv_57_1_tasmesh_support.ino`,
  `MESHstartNode` sous `#ifdef ESP8266`), un nœud coupe Wi-Fi et serveur web, et la charge utile ne relaie que MQTT
  (plan `tasmesh-evolution-amont`, correction n° 1).
- 6 Wemos à la place de l'acquisition : écarté le 2026-11-28 (conversation « Wemos pour débitmètres ») : pas de Berry
  sur ESP8266, donc ni esclave ModBus, ni push, ni historique ; le gain est de quelques euros.

### À surveiller (repris de `debits-deux-cartes`)
1. Maître à jour face à un esclave d'avant la modification : réponse `[v, 0, 0, …]` → « inconnu », jamais « 0 L/min »
   (bit 12) ; flasher l'acquisition AVANT l'écran (A3).
2. Fenêtre changée par `ReglageDebits` sur l'acquisition sans la recopier sur l'écran (`ReglageEcranDebits fenetre`)
   → « inconnu » entre deux mesures, message `ECRAN_DEBITS: fenetre ?` dans le journal du maître.
3. Push en double ou en retard → ignoré par `accepteSeq`, pas de recul de la valeur affichée.
4. Redémarrage de l'écran → l'acquisition se reconnecte seule, sans redémarrer, compte sans trou (A5).

Contraintes : compilations et FS par la page Build (:7700) seulement ; `data/fs/*.be` et `user_config_override.h` :
demander avant toute modification hors de ce que la conception nomme ; logs selon la charte du `CLAUDE.md`.

## A1 — Matériel de l'acquisition, à réception
Carte retenue le 2026-11-29 : **Waveshare ESP32-S3-ETH-8DI-8RO** (version sans PoE ; voie A du classeur
`outils_docs/materiel/MODULES_CONSEILLES.xlsx`). Lu sur le wiki Waveshare (https://www.waveshare.com/wiki/ESP32-S3-ETH-8DI-8RO)
le 2026-11-29 : DI1 à DI8 = GPIO 4 à 11, optocouplées, 5-36 V, entrée active ou passive (NPN ou PNP) ; RS485 isolé
TX GPIO17 / RX GPIO18, sens automatique, 120 Ω par cavalier ; W5500 MOSI 13, MISO 14, SCLK 15, CS 16, INT 12 ; I2C SDA 42 /
SCL 41 (TCA9554 0x20 pour les 8 relais, horloge PCF85063, INT 40) ; WS2812 GPIO38, buzzer 46, carte TF 45/47/48 ;
alimentation 7-36 V ou USB-C 5 V ; module WROOM-1U-N16R8 d'après la page produit (non lu mot pour mot). Non donnés :
référence de l'optocoupleur, courant d'entrée, fréquence maximale, câblage du commun, sortie 5 V pour les capteurs.
Conséquences : l'adaptation BAT85 + rappel 3,3 V du plan d'origine est sans objet (les optocoupleurs la remplacent) ;
ni l'Ethernet ni l'antenne externe ne servent au lien avec la box (écran maître de tout, décision du 2026-11-29) ; les
relais restent inutilisés.
- [x] Platine de l'acquisition choisie — preuve : réponse de l'utilisateur du 2026-11-29 (« ESP32-S3-ETH-8DI-8RO », après « la platine d'acquisition choisie est une carte Waveshare ») ; écran gardé maître malgré l'Ethernet de la carte (même réponse)
- [x] Persist de l'acquisition aligné sur la Waveshare (accord de l'utilisateur avant écriture) : `compteur3`/`compteur4` de GPIO 15/16 (W5500) vers 8/9 (DI5, DI6) ; I2C de SDA 9 / SCL 8 vers SDA 42 / SCL 41 ; RS485 de RX 17 / TX 18 vers RX 18 / TX 17 ; `ledLink` OFF et WS2812 de la carte en voyant d'état (`ledRGB` ON sur GPIO38, choix de l'utilisateur), donc `${berry_commun.leds}` passé des exclusions à `custom_berry_solidify` du cenv et `ledsFonctions` + `demarrage.leds()` dans l'autoexec, comme le grenier du RDC — preuve : (2026-11-29) accord de l'utilisateur ; `git diff --numstat` du persist : 9 lignes changées, relues par `garde_lecture.py --lire --lignes` ; `banc_debits.py` VERT ; `banc_demarrage.py --carte tasmota32s3-bureau-serveur-debits-pac` ROUGE avant (seul écart : driver `CONTROLE_LEDS` en plus), référence réenregistrée sur une copie de `data/fs` du commit 05eab509d, puis VERT sur la copie et sur le `data/fs` de travail ; `test_assistant_persist_generation.py` : écarts `pinsI2C#.pin` et `ledRGB.pin` de l'acquisition ajoutés aux tolérances des cartes Waveshare 8DI-8RO (`DEBITS_`) et disparus ; il reste ROUGE sur `rejeu_parc` (15 cartes) et `autoexec_cuve`, à l'identique sur 05eab509d (worktree temporaire) : rouge préexistant, d'autres sessions, non traité ici ; puis `led1` (GPIO39, aucune LED documentée sur la carte) passé à OFF à la demande de l'utilisateur : 10 lignes changées au total, `banc_demarrage` et `banc_debits` VERT, écarts de l'acquisition au rejeu inchangés
- [x] Classeurs de brochage de l'acquisition (`outils_docs/Schémas de branchement - Attribution des PINS des modules/bureau/tasmota32s3-serveur-debits-pac/`) et `modules_conseilles/besoins_envs.json::carte_actuelle` mis à jour pour la Waveshare — preuve : (2026-11-29, demande de l'utilisateur) classeur régénéré par `outils_pc/genere_brochage_horizontal.py data/bureau/tasmota32s3-serveur-debits-pac <xlsx> waveshare-s3-eth-8di-8ro <photo de la cave>` (l'ancien, celui du DevKitC-1, reste dans git au commit 324ecf882), textes relus (DI1 à DI6 = débits 1 à 6, DI7-DI8 libres, RS485 Tx/Rx, WS2812 38, I2C 41/42) et rendu vu en image (cases face aux vis) ; générateur complété des GPIO câblés de la carte (W5500 12 à 16, horloge 40) ; `test_genere_brochage.py` VERT ; `besoins_envs.json` : carte, statut, rôle (relevé, push, commandes), entrées DI1 à DI8, bus RS485 18/17, Ethernet câblé non utilisé, WS2812, I2C 42/41, incertitudes, JSON valide ; classeur de l'affichage 7B inchangé (rien n'y bouge)
- [ ] Raccordement des YF-B2 aux entrées optocouplées : alimentation des capteurs (5-15 V ; une alimentation 12 V commune avec la carte, 7-36 V, est à confirmer), mode NPN (passif) ou actif, câblage du commun ; schéma de la carte ou notice lus, sinon essai sur une voie ; signal vu par l'ESP32 (sens inversé ou non) noté. Lu le 2026-11-29 sur l'image « digital input connection » de la page produit (https://www.waveshare.com/img/devkit/accBoard/ESP32-S3-ETH-8DI-8RO/ESP32-S3-ETH-8DI-8RO-details-9.jpg ; le wiki n'en dit rien) : bornier COM, DGND, DI1 à DI8 ; contact sec = contact entre DIx et DGND, COM libre ; contact humide = source 5-36 V entre COM et le commun des contacts, polarité au choix (« or »), DGND libre, et Waveshare range le « NPN proximity sensor » dans ce cas. Câblage retenu pour les YF-B2 (sortie NPN avec rappel interne) : une alimentation 12 V, + vers le + de la carte, les fils rouges et COM ; − vers le − de la carte et les fils noirs ; fil jaune de la voie n vers DIn (DI1 à DI6) ; DGND libre. Reste inconnu : courant d'entrée (le capteur en accepte 10 mA, analyse du 2026-11-08), fréquence maximale (A2)
- [ ] Facteur K confirmé (référence lue sur l'étiquette du capteur ; volume connu passé dans un capteur : impulsions / litres × 60)
- [ ] PAC Daikin Altherma haute température, première génération : module `EKHBRD011/014/016` `AAV1` ou `AAY1` et ballon `EKHTS`, d'après les photos de la documentation du 2026-11-29 ; reste à lire sur la plaque la puissance et la phase, puis le débit minimal de la notice et ΔT réglé ; plage du capteur reconfirmée (part de chaque radiateur × débit minimal ≥ 1 L/min), guide `outils_docs/chauffage/EQUILIBRAGE_CHAUFFAGE_NOURRICE.md` § 2.1 bis et ter

## A2 — Essai de charge sur banc (acquisition seule, avant l'achat des 5 autres capteurs)
- [ ] Générateur : second ESP32 en `PwmFrequency` sur 6 sorties câblées aux entrées de l'acquisition (script prêt : `outils_pc/essai_charge_debits.py`). Entrées optocouplées 5-36 V : une sortie 3,3 V ne les attaque pas directement, il faut un transistor NPN par voie (mode passif) ou le montage retenu en A1
- [ ] Fréquence maximale des entrées optocouplées mesurée (non donnée par Waveshare) : aucune impulsion perdue à 1 000 Hz par voie
- [ ] Paliers 11, 55, 275 Hz (1, 5 et 25 L/min), puis 1 000 et 2 000 Hz par voie : impulsions comptées contre envoyées (écart < 0,5 %)
- [ ] Voies 1-2 (`FlowRateMeter`, période lissée par le pilote) contre voies 3-6 (`Counter`, moyenne sur la fenêtre Berry) à la même fréquence : écart < 1 % en débit stable, puis en débit haché (marche 2 s, arrêt 2 s) ; `CounterDebounce` lu (0 attendu, sinon sous la période de 25 L/min, 3,6 ms)
- [ ] Résultats reportés au § 6 ter de l'analyse (estimation remplacée par la mesure)

## A2b — Fausses mesures dans l'acquisition (essais sans capteur)
Demande de l'utilisateur du 2026-11-29 : tester la chaîne acquisition → push UDP → écran sans débitmètre ni générateur.
- [x] Commande Berry personnalisée `ReglageDebits simulation <voie|tous> <L/min|rampe|arret|muet|off>` (sous-commande de la commande de la carte, `tasmota.add_cmd`, lancée depuis la console, la page web ou MQTT) dans `debitsFonctions.be` : comptages fictifs par voie à la place des compteurs (débit fixe en L/min, rampe, arrêt, voie muette), `off` pour revenir au réel ; jamais écrite au persist (un redémarrage rend les vraies mesures) ; mode signalé dans le JSON et sur l'écran pour ne jamais confondre avec une vraie mesure (bit 13 du mot d'états, conception en A6b) — preuve : (2026-11-29) module à part `debitsSimulation.be` (dossier de l'acquisition, compilé par l'autoexec : `debitsFonctions.be` à 496 lignes) ; profils L/min, rampe (0 à 12 L/min, +1 par fenêtre, voies décalées de 2), arret, muet (série à 0 reculée), absent, off ; entrées BRUTES remplacées (compteurs, Rate) puis calcul réel ; à chaque changement : relevé repris sur les vrais compteurs, débits effacés, push immédiat ; bit 13 du mot d'états, JSON à `null` + `"Simulation":true`, aucune sauvegarde
- [x] Banc `banc_debits.py` : chaque profil vérifié, avec témoins ; mode absent après redémarrage — preuve : (2026-11-29) nouveau banc `banc_debits_simulation.py` VERT (30 vérifications : chaque profil, coutures d'entrée et de sortie, fenêtre partielle, refus, module rechargé sans voie simulée, aucune sauvegarde ; 20 mutants rouges) ; `banc_debits.py` VERT (138 vérifications, bouton `dbSimu` du driver) ; `banc_debits_vue.py` VERT (bandeau, bouton, 3 mutants)
- [x] Bouton et bandeau (demande de l'utilisateur du 2026-11-29, choix : bascule rampe / arrêt, icône MDI `test-tube`, Apache 2.0) : bouton « Simuler les débits » / « Arrêter la simulation » sur la page Réglages du 7B (`ReglageEcranDebits simulation`, relayé à l'acquisition par HTTP à l'IP apprise par ModBus) et sur les deux pages web (`dbSimu=rampe|off`, cible portée par le bouton : un double appui ne s'annule pas) ; bandeau orange à éprouvette dans l'en-tête du 7B (mini-police `mdi-eprouvette.ttf`, glyphe remappé en U+E668) et en tête de la vue A des deux pages ; pendant la simulation, D1 à D6 et Total à `null` dans le JSON (historique de l'acquisition et Pi non pollués), `"Simulation":true` — preuve : (2026-11-29) `banc_ecran_debits.py` VERT (182 vérifications, 19 mutants de la simulation rouges : bit 13, bandeau opaque, icône, bouton orange, règle `hasp#p3b52#event`, envoi différé, cible inversée ou quelconque, IP inconnue, code HTTP, esclave du bloc) ; module `ecranDebitsSimulation.be` (7B) ; `ecran.json` puis `pages.jsonl` et `ecranLvgl.be` régénérés par l'atelier (témoin : 0 fichier changé) ; `mdi-eprouvette.ttf` 1 120 octets (aperçu PIL de l'icône), catalogue régénéré, `--verifier` à jour, `test_atelier_ecrans_catalogue.py` VERT ; `banc_demarrage.py` : références des deux cartes réenregistrées, écart relu (1 `.bec` par carte, règle `hasp#p3b52#event`, globales des deux modules, rien de retiré), variante LVGL VERT (0 erreur) ; `verifie_berry.py` : 12 fichiers, 0 erreur, 0 avertissement de charte. Rendu sur la dalle à voir à l'essai
- [x] Essai sur les deux cartes : chaque profil vu sur l'écran (valeurs, « arrêt », « inconnu » pour la voie muette), puis `off` — preuve : (2026-11-30, 05:14 à 05:20) FS des deux cartes par la page Build (acquisition jointe par `192.168.0.51:8080`, 10 668 Ko libres ; 7B 11 008 Ko libres) ; `ReglageEcranDebits simulation` sans argument (commande du bouton de la dalle) : syslog « SIMULATION: « rampe » demande a l'acquisition (192.168.4.2) » puis « SIMULATION_DEBITS: toutes les voies : rampe » ; mot d'états du 7B 12 288 (bits 12 et 13) ; dalle capturée (`lv.screenshot`) : bandeau orange à éprouvette « SIMULATION · relevé il y a 3 s », rampe 12, 1, 3, 5, 7, 9 L/min, bouton orange « Arrêter la simulation » en page 3 ; profils voie par voie : 4,5 L/min, `muet` (« muet » en rouge, journal `CAPTEUR_MUET_ERREUR ... (simulation)`), `absent` (« -,-- » grisé), `ARRET` (« arrêt »), total « (partiel) » ; JSON de l'acquisition `D1` à `D6` et `Total` à `null` avec `"Simulation":true` ; arrêt par le bouton web du 7B (`dbSimu=off`, relayé), puis bouton web de l'acquisition (rampe puis off) ; après l'arrêt : bit 13 effacé (A7 4096), débits réels revenus, bandeau disparu, bouton « Simuler les débits ». Captures dans `.superpowers/sdd/debits-pac-deux-cartes/essai_a2b/` (brouillon non suivi). Historique : celui de l'acquisition reçoit `null` ; le 7B n'en a pas sur carte (`/histo` répond 404) ; la courbe de 30 min de la dalle (en RAM, jamais sauvée) montre la rampe, sous le bandeau. Écart : le SENSOR MQTT du 7B publie A1 à A6 fictifs (voir « Améliorations restantes »)

## A3 — Compilation et premier flash des deux cartes
- [x] `banc_demarrage.py` des deux variantes d'interface de l'écran (`custom_interface_ecran` = haspmota et lvgl), `ecranHaspmota.be` et `ecranLvgl.be` existant tous deux — preuve : (2026-11-29) haspmota = `banc_demarrage.py --carte tasmota32s3-bureau-ecran-debits-pac` VERT contre sa référence (`/ecranHaspmota.bec` compilé) ; lvgl = `--dossier data/bureau/tasmota32s3-ecran-debits-pac --env tasmota32s3-bureau-ecran-debits-pac --cenv <copie du cenv, option à lvgl>` VERT, `/ecranLvgl.bec` compilé, 0 erreur, 0 exception ; témoin rouge : sans aucune interface sur le FS → `ECRAN_ERREUR: aucune interface d'ecran sur le FS`, ROUGE. Le banc retire lui-même les fichiers de l'interface non choisie (`preparation_boot.be::autresInterfaces`) : une variante s'essaie par le cenv, pas en retirant des fichiers à la main
- [x] Compilation des deux envs par la page Build, SUCCESS lu en fin de journal, flash de l'acquisition < 80 % ; `ecranFonctions` solidifié vu dans le firmware de l'écran — preuve : (2026-11-29) page Build, après les commits b543ddc30 et f75b57ea4 : `tasmota32s3-bureau-serveur-debits-pac SUCCESS 01:44:02`, Flash 74,3 % (2 970 855 / 3 997 696 octets), `ledsFonctions` et `controleLeds` solidifiés ; `tasmota32s3-bureau-ecran-debits-pac SUCCESS 01:40:49`, Flash 91,5 % (3 655 975 octets), « Will solidify ecranFonctions.be » au journal
- [x] Avant le premier flash de l'écran (demande de l'utilisateur du 2026-11-29) : programme d'usine sauvegardé (16 Mo lus par esptool sur l'USB-C « UART1 », lecture vérifiée par la puce), rangé dans `outils_docs/sauvegardes_cartes/` (ignoré par git) ; réglage de luminosité cherché dans ce programme (textes du binaire) — preuve : (2026-11-29) `outils_docs/sauvegardes_cartes/tasmota32s3-ecran-debits-pac/usine_7B_2026-11-29.bin`, 16 777 216 octets, sha256 d7bf42cd28e659fd9c8444b86e4893a66a71c59bcbc93375e15b4cde7d236baa, `verify-flash` « Verification successful (digest matched) » ; partitions nvs, phy_init, factory 8 Mo ; application `14_lvgl_ui` du 9 mai 2025 (IDF 5.4) ; textes « Sliding to change brightness », `DEV_SET_PWM` ; COM7, SW1 dans la position trouvée par essai, `PYTHONIOENCODING=utf-8`. Restauration : `esptool --chip esp32s3 --port COM7 write-flash 0 <fichier>`
- [x] Acquisition flashée en premier (USB, « Effacer puis téléverser »), puis l'écran — preuve : (2026-11-29) ordre inversé : l'écran flashé d'abord (essais de A4), l'acquisition ensuite, sur la carte du grenier RDC réutilisée (COM6, MAC 44:B1:76:A8:4E:38, ordre de l'utilisateur « flashe la quand meme ») ; page Build `erase_upload` `tasmota32s3-bureau-serveur-debits-pac SUCCESS 00:33:25`, « Hash of data verified » sur les 6 zones, système de fichiers compris ; console USB à 18 h 22 : `Status 1` BootCount 1, démarrée à 18 h 19 ; `Status 5` IP 192.168.4.2, passerelle 192.168.4.1 (point d'accès du 7B), hôte SERVEUR-DEBITS-PAC ; `Status 4` tas 207 Ko, PSRAM libre 5 106 Ko ; `ReglageDebits` répond (fenêtre 10, K 11 sur les 6 voies, débits 0) ; `tasmota._drivers` = les 11 drivers de la référence de `banc_demarrage` (CONTROLE_Debits, _MODBUS, _UDP ×2, _LEDS, _RANGE_EXTENDER, _DISCOVERY, _GENERAL, _WEB, HISTORIQUE_WEB, QRCODE_PAGE) et `tasmota._ccmd` = ses 8 commandes

## A4 — Écran 7B sur la carte
- [x] Image, couleurs, tactile, rétroéclairage ; adresse 0x5D du GT911 ; sens du PWM de luminosité (registre 0x05 de l'expandeur, `ReglageEcranDebits pwmInverse OFF` si l'écran s'assombrit quand la luminosité monte). Acquis le 2026-11-29 (essais sur la dalle, à 14 h) : PWM haut = sombre (`pwmInverse` ON juste), EXIO2 éteint, GT911 en 0x5D après `Restart 1` ; une écriture du registre 0x03 annule le PWM, d'où `ecranFonctions::lumiere` corrigé (sorties d'abord, PWM en dernier, 100 % = 0), banc `banc_ecran_debits.py` VERT avec 3 témoins ; CH32 bloqué deux fois, débloqué par coupure d'alimentation (fiche du 7B § 3). Après le flash du 2026-11-29 (page Build SUCCESS) : `ReglageEcranDebits luminosite 30` puis `100` vus deux fois sur la dalle. Scintillement à 17,5 Hz (16 MHz, marges de la démo) : marges réduites essayées (`:V,1,16,4,16,1,3,2,13,1`, 24,4 Hz), écran noir puis image décalée au bout de quelques minutes, abandonnées ; marges de la démo gardées, léger scintillement jugé tolérable par l'utilisateur (2026-11-29). Couleurs justes (utilisateur, 2026-11-29) ; boutons 4 et 5 de la barre jamais surlignés : `ecranHaspmota::affiche` corrigé (tous les boutons de `NAV`), banc VERT (160 vérifications, 2 témoins), vu au doigt sur la dalle — preuve : essais du 2026-11-29 décrits ici, `banc_ecran_debits.py` VERT
- [x] Veille vue sur la dalle : 10 % après `veille` min sans toucher, éteint `extinction` min plus tard, un toucher rend la luminosité réglée sans actionner le bouton touché (voile) ; luminosité de service à 100 % (demande de l'utilisateur du 2026-11-29 ; persist `modules.ecranDebits.luminosite` passé de 80 à 100 le 2026-11-29, accord de l'utilisateur). Essais du 2026-11-29 (veille 1 min, extinction 1 min) : gradation à 60 s et extinction à 120 s vues sur la dalle, voile posé, le « − » touché au réveil n'a pas joué ; réveil SANS effet (écran resté noir) : trames I2C collées, la première perdue (mesuré : 16 sur 20), pause de 10 ms ajoutée à `ecranFonctions::lumiere` et `preinit.be`, bancs VERTS. Après le flash (page Build SUCCESS, 17 h 15) : 3 cycles sur 3 réussis à 17 h 21-17 h 29 (gradation à 60-65 s, extinction à 120-130 s, réveil à pleine luminosité depuis l'extinction deux fois et depuis 10 % une fois, le « − » touché au réveil sans effet, GT911 resté en 0x5D) ; veille 5 et extinction 30 remises — preuve : suivi console de `ecranFonctions.etatVeille` et observations de l'utilisateur du 2026-11-29, `banc_ecran_debits.py` et `banc_preinit_7b.py` VERTS
- [x] Stabilité avec le Wi-Fi : point d'accès + NAPT + LVGL sur une journée, tas et PSRAM notés ; si le 7B ne tient pas, revenir sur la décision du maître (Contexte). En fin de journée : `Status 1` (`RestartReason`) et contrôle du CH32 (veille vue sur la dalle, ou `03 ← 0xDD` qui doit faire disparaître le GT911) : un plantage suivi d'une veille inerte relierait les deux. Journée « minuit à minuit ». — preuve : journée du 2026-12-11, 90 relevés `Status` par carte (`%LOCALAPPDATA%\outils_tasmota\releves\stabilite_7B_2026-12-11.tsv`, toutes les 15 min jusqu'à 00:17 le 12/12 ; trou de 02:17 à 04:47 dû à un redémarrage Windows Update du PC). 7B : BootCount 122 toute la journée, `Uptime` 2T00:16:36 à 00:17 (aucun redémarrage), tas libre 88 à 90 Ko, PSRAM libre 2 123 à 2 214 Ko sans dérive régulière, RSSI 90 au moins, `LinkCount` 1. Acquisition : BootCount 26, `Uptime` 1T18:03, tas 192 à 193 Ko, PSRAM 5 050 à 5 131 Ko, RSSI 98 au moins, `LinkCount` 1. Syslog du 7B du 11/12 : 00:00:00 à 23:59:44, 5 878 lignes, aucune ERR, CRIT ni WARN. CH32 : veille vue sur la dalle et réveil au toucher, constatés par l'utilisateur le 12/12 vers 02:15, 7B toujours sans redémarrage (BootCount 122, `Uptime` 2T02:18:31 à 02:18). Le 7B tient : la décision du maître n'est pas à revoir. Décision de l'utilisateur (2026-12-11) : recompilation du 7B, du P4 et des cartes qui solidifient `discoveryFonctions` et `modBus_TasmotaSlaveModBus`, et envoi du FS du 7B, le 12/12 après la lecture du relevé
  (`diverses.heureReboot` 00:00). Relevé du 2026-12-06 (syslog) : de 00:00 à 07:05, 0 ligne d'erreur, tas 104-105 Ko, acquisition
  reconnectée en 4 s ; interrompu vers 08:07 par le FS des contours (choix de l'utilisateur), tas 102 Ko à 3 min 45 ; à refaire sur
  la journée du 2026-12-07. Le redémarrage programmé de minuit est revenu en « RTC Watch dog reset » (BootCount 110), pas en
  « Software reset » : cause non établie, à revoir au prochain minuit. Revu le 2026-12-06 (syslog du 01/12 au 06/12) : pas propre
  à minuit, 9 des 46 redémarrages demandés au 7B finissent en code 16 sans crash enregistré (24 propres, 13 avec exception),
  aucune autre carte ; persist sauvé avant (`support_wifi.ino::EspRestart` atteint) ; hypothèse : blocage pendant le reset
  matériel (dalle RGB en PSRAM), rattrapé par le chien de garde RTC. Pour trancher : console série du 7B de 23:59 à 00:01
  (ligne ROM `rst:0x10`, panic ou non juste avant).
  Relevé du 2026-12-06 06:50 au 2026-12-07 06:53 (`Status 1/4/11` toutes les 15 min, 97 lignes) : aucun redémarrage subi.
  Tas 99 à 102 Ko, PSRAM libre 2 635 à 2 752 Ko (FreeType compris), RSSI 90 à 100. Redémarrages : FS ou flash de la session
  (~08:07, ~11:31, 01:49), deux coupures d'alimentation faites par l'utilisateur (11:50-12:34 et 15:05-16:33, « Vbat power on
  reset », confirmé le 2026-12-07), minuit du 2026-12-07 propre (« Software reset CPU », BootCount 115, `CONTROLE_GENERAL: Reboot
  du module programmé à 00:00` à 23:59:59). Plus longue tranche sans intervention : 16:33 à 00:00. Reste pour cocher : une
  journée entière sans envoi ni coupure, et le contrôle du CH32 en fin de journée. Le 2026-12-09 (FS de la courbe) et le
  2026-12-10 (FS des améliorations f6a9f159d vers 05:00, choix de l'utilisateur) ne comptent pas : première journée possible le 2026-12-11. Relevé
  lancé le 2026-12-10 (processus détaché, lecture seule) : `%LOCALAPPDATA%\outils_tasmota\releves\releve_status.py`, `Status 1/4/11`
  du 7B et de l'acquisition à hh:02, :17, :32, :47 du 11/12 00:02 au 12/12 00:17, sortie `stabilite_7B_2026-12-11.tsv` ; syslog
  en marche (`%TEMP%\syslog_tasmota.log`). Essai du 10/12 07:05 : 7B tas 90 Ko, PSRAM libre 2 188 Ko (moins qu'au relevé du 06/12)
- [x] Écran de la cave (`data/cave/tasmota32s3-ecran/display.ini`, toujours à 30 MHz et marges de la démo) : passer à 16 MHz en gardant les marges de la démo (retenu sur le 7B des débits le 2026-11-29 ; marges réduites instables) avant son premier essai sur carte (plantages à 30 MHz, CH32 bloqué ensuite). Fait au dépôt le 2026-11-29 (accord de l'utilisateur) : 16 MHz, pause I2C de 10 ms dans son `preinit.be` (banc `banc_preinit_7b.be` VERT sur ce fichier, ROUGE sur l'ancien), navigation sans animation dans `ecranCaveHaspmota.be` (`banc_ecran_cave.py` VERT, 121 contrôles, 4 témoins faits à la main ROUGES ; topic du banc lu dans le persist, il figeait `-v2`), `banc_demarrage.py` VERT (référence de la cave réenregistrée : + `ecranCaveHaspmota_navigue`). Reste : essai sur la carte — preuve :
  commit b638129d9 (`:H` de `data/cave/tasmota32s3-ecran/display.ini` passé de 30 à 16 MHz, `:V` de la démo) ; l'essai sur la
  carte est suivi par la première étape d'A9 de `tasks/plans/ecran-cave-vues-commandes.md` (flash USB de l'écran), le 2026-12-06
- [x] Polices TTF sous `/sd/polices` AVEC et SANS carte SD : chemin vu par LVGL, RAM et PSRAM de FreeType (4 tailles), rendu, place en flash pendant le premier rangement sans SD (~290 Ko) — preuve : sans SD seulement, décision de l'utilisateur du 2026-12-06 (« sans objet » pour l'essai avec SD) ;
  capture LVGL de la page 1 du 2026-12-06 à 08:11 (Roboto Condensed et glyphe MDI du menu rendus depuis `/sd` de la flash, pas
  de carte SD au persist) ; UfsFree 10 860 Ko (menu-sandwich A10). La PSRAM de FreeType (16 jeux : 14 tailles de Roboto, 2 MDI)
  se note avec la stabilité ci-dessus
- [x] Interface LVGL pur (`ecranLvgl.be` généré par l'atelier) compilée et vue sur la dalle, banc `berry/banc_ecran_lvgl.py` VERT — preuve : sans objet le 2026-12-06 : le 7B tourne en HASPmota (`custom_interface_ecran = haspmota`), `ecran.json` est en mode menu et l'atelier ne régénère plus `ecranLvgl.be` (remarque « ecranLvgl.be non régénéré » à l'écriture du 2026-12-06) ; suite dans l'amélioration « Interface LVGL du 7B en mode menu » de `tasks/plans/menu-sandwich-ecrans.md`
- [x] Modèle `outils_docs/schemas/modele_persist.json` : nouvelles clés d'écran (luminosité, gradation de la veille) ajoutées par « Mettre à jour le modèle » de la page 7900 quand le pilote les crée — preuve : commit c2b89a7ec (2026-11-11) ajoute `luminosite`, `pwmInverse`, `veille`, `extinction` aux clés de l'écran du modèle (`git log -S'"pwmInverse"'`) ; la gradation est la constante `ecranFonctions.GRADATION`, pas une clé

## A5 — Liaison RS485 + push UDP sur les deux cartes
- [x] Câble RS485 posé : A sur A (7B : J7 broche 1), B sur B (J7 broche 2) ; J7 n'a pas de GND : masse de référence prise sur une borne GND du 7B (POWER, GPIO, I2C ou UART2) et reliée au GND du RS485 isolé de l'acquisition s'il a une borne ; terminaison 120 Ω aux deux bouts (7B : inverseur « RS-485 » de SW2 sur ON, « CAN » sur OFF ; acquisition : cavalier 120 Ω) ; fiche `WAVESHARE_ESP32-S3-Touch-LCD-7B.md` § 1 — preuve : 2026-12-10, câble posé, constaté par l'utilisateur (essai « RS485 seul » fait)
- [x] RS485 seul (Wi-Fi de l'acquisition coupé) : les 6 débits sur l'écran au rythme du relevé ; push seul (câble débranché) : écran à jour ≤ 2 s après la fin d'une fenêtre ; les deux coupés : « inconnu » après 2 fenêtres. Push seul acquis le 2026-11-29 (sans câble, acquisition sur le point d'accès du 7B) : pastille verte vue par l'utilisateur ; console du 7B (COM7) relevée chaque seconde pendant 25 s : `derniersSeq` de l'esclave 1 passe de 39 à 42, un push toutes les 10 s, et `ecranDebitsFonctions.age` retombe à 0 ou 1 s à chaque push (maximum 10 s) ; aucun relevé 0x04 vu entre deux push dans ces 25 s. Restent RS485 seul et les deux coupés — preuve : 2026-12-10, RS485 seul et les deux coupés constatés par l'utilisateur (câble posé)
- [x] Écran redémarré : l'acquisition revient seule sur le point d'accès, sans redémarrer, compteurs continus ; durée de la coupure réseau de l'acquisition notée ; tas des deux cartes mesuré avant et après une heure. Essai fortuit du 2026-11-29 (redémarrage du 7B après son OTA, 20:38 à 20:39:37) : NON conforme. L'acquisition a redémarré seule vers 20:42:19 (`Software reset CPU`, BootCount 2, cause non lue : plus de syslog pendant la coupure), puis s'est reconnectée au Wi-Fi maison (192.168.0.68, plus derrière le NAPT) en ouvrant son propre point d'accès `ACQUISITION-DEBITS-PAC-GATEWAY` ; l'écran a refusé ses envois vers 192.168.4.2 (`POMPE_QUEUE`), déclaré l'esclave 1 muet (20:40:45), puis appris la route 192.168.0.68 (20:42:39) : liaison rétablie seule, environ 4 min de coupure. Lu ensuite sur la carte : AP1 `ECRAN-DEBITS-PAC-GATEWAY`, AP2 `MAISON` ; au redémarrage de l'envoi FS (21:2x, point d'accès de l'écran présent), l'acquisition rejoint encore `MAISON` (192.168.0.68), puis revient seule sur l'AP de l'écran à 22:06:15 sans redémarrer (44 min de fonctionnement : rebalayage `SetOption57`). Cause lue (2026-11-29, code `support_wifi.ino` et valeurs relues sur la carte par un `webclient` depuis l'écran) : `WifiConfig` 2 (WifiManager, `WIFI_CONFIG_TOOL` du `user_config_override.h` commun) ; à la perte de l'AP1, `WifiCheckIp` réduit les essais (`WL_NO_SSID_AVAIL`), bascule `sta_active` sur l'AP2 sans lui laisser le temps de se connecter, puis `WifiConfig(WIFI_MANAGER)` : portail de 180 s et redémarrage (`WIFI_CONFIG_SEC`), soit environ 3 min 30 ; au démarrage, `WifiBegin(3)` reprend l'AP « dernier utilisé » (AP2) car `SetOption56` est OFF (`serveur.wifi.selectSignalFort` OFF au persist) ; RSSI relus : 100 sur l'AP de l'écran, 38 sur `MAISON`. Remède choisi par l'utilisateur (2026-11-29) : `WifiConfig 5` (Wait : l'AP1 est réessayé sans fin, ni bascule ni portail ni redémarrage) envoyé UNE fois à la carte (gardé dans ses Settings, perdu sur une remise à zéro des Settings : aucune clé de persist), et `serveur.wifi.selectSignalFort` ON au persist du dépôt et de la carte (`SetOption56` : au démarrage, l'AP le plus fort). Essai du 2026-11-29 à 22:20:29 (`Restart 1` de l'écran) : CONFORME pour la reconnexion, l'acquisition revient sur `ECRAN-DEBITS-PAC-GATEWAY` à 22:20:52 sans redémarrer (BootCount 3, uptime continu), coupure de 23 s ; un seul `TERMINE_EN_VOL` (22:20:56), l'écran ayant d'abord pris l'IP périmée de la fiche (192.168.0.68) avant d'apprendre 192.168.4.2 (22:21:00). Reste le tas des deux cartes avant et après une heure Essai du 2026-11-30 (redémarrage du 7B après l'envoi de son FS, vers 05:06:45) : reconnexion CONFORME, l'acquisition est revenue seule sur `ECRAN-DEBITS-PAC-GATEWAY` (syslog par le NAPT dès 05:07:03), sans redémarrer (Uptime 10 min 13 s à 05:13, compté depuis l'envoi de son propre FS) ; restent les compteurs continus et le tas sur une heure. Avant l'essai, sa fiche `esclave1` dans la table du 7B gardait 192.168.0.68 (voir « Améliorations restantes ») — preuve : 2026-12-10, compteurs continus et tas des deux cartes sur une heure constatés par l'utilisateur
- [x] Téléphone sur `SERVEUR-DEBITS-PAC-GATEWAY` : Internet par le NAPT ; page d'équilibrage par `http://192.168.0.51:8080/equilibrage` depuis le Wi-Fi maison ; MQTT des deux cartes reçu — preuve : 2026-12-10, constaté par l'utilisateur (téléphone sur le point d'accès du 7B, Internet, page :8080/equilibrage depuis le Wi-Fi maison, MQTT des deux cartes)
- [x] Fiche ImAlive de l'acquisition rangée dans `/json/discovery.json` du 7B. Constat du 2026-11-29 : table du 7B vide (`{}`) alors que la fiche `esclave1` de l'acquisition existe (192.168.4.2, `voieCommandes` Serial) ; `ReglageUDP forceEnvoiParams ON` sur l'acquisition : la fiche arrive au 7B, puis `BRY: Exception> 'attribute_error' - 'discoveryFonctions' undeclared` dans `discoveryFonctions_rangeFicheImAlive`, appelée par `udpFonctions_reglageUDP`. Cause lue : les fonctions de `discoveryFonctions` (11 sur le fichier) s'appellent par le nom GLOBAL `discoveryFonctions`, publié seulement par `controleDiscovery.be::controleDiscovery_init` ; l'autoexec du 7B ne charge pas `controleDiscovery` et son persist a `serveur.discovery.activation` OFF. Effets : pas de routage :8080 vers l'acquisition, pas d'IP ni de voie pour les commandes ModBus (« TERMINE_EN_VOL: abandon ... (esclave 1) » vu au journal du 7B), `/discovery` vide. Remèdes : découverte activée sur le 7B (persist + ligne `demarrage.charge(["controleDiscovery"], "serveur.discovery")` dans son autoexec, comme l'acquisition), ou `import discoveryFonctions` en tête des fonctions appelées hors du driver (`data/fs`, recompilation). Choix de l'utilisateur (2026-11-29) : « il faut activer discovery sur l'ecran et l'acquisition » ; l'acquisition l'avait déjà (clé ON, autoexec qui charge `controleDiscovery`, driver vu sur la carte) ; `discoveryFonctions.be` et `controleDiscovery.be` sont déjà dans `berry_commun.socle`, solidifiés par les deux envs (« Will solidify » au journal de l'écran) : rien à recompiler — preuve : (2026-11-29) écran : `serveur.discovery.activation` ON dans le fichier du dépôt et sur la carte (par `Br` puis `persist.save()`, réglages de la carte gardés), ligne `demarrage.charge(["controleDiscovery"], "serveur.discovery")` ajoutée à son autoexec ; `banc_demarrage.py --carte tasmota32s3-bureau-ecran-debits-pac` ROUGE avant (écart : + `CONTROLE_DISCOVERY`, + règles Eth, Mqtt, Wifi, + `ReglageDiscovery`, rien d'autre), référence réenregistrée, VERT ; FS reconstruit et `autoexec.be` envoyé par la page Build (onglet Fichiers, OTA, redémarrage) ; sur la carte : `CONTROLE_DISCOVERY` dans `tasmota._drivers`, `global.discoveryFonctions` présent ; `forceEnvoiParams` de l'acquisition sans exception, fiche `esclave1` Online (192.168.4.2, voie Serial, port 8080) dans une table de 16 cartes ; routage créé seulement au `System#Boot` du maître, donc lancé une fois à la main (`RoutageRangeExtender` → `RgxPort tcp, 8080, 192.168.4.2, 80`, Succès) ; `http://192.168.0.51:8080/` (« Serveur Débits de PAC ») et `/equilibrage` répondent 200 depuis le PC
- [x] Si le câble manque à la pose — preuve : (2026-12-06) firmware du 7B flashé à 11:30 (correctif 305e64d27 compris) : aux trois démarrages suivants (11:31:39, 12:34:28, 16:33:39), syslog « ROUTE_ESCLAVE: esclave d'ID=1 : voie UDP, IP 192.168.4.2 (fiche) » d'emblée, et aucun TERMINE_EN_VOL ni ESCLAVE_MUET de l'esclave 1 jusqu'à 17:25 (à 08:06, avant ce flash : voie Serial, 4 abandons en 1 min) ; `voieCommandes` de l'esclave 1 passé en UDP, relevé et push par le point d'accès essayés comme ci-dessus ; sinon cette étape est cochée « sans objet » avec la preuve du câble posé. Le 2026-11-29 (demande de l'utilisateur) : `ReglageModbus VoieCommandes UDP` sur l'acquisition (réponse « voieCommandes=UDP, OK », fiche republiée, `drivers.ModBus.voieCommandes` UDP au persist du dépôt) ; la fiche du 7B dit UDP, mais le relevé 0x04 de 4704 part encore en série (`MBS: MBR Recv timed out`, message en vol `voie Serial`, `TERMINE_EN_VOL` toutes les 20 s, aucun `ROUTE_ESCLAVE`). Cause lue : le persist de l'écran déclare `Conn16channel1` inactif avec l'id 1, et `modbusFonctions::estConn16` ne regarde pas l'activation, donc `voieDe(1)` rend « Serial » et `annonceRoute` sort sans rien dire. Corrigé dans le code le 2026-11-29 (commit 305e64d27 : `estConn16` ignore une carte 16 relais inactive, banc ModBus
  « T1 : voie de chaque destinataire ») ; le persist de l'écran reste tel quel. Syslog du 2026-12-06 : après le redémarrage de
  08:07, 6 abandons `TERMINE_EN_VOL` (esclave 1) en une minute, « voie Serial » puis « voie UDP » à 08:08:00 quand la fiche de
  l'acquisition arrive, plus aucun abandon jusqu'à 10:46 ; reste à revoir après le flash du 7B du 2026-12-06
- [x] Garage : grille ModBus repassée (`testeur_udp`, onglet « Grille ModBus ») après le prochain flash d'une carte du garage, aucun écart — preuve : 2026-12-10, grille repassée sans écart, constaté par l'utilisateur

## A5b — Retour de l'acquisition derrière le point d'accès du 7B (MAISON en secours)
Demande du 2026-11-30 (« corriger l'accès de la carte d'acquisition au rangeextender ») ; option choisie : rappel par l'acquisition. Chaque bascule (`Ap 1` ou `Ap 2`) redémarre l'acquisition (`CmndAp`) et remet ses compteurs à zéro ; un redémarrage du 7B (AP absente moins de 10 min) n'en provoque aucune.
- [x] Cause mesurée — preuve : console de l'acquisition (COM6, 2026-11-30) « Connexion à l'AP2 MAISON ... (Strongest) » ; `WifiScan` du 08:17 : `MAISON` à -49 et -50 dBm, `ECRAN-DEBITS-PAC-GATEWAY` à -54 dBm ; `SetOption56` ON, `SetOption57` ON, `WifiConfig 5` ; `support_wifi.ino::WifiCheckIp` : en `WIFI_WAIT`, aucune bascule vers l'AP2 hors du balayage de `SetOption56`
- [x] Module `debitsWifi.be` (dossier de l'acquisition, compilé par l'autoexec, armé par `controleDebits.init`) : un tour par minute ; sur MAISON, toutes les 10 min, `RgxState` demandé au 7B (`serveur.rangeExtender.ipMaitre`), ON → `Ap 1` ; Wi-Fi absent 10 min d'affilée → l'autre réseau — preuve : `banc_debits_wifi.py` VERT (22 vérifications, 14 mutants rouges, dont `tasmota.yield()` avant le GET demandé par la relecture) ; `banc_debits.py` VERT (145, armement vérifié, rouge avant la ligne du driver ; driver qui va au bout si le retour Wi-Fi manque, rouge avant le `try`) ; `banc_demarrage.py` VERT après réenregistrement (écart : + minuterie `debitsWifi`, + `/debitsWifi.bec`, + 6 globales) ; `verifie_berry.py` : 0 erreur, 0 avertissement
- [x] `serveur.wifi.selectSignalFort` OFF au persist du dépôt — preuve : `garde_lecture.py --lire ... --cle serveur.wifi`, JSON valide
- [x] FS envoyé par la page Build (OTA) ; `UfsFree` avant : 10688 — preuve : page Build, exécution 5152 « SUCCESS » (2 min 10 s, 2026-11-30 08:35) ; sur la carte : `UfsFree` 10680, redémarrée à 08:36:02, `SetOption56` OFF (appliqué par `configGlobal`), minuterie `debitsWifi` présente dans `tasmota._timers`, `Ap` = 2 (MAISON) avant le premier rappel
- [x] Sur la carte : le rappel ramène seul l'acquisition sur l'AP du 7B — preuve : syslog du 2026-11-30, 08:46:00 « DEBITS_WIFI: point d'acces du 7B actif : retour de l'acquisition derriere lui (Ap 1, redemarrage) ! » (10 min après le démarrage de 08:36), 08:46:10 « WIF: Connexion à l'AP1 ECRAN-DEBITS-PAC-GATEWAY », IP 192.168.4.2 ; `RgxClients` du 7B : 44B176A84E38 en 192.168.4.2 (-54 dBm) ; relevés ModBus UDP du 7B reçus de 192.168.4.1 toutes les 10 s ; après le renvoi du FS (version sans demande de redirection, redémarrage 09:04:37) : « WIF: Connexion à l'AP1 ECRAN-DEBITS-PAC-GATEWAY ... (LastUsed) », `Ap` = 1, `http://192.168.0.51:8080/` 200, aucune ligne `DEBITS_WIFI_ERREUR`
- [x] Redirection 8080 après une bascule : le 7B ne la pose qu'à son `System#Boot` (`controleRangeExtender`) ou à l'affichage de `http://192.168.0.51/discovery` (`discoveryFonctions_affichePageDiscovery`) ; après le rappel de 08:46, `http://192.168.0.51:8080/` muet (000) jusqu'à un `RoutageRangeExtender` lancé à la main (« RgxPort tcp, 8080, 192.168.4.2, 80 », Succès ; puis 200 sur `/` et `/equilibrage`). Essai de la faire demander par l'acquisition (2026-11-30) : ÉCHEC sur la carte, `webclient` vers le 7B depuis derrière son AP → -2, par 192.168.0.51 comme par 192.168.4.1 (son propre AP est aussi en 192.168.4.1 ; l'UDP n'y arrive qu'avec une socket liée à la STA, `udpFonctions_envoiUDP`) ; code retiré. En attendant : ouvrir une fois `/discovery` du 7B après une bascule ; correction durable côté maître proposée dans « Améliorations restantes ». Correction du 2026-12-06 (décision de
  l'utilisateur, qui remplace en partie celle du 2026-10-04) : `rangeExtenderFonctions.redirigeFiche` appelée à chaque `ImAlive`
  par `udpFonctions.reglageUDP`, `RgxPort` seulement si la redirection manque ou si l'IP a changé, IP hors du réseau du point
  d'accès refusée par `rangeExtenderFonctions.redirige` ; `test_discovery.be` section 6 ter VERT (331 contrôles), 5 témoins
  ROUGES. Reste : compilation des maîtres 7B et P4 (solidifiés) et une bascule réelle avec :8080 revenu sans geste — preuve : 2026-12-10, maîtres compilés et bascule réelle avec :8080 revenu sans geste, constatés par l'utilisateur
- [x] 7B redémarré (accord de l'utilisateur) : l'acquisition revient seule sur son AP sans redémarrer, 8080 rétabli — preuve : 2026-11-30, acquisition derrière le 7B depuis 09:04 (Uptime 9 h 39 min, BootCount 13 avant l'essai) ; `Restart 1` du 7B à 18:44:34 ; « WIF: Connexion à l'AP1 ECRAN-DEBITS-PAC-GATEWAY ... (LastUsed) » à 18:44:58 ; à 18:46:37, Uptime 9 h 42 min et BootCount 13 (pas de redémarrage), `Ap` = 1, `RgxClients` du 7B : 192.168.4.2, `http://192.168.0.51:8080/` 200
- [x] `SetOption57 0` envoyé une fois (hors persist, comme `WifiConfig 5`) : le rebalayage de 44 min la renverrait sur MAISON si MAISON dépassait l'AP du 7B de 10 dB — preuve : réponse `{"SetOption57":"OFF"}` de la carte (2026-11-30 08:37)

## A6 — Page web de l'acquisition
- [x] 6 lignes nommées (`web_sensor`) ; lignes natives des compteurs bruts et du `FlowRateMeter` jugées sur la vraie page avec l'utilisateur (gardées ou masquées) — preuve : 2026-12-06 vers 16:43, page de l'acquisition par `http://192.168.0.51:8080/` (capture Chrome) : les 6 lignes nommées de la vue A, Total et âge du relevé, aucune ligne native ; décision de l'utilisateur : lignes natives gardées masquées (`WebSensor96` réglé par `controleDebits.be` depuis `modules.debits.environnement.debitmetres.affichageWebSensor`)
- [x] Présentation de la zone des capteurs choisie parmi les maquettes A, B, C de `outils_docs/debits_page_web/` : vue A, lignes à barre — preuve : `outils_docs/debits_page_web/README.md` § Choix de l'utilisateur (choix du 2026-11-29)
- [x] Vue A réalisée sur la page de l'acquisition (actions A6c à A6h, conception `2026-11-29-debits-vue-a-design.md` ; demande de l'utilisateur du 2026-11-29 : « embellir »), puis reproduite sur la page web de l'écran 7B (même demande) ; lignes natives masquées par le persist : `diverses.affichageTempESP32` OFF, et une clé `affichageWebSensor` à ajouter au bloc `debitmetres` (`WebSensor96 0`) ; banc avec témoins, vue dans Chrome et sur les deux cartes — preuve : (2026-11-29) étapes A6c à A6h cochées : `banc_debits_vue.py` (17 contrôles, identité des deux copies, 9 témoins), `banc_debits.py` et `banc_ecran_debits.py` VERTS ; FS envoyé aux deux cartes (séries 29620 et 29934 de la page Build) ; pages d'accueil des deux cartes vues dans Chrome le 2026-11-29 à 21:23 (vue A, `WebSensor96` = `!96`, `SetOption146` OFF)

## A6b — Mode équilibrage : mesures plus fréquentes pendant le réglage des nourrices
Demande et choix de l'utilisateur du 2026-11-29 : fenêtre de 2 s, réglable ; arrêt automatique après 30 min et à la main ;
interrupteur sur la page `/equilibrage` et sur l'écran 7B, en plus de la commande. Fenêtre courte = moins précise à faible
débit sur les voies 3-6 (à 2 L/min : ±2,3 % en 2 s contre ±0,5 % en 10 s), voies 1-2 (`FlowRateMeter`) inchangées.

**Conception de la liaison pour A2b et A6b (proposition du 2026-11-29, lecture seule, à valider avant de coder).**
- Mot d'états (registre 4710, uint32, `debitsFonctions::publieModbus`) : bits 0-12 inchangés, bits 13 à 31 libres. Ajouts :
  bit 13 = simulation active (A2b, bandeau « SIMULATION » sur l'écran et la page) ; bit 14 = équilibrage actif ; bits 16-21 =
  fenêtre en cours en s (2 à 60 ; 0 = acquisition d'avant, l'écran garde son réglage) ; bits 22-27 = numéro de mesure (A6j,
  0 à 63, inchangé par un push de réglage). Tout reste sous 2^28 : loin de
  `SENTINELLE_UINT32` (0x7FFFFFFF). Le mot passe par le push UDP ET par le relevé 0x04 (même `value`), donc par les deux voies.
  Un écran d'avant ne lit que ses masques (bits 0-11) : compatible dans les deux sens.
- Fraîcheur côté écran : limite = 2 × max(fenêtre annoncée par le dernier mot reçu, `ReglageEcranDebits fenetre`), la fenêtre
  annoncée lue sur la `value` brute de l'entrée 7 (pas par `ecranDebitsFonctions::valeur`, qui dépend elle-même de la limite).
  Le max évite le trou au retour de 2 à 10 s (le dernier mot annonçait 2 s, le suivant arrive 10 s plus tard) sans logique de
  transition. Prix : en équilibrage, un silence de l'acquisition se voit après 20 s au lieu de 4. Le réglage de l'écran
  devient un plancher : la recopie à la main n'est plus nécessaire.
- Commande écran → acquisition : l'esclave traite tout 0x06 hors ruban par `Power<registre>` (`modbusFonctions.be`, branche
  `ECRITURE_REGISTRE_UNIQUE`) : un 0x06 vers un registre des débits lancerait `Power4711`. Voie recommandée : registre de
  commande 4711, codes 0x02 = équilibrage ON, 0x01 = OFF (convention des relais) ; crochet générique dans `modbusFonctions.be`
  (`data/fs`, accord requis) : table registre → fonction(code, octet2) dans `modbusFonctions.etat()` (module solidifié : pas
  d'attribut ajouté à chaud), remplie par `declareEcriture(4711, …)` au chargement de `controleDebits`, consultée avant le repli
  `Power`, même trame en réponse ; banc `banc_test_modbus.py` (registre déclaré : fonction appelée, aucun `Power` ; non déclaré :
  `Power` comme avant, témoin). L'écran envoie la trame par `modbusFonctions.envoiMsgModbus(trame, "Commande", 1)` comme
  `modbusFonctions::voieRelai` : la voie (UDP ou série) suit `voieCommandes`. Ordre explicite ON ou OFF selon le bit 14, jamais
  une bascule (un push perdu n'inverse pas l'ordre). À vérifier en codant : ce que le maître fait de la réponse 0x06 d'un
  registre qui n'est pas un relai (`modBus_TasmotaSlaveModBus.be`), sans erreur parasite au journal.
  Variante sans toucher `data/fs` : relais 1 de la 8RO (`I2C_TCA9554`, déjà géré par `configDevices.be`) nommé « Équilibrage »,
  règle sur `Power1` dans l'acquisition, ordre de l'écran par la voie des relais existante (0x06 au registre 224) ; bouton
  natif gratuit sur la page principale ; prix : relais qui claque, `PowerOnState 0` à poser, état du relais à tenir avec la
  minuterie. Écartée : relais virtuel `Debits_…`, car `configDevices.be` ne compte pas un préfixe inconnu dans
  `devices_present` (donc `data/fs` à toucher quand même).
- Retour d'état : changement de mode = mesure lancée aussitôt (nouvelle fenêtre, comptée en ms réelles par
  `debitsFonctions::calcule`), donc un push avec le nouveau bit 14 sans attendre la fin de l'ancienne fenêtre.
- **Revu en codant (2026-12-06).** La commande écran → acquisition passe par le relais HTTP d'A6i
  (`ecranDebitsAcquisition::ecranDebitsAcquisition_relaie`, `ReglageDebits <commande>` à l'IP apprise par ModBus, comme la
  simulation et la durée de relevé) : ni crochet 0x06 dans `data/fs/modbusFonctions.be`, ni relais 8RO. Les bits 16 à 21
  (durée annoncée) existent depuis A6i : la fenêtre rapide y passe d'elle-même. Le changement de mode pousse le mot d'états
  tout de suite (sans mesurer). Logique dans un module à part, `debitsEquilibrage.be` (`debitsFonctions.be` était à 499
  lignes) ; le JSON SENSOR n'est pas touché (flux du Pi de la cave), l'état est dans la réponse de `ReglageDebits`. Commande :
  `ReglageDebits equilibrage on|off|fenetre <2 à 60 s>|duree <1 à 240 min>`.
- [x] Commande Berry `ReglageDebits equilibrage ON|OFF` — preuve : (2026-12-06, non commité, pas encore sur la carte) `data/bureau/tasmota32s3-serveur-debits-pac/debitsEquilibrage.be` ; crochets dans `debitsFonctions.be` (`fenetre`, bit 14 de `publieModbus`, aide, réponse ; 498 lignes) ; `banc_debits_equilibrage.py` VERT (29 contrôles, 13 témoins rouges ; rouge sur le `debitsFonctions.be` d'avant : `key_error: equilibrage`) ; `banc_debits.py` VERT (145), `banc_debits_simulation.py` VERT, `banc_demarrage.py` VERT après réenregistrement de l'acquisition (seuls écarts : `debitsEquilibrage.bec` et ses 9 globales) ; `verifie_berry.py` 0 erreur ; écart choisi : état dans la réponse de la commande, PAS dans le JSON SENSOR (flux du Pi de la cave inchangés) ; sur l'acquisition : fenêtre `fenetreEquilibrage` (défaut 2 s, bornes 2 à 60, au persist) au lieu de `fenetre` ; arrêt seul après `dureeEquilibrage` min (défaut 30, au persist) ; mode jamais écrit au persist (un redémarrage repart en fenêtre normale) ; état et minutes restantes dans la réponse et le JSON ; fraîcheur ModBus redéclarée à chaque changement (`debitsFonctions::declareModbus`)
- [x] Fenêtre en cours transmise à l'écran dans la liaison (remplace la recopie à la main de « Améliorations restantes ») : l'écran ne marque plus « périmé » au retour de 2 à 10 s — preuve : (2026-12-06) bits 16 à 21 d'A6i portent `debitsFonctions.fenetre()`, qui rend la fenêtre rapide pendant le mode ; `banc_debits_equilibrage.py` VERT : durée annoncée 2 s au lancement et 10 s au retour (à la main et par la minuterie), chacune poussée dès le changement de mode ; le 7B prend la durée annoncée pour sa fraîcheur depuis A6i (`banc_ecran_debits.py` VERT) ; reste à le voir sur la dalle (dernière étape)
- [x] Page `/equilibrage` : interrupteur « Mesure rapide » (état et minutes restantes relus, relecture de la page au rythme de la fenêtre en cours), anti-CSRF comme les autres envois de la carte — preuve : (2026-12-06, choix de l'utilisateur : page d'accueil ET mémo `/equilibrage` du 7B, l'acquisition étant derrière le NAPT) bouton `#rapide` dans la barre du haut du mémo (`memo.html`, `memo.js`, relu toutes les 2 s comme le reste), `POST action=rapide` (`v` = `on` ou `off`, sinon 400 ; liste blanche et `check_privileged_access` de `memoPage.be::memoPage_route`), `f=etat` rend `rapide` ; bouton sous la vue A de la page d'accueil (`?dbEq=on|off`, comme `dbSimu`) ; écart : pas de minutes restantes, le 7B ne lit que le bit 14 ; `banc_memo.py` VERT (121 contrôles, 32 témoins), `node --check memo.js` OK
- [x] Écran 7B : interrupteur sur la page Réglages, commande envoyée à l'acquisition (ModBus UDP tant qu'il n'y a pas de câble RS485), état relu dans la liaison (un arrêt par la page web ou par la minuterie se voit sur l'écran) — preuve : (2026-12-06, choix de l'utilisateur : 5 lignes resserrées au pas de 88 px) `ecran.json` puis `pages.jsonl` par l'atelier (ligne 6 : p3b61, p3b65, bouton p3b62) ; `ecranHaspmota.be` (`COMMANDES` p3b62, bouton bleu tant que le bit 14 est lu) ; `ReglageEcranDebits equilibrage [on|off]` relayé par HTTP (`ecranDebitsAcquisition.be::ecranDebitsAcquisition_equilibre`, pas par ModBus : voir « Revu en codant ») ; `banc_ecran_debits.py` VERT (253 contrôles, 211 témoins), `banc_dalle_memo.py`, `banc_debits_vue.py`, `banc_pression_circuit.py`, `banc_demarrage.py` VERTS (réenregistrement du 7B : règle `hasp#p3b62#event` et 4 globales) ; `ecranLvgl.be` (interface de secours, plus régénérée en mode menu) non touché
- [x] Bancs `banc_debits.py` et `banc_ecran_debits.py` (marche, arrêt à la main, arrêt à 30 min, redémarrage, fenêtre transmise, avec témoins), puis essai sur les deux cartes : bascule depuis la page et depuis l'écran, arrêt seul vu après une durée raccourcie — preuve : (2026-12-07, syslog) FS des deux cartes envoyés par la page Build (acquisition à 01:44, `debitsEquilibrage.be` compris ; 7B à 01:48), démarrages sans erreur de chargement ; `ReglageDebits equilibrage duree 1` puis `ReglageEcranDebits equilibrage` (la commande du bouton p3b62) : `RELAIS_ACQUISITION: « equilibrage on »` et `EQUILIBRAGE_DEBITS: mesure rapide lancee, toutes les 2 s pendant 1 min` à 01:51:19, pushes vers le 7B toutes les 2 s (01:51:24 à 01:52:18), mot d'états reçu 151552 (bit 14 levé, durée annoncée 2 s) ; arrêt seul à 01:52:19 « au bout de 1 min, retour a 60 s », push immédiat (bit 14 à 0, durée annoncée 60 s) ; page d'accueil `?dbEq=on` à 01:53:27 (bouton « Arrêter la mesure rapide » affiché), mémo `POST action=rapide v=off` 200 à 01:53:42, « arretee a la main » ; jusqu'à 01:56, aucune erreur ni « périmé » sur le 7B, relevés toutes les 10 s ; durée remise à 30 min. Écarts : appui réel sur la dalle (p3b62) non fait, seule sa commande a été rejouée ; la mesure rapide ne change pas la cadence du SENSOR MQTT (TelePeriod, 5 min) ; envoi du FS = persist du dépôt, la fenêtre de 60 s de l'acquisition (absente du dépôt) a été remise par `ReglageDebits fenetre 60`

## A6c — Vue A : module debitsVue et son banc
Conception approuvée le 2026-11-29 : `docs/superpowers/specs/2026-11-29-debits-vue-a-design.md` ; maquette `outils_docs/debits_page_web/maquettes_page_web.html`, fonctions `modeleA()` et `pied()`. Réalisation dans la conversation (choix de l'utilisateur du 2026-11-29). Un module Berry pur `debitsVue` rend les lignes du tableau des capteurs ; copié octet pour octet dans les deux dossiers de carte, il est appelé par la `lignesWeb` de chaque carte.

Contraintes communes (valent pour toutes les actions) :
- HTML de `modeleA()` et `pied()` de la maquette, styles en ligne seulement : ni `<style>`, ni script, aucune accolade
  `{` dans la sortie hormis `&#123;` (la page de Tasmota remplace `{s}`, `{m}`, `{e}`, `{t}` dans le texte reçu).
- Palette de l'écran 7B : normal `#E8EDF2`, imprécis `#FFA53F`, muet `#FF5A5A`, inconnu `#5B6B7C`, arrêt `#9FB3C8`,
  bleu `#3FA7FF`, gris `#999`, fond de barre `#3a3a3a`. Nombres à virgule, deux décimales.
- Berry : aucune variable nommée comme un builtin (`format`, `str`, `int`...), `import` en tête de chaque fonction,
  appel par `debitsVue.nom`. Pas de `{n,m}` dans une regex.
- `debitsFonctions.be` fait 499 lignes : il doit rester sous 500 après A2.
- Aucun banc Berry sur le vrai `data/fs` ni aucun Chrome pendant un build (passer une copie de `data/fs`, attendre la fin).
- Persist : lecture par `python .claude/hooks/garde_lecture.py --lire <fichier> --cle <cle>` ; une modification ne
  change que la ligne visée (pas de `json.dump` qui réécrirait tout le fichier). Accord donné avec la conception.
- Commits : seulement sur demande de l'utilisateur (`/commite`), après les agents prévus en A6.

Points de vigilance (entrées que la conception ne cite pas, couvertes par un test nommé) :
1. Nom de voie avec `<`, `&` ou `{m}` : affiché tel quel, tableau intact (A6c, « nom échappé »).
2. Aucune voie mesurée (carte qui démarre, écran sans relevé) : six `-,--`, total `-,--`, « aucune mesure », pas
   d'exception (A6c, « tout inconnu »).
3. PAC arrêtée, toutes les voies à 0 : part vide, barres à 0, pas de division par zéro (A6c, « tout à l'arrêt »).
4. Exception dans `lignesWeb` de l'écran (persist édité à la main) : une ligne d'erreur par changement de message, la
   page d'accueil reste servie (A6f, « web_sensor protégé »).
5. Relevé ancien : âge de 120 s ou plus écrit en minutes ; âge inconnu (horloge pas encore à l'heure sur l'écran,
   `ecranDebitsFonctions.age` rend `nil`) écrit « aucune mesure » (A6c, « âge en minutes », « âge inconnu »).

Fichiers : créer `data/bureau/tasmota32s3-serveur-debits-pac/debitsVue.be`, sa copie
`data/bureau/tasmota32s3-ecran-debits-pac/debitsVue.be`, `outils_docs/scripts_python/berry/banc_debits_vue.be` et
`banc_debits_vue.py`.

Interfaces produites :
- `debitsVue.COULEURS` : map de la palette ci-dessus (clés `normal`, `imprecis`, `muet`, `inconnu`, `arret`, `bleu`,
  `gris`, `fond`).
- `debitsVue.etat(v)` : `v` = `{"nom": string, "q": real|nil, "muet": bool, "imprecis": bool}` ; rend `"inconnu"` si
  `q == nil`, sinon `"muet"` si `muet`, sinon `"arret"` si `q <= 0`, sinon `"imprecis"` si `imprecis`, sinon `"normal"`.
- `debitsVue.lignes(voies, fenetre, age)` : `voies` = liste de maps `v` ; `fenetre` = int (s) ; `age` = int (s) ou `nil`.
  Rend une liste de `size(voies) + 1` chaînes : une ligne `<tr><td colspan=2 ...>` par voie (HTML de `modeleA()`),
  puis le pied (HTML de `pied()`). Total = somme des `q` connus (`-,--` si aucun), suivi de « L/min (partiel) » quand
  au moins une voie est inconnue et une autre connue. Part = `int(q * 100 / total + 0.5)` en `%`, vide si total nul.
  Barre = `int(q * 100 / max + 0.5)` %, 0 si `max` nul. Texte sous la barre : part (normal), « part · imprécis »,
  « capteur muet ? », « arrêt », « pas de mesure ». Pied : « mesure toutes les F s · il y a A s », « il y a N min »
  si `A >= 120` (N = A / 60), « aucune mesure » si `age == nil`. Noms échappés : `&` -> `&amp;`, `<` -> `&lt;`,
  `{` -> `&#123;`.

- [x] Écrire `banc_debits_vue.be` (arguments : dossier de sortie, chemin du module, défaut la copie de l'acquisition ;
  dernière ligne `BANC_DEBITS_VUE: OK|ECHEC` ; écrit `<sortie>/vue_a.html`, les lignes mises bout à bout). Cas, avec les
  voies de la maquette `[3.42, 2.86, 0.64 imprécis, 4.18, 0 muet, 2.40]`, fenêtre 10, âge 4 :
  « 7 lignes » ; « voie 1 normale » (`3,42`, `25 %`, `width:82%`, pastille `#3FA7FF`) ; « voie 3 imprécise »
  (`0,64`, `5 % · imprécis`, `#FFA53F`, `width:15%`) ; « voie 4 barre pleine » (`width:100%`) ; « voie 5 muette »
  (`0,00`, `capteur muet ?`, `#FF5A5A`, `width:0%`) ; « pied » (`13,50`, `mesure toutes les 10 s · il y a 4 s`) ;
  « arrêt » (q = 0 sans muet : `arrêt`, `#9FB3C8`) ; « inconnu » (q = nil : `-,--`, `pas de mesure`, `#5B6B7C`) ;
  « total partiel » ; « tout inconnu » (six `-,--`, total `-,--`, pas de « partiel ») ; « tout à l'arrêt » (six voies à
  0 : aucun `%`, barres `width:0%`) ; « âge en minutes » (150 -> `il y a 2 min`) ; « âge inconnu » (`aucune mesure`) ;
  « nom échappé » (`<b>A&B{m}` -> `&lt;b>A&amp;B&#123;m}`) ; « aucune accolade » (ni `{s}`, ni `{m}`, ni `{e}`, ni `{t}`
  dans toute la sortie) ; « etat » (les cinq valeurs de `debitsVue.etat`). — preuve : `outils_docs/scripts_python/berry/banc_debits_vue.be`, 17 contrôles (+ « âge de 119 s » et « accolade »)
- [x] Le lancer avant le module : `lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_debits_vue.be <dossier vide>` ; attendu : dernière ligne `BANC_DEBITS_VUE: ECHEC` (module absent) — preuve : `module illisible : io_error ... debitsVue.be` puis `BANC_DEBITS_VUE: ECHEC` (2026-11-29)
- [x] Écrire `debitsVue.be` dans le dossier de l'acquisition (`#@ solidify:` absent : chargé depuis le LittleFS), en-tête
  qui dit qu'il est copié à l'identique sur l'écran et que le banc le vérifie — preuve : `data/bureau/tasmota32s3-serveur-debits-pac/debitsVue.be`
- [x] Relancer le banc ; attendu : `BANC_DEBITS_VUE: OK` — preuve : 17 OK, `BANC_DEBITS_VUE: OK` (2026-11-29)
- [x] Écrire `banc_debits_vue.py`, sur le modèle de `banc_debits.py` : lance le `.be`, puis compare octet pour octet les deux
  copies de `debitsVue.be` (témoin : une copie temporaire modifiée d'un caractère doit être déclarée différente), puis des
  mutants qui doivent chacun rendre le banc rouge : nom non échappé, barre en valeur absolue, imprécis non coloré, muet
  affiché normal, point décimal gardé, part tronquée sans `+ 0.5`, âge jamais écrit en minutes, « partiel » oublié
  (texte exact choisi dans le module écrit, présent une seule fois). Code de sortie 0 = vert. — preuve : `outils_docs/scripts_python/berry/banc_debits_vue.py`, 9 mutants (+ « accolade non échappée »)
- [x] Copier le module dans le dossier de l'écran, puis `python outils_docs/scripts_python/berry/banc_debits_vue.py` ;
  attendu : `VERT`, chaque mutant `OK`, témoin d'identité rouge, code 0 — preuve : avant la copie : identité ECHEC, ROUGE, code 1 ; après : VERT, code 0, 9 mutants rouges, témoin d'identité vu (2026-11-29)
- [x] Rendu vu : envelopper `vue_a.html` dans le cadre de la maquette (fonction `cadre()`), Chrome sans tête
  `--window-size=440,900 --screenshot`, profil temporaire nommé `sonde_*`, Chrome arrêté après ; regarder l'image à côté
  de la maquette A (aucun build en cours : vérifié dans la même commande) — preuve : `.superpowers/sdd/debits-pac-deux-cartes/rendu_berry.png` identique à `maquette_a.png`, 4408 octets des deux côtés (2026-11-29)

## A6d — Vue A, acquisition : lignesWeb passe par debitsVue
Fichiers : `data/bureau/tasmota32s3-serveur-debits-pac/debitsFonctions.be` (`debitsFonctions_lignesWeb`), `autoexec.be`
de l'acquisition (liste `demarrage.compile([...], "modules.debits")`), `outils_docs/scripts_python/berry/banc_debits.be`
(section des lignes de la page et cas « nom echappe dans la page »), `banc_debits.py` (liste `MUTANTS`).

Interfaces : consomme `debitsVue.lignes` (A6c). `debitsFonctions.lignesWeb()` garde son nom et rend
`debitsVue.lignes(voies, debitsFonctions.fenetre(), age)`, avec `voies[i]` = `{"nom": debitsFonctions.voie(i)["nom"],
"q": debits[i], "muet": muets[i], "imprecis": debitsFonctions.imprecis(debits[i])}` et `age` =
`(tasmota.millis() - releve["t"]) / 1000`, `nil` sans relevé. `controleDebits.web_sensor` ne change pas.

- [x] Adapter `banc_debits.be` : le faux dossier de modules reçoit `debitsVue.be` ; les cas existants vérifient le nouveau
  HTML (« 7 lignes », `Départ 1` avec `1,00` et `67 %`, `imprécis`, `-,--`, `capteur muet ?` sur la voie 1 seulement,
  nom échappé en ligne 6) ; nouveau cas « âge du pied » (relevé il y a 4 s -> `il y a 4 s`) — preuve : `banc_debits.be` : `debitsVue.be` dans le faux dossier de modules, cas « page (vue A) : nom par defaut, debit a virgule et part » et « page : age du pied, releve il y a 4 s » (les cas imprécis, sans mesure, muet et nom échappé gardés)
- [x] `python outils_docs/scripts_python/berry/banc_debits.py` ; attendu : ROUGE sur ces cas (ancien rendu) — preuve : 2 ECHEC, exactement ces deux cas, `BANC_DEBITS (enveloppe): ROUGE`, code 1 (2026-11-29)
- [x] Remplacer le corps de `debitsFonctions_lignesWeb` (l'échappement des noms part dans `debitsVue`), ajouter
  `"debitsVue"` à la liste compilée de l'autoexec, retirer de `MUTANTS` le témoin « nom non echappe » (déplacé en A1) — preuve : `debitsFonctions.be::debitsFonctions_lignesWeb` appelle `debitsVue.lignes` ; `autoexec.be` de l'acquisition compile `debitsVue` ; témoin « nom non echappe » retiré de `banc_debits.py` (il vit dans `banc_debits_vue.py`) ; `verifie_berry.py` : 0 erreur, 0 avertissement
- [x] `python outils_docs/scripts_python/berry/banc_debits.py` puis `banc_debits_vue.py` ; attendu : `VERT` deux fois ;
  `wc -l debitsFonctions.be` < 500 — preuve : `banc_debits.py` VERT (131 contrôles OK), code 0 ; `banc_debits_vue.py` VERT, code 0 ; `debitsFonctions.be` 484 lignes (2026-11-29)

## A6e — Vue A, acquisition : lignes natives masquées
Fichiers : `data/bureau/tasmota32s3-serveur-debits-pac/controleDebits.be` (`init`), `_persist.json` de l'acquisition,
`banc_debits.be` (section du driver), `outils_docs/reference_berry/DEBITS_PAC.md`.

Interface : clé `modules.debits.environnement.debitmetres.affichageWebSensor`, `"ON"` ou `"OFF"`, absente = `"ON"`.
`controleDebits.init` envoie `WebSensor96 <valeur>` par `tasmota.cmd(..., boolMute)`, comme `configDevices.be` le fait
pour `WebSensor1` des compteurs.

- [x] Cas du banc, section du driver : clé à `OFF` -> `WebSensor96 OFF` dans `global.CMDS` ; clé absente ->
  `WebSensor96 ON` (le cas existant « calibrage du FlowRateMeter neutralise » compare toute la liste `global.CMDS` : l'étendre) — preuve : `banc_debits.be` : cas « calibrage du FlowRateMeter neutralise ; lignes FlowRateMeter de la page gardees (cle affichageWebSensor absente) » (`WebSensor96 ON`) et « debitmetres.affichageWebSensor OFF : WebSensor96 OFF a l'init »
- [x] Lancer `banc_debits.py` ; attendu : ROUGE sur ces cas — preuve : ces 2 cas ECHEC, `BANC_DEBITS (enveloppe): ROUGE` (2026-11-29)
- [x] Ajouter l'envoi dans `controleDebits.init` ; relancer ; attendu : `VERT` — preuve : `controleDebits.be::init` envoie `WebSensor96` ; `banc_debits.py` VERT, 132 contrôles OK, code 0 ; repris après la relecture finale (le banc lisait le vrai bloc, passé à `OFF` à l'étape suivante, et n'avait pas été relancé) : cas « clé absente » joué sur la copie, cas « vrai persist : debitmetres.affichageWebSensor OFF », `controleDebits.be::web_sensor` protégé (une erreur par message, rien d'envoyé à moitié), 135 contrôles, VERT, code 0
- [x] Persist de l'acquisition : `diverses.affichageTempESP32` de `"ON"` à `"OFF"`, et `"affichageWebSensor": "OFF"` ajouté
  au bloc `modules.debits.environnement.debitmetres` ; relu par `garde_lecture.py --lire ... --cle` (deux valeurs `OFF`) — preuve : les deux clés relues `"OFF"` par `garde_lecture.py --lire ... --cle` ; JSON valide, fins de ligne CRLF gardées
- [x] Assistant persist (7900) : si `modele_persist.json` décrit `affichageWebSensor` pour les compteurs (lu par
  `garde_lecture.py --lire ... --cle`), y décrire la même clé pour les débitmètres ; sinon le noter ici, sans rien changer — preuve : `outils_docs/schemas/modele_persist.json` : groupe des débitmètres `{"affichageWebSensor": "OFF"}`, comme les compteurs (3 lignes) ; bancs de l'assistant `modele`, `fidelite`, `elements` et `generation` rouges, mais aucun de leurs 28 échecs ne cite ces clés (écarts du parc venus d'autres chantiers, voir Améliorations restantes)
- [x] `DEBITS_PAC.md` : une phrase sur la nouvelle clé et sur la vue A de la page d'accueil — preuve : `outils_docs/reference_berry/DEBITS_PAC.md`, § L'acquisition en détail, ligne « Sorties »

## A6f — Vue A, écran 7B : sa page d'accueil
Fichiers : `data/bureau/tasmota32s3-ecran-debits-pac/ecranDebitsFonctions.be` (nouvelle `lignesWeb`),
`controleEcranDebits.be` (nouveau `web_sensor`), `autoexec.be` de l'écran (liste `demarrage.compile([...],
"modules.ecranDebits")`), `_persist.json` de l'écran, `outils_docs/scripts_python/berry/banc_ecran_debits.be`.

Interfaces : consomme `debitsVue.lignes` (A6c). `ecranDebitsFonctions.lignesWeb(now)` (`now` = secondes,
`tasmota.rtc()["local"]`, comme `modele`) rend `debitsVue.lignes(voies, reglage("fenetre"), age(now))`, avec `voies[i]` =
`{"nom": nom de l'entrée i + 1 (défaut « Débit n », même règle que modele), "q": debits(now)[i], "muet":
etats(now)["muets"][i], "imprecis": frais ? etats["imprecis"][i] : imprecis(q)}`.
`CONTROLE_EcranDebits.web_sensor()` envoie chaque ligne par `tasmota.web_send`, dans un `try` : `self.echec("web",
...)` et `self.retabli("web", ...)`, comme `every_second`.

- [x] Cas du banc, section « modele d'ecran » (mêmes valeurs posées par `poseTout`) : « lignesWeb : 7 lignes »,
  `123,45` en voie 1, `capteur muet ?` en voie 2, `imprécis` en voie 3, `il y a 0 s` dans le pied ; section du driver :
  « web_sensor : 7 lignes envoyées » (faux `tasmota.web_send` qui empile) et « web_sensor protégé » (`lignesWeb`
  remplacée par une fonction qui lève : aucune exception remontée, une seule ligne d'erreur sur deux appels) — preuve : `banc_ecran_debits.be` : `debitsVue.be` dans le faux dossier de modules, faux `tasmota.web_send` ; cas « lignesWeb (vue A) : 7 lignes, 123,45 en voie 1, voie 2 muette, voie 3 imprecise, releve il y a 0 s », « web_sensor : 7 lignes de la vue A envoyees, aucun log » et « web_sensor : persist illisible, aucune exception remontee, une seule erreur sur deux appels »
- [x] `python outils_docs/scripts_python/berry/banc_ecran_debits.py` ; attendu : ROUGE sur ces cas — preuve : `attribute_error: module 'ecranDebitsFonctions' has no member 'lignesWeb'`, ROUGE (2026-11-29)
- [x] Écrire `ecranDebitsFonctions_lignesWeb`, le `web_sensor` du driver, ajouter `"debitsVue"` à la liste compilée de
  l'autoexec ; relancer ; attendu : `VERT` — preuve : `ecranDebitsFonctions.be::ecranDebitsFonctions_lignesWeb` et `nomVoie` (nom partagé avec `modele`, le témoin « nom du persist ignore » vise `nomVoie`), `controleEcranDebits.be::web_sensor` protégé par `echec`/`retabli`, `debitsVue` compilé par l'autoexec ; `banc_ecran_debits.py` VERT, 164 contrôles, code 0 ; `verifie_berry.py` 0 erreur
- [x] Persist de l'écran : `diverses.affichageTempESP32` de `"ON"` à `"OFF"` ; relu par `garde_lecture.py --lire ... --cle` — preuve : relu `"OFF"` par `garde_lecture.py --lire ... --cle diverses.affichageTempESP32` ; fins de ligne CRLF gardées
- [x] Même HTML des deux côtés : dans `banc_debits_vue.be`, un cas qui charge les deux copies et compare leurs sorties
  pour les mêmes voies (redondant avec l'identité des fichiers, mais il attrape une copie chargée depuis un mauvais chemin) — preuve : fait dans `banc_debits_vue.py` : le banc Berry tourne aussi sur la copie de l'écran, par son propre chemin (« copie de l'ecran 7B chargee par son propre chemin : memes lignes, banc vert »), VERT code 0

## A6g — Vue A, démarrage des deux cartes et documents
Fichiers : `outils_docs/scripts_python/berry/bouchons_berry/demarrage/tasmota32s3-bureau-serveur-debits-pac.txt` et
`tasmota32s3-bureau-ecran-debits-pac.txt`, `.claude/skills/bancs/SKILL.md` (ligne des binômes de carte).

- [x] `python outils_docs/scripts_python/berry/banc_demarrage.py --carte tasmota32s3-bureau-serveur-debits-pac` puis
  `--carte tasmota32s3-bureau-ecran-debits-pac` (variantes `haspmota` et `lvgl` de l'écran) ; lire le diff : seul écart
  admis, `debitsVue` compilé ; puis `--enregistre` ; relancer : vert — preuve : écart lu : seuls `/debitsVue.bec` compilé et les noms de ses fonctions déclarés (plus `ecranDebitsFonctions_lignesWeb` et `_nomVoie` sur l'écran), rien de retiré ; `--enregistre` puis VERT, code 0, pour les deux cartes (2026-11-29)
- [x] Skill `bancs` : `banc_debits_vue.py` ajouté à la ligne des binômes de carte (`debitsVue.be` des deux dossiers) — preuve : `.claude/skills/bancs/SKILL.md`, ligne des binômes de carte : `debitsVue.be` et `banc_debits_vue.py`
- [x] `python outils_docs/scripts_python/maintenance/verifie_references_docs.py` ; attendu : code 0 — preuve : code 0, 91 documents, 0 défaut ; `CARTE_MODULES_BERRY.md` régénéré par `carte_modules_berry.py` (78 modules, `debitsVue` compté)

## A6h — Vue A, sur les cartes, commit
- [x] Noms des pièces (demande de l'utilisateur du 2026-11-29 : « Débit » + pièce, d'après `outils_docs/plan_maison/placement.json`) dans les deux persists ; sur la dalle (« les noms des pièces doivent également être notés sur l'écran LCD »), pièce seule par `ecranDebitsFonctions.nomDalle` (choix de l'utilisateur), colonne de nom de la page 1 à 260 px et barre à 452 px, nom de la page 2 en Roboto Condensed 20, par l'atelier des écrans (`ecran.json` puis `pages.jsonl` et `ecranLvgl.be` régénérés) — preuve : (2026-11-29) noms relus par chemin JSON (12 blocs sur l'acquisition, 6 sur l'écran) ; témoin de l'atelier vide (description inchangée = 0 fichier changé), puis 18 objets changés ; largeurs mesurées sur la TTF (250 px au plus en 28, 184 px en 20) ; `banc_ecran_debits.py` VERT 167 vérifications (rouge vu avant `nomDalle`) + témoins « prefixe garde sur la dalle », « prefixe retire sur la page web », « numero seul affiche », « libelle vide », témoin des polices reporté de la taille 24 à la 16 (plus de taille 24 entière dans `pages.jsonl`) ; `banc_debits.py` VERT ; `banc_demarrage.py` VERT pour les deux cartes (écran réenregistré, seul écart : `ecranDebitsFonctions_nomDalle`)
- [x] Noms vus sur la dalle après l'envoi du FS : pages 1 et 2, aucun nom coupé ni débordant — preuve : (2026-11-29, 21:14) captures `lv.screenshot()` par `atelier_ecrans_capture.capture` des pages 1 et 2 (le BMP sort retourné, redressé pour la lecture) : les six pièces sur une ligne, « Salon + Salle à manger » loin de la barre en page 1, dans sa colonne en page 2 ; `Br ecranDebitsFonctions.nomDalle(1)` sur la carte = « Cuisine + WC », `nomVoie(6)` = « Débit Chambre Axel & Gaël »
- [x] Avec l'accord de l'utilisateur, envoi du FS des deux cartes par la page Build (:7700, onglet Fichiers) ; persist changé : supprimer persist et autoexec, redémarrer, renvoyer, relire (règle du dépôt) ; place libre (`UfsFree`) comparée à l'image avant l'envoi — preuve : (2026-11-29) `UfsFree` 11 020 Ko (écran) et 10 680 Ko (acquisition) pour des dossiers de 331 et 142 Ko ; `display.ini` et `preinit.be` de la carte comparés au dépôt avant l'envoi (identiques : réglages d'horloge en essai non touchés) ; série 29620 (écran, 192.168.0.51, SUCCESS, BootCount 30, `pages.jsonl`, `autoexec.be`, `display.ini`, `preinit.be` relus identiques au dépôt) et série 29934 (acquisition, 192.168.0.68, SUCCESS, BootCount 3), persist envoyé en dernier avec rechargement de Berry (`build_ota_fs`). Après l'envoi, l'écran garde « voie Serial » environ 70 s au démarrage (fiche de l'acquisition pas encore prise en compte, 4 `TERMINE_EN_VOL` de 21:12:28 à 21:13:26), puis « voie UDP, IP 192.168.0.68 (apprise) » à 21:13:20 et plus aucun abandon (13 FC16 et 16 FC04 reçus de 21:13:30 à 21:15:56)
- [x] Page d'accueil des deux cartes vue dans Chrome : vue A, plus de température de l'ESP32 ni de lignes FlowRateMeter ; télémétrie `tele/.../SENSOR` toujours complète (bloc `DEBITS`, `FlowRateMeter`) ; image comparée à la maquette — preuve : (2026-11-29, 21:23) captures Chrome headless des deux pages d'accueil : vue A (point, nom complet « Débit … », valeur, L/min, barre, état ; total ; « mesure toutes les 10 s · il y a N s »), conforme à la maquette A ; `/?m=1` des deux cartes : 0 ligne de température ni de FlowRateMeter ; `WebSensor96` = `!96` et `SetOption146` OFF sur les deux ; `Status 10` de l'acquisition : `COUNTER`, `Débit` (le FlowRateMeter, nom traduit) et `DEBITS`. Effet à savoir : `SetOption146` OFF retire aussi la température de l'ESP32 de la télémétrie `SENSOR` des deux cartes
- [x] Sur demande de l'utilisateur : agents `controleur-secrets`, `verificateur-solidification` et `relecteur-berry` sur le lot, puis `/commite` — preuve : (2026-11-29) solidification « aucun bloquant », relecture Berry « aucun bloquant » (bloc TAILLE DU BINOME de controleModbus.be régénéré), secrets « rien à signaler » ; commits 305e64d27, f37f6d987, 8cc6dd57d (non poussés)
- [x] Cocher en A6 l'étape « Vue A réalisée » avec la preuve — preuve : (2026-11-29) étape A6 « Vue A réalisée » cochée avec ses preuves (bancs, séries 29620 et 29934, captures Chrome)

## A6i — Relevé des débits réglé depuis la dalle et la page web du 7B
Demandes de l'utilisateur du 2026-11-30 : « Fenêtre de mesure » n'est pas parlant ; la fréquence de relève (durée de mesure
de l'acquisition, plus longue = plus précise à petit débit) se règle aussi depuis la dalle ; l'en-tête le montre ; tout ce
qui se règle sur la dalle se règle aussi sur la page web. Choix du 2026-11-30 : libellé « Relevé des débits », 1 s par appui,
en-tête « relevé il y a 4 s sur 10 s ». Conception (reprise de la liaison proposée en A6b) : l'acquisition est la seule
source et annonce sa durée dans les bits 16 à 21 du mot d'états (4710), avec un push dès qu'elle change ; la dalle et la page
du 7B la demandent par le relais HTTP de la simulation (`ReglageDebits fenetre <s>`), le réglage du persist du 7B n'est plus
qu'un secours si rien n'est annoncé ; page web du 7B : relevé, veille et luminosité en - / + (cible portée par le bouton),
puis la simulation.
- [x] Acquisition : durée annoncée dans le mot d'états, push immédiat à `ReglageDebits fenetre` ; `banc_debits.py` avec témoins — preuve : (2026-11-30) `debitsFonctions.be::publieModbus` (bits 16 à 21) et branche FENETRE de `reglageDebits` (push si `modbus` ON) ; `banc_debits.py` VERT, 142 vérifications, 56 témoins rouges dont « durée de relevé absente du mot d'états », « pas de push au changement de durée », « push au changement de durée même ModBus coupé »
- [x] 7B : module de relais vers l'acquisition (IP, envoi différé, durée annoncée, demandée, affichée), réglage « fenetre » relayé
  par la dalle, la commande et la page ; fraîcheur et pastille sur la durée annoncée ; `banc_ecran_debits.py` avec témoins — preuve : (2026-11-30) nouveau module `ecranDebitsAcquisition.be` (relais commun, la simulation y passe) ; `ecranDebitsFonctions.be::fixe`, `::courant`, `::ajuste` ; `controleEcranDebits.be::web_sensor` (dbReg) ; page QR sortie dans `ecranDebitsQr.be` (limite des 500 lignes : 514 -> 451) ; `banc_ecran_debits.py` VERT, 206 vérifications, 174 témoins rouges dont 15 du module d'acquisition (« demande close sans confirmation », « demande sans délai d'abandon », « bits de la durée décalés »...)
- [x] Page web du 7B : réglages - / + (relevé, veille, luminosité) dans la vue A ; pied « relevé il y a N s sur M s » sur les
  deux pages ; `banc_debits_vue.py` avec témoins — preuve : (2026-11-30) `debitsVue.be::lignes` (5e paramètre `reglages`) et `::bouton`, copies identiques sur les deux cartes ; `banc_debits_vue.py` VERT, 29 vérifications, 16 témoins rouges dont « bouton à la borne garde une cible », « pied sans la durée du relevé »
- [x] Dalle : « Relevé des débits », sous-titre, en-tête et bandeau de simulation élargis (atelier des écrans, témoin d'écriture) — preuve : (2026-11-30) témoin : la description actuelle régénérait `pages.jsonl` et `ecranLvgl.be` à l'identique ; écrit par `atelier_ecrans_ecriture.ecrit` (4 lignes par fichier : id 21 et 25 de la page 3, bandeau id 6 à 410 px et texte id 8 à 340 px, mesurés avec la police de la dalle : 325 px au plus, total à droite dès 672 px) ; `banc_ecran_debits.py` : polices sans faute, 26 clés du modèle décrites
- [x] Démarrage des deux cartes, `verifie_berry.py`, documents (`DEBITS_PAC.md`, `COMMANDES.md`, aides) — preuve : (2026-11-30) `banc_demarrage.py` VERT sur les 8 cartes après réenregistrement des deux références, écart relu : 7B +2 `.bec` (`ecranDebitsAcquisition`, `ecranDebitsQr`), +14 globales, -3 (QR et envoi déplacés) ; acquisition +1 (`debitsVue_bouton`) ; `verifie_berry.py` : 16 fichiers, 0 erreur ; `verifie_references_docs.py` : 0 défaut ; `DEBITS_PAC.md` (durée de relevé), `COMMANDES.md`, aide `ReglageEcranDebits fenetre` ; `CARTE_MODULES_BERRY.md` régénérée
- [x] Avec l'accord de l'utilisateur : FS des deux cartes (l'image du 7B porte `ecranDebitsAcquisition.be` et `ecranDebitsQr.be`), essai : dalle - / +, page web, en-tête, pastille à 2 relevés manqués ; `ReglageEcranDebits` (champ `fenetre`) et l'en-tête restent sur la durée annoncée pendant plusieurs relevés RS485 de suite, pas seulement après un push. Fait le 2026-11-30 (acquisition derrière le 7B, relevés par UDP : câble RS485 pas posé) : FS des deux cartes en place ; page web `/?m=1&dbReg=fenetre:12` → « RELAIS_ACQUISITION: « fenetre 12 » envoye a l'acquisition (192.168.4.2) » (09:08:23), puis `ReglageEcranDebits` et `ReglageDebits` de l'acquisition à 12 sur six lectures de 09:08:32 à 09:09:19, `ecranDebitsAcquisition.annoncee()` = 12 sur le 7B ; remis à 10 de la même façon, relu à 10 des deux côtés. Restent la dalle (- / +, en-tête, pastille) et les relevés RS485 — preuve : 2026-12-10, dalle (- / +, en-tête, pastille) vérifiée par l'utilisateur sur le 7B ; les relevés RS485 de suite acquis à l'essai « RS485 seul » de l'A5 (câble posé, constaté par l'utilisateur le 2026-12-10)

## A6j — Âge réel du relevé : compteur de mesures dans le mot d'états
Constat du 2026-12-06 (question de l'utilisateur : « relevé il y a xx s sur 60 s », xx ne dépasse jamais 10) : l'âge affiché
(`ecranDebitsFonctions::ecranDebitsFonctions_age`) est celui de la dernière LECTURE par le 7B (`constateA`, remis à l'heure par
le maître ModBus à chaque push ET à chaque relevé périodique, `drivers.ModBus.periodeReleve` = 10 s dans le persist du 7B), pas
celui de la mesure de l'acquisition (une par minute à 60 s). Choix de l'utilisateur du 2026-12-06 : compteur de mesures.
- [x] Acquisition : numéro de mesure dans les bits 22 à 27 du mot d'états — preuve : `banc_debits.py` VERT le 2026-12-07, détail ci-dessous.
  (0 à 63, +1 à chaque `debitsFonctions::mesure`,
  inchangé par un push de changement de mode ou de réglage) ; reste sous `SENTINELLE_UINT32` ; banc `banc_debits.py` (numéro
  qui avance d'une mesure à l'autre, repasse de 63 à 0, inchangé par `ReglageDebits fenetre`, témoins). Détail :
  `debitsFonctions::debitsFonctions_mesure` et `debitsFonctions_publieModbus` ; `banc_debits.py` ROUGE avant le code (6 tests),
  VERT après, 3 mutants rouges (numéro absent, sans retour à 0, qui n'avance pas) ; le test « fenetre 1 refusée » suivait la
  fenêtre du vrai persist (60 s depuis d3ccf9e8e), il compare désormais à la valeur d'avant (2026-12-07)
- [x] 7B : heure de la mesure notée quand le numéro change — preuve : `banc_ecran_debits.py` VERT le 2026-12-07, détail ci-dessous.
  (push ou relevé), âge = temps depuis cette heure ; acquisition
  d'avant (bits 22 à 27 jamais changés) : repli sur `constateA` comme aujourd'hui ; la fraîcheur (« périmé ») garde
  `constateA` (une acquisition qui répond est vivante) ; banc `banc_ecran_debits.py` (relevé de la même mesure : âge qui
  continue à monter jusqu'à la fenêtre ; nouvelle mesure : âge à 0 ; repli ; témoins). Détail :
  `ecranDebitsAcquisition::ecranDebitsAcquisition_ageMesure` (date = `constateA` du relevé qui change le numéro ; repli sans
  changement vu, heure future ou de plus d'un jour), appelée par `ecranDebitsFonctions::ecranDebitsFonctions_modele` (texte
  seulement, pastille sur `age`) et `ecranDebitsFonctions_lignesWeb` ; `memoPage` et `memoRegles` gardent `age` ;
  `banc_ecran_debits.py` ROUGE avant le code (4 tests), VERT après (272 vérifications), 10 mutants A6j rouges ;
  `banc_demarrage.py` VERT (référence du 7B : +1 globale `ecranDebitsAcquisition_ageMesure`) ; bancs voisins VERTS
  (debits_wifi, equilibrage, simulation, vue, memo, dalle_memo, pression_circuit) ; `banc_ecran_lvgl.py` ROUGE sur l'interface
  LVGL générée non régénérée (pages, objets, polices), sans lien avec A6j ; `verificateur-solidification` et `relecteur-berry`
  sans bloquant (2026-12-07)
- [x] Docs, relectures, commit, FS des deux cartes, essai à 60 s — preuve : commit 857e9664a ; FS le 2026-12-07, détail ci-dessous.
  (`DEBITS_PAC.md`, conception de la liaison en A6b) ; avec l'accord de l'utilisateur, FS des
  deux cartes ; essai à 60 s : le bandeau monte jusqu'à environ 60 s puis revient à 0. Détail : FS par la page Build, accord
  de l'utilisateur (« oui, envoie les deux FS ») : acquisition 20:30-20:34 (SUCCESS, fenêtre 60 gardée, numéro de mesure lu
  dans le mot d'états du 7B : 1 puis 2), 7B 20:57-21:00 après les commits des autres sessions sur ses fichiers (1e483d03d,
  86e30de26 ; SUCCESS, BootCount 117). Sur le 7B, `ageMesure` relevé toutes les 10 s : 1, 12, 23, 34, 45, 56 puis 7 (numéro
  27 → 28), pendant que l'âge du relevé restait de 0 à 9 s ; texte du modèle de la dalle : « relevé il y a 13 s », « 34 s »,
  « 55 s sur 60 s ». Vu par la console (modèle transmis à la dalle), pas à l'œil sur la dalle

## A7 — Pose, étalonnage et documentation
- [ ] Débit affiché par la PAC relevé AVANT la pose des capteurs (référence)
- [ ] Pose sur la nourrice, 6 voies affichées et nommées sur l'écran et la page de l'acquisition
- [ ] Débit de la PAC relevé APRÈS la pose : au-dessus de son minimum constructeur, aucun défaut de débit sur une semaine
- [ ] Contrôle de cohérence : somme des 6 débits contre le débit de la PAC, K corrigé par `ReglageDebits` si besoin
- [ ] Mode d'emploi `outils_docs/reference_berry/DEBITS_PAC.md` complété par l'étalonnage réel ; `verifie_references_docs.py` 0 défaut. Fiche à remplir prête le 2026-12-11 (`DEBITS_PAC.md`, puce « Étalonnage à la pose » : relevés avant et après,
  méthode du seau, correction commune des K, tableaux) ; reste à y porter les mesures réelles
- [ ] Commit par `/commite`

## A8 — Plans rattachés
- [ ] `tasks/plans/atelier-ecrans.md` réalisé et clos (preuve attendue : essai réel de son A20 sur l'écran des débits)
- [ ] `tasks/plans/historique-debits.md` : son A4 (essai sur l'acquisition)
- [x] `tasks/plans/equilibrage-par-la-carte.md` : son A5 (FS envoyé, bouton « Équilibrage » depuis le téléphone, favori vers `/equilibrage`, tas mesuré avant et après) — preuve : 2026-12-10, constaté par l'utilisateur ; plan clos le 2026-12-10

## A9 — Mémo d'équilibrage guidé, servi par le 7B
Demande de l'utilisateur du 2026-11-29 : un mémo pas à pas pour équilibrer la nourrice et les radiateurs (vérifications et
réglages par défaut avant de commencer, étapes à cocher qui peuvent lancer des commandes, départs favorisés et défavorisés
repérés sur les mesures, conseil d'ouvrir ou de fermer telle branche, place pour la loi d'eau quand les thermomètres départ
et retour de la PAC seront posés), sur la dalle et sur une page web ; plusieurs visuels à proposer. Réponses du 2026-11-29 :
guide `/equilibrage` et mémo **fusionnés en une page servie par le 7B** (l'acquisition, derrière le NAPT du 7B, n'est pas
joignable depuis le Wi-Fi de la maison) ; dalle : **liste à cocher à gauche, un conseil par départ à droite** ; vannes de la
nourrice **sans graduation** (conseils en fractions de tour, comptées depuis la vanne fermée) ; cibles tirées de la
**puissance des radiateurs** (estimateur existant, Q = P / (1,163 × ΔT)). Reprend l'étape A5 restante du plan
`equilibrage-par-la-carte` (à clore ensuite, bilan compris).
- [x] Recherche (méthodes proportionnelle et par ΔT, perte de charge en Q², règles de conseil, loi d'eau de la Daikin HT 1re génération) et maquettes : plusieurs visuels de la page web et de la dalle, choix de l'utilisateur — preuve : (2026-11-30) recherche `outils_docs/chauffage/RECHERCHE_MEMO_EQUILIBRAGE_2026-11-29.md` (24 étapes en 5 phases, règles R0 à R15, λ = (Q/ΣQ)/(P/ΣP), [A-02], [E-04], loi d'eau [3-00] à [3-03]) ; six maquettes `outils_docs/equilibrage_memo/maquettes_memo.html` et `captures/` ; choix de l'utilisateur du 2026-11-30 (consignés dans le `README.md` du dossier) : page web A (tableau de bord), dalle D3 (tuiles à mots, étape en cours agrandie), conseil grisé pendant le minuteur (R8), estimateur de puissance aussi sur la dalle. Reste à mesurer : le nombre de tours d'une vanne grande ouverte (hypothèse des maquettes : 3)
- [x] Conception écrite (`docs/superpowers/specs/`), approuvée par l'utilisateur, puis étapes de réalisation détaillées ici — preuve : (2026-11-30) `docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md`, relue par un bâtisseur sans contexte (10 questions : 9 tranchées dans la conception, 1 posée à l'utilisateur : état en `/json`, exception datée au §3 bis de `SOLIDIFICATION_BERRY.md`) ; approuvée par l'utilisateur le 2026-11-30 (« Conception validée ») ; étapes en A9a à A9d
- Note du 2026-11-30 : maquettes faites (`outils_docs/equilibrage_memo/maquettes_memo.html`, captures et `README.md` : web A, B, C ; dalle D1, D2, D3), choix de l'utilisateur à recueillir. Pendant une simulation (A2b), la page `/equilibrage` montre les débits fictifs sans le dire : le mémo devra lire le drapeau `Simulation`. MIN_FLOW de la PAC inconnu (à demander à Daikin)

## A9a — Mémo, moteur : cases, état, règles et leur banc
Conception : `docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md` (la lire avant chaque action A9). Prérequis : le
lot A6i est commité (accord du 2026-11-30) ; aucune ligne du mémo avant.

Contraintes communes (valent pour A9a à A9d) :
- Modules dans `data/bureau/tasmota32s3-ecran-debits-pac/`, ajoutés à `demarrage.compile([...], "modules.ecranDebits")` de
  l'autoexec du 7B, jamais dans `data/fs`. Fichiers sous 500 lignes. Logs : `ecranDebitsFonctions.log`, préfixes
  `MEMO_EQUILIBRAGE:` et `MEMO_EQUILIBRAGE_ERREUR:`, pas d'`info` dans `every_second` ni `web_sensor`.
- Berry : aucune variable nommée comme un builtin, `import` en tête de chaque fonction, appels `module.fonction`, pas de
  `{n,m}` dans une regex. Aucun appel HTTP ni écriture de fichier dans un toucher, `web_sensor` ou `every_second` : timers.
- Temps : `now` = epoch en s, comme `ecranDebitsFonctions.debits(now)` ; `dernier` et les photos en epoch.
- Seuils exacts (conception, § Les règles) : pas 1 huitième si |e| < 0,20, 2 si < 0,40, sinon 4 ; R3 et R5 au-dessus de
  1,10 ; R4 sous 0,90 ; R7 sous 0,85 ; R6 ≤ 0,10, ≤ 0,15 après 2 tours sans gain (gain < 0,02) ; R0 baisse > 50 % en
  moins de 60 s ; R1 max/min > 1,05 sur 120 s ; R2 sous 2 ou au-dessus de 25 L/min ; R8 60 s froid, 300 s chaud ; R9
  2 départs ouverts au moins, `minFlow × 1,1` ; R10 hausse < 25 %.
- Aucun banc Berry sur le vrai `data/fs` ni Chrome pendant un build (vérifier `pio.exe`/`scons.exe` dans la même commande).
- Commits : seulement par `/commite`, sur demande de l'utilisateur.

Points de vigilance (entrées que la conception ne cite pas, chacune couverte par un cas nommé du banc) :
1. Acquisition muette en pleine séance (six débits `nil`) : ni conseil ni exception, message « pas de mesure » (« séance sans mesure »).
2. Horloge pas encore à l'heure ou `dernier` dans le futur (carte redémarrée avant le NTP) : attente bornée à R8, jamais
   négative ni infinie (« dernier dans le futur »).
3. Fichier d'état tronqué (5 départs, `cases` qui n'est pas une liste) : valeurs par défaut, fichier renommé, une erreur
   (« fichier tronqué »).
4. Entrées refusées (départ 0 ou 7, rang 5, case inconnue, valeur non entière ou hors bornes, action inconnue) : état
   inchangé, aucune écriture programmée (« entrées refusées »).
5. Quatre vannes fermées sur six et λ_max à 1,30 : aucune fermeture proposée (R9, « deux ouvertes »).

Fichiers : créer `memoCases.be`, `memoEquilibrage.be`, `memoRegles.be` (dossier du 7B),
`outils_docs/scripts_python/berry/banc_memo.be` et `banc_memo.py` ; modifier l'autoexec du 7B, `controleEcranDebits.be`
(`every_second`), la référence `bouchons_berry/demarrage/tasmota32s3-bureau-ecran-debits-pac.txt`.

Interfaces produites (consommées par A9b et A9c) :
- `memoCases.PHASES` (5 titres), `memoCases.CASES` (28 maps `{"n", "phase", "court", "long", "cmd"}`, `cmd` nil, `"o"`,
  `"p"` ou `"f"`, textes de la constante `PH` de la maquette, texte long d'une case éclair = sa bulle `CMD`),
  `memoCases.AVANT` (les 10 lignes `AV`), `memoCases.indice(n)` -> int ou nil.
- `memoEquilibrage.FICHIER = "/json/memoEquilibrage.json"`, `memoEquilibrage.defaut()` -> map (schéma de la conception ;
  radiateur 1 de chaque départ : `a22`, h 600, l 800, 800, 1000, 1100, 1200, 1400 mm, repris de `DEFAUT_RAD` de
  `equilibrage.html`), `memoEquilibrage.etat()` -> map chargée une fois, `memoEquilibrage.change()` (écriture 5000 ms après
  la dernière action, timer `"memoEcriture"`), `memoEquilibrage.agit(action, a, now)` -> nil si fait, sinon le message du
  refus ; `action` parmi `cocher` (`a["n"]`), `fait`, `radiateur` (`d`, `k`, `champ`, `v`), `position` (`d`, `v`),
  `chaud` (`v`), `parametre` (`nom`, `v`), `nouvelle` ; `a` = map de chaînes (POST) ou d'entiers (dalle).
- `memoRegles.TYPES` (table de `equilibrage.html`), `memoRegles.puissance(r)` -> real (W à ΔT 50) ou nil,
  `memoRegles.puissanceDepart(dep)` -> real ou nil, `memoRegles.pas(e)` -> 1, 2 ou 4, `memoRegles.lambdas(q, p)` -> 6
  real ou nil, `memoRegles.conseil(etat, q, now)` -> `{"regle", "depart", "sens", "pas", "texte"}` (`depart` nil sans
  geste), `memoRegles.attente(etat, now)` -> s restantes (0 = libre), `memoRegles.suit(now)` (appelée chaque seconde :
  rien sans nouveau relevé, sinon tampon de 120 s, photo attendue, coche de 3.4, conseil figé), `memoRegles.modele(now)`
  -> map lue par la page et la dalle : `phase`, `etape`, `cochees`, `departs` (6 maps : `nom`, `q`, `lambda`, `ecart`,
  `mot`, `couleur`, `position`, `horsPlage`, `exclu`, `puissance`), `conseil` (`texte`, `depart`, `grise`), `attente`,
  `simulation`, `message`, `photos`, `params`.

- [x] Écrire `banc_memo.be` (arguments : dossier de sortie, dossier des modules ; dernière ligne `BANC_MEMO: OK|ECHEC`) :
  faux `tasmota` (millis, set_timer qui empile, remove_timer, rtc) et faux `ecranDebitsFonctions` (`debits`, `etats`,
  `age`, `nomVoie`) et `ecranDebitsAcquisition` (`annoncee`, `fenetre`, `demandeFenetre` qui note ses appels). Cas, avec
  le jeu de la maquette (6 départs `DEP`, ΣQ 21,3 L/min, ΣP 9 700 W) : « 28 cases, 5 phases, numéros uniques, 4 cases
  éclair » ; « λ de la maquette » (λ à 0,01 près de `DEP`) ; « pas aux seuils » (0,19 -> 1, 0,20 -> 2, 0,39 -> 2, 0,40
  -> 4) ; un cas qui déclenche et un qui ne déclenche pas pour chacune de R0 à R10 ; « R5 sans R7 : 1/8 sur λ_max » ;
  « R8 froid 60 s, chaud 300 s » ; « attente à froid de 120 s (R1) » ; « conseil figé, puis caduc avec message » ;
  « Fait sans conseil refusé » ; « boucle 3.3 à 3.6 » (Fait, attente, 3.4 cochée seule, photo, décoche, tour compté,
  R6 coche 3.6) ; « 1.4 ouvre tout » ; « 2.2 froid, 2.4 chaud » ; « grandeOuverte de 24 à 32 » ; « départ muet exclu » ;
  « débit nul exclu, signalé si pos > 0 » ; « hors plage jamais visé » ; « simulation : Fait, éclair et position
  refusés, case simple acceptée » ; « photo au premier relevé de 30 s seulement » ; « écriture différée unique » ;
  « fichier absent », « fichier illisible renommé » ; « estimateur » (a22 600 × 1000 = 1650 W ; f3 10 éléments = 700 W ;
  connu 1000 W à ΔT 60 = 1000 × (50/60)^1,3 ; h 900 : × 1,5^0,8) ; les 5 points de vigilance — preuve : (2026-11-30) `outils_docs/scripts_python/berry/banc_memo.be`, 94 vérifications dont les 5 points de vigilance et le contrôle de 4.3 (λ qui bouge de plus de 15 %) ; (2026-12-01, relecture `relecteur-berry`) la vigilance 1 était prouvée sur un relevé neuf de six nil, chemin que la carte n'emprunte pas : faux `ecranDebitsFonctions` du banc rendu fidèle à `valeur` (débits nil après 2 durées de relevé), cas « acquisition muette » sur l'âge qui monte, `memoRegles.suit` corrigé (relevé périmé traité une fois, conseil annulé, tampon vidé) ; aussi : conseil annulé jamais refigé dans le même relevé, annonce gardée jusqu'au Fait, favorisée notée fermée = avis R9 ; `banc_memo.py` VERT, 112 vérifications, 25 témoins rouges
- [x] Le lancer avant les modules : `lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_memo.be <sortie> <dossier sans module>` ; attendu : `BANC_MEMO: ECHEC` — preuve : (2026-11-30) sortie « ECHEC module absent » x3, `import_error module 'memoCases' not found`, `BANC_MEMO: ECHEC`
- [x] Écrire `memoCases.be`, puis `memoEquilibrage.be`, puis `memoRegles.be` (en-tête : rôle, conception, cible de log) — preuve : (2026-11-30) `data/bureau/tasmota32s3-ecran-debits-pac/memoCases.be` (75 lignes), `memoEquilibrage.be` (262), `memoRegles.be` (413) ; arbitrages dans le registre `.superpowers/sdd/debits-pac-deux-cartes/progress.md` (R9 sur les autres départs ouverts, R10, bulles de 2.1 et 4.4, 1.4 en simulation)
- [x] Relancer le banc ; attendu : `BANC_MEMO: OK`, chaque cas lu — preuve : (2026-11-30) `BANC_MEMO: OK`, sortie relue ligne à ligne ; deux faux verts corrigés en route (`string.find` rend -1 et non nil : tests en `>= 0` / `< 0`)
- [x] Écrire `banc_memo.py` sur le modèle de `banc_ecran_debits.py` (copie des modules, code de sortie 0 = vert) et ses
  mutants, chacun doit rendre le banc rouge : seuil du pas à 0,25 ; R0 ignorée ; R1 ignorée ; R8 chaud à 60 s ; R9 à 1
  départ ; conseil remplacé en silence ; Fait sans conseil appliqué ; écriture immédiate ; fichier illisible écrasé ;
  départ muet compté ; hors plage visé ; Fait accepté en simulation ; photo sur l'ancienne durée ; position hors bornes
  acceptée ; exposant 0,8 oublié (texte exact pris dans le module écrit, présent une seule fois) ; attendu : `VERT`, code 0 — preuve : (2026-11-30) `python outils_docs/scripts_python/berry/banc_memo.py` : 94 vérifications, 16 témoins rouges (les 15 du plan et « 4.3 sans comparaison »), `VERT`, code 0
- [x] Autoexec du 7B (`memoCases`, `memoEquilibrage`, `memoRegles` compilés) et `controleEcranDebits.every_second`
  (`memoRegles.suit(now)`) ; `banc_ecran_debits.py` VERT ; `banc_demarrage.py --carte tasmota32s3-bureau-ecran-debits-pac`,
  écart relu (+3 `.bec`, globales du mémo) puis `--enregistre` ; `verifie_berry.py` 0 erreur ; `wc -l` < 500 — preuve : (2026-11-30) `autoexec.be` du 7B, `controleEcranDebits.be::every_second` (try propre, clé d'échec `memo`) ; `banc_ecran_debits.py` VERT (207, faux `memoRegles` et cas « memoRegles.suit appelé à l'heure locale ») ; `banc_demarrage.py --carte tasmota32s3-bureau-ecran-debits-pac` : écart relu (+3 `.bec`, +42 globales toutes préfixées `memo`, une globale `cases` renommée `memoCases_liste`), `--enregistre`, puis VERT ; `verifie_berry.py` 0 erreur, 0 avertissement ; lignes : 75, 262, 413, banc 493

## A9b — Mémo, page web `/equilibrage` du 7B
Fichiers : créer `memoPage.be`, `memo.html`, `memo.js` (dossier du 7B, rangés en `/sd/html` et `/sd/js` au démarrage) ;
modifier `controleEcranDebits.be` (`web_add_handler`, `web_add_main_button`), l'autoexec du 7B, `banc_memo.be` et
`banc_memo.py`, `outils_docs/reference_berry/DEBITS_PAC.md`, une ligne d'`outils_docs/INDEX.md` (§ 2, débits).

Interfaces : consomme `memoRegles.modele`, `memoEquilibrage.agit`, `memoCases.CASES` (A9a). Produit
`memoPage.traite(methode, args, referer, now)` -> `[code, corps, type]` (testable sans serveur web), et `memoPage.route()`
qui l'appelle et répond. `GET` sans Referer : page de relais sans donnée (`equilibragePage.be::envoieRelais` de
l'acquisition), puis `webserver.check_privileged_access()` dans `route` ; `GET` : `memo.html` puis `memo.js` ; `?f=cases` ; `?f=etat` ; `POST` : `agit`, 200 ou 400 avec le message.

- [x] Cas du banc : « relais sans Referer » (aucun débit dans la réponse) ; « f=cases : 28 » ; « f=etat : clés du
  modèle » ; « POST cocher 1.1 : 200, case cochée, écriture programmée » ; « POST inconnu : 400, état inchangé » ;
  « nom de départ avec < et & échappé dans f=etat » ; lancer : rouge attendu, puis écrire `memoPage.be`, vert — preuve : (2026-12-01) section « page /equilibrage » de `banc_memo.be` (9 cas, dont relais en ?r=1, clé en trop, clé manquante) ; rouge sans le module (`import_error module 'memoPage' not found`), puis `BANC_MEMO: OK` (108 vérifications)
- [x] Mutants de `banc_memo.py` : relais oublié ; action inconnue acceptée ; nom non échappé ; attendu : chacun rouge — preuve : (2026-12-01) `banc_memo.py` VERT, 22 témoins rouges dont « relais oublié », « champ inattendu accepté » (l'action inconnue est refusée deux fois, par la liste blanche puis par `agit` : arbitrage au registre) et « nom non échappé »
- [x] `memo.html` et `memo.js` : vue A de la maquette (en-tête, 5 phases dépliables, 6 barres de λ avec bande ±10 %,
  conseil, minuteur, photos, positions corrigeables par 1/8, estimateur, loi d'eau en lecture, « Nouvelle séance » avec
  confirmation), relecture de `?f=etat` toutes les 2 s, mode téléphone à 390 px — preuve : (2026-12-01) `data/bureau/tasmota32s3-ecran-debits-pac/memo.html` (76 lignes) et `memo.js` (204, `node --check` OK) ; route et bouton « Équilibrage » dans `controleEcranDebits.be::web_add_handler` et `::web_add_main_button` ; carte des radiateurs = éditeur des radiateurs de chaque départ, avec le facteur des températures réelles indicatif (non envoyé)
- [x] Sonde Chrome hermétique (`outils_pc/sonde_hermetique.py`) sur un `?f=etat` figé : rendu large et 390 px regardés à
  côté de `captures/web-a.png` et `web-a-tel.png`, console sans erreur, Chrome `sonde_*` arrêté ; aucun build en cours — preuve : (2026-12-01) modèle figé par les vrais modules (script du dossier de travail, faux firmware de `banc_memo_commun.be`), servi par un serveur local ; rendu large (Chrome sans interface, 1180 px) et 390 px (playwright-cli : largeur de défilement 390, aucun débordement ; Chrome sans interface rognait à 390 px) regardés à côté des deux captures ; console vide, hors `favicon.ico` du serveur de sonde ; 3 défauts corrigés (valeurs `undefined` des champs d'un radiateur « connu », note collée, listes tronquées) ; clics rejoués : `action=cocher&n=3.5` et `action=position&d=1&v=23` reçus ; sondes arrêtées, aucun Chrome `sonde_memo` restant ; `sonde_hermetique.py` ne s'applique pas (page de carte, sans barre commune)
- [x] Tailles de `memo.html` et `memo.js` notées ici (à comparer à `UfsFree` en A9d) ; `DEBITS_PAC.md` (mémo, route,
  fichier d'état et son exception) ; ligne d'`INDEX.md` ; `verifie_references_docs.py` 0 défaut ; `banc_demarrage.py` VERT — preuve : (2026-12-01) `memo.html` 10 366 octets, `memo.js` 13 363, modules du mémo 44 029 (`.be`, avant compilation) ; puce « Mémo d'équilibrage guidé » de `DEBITS_PAC.md` (fichier d'état à ne jamais supprimer) ; ligne d'`INDEX.md` § 2 ; `verifie_references_docs.py` : 91 documents, 0 défaut ; `banc_demarrage.py --carte tasmota32s3-bureau-ecran-debits-pac` : écart relu (+`/memoPage.bec`, 7 globales `memoPage_*`), `--enregistre`, VERT ; `banc_ecran_debits.py` VERT (207)

## A9c — Mémo, dalle D3 et page des radiateurs
Fichiers : `outils_docs/atelier_ecrans/cartes/tasmota32s3-bureau-ecran-debits-pac/ecran.json`, `pages.jsonl` et
`ecranLvgl.be` régénérés, `ecranHaspmota.be` (ou un `memoHaspmota.be`), persist du 7B (`modules.ecranSysteme.page` de 4
à 5), `banc_ecran_debits.be` et `.py`, référence de `banc_demarrage`.

Interfaces : consomme `memoRegles.modele` et `memoEquilibrage.agit` (A9a). Pages : 4 Équilibrage, 5 Système, 6 QR code
(`"menu": false`, bouton depuis Système), 7 Radiateurs (`"menu": false`, bouton « Radiateur ? » de la page 4).

- [x] Avec l'accord de l'utilisateur, d'abord : une liste déroulante HASPmota essayée seule sur la dalle (jamais essayée sur le 7B, `tasks/plans/atelier-ecrans.md`), toucher journalisé ; sans succès, la page 7 passe le type par ◀ ▶ — preuve : (2026-12-01) accord du 2026-12-01 ; page 9 créée en RAM par `Br` (aucun fichier écrit, aucune socket ouverte par la carte), `dropdown` p9b2 de 5 types, `text_font` 28 ; l'utilisateur a touché la liste : 8 événements `changed` relevés par une règle `hasp#p9b2`, rangs 0 à 4 et textes exacts (« Fonte 3 colonnes » rang 2, « Puissance connue » rang 4…) ; page 9 et règle retirées, retour en p1, tas 110 Ko. La liste déroulante est retenue, pas de ◀ ▶
- [x] Témoin : la description actuelle régénère `pages.jsonl` et `ecranLvgl.be` à l'identique (`atelier_ecrans_ecriture.prevu`) — preuve : (2026-12-01) `temoin_regen.py` du dossier de travail (`a9c/`) sur `ecran.json` du dépôt : « aucun » fichier changé ; la même description avec un texte de la page 3 modifié : 3 fichiers changés, 2 lignes chacun (le témoin voit l'écart)
- [x] Description : renumérotation, page 4 (sélecteur de phase, 7 lignes de cases, étape agrandie avec Fait, bandeau du conseil, minuteur, 6 tuiles 3 × 2 avec position), page 7 ; écrite par `atelier_ecrans_ecriture.ecrit` ; persist du 7B (page Système à 5) relu par `garde_lecture.py --lire ... --cle modules.ecranSysteme.page` — preuve : (2026-12-01) `a9c/decrit.py` du dossier de travail, validateur 0 erreur, écrit par `ecrit` avec `build_serie.builds_en_cours_defaut` (aucun build) : `ecran.json`, `pages.jsonl` (307 lignes), `ecranLvgl.be` ; témoin de régénération « aucun » après écriture ; barre à 6 boutons (QR code en 6e, choix de l'utilisateur du 2026-12-01, la page Système construite refuse un bouton ajouté), ids de la page 4 de 130 à 244 (hors 1 à 121 d'`ecranSysteme`) ; persist : `cles_persist.py` ne voit que `modules.ecranSysteme.page`, 1 ligne, relue à 5
- [x] Cas de `banc_ecran_debits.be`, rouges avant le code : « page 4 dessinée depuis un modèle figé » (textes, couleurs des tuiles, conseil grisé pendant l'attente, lignes décalées sous l'étape agrandie) ; « Fait de la dalle : `agit` par `tasmota.defer`, aucune écriture dans le toucher » ; « page Système sur 5, QR hors barre » ; « page 7 : - / + bornés » ; puis le code HASPmota ; `banc_ecran_debits.py` VERT avec ses nouveaux mutants (tuile sans couleur, conseil jamais grisé, écriture dans le toucher) — preuve : (2026-12-01) cas dans un banc à part, `banc_dalle_memo.be` (194 lignes ; `banc_ecran_debits.be` en a déjà 1 095), rouge avant le code (`memoTouche` absent), puis code de la dalle dans `ecranHaspmota.be` (487 lignes, pas de fichier séparé : il partirait aussi avec l'interface LVGL) ; `banc_dalle_memo.py` VERT, 28 vérifications, 8 témoins rouges (tuile sans couleur, conseil jamais grisé, Fait sur conseil grisé, écriture dans le toucher, lignes non décalées, bornes de la page 7, saut animé, phase non bornée) ; « QR hors barre » remplacé par « QR code en 6e bouton » (choix de l'utilisateur) ; `banc_ecran_debits.py` VERT (207, barre à 6 et 2 sauts) ; `banc_page_systeme.py` VERT sur la page 5 ; `banc_memo.py` VERT (112, `sens` et `pas` ajoutés au bloc du conseil)
- [x] `ecranLvgl.be` régénéré compile (`verifie_berry.py`), pages 4 et 7 figées (limite écrite dans son en-tête) ; `banc_demarrage.py` VERT après relecture de l'écart ; capture de la dalle (`capture_dalle.py` du dossier de travail ou rendu de l'atelier) regardée à côté de `captures/dalle-D3.png` — preuve : (2026-12-01) `verifie_berry.py` sur `ecranLvgl.be`, `ecranHaspmota.be`, `memoRegles.be` : code 0, 0 erreur ; limite écrite dans le `commentaire` des pages 4 et 7 d'`ecran.json` et dans la puce du mémo de `DEBITS_PAC.md`, pas dans l'en-tête d'`ecranLvgl.be` (généré, NE PAS EDITER) ; `banc_demarrage.py --carte tasmota32s3-bureau-ecran-debits-pac` VERT, référence réenregistrée après relecture (+19 règles `hasp#p4b`/`p7b`, +12 globales `ecranLvgl_p4b`/`p7b`) ; rendu PIL du dossier de travail (`a9c/rendu.py`, vrai `ecranHaspmota.memo` sur un modèle figé, vraie police) regardé à côté de `dalle-D3.png` sur 4 états (D3, avis long avec note, attente, phase 2) : même disposition, 0 débordement ; `a9c/largeurs.py` mesure les 200 textes possibles (cases des 5 phases, aides, gestes, 11 avis, refus, notes, tuiles, page 7) dans leur géométrie : 3 débordements trouvés puis corrigés (titre de phase en police 20 ; ligne 184 en 420 × 48 ; avis sans geste en petit sur 2 lignes, label 187), 0 ensuite ; dernière ligne des tuiles : consigne courte de D3 de 3.3 à 3.6, position de la vanne ailleurs (spec : « consigne courte » et position pour 3.7) ; `banc_dalle_memo.py` VERT, 33 vérifications, 12 témoins rouges (dont tuiles sans consigne, geste redit pendant l'attente, avis en gros, phase feuilletée figée quand l'étape change) ; relecture `relecteur-berry` : `key_error` de `sens` hors phase 3 (branche vide de `memoRegles::memoRegles_blocConseil`) et phase feuilletée figée, corrigés par un test rouge puis vert chacun ; `banc_memo.py` VERT (113, témoin « conseil vide sans sens ni pas ») ; `banc_ecran_debits.py` (207), `banc_page_systeme.py` VERTS ; `verificateur-solidification` : OK, le FS suffit ; `ecranHaspmota.be` à 499 lignes ; écarts restants : coche ✓ et éclair ⚡ absents de la police TTF (carré vert, mot « carte »), symbole ▾ de la liste à voir sur la vraie capture (A9d)

## A9d — Mémo, essai sur le 7B et clôture
- [x] Avec l'accord de l'utilisateur : FS du 7B par la page Build (place libre comparée par la page, tailles d'A9b), avec
  le persist (`modules.ecranSysteme.page` à 5) dans le même envoi : supprimer persist et autoexec, redémarrer, renvoyer,
  relire (sinon `ecranSysteme` écrit encore sur la page 4, devenue Équilibrage) ; pas de firmware (le 7B ne solidifie que
  le socle de `data/fs`, le mémo et `ecranHaspmota` sont compilés en `.bec` au démarrage) ; tas noté avant et après la
  première ouverture de `/equilibrage` et de la page 4 de la dalle — preuve : 2026-12-02, `ecranSysteme.page()` lu 5 sur la
  carte, tas 103 -> 102 Ko après `/equilibrage` (24 060 octets) -> 102 Ko après la page 4 ; capture LVGL de la page 4 et
  capture Chrome de `/equilibrage` (coches ✓ et ▾ rendues, ⚡ non visible : phase 2 repliée). Écarts : firmware renvoyé
  (pile 32 Ko, `MODIFICATIONS_FIRMWARE.md`) ; plantage au démarrage corrigé dans `ecranHaspmota::ecranHaspmota_demarre`
  (amorce, puis `pages.jsonl` ligne à ligne avec `tasmota.yield()` + `tasmota.delay(0)` : limite Berry de 4 s et chien de
  garde `USE_ESP32_WDT` que `yield` ne nourrit plus après une callback imbriquée, issue amont arendst/Tasmota 25371) ; vrai
  redémarrage BootCount 95 -> 96, objets p4b141 et p7b31 présents ; « OTA impossible » de la page Système corrigé
  (`ecranSysteme::ecranSysteme_memoire`, partition safeboot), « possible » relu sur la carte
  Renvoi : la barre de boutons du bas du 7B est remplacée par le menu sandwich, livré et essayé sur la carte par le plan
  `menu-sandwich-ecrans` (clos le 2026-12-05 ; la partie cave est reportée à `ecran-cave-vues-commandes` A9)
- [ ] Reprise des puissances de l'acquisition : script jetable du dossier de travail qui lit
  `http://192.168.0.51:8080/equilibrage?f=reglages`, convertit (radiateur 1 de chaque départ, sinon type « connu ») et
  poste les radiateurs au mémo du 7B ; relu sur la page et la dalle. État du 2026-12-05 : script prêt (Referer
  `http://192.168.4.2/` exigé par le contrôle du firmware derrière la redirection) ; l'acquisition rend `{}` (aucun réglage
  enregistré, effacé par un envoi du FS en image), mémo aux valeurs par défaut de `memoEquilibrage.be` ; l'utilisateur
  rouvre la page de l'acquisition pour réenregistrer depuis son navigateur, sinon saisie directe au mémo. Départ 1
  « Cuisine + WC » et départ 2 « Salon + Salle à manger » : deux radiateurs en parallèle chacun, radiateur 2 à ajouter au
  mémo sur ces deux départs (case 3.1 du mémo : les deux départs cités, le 2026-12-05)
- [x] Séance courte en vrai : ouvrir (relevé passé à 30 s), photo, un conseil, Fait sur la dalle, case vue cochée sur la
  page, attente grisée, fermer (relevé revenu à la durée d'avant) ; une simulation lancée refuse « Fait » — preuve : 2026-12-10, constaté par l'utilisateur
- [x] Question à l'utilisateur : retirer ou non la page `/equilibrage` de l'acquisition ; A8 et l'A5 de
  `equilibrage-par-la-carte` cochés, ce plan-là clos avec son bilan ; commit par `/commite`. Décision du 2026-12-10 : la page
  de l'acquisition est GARDÉE (secours depuis le téléphone, réglages de radiateurs encore à reprendre vers le mémo). Reste : les
  essais au téléphone de l'A5 de `equilibrage-par-la-carte` (bouton « Équilibrage », favori, puissances relues d'un autre appareil) — preuve : 2026-12-10, constaté par l'utilisateur (essais au téléphone faits) ; `equilibrage-par-la-carte` clos avec son bilan

## A9e — Pression du circuit sur le 7B (écran, page, mémo)
Décidé avec l'utilisateur le 2026-12-05 sur aperçus (captures réelles retouchées) :
- **Carte** : le 7B s'abonne (écran, page et mémo y sont ; accès direct au broker) ; l'acquisition n'est pas touchée.
- **Source** : `cave/capteurs` du Pi de la cave (Node-RED, toutes les 5 min, non retenu), pression en bar dans
  `node2.capteur1.value`, défaut dans `node2.capteur1.error` (≠ 0 : hors limites du Pi [0 ; 1,8]) ; la clé `pression` du
  message vaut toujours 0 : ignorée. Revu à l'essai sur la carte (2026-12-05, choix de l'utilisateur) : `cave/capteurs` fait
  2,8 Ko, au-delà du tampon MQTT de 2 Ko (`MQTT_MAX_PACKET_SIZE` 2048) : le 7B coupait sa connexion à chaque publication
  (`MqttCount` 3 en 7 min, reconnexions à 22:20:22 et 22:25:22) sans rien recevoir. Le Pi publie en plus `cave/pression`
  (même format réduit à `node2.capteur1.value` et `.error`, 47 octets ; nœuds `a9e00001.c0ffee` et `a9e00002.c0ffee`), topic
  par défaut du 7B. Réduit à ces deux champs après un second essai : `timestamp_majCompteur` (13 chiffres) dépasse les entiers
  de 32 bits de Berry sur l'ESP32, `json.load` rendait `nil` (console : « Message sans pression numerique » à 22:39:25) ;
  le module journalise désormais à part un message illisible.
- **Seuils** : barre de 0 à 1,8 bar (pleine au-delà), repère à 1 bar ; sous 1 bar orange « basse » ; `error` ≠ 0 rouge
  « erreur capteur » ; aucun message depuis 15 min (ou avant le premier) gris « -,-- ». Défauts dans le code, surchargeables
  par la clé facultative `modules.ecranDebits.pression` {`topic`, `min`, `max`, `peremption`} (persist du 7B inchangé).
  Revu après les relectures du 2026-12-05 : `error` 4 est l'alarme de plage du Pi (sous 0,6 ou au-dessus de 1,8 bar, nœud
  `45ca785f` du flux), seuls 1 à 3 sont des pannes (nœud `25cba95c`) : rouge pour 1 à 3, l'état vient de la valeur sinon ;
  état orange « haute » au-dessus de 1,8 bar (choix de l'utilisateur) ; imports de `pressionCircuit` sous garde (ligne omise,
  page intacte) ; `banc_ecran_debits.be` et `banc_memo.be` en exception datée des 500 lignes (choix de l'utilisateur).
  Prérequis « Avant de débuter » du mémo aligné : « Pression 1 à 1,8 bar à froid » (choix confirmé le 2026-12-05) ; le guide
  `EQUILIBRAGE_CHAUFFAGE_NOURRICE.md` garde son conseil général (1 à 1,5 bar, la notice de la PAC prime).
- **Affichage** : écran page 1, 7e ligne sous les six départs, séparée par un trait (nom, barre, valeur, « bar », état) ;
  page web du 7B, ligne sous « Total » au style de `debitsVue` (insérée par `lignesWeb`, `debitsVue.be` inchangé : copie
  identique de l'acquisition) ; mémo web : pastille dans la barre du haut, valeur à côté du prérequis de pression, bulle
  sous la case 1.3 ; dalle : ligne 1.3 terminée par « · 0,66 bar (1 à 1,8) », en orange sous 1 bar.
- **Code** : module neuf `pressionCircuit.be` (dossier du 7B, compilé en `.bec` avec `modules.ecranDebits`) ; une ligne
  ou deux dans `controleEcranDebits.be`, `ecranDebitsFonctions.be`, `ecranHaspmota.be` (487 lignes : rester sous 500),
  `memoPage.be`, `memo.js` ; objets de la page 1 ajoutés par la description de l'atelier (`prevu` puis `ecrit`).
- [x] Banc `berry/banc_pression_circuit.py` + `.be` écrit d'abord, rouge — preuve : 2026-12-05, premier passage « module
  absent … ROUGE », code 1 ; couvre le message au format du flux Node-RED (valeur, `error`, nœud ou capteur absent, JSON
  illisible), la péremption, les bornes de la barre, les textes des quatre états, le suffixe de la dalle, la ligne web ;
  37 vérifications, largeur de la ligne 1.3 mesurée à la police de l'écran (279 px sur 300), couleurs comparées aux deux
  palettes ; 10 témoins rouges sur 10 (dont l'échec logué sans `_ERREUR`, contrôle ajouté avant le module)
- [x] `pressionCircuit.be` et son abonnement compilés par l'autoexec — preuve : 2026-12-05, `banc_pression_circuit.py` VERT ;
  abonnement dans `controleEcranDebits.init` (try, cible `ecranDebits`) ; `verifie_berry.py` 0 erreur 0 avertissement (module, driver, autoexec) ;
  `banc_demarrage` : seul écart du 7B `/pressionCircuit.bec` et ses 11 globales, référence réenregistrée
  (`--carte … --enregistre`), les 9 autres cartes OK
- [x] Écran : 7e ligne de la page 1 et ligne 1.3 de la dalle — preuve : 2026-12-05, objets p1b70 à p1b77 (trait, nom,
  barre, valeur, « bar », état, repère de 1 bar et son chiffre, sans liaison au modèle) ajoutés à `ecran.json` par l'atelier
  (`prevu` : 8 lignes de plus dans chaque fichier, rien d'autre ; `ecrit`), `pages.jsonl` réécrit ; `ecranHaspmota.affiche`
  appelle `pressionCircuit.ecrit` en dernier, `memoPage4` écrit texte et couleur de chaque ligne (492 lignes) ;
  `banc_ecran_debits` VERT (221, dont 3 cas neufs : objets présents et gris sans mesure, 0,66 bar orange, abonnement ;
  faux `mqtt` ajouté), `banc_dalle_memo` VERT (3 cas neufs : 1.3 sans mesure, à 0,66 bar en orange, retour au blanc)
- [x] Page web du 7B et mémo web, un cas par banc — preuve : 2026-12-05, `lignesWeb` insère la ligne sous « Total »
  (12 lignes, Total avant la pression en simulation), `memoPage.etat` rend `pression` (repli « -,-- » si le module échoue),
  `memo.js` : pastille, valeur au prérequis, bulle sous 1.3 (`node --check` OK) ; capteur muet du Pi (value null, error 2)
  pris en charge : rouge « -,-- », rien journalisé ; `banc_pression_circuit` VERT (49, 16 témoins rouges),
  `banc_ecran_debits` VERT (223), `banc_memo` VERT (115), `banc_dalle_memo` VERT (36, nettoyage de fin de cas remis à
  `recu = nil`), `banc_debits_vue` VERT (29) ; `banc_demarrage` VERT après réenregistrement (seul écart :
  `ecranDebitsFonctions_echecPression`) ; `CARTE_MODULES_BERRY.md` régénérée, `verifie_references_docs.py` 0 défaut
- [x] Docs, relectures et commit — preuve : commit 3937f31d2 (2026-12-05, 26 fichiers) ; `DEBITS_PAC.md` (puce
  « Pression du circuit »), ligne d'`INDEX.md`, `CARTE_MODULES_BERRY.md` régénérée ; `verificateur-solidification` : aucun
  bloquant (modules du 7B en `.bec`, rien de solidifié ne change) ; `relecteur-berry` : prêt, correctifs pris (topic réglable
  dans le message de perte, en-tête), le reste en amélioration [projet] ; `relecteur-pages-web` : prêt, étiquette du prérequis
  « capteur muet ou en panne » ; `controleur-secrets` : rien de bloquant ; bancs relancés après correctifs, tous VERTS
- [x] FS du 7B, captures, première valeur, tas — preuve : 2026-12-05, accord de l'utilisateur (« continue ») ; FS par la page
  Build à 22:16 (succès, mais aucune valeur : message de 2,8 Ko, puis entier de 13 chiffres, voir la note « Source ») et à
  22:52 (succès, 238 s, topic `cave/pression`) ; avertissement « persist relu différent » expliqué par
  `demarrage.be::demarrage_prologue` (listes vides élaguées, drivers inactifs mis en veille) ; première valeur 0,75 bar
  `error` 0 à 1 min 40 de marche, `MqttCount` 1 ; captures LVGL page 1 (7e ligne « 0,80 bar basse », barre orange, repère à
  1) et page 4 (« 1.3 Purger, filtre · 0,80 bar (1 à 1,8) » en orange), Chrome : accueil (ligne sous le Total) et mémo
  (pastille, étiquette du prérequis, bulle de 1.3) ; tas 102 Ko avant, 101 en marche, 102 après redémarrage
- [x] Contour des 7 barres de la page 1 (débits et pression) à la couleur de l'état, variante C des maquettes — preuve : commit 45d63c33b ; FS du 7B par la page Build le 2026-12-06 vers 08:07 (SUCCESS, 154 s, choix de l'utilisateur de ne pas attendre minuit) ; sur la carte, `p1b12` : `bg_opa` 255, `border_width` 2, `pad_left` 3, contour rouge (voie muette), `p1b72` orange (pression basse) ; capture LVGL de la page 1 à 08:11 conforme à `contours-C.png` ; tas 102 Ko à 3 min 45 ;
  `outils_docs/ecran_debits_7B/contours-*.png` choisie le 2026-12-06 : piste opaque (`bg_opa` 255, le thème la laissait à 51,
  lu sur la carte), contour 2 px, remplissage en retrait de 3 px (`ecran.json` puis `pages.jsonl` par l'atelier),
  `border_color` écrit par `ecranHaspmota.be::ecranHaspmota_affiche` et `pressionCircuit.be::pressionCircuit_ecrit` ;
  bancs `banc_ecran_debits.py`, `banc_pression_circuit.py`, `banc_dalle_memo.py` VERTS, témoins des contours rouges ; reste le
  FS du 7B (après le relevé de stabilité d'A4) et la capture de la dalle

## A9f — Pression et températures d'eau de la PAC sur le 7B, choix des courbes
Demande de l'utilisateur du 2026-12-06 : une autre page rassemble la pression du réseau de chauffage, la T° de l'eau aller
PAC et la T° de l'eau retour PAC ; sur la page « Courbes » (page 2 de la dalle), une liste déroulante choisit les données du
graphique : « Débits » montre les débits comme aujourd'hui, chacun avec une case à cocher qui l'affiche ou le masque sur le
graphique ; « Pressions et T° Eau PAC » montre de la même façon la pression, la T° aller et la T° retour, chacune avec sa case.
- [x] Source des deux températures (aller et retour PAC) trouvée et lue sur le broker : topic, clé, unité, rythme, valeur en — preuve : 2026-12-08, flux du Pi de la cave lu par SSH (nœud `563a6760.195ba8` « global capteurs_node1 ») et `cave/capteurs` lu sur le broker à 04:43 et 04:48 ; demande envoyée à serveurs-pi-b1 à 04:52
  panne ; même contrainte que la pression (A9e : message sous le tampon MQTT de 2 Ko du 7B, entiers sous 32 bits) ; si le Pi
  de la cave doit publier un message réduit, demande faite à la session des serveurs Pi (serveurs-pi-b1) et sujet signalé à
  serveurs-pi-67 (ACL Mosquitto).
  Constat : nœud MySensors `node1`, `capteur0` « T° Eau Aller PAC » et `capteur1` « T° Eau Retour PAC » (DS18B20), `value` en
  °C au dixième, `error` 0 normal, 1 à 3 panne du nœud, 4 hors limites du Pi ; une mesure toutes les 5 min environ
  (`timestamp_majCompteur` 04:42:39 puis 04:48:21) ; le Pi ne marque PAS ces sondes muettes (seule la pression l'est,
  `b53b13ff.ab945`). Relevé : aller 45,0 puis 45,3 °C, retour 53,6 puis 53,2 °C, le retour plus chaud que l'aller (à
  expliquer). Demandé : `node1.capteur0` et `capteur1` réduits à `{value, error}` ajoutés à `cave/pression` (~130 octets, même
  topic, donc pas d'ACL nouvelle ; `pressionCircuit.be` lit par `.find`), sonde muette marquée après 15 min ; réponse attendue
- [x] Cadrage avec l'utilisateur, sur maquettes (règle du dépôt : choix visuel sur image) : nouvelle page sur la dalle — preuve : réponses de l'utilisateur du 2026-12-08 (C1, P1 avec l'écart aller - retour, ligne web, 5 h), consignées dans `outils_docs/ecran_debits_7B/README.md` (« Page PAC et choix des courbes »), maquettes `pac-*.png` et `maquettes_pac_courbes.html` ; nouvelle page = page 8, dernière tuile du menu (défaut annoncé) ; °C sur l'axe gauche (0 à 60), bar sur l'axe droit (0 à 2)
  seulement ou aussi sur la page web du 7B ; place de la page dans le menu sandwich ; disposition de la liste déroulante et des
  cases de la page « Courbes » ; échelles du graphique quand bar et °C sont tracés ensemble ; durée de la courbe (30 min
  aujourd'hui, une pression toutes les 5 min n'y donne que 6 points) ; cases cochées au démarrage et gardées ou non
- [x] Nouvelle page « Pression et T° eau PAC » : valeurs, états (seuils, capteur muet, périmé) comme la ligne de pression — preuve : 2026-12-08, `eauPac.be` (dossier du 7B) lu par `pressionCircuit.recoit` (format déployé par serveurs-pi-b1 à 05:16:51, trame réelle de 05:18:39 recopiée dans le banc), page 8 (objets p8b11 à p8b42, tuile 208 du menu, glyphe `F050F` ajouté à `genere_police_menu.py`), ligne web sous la pression ; `banc_eau_pac.py` VERT (25 vérifications, 17 témoins rouges), `banc_pression_circuit.py` VERT
  d'A9e ; module de réception des températures (modèle `pressionCircuit.be`) ; banc avec témoins
- [x] Page « Courbes » : liste déroulante « Débits » / « Pressions et T° Eau PAC », une case par série qui l'affiche ou la — preuve : 2026-12-08, `ecranCourbes.be` (courbe sortie d'`ecranHaspmota.be`, 498 → 446 lignes), 9 séries (pression sur l'axe secondaire), `hide_series`, cases `p2b11` à `p2b61` ; `banc_ecran_debits.py` VERT (281 vérifications ; 21 témoins de `ecranCourbes.be` rouges, dont 2 ajoutés après avoir survécu : axe des débits en liste PAC, cases gardées au redémarrage) ; `banc_demarrage.py --carte` VERT après réenregistrement (2 `.bec` de plus)
  masque sur le graphique, valeurs de la liste choisie à gauche ; historique des 3 nouvelles séries tenu même quand la liste
  montre les débits ; banc `banc_ecran_debits.py` (changement de liste, case décochée = série masquée, témoins)
- [x] Atelier des écrans (`ecran.json` puis `pages.jsonl`), RAM mesurée avant et après (tas du 7B), docs (`DEBITS_PAC.md`),
  relectures, commit ; avec l'accord de l'utilisateur, FS du 7B et captures de la dalle.
  Fait le 2026-12-08 : commit ca737f87f ; FS du 7B par la page Build (accord de l'utilisateur), premier essai en échec au PC
  (`uv` en délai dépassé, CPU à 100 %, `setup_python_env` à None, carte non touchée), second réussi (buildfs 541 s), carte
  redémarrée vers 19:20:30 en « RTC Watch dog reset » (motif connu, voir A4), stable ensuite ; tas 102 Ko avant, 103 Ko après
  (PSRAM 2 657 puis 2 700 Ko) ; sur la carte à 19:25 : `eauPac.bec` et `ecranCourbes.bec` présents, 9 séries, page 8 « 44,5 »,
  « 51,1 », « 0,77 », écart -6,6 °C, ligne web « T° eau PAC aller / retour 44,5 / 51,1 °C écart -6,6 °C ». Reste : la dalle vue
  par l'utilisateur (page 8, liste PAC et cases de la page Courbes) — preuve : 2026-12-10, dalle (page 8, liste PAC, cases de la page Courbes) vue par l'utilisateur
- [x] Durée réglable de la courbe des débits (demande de l'utilisateur du 2026-12-08, proposition acceptée) : ligne « Courbe des — preuve : commit f3171d2d7 ; FS du 7B par la page Build le 2026-12-09 (SUCCESS 600 s, 03:01) ; sur la carte à 03:02 : `courbeDebits.bec` et `ecranDebitsAide.bec` présents, p3b73 « 30 min », `ReglageEcranDebits courbe 60` -> p3b73 « 1 h », p2b72 « -1 h », courbe vidée (points 2 -> 64), 45 refusé, retour à 30 ; tas 102 -> 103 Ko
  débits » sur la page Réglages de la dalle et la page web, 30 min, 1 h, 2 h, 6 h ou 12 h (60 points, un point = moyenne des
  relevés depuis le précédent), persist `modules.ecranDebits`, `ReglageEcranDebits courbe <min>` ; changement = courbe vidée ;
  liste PAC fixe à 5 h ; maquette de la page Réglages à 6 lignes d'abord ; bancs avec témoins
  Fait le 2026-12-08 (pas encore sur la carte) : maquette B choisie (`outils_docs/ecran_debits_7B/README.md`) ; `courbeDebits.be`
  (dossier du 7B, FS seul : l'historique solidifié de `ecranFonctions` reste pour la cave), aide de `ReglageEcranDebits` sortie
  dans `ecranDebitsAide.be` (`ecranDebitsFonctions.be` 497 → 475 lignes), page 3 réécrite par l'atelier (6 lignes au pas de 86 px),
  étiquettes du temps de la page 2 suivant la durée, `dbReg=courbe` sur la page d'accueil ; `banc_ecran_debits.py` VERT
  (299 vérifications ; témoins de `courbeDebits.be` et de l'aide), `banc_demarrage.py --carte` réenregistré (2 `.bec`, 2 règles).
  Reste : la dalle vue par l'utilisateur (page 3 et boutons - / +, page Courbes à 1 h ou plus)

## Améliorations restantes
- [x] [projet] Mesure rapide (A6b, relectures du 2026-12-06) : clé `actif` dans le modèle d'écran `equilibrage` au lieu de la comparaison du libellé dans `ecranHaspmota.be` ; libellé du mémo (« Mesure rapide en cours · arrêter ») aligné sur « Lancer / Arrêter la mesure rapide » ; état « demande envoyée, en attente » après un clic tant que le bit 14 n'a pas confirmé ; bouton du mémo actif en simulation (voulu ?) — preuve : 2026-12-10, clé `actif` du modèle lue par `ecranHaspmota.be`, libellé « Mesure rapide demandée » jusqu'au bit 14 (`ecranDebitsAcquisition::ecranDebitsAcquisition_boutonEquilibrage`, 30 s au plus), libellé du mémo venu de la carte (`rapideBouton`), en simulation bouton du mémo et `POST action=rapide` limités à l'arrêt (`off`), décision de l'utilisateur ; « demandée » effacé dès que l'acquisition refuse l'ordre ; bancs `banc_ecran_debits`, `banc_memo` avec témoins ; FS du 7B après le relevé du 11/12
- [x] [projet] `dbEq`, `dbSimu`, `dbReg` de la page d'accueil du 7B sont des GET à effet de bord, déclenchables par un site tiers depuis le navigateur (mot de passe web exigé, Referer non contrôlé) : à durcir ensemble si voulu — preuve : 2026-12-10, suivis seulement si le Referer désigne le même hôte que la requête (`controleEcranDebits::memeSite`) ; `banc_ecran_debits` : Referer étranger, absent, faux préfixe, Host absent ignorés, deux témoins ; FS du 7B après le relevé du 11/12
- [x] [projet] Envoi d'un seul fichier par la page Build : `debitsFonctions.be` importe `debitsEquilibrage` hors `try` chaque seconde ; les deux fichiers vont ensemble (FS complet de l'acquisition) ; `debitsFonctions.equilibrage()` (try, une ligne d'erreur), banc_debits mode sans module — preuve : commit f6a9f159d (2026-12-09), bancs VERTS (pression, mémo, écran, débits, équilibrage, simulation, dalle du mémo, démarrage des deux cartes)
- [x] [projet] Pression du circuit : capteur muet republié par le Pi avec sa vieille valeur (vu par l'audit du Pi du 2026-12-05) — preuve : décision de l'utilisateur du
  2026-12-05 (le Pi ne le republie pas : `value` null, `error` 2, après 5 min sans mesure, pression seule) ; nœud
  `b53b13ff.ab945` du flux du Pi de la cave modifié par SSH (sauvegarde `flows_serveur-cave.json.avant-pression-muette-2026-12-05`,
  Node-RED redémarré à 20:50, publications revues à 20:55 et 21:00) ; code testé sur ce PC (6 cas) puis sur l'état réel du Pi
  (mesure de 20 s : 0,65 bar, error 0 ; même état vieilli de 10 min : null, 2) ; le 7B l'affiche en rouge « -,-- »
- [x] [conversation] Case 3.1 du mémo précisée (demande de l'utilisateur du 2026-12-05) : départ qui dessert plusieurs
  radiateurs en parallèle (Cuisine + WC), partage par les tés avant la nourrice, radiateur qui prend trop d'eau repéré à sa
  sortie presque aussi chaude que son entrée ; texte court de la dalle inchangé — preuve : 2026-12-05, `memoCases.be`
  (texte long, 538 caractères) ; `verifie_berry.py` 0 erreur ; `banc_memo` et `banc_dalle_memo` VERT ; envoyé au 7B par la
  page Build (buildfs, puis action « fichiers » avec `memoCases.be` seul et `BrRestart`, 7,9 s) ; `/equilibrage?f=cases`
  relu sur la carte : nouveau texte servi, état du mémo intact, `memoCases.bec` présent, menu actif, BootCount 106 inchangé
- [x] [projet] Mémo : `memoRegles.be::memoRegles_conseil` dit « Pas de mesure : l'acquisition ne répond pas » dès qu'aucun
  débit n'est retenu, y compris quand les 6 voies sont « muettes » (0 L/min depuis 10 min, circulateur arrêté) alors que la
  liaison est bonne (vu le 2026-12-05 : `etats` frais, âge 1 s, 6 débits à 0, 6 muets) ; distinguer « pas de relevé » de
  « aucune circulation » dans le texte, avec un cas de `banc_memo` ; texte « Aucune circulation » si `etats` frais — preuve : commit f6a9f159d (2026-12-09), bancs VERTS (pression, mémo, écran, débits, équilibrage, simulation, dalle du mémo, démarrage des deux cartes)
- [x] [projet] Pression du circuit, remarques de `relecteur-berry` du 2026-12-05 laissées de côté : la ligne d'erreur de perte
  n'est émise que par `pressionCircuit.be::pressionCircuit_ecrit` (appelé en dernier par `ecranHaspmota.affiche`, rien si la
  page 1 n'existe pas) ; aucun message depuis le démarrage = aucune ligne ; silence de plus de 24,8 jours = âge négatif,
  vieille valeur vue fraîche (remettre `recu` à nil à la perte) ; `ecranDebitsFonctions.be::ecranDebitsFonctions_echecPression`
  garde un seul message pour les trois sites, jamais oublié après un succès ; `pressionCircuit.suit` chaque seconde, `retabliPression` — preuve : commit f6a9f159d (2026-12-09), bancs VERTS (pression, mémo, écran, débits, équilibrage, simulation, dalle du mémo, démarrage des deux cartes)
- [x] [projet] Suites de la relecture du 2026-12-09 : `eauPac.be` a le même défaut des 24,8 jours que la pression (`recu`
  jamais remis à nil, âge négatif après un long silence, vieille valeur vue fraîche ; corrigé le 2026-12-10 :
  `eauPac.be::eauPac_echantillonne` oublie l'heure au-delà de la péremption, `banc_eau_pac` VERT, deux témoins) ; reste : l'aide du 7B pourrait garder sa liste
  résumée dans `ecranDebitsFonctions` et n'importer `ecranDebitsAide` que pour le détail, comme l'acquisition (`debitsAide.be`),
  mais `ecranDebitsFonctions.be` est à 494 lignes — preuve : 2026-12-10, aide résumée remise dans `ecranDebitsFonctions.be::ecranDebitsFonctions_aideReglageEcranDebits` (496 lignes, une entree par ligne), détail seul dans `ecranDebitsAide.be` ; à la péremption `eauPac` efface aussi valeurs et erreurs (demande de l'utilisateur) ; `banc_ecran_debits` (cas sans `ecranDebitsAide.be`, 2 témoins), `banc_eau_pac` (3 témoins), `banc_memo`, `banc_dalle_memo`, `banc_demarrage` du 7B VERTS ; FS du 7B après le relevé du 11/12
- [x] [projet] `data/fs` (maître Range Extender) : reposer la redirection `<maître>:<routagePort>` quand la fiche ImAlive d'un de SES esclaves arrive avec une IP changée (`discoveryFonctions_rangeFicheImAlive` → `rangeExtenderFonctions.redirige`), au lieu du seul `System#Boot` et de l'affichage de `/discovery` ; vu le 2026-11-30 après une bascule MAISON → AP du 7B de l'acquisition (A5b). Demande l'accord (data/fs) et la recompilation des maîtres (7B, P4) — preuve : réalisé le 2026-12-06 (décision de l'utilisateur), voir l'étape « Redirection 8080 après une bascule » d'A5b
- [x] [projet] Simulation (A2b) : le SENSOR du 7B (`TasmotaSlaveModBus1.ANALOG`, json_append du module ModBus de `data/fs`) publie A1 à A6 fictifs pendant une simulation (vu le 2026-11-30 : 500 à 1 100) ; à taire quand le bit 13 est levé si le Pi ou l'historique les lisent (accord requis : `data/fs`) — preuve : 2026-12-11 (décision de l'utilisateur, crochet générique), `modBus_TasmotaSlaveModBus.json_append` omet `ANALOG` d'un esclave quand `global.modbusEsclaveFictif(nom)` est vrai, posé par `controleEcranDebits.init` (bit 13) ; l'historique du Pi lit tout `tele/#` ; `banc_test_modbus` (4 cas) et `banc_ecran_debits` avec témoin ; firmware du 7B et du P4 à recompiler (module solidifié)
- [x] [projet] `data/fs/discoveryFonctions.be` : la fiche d'un esclave n'est reconstruite qu'à la connexion Wi-Fi du démarrage (`changementEtatDemarrage`) ; passé de MAISON au point d'accès du 7B sans redémarrer, l'acquisition gardait 192.168.0.68 dans la table du 7B et `RoutageRangeExtender` la redirigeait vers cette IP (corrigé le 2026-11-30 par un redémarrage). Son `Status 5` montrait aussi la passerelle de MAISON (192.168.0.254) sur 192.168.4.2. Reconstruire la fiche à chaque `Wifi#Connected` — preuve : 2026-12-11, clos sans code (décision de l'utilisateur) : la règle Wifi de `controleDiscovery` n'est jamais retirée et le firmware émet Wifi#Connected à chaque reconnexion (`support_wifi.ino::WifiSetState`), la fiche est donc déjà reconstruite ; la redirection est reposée à chaque ImAlive depuis le 2026-12-06, bascule réelle constatée par l'utilisateur le 2026-12-10 (A5b)
- [x] [projet] Page de l'acquisition injoignable par `192.168.0.51:8080` (signalé par l'utilisateur le 2026-11-30) — preuve : cause lue dans lwIP : la réponse d'une carte redirigée est réécrite par la PREMIÈRE redirection de même destination (`ip4_napt.c::ip_portmap_find_dest`) ; le 7B redirigeait aussi vers 192.168.4.2:80 les fiches de la cuve (8081) et du portail (8083), esclaves du P4 reçues par le broker commun, et seul 8083 répondait. Hypothèse vérifiée sur la carte (8081 et 8083 redirigées vers des IP vides : 8080 répond `SERVEUR-DEBITS-PAC`). Correction, avec l'accord de l'utilisateur (« Il faut faire une distinction ») : `rangeExtenderFonctions.monEsclave` (ipMaitre de la fiche = notre IP, sinon même groupTopic, sinon comme avant), appliqué par `routageRangeExtender`, la pose des redirections de `affichePageDiscovery` et `etatReseau` (plus de « carte remplacée ? » sur les esclaves du garage) ; `test_discovery.be` OK (319 tests, section 6 bis : 2 cas rouges avant le code, 3 témoins ; décors 4 à 6 et 26c alignés sur l'IP du maître) ; `banc_demarrage.py` VERT (6 cartes et les deux cartes de débits), `banc_boot.py` OK. Reste : un FIRMWARE du 7B (build par la page :7700 puis OTA), le FS ne suffit pas : `rangeExtenderFonctions` et `discoveryFonctions` sont solidifiés sur cet env (`CARTE_MODULES_BERRY.md` : S) et un module solidifié passe avant le fichier du FS (`be_module.c::be_module_load_nocache`, `load_native` avant `load_package`) ; d'ici là, le contournement `RgxPort` tient jusqu'au prochain redémarrage du 7B
- [x] [projet] Mineurs de la relecture de la simulation (2026-11-30) : `ecranLvgl.be` généré appelle `tasmota.cmd(...)` sans `boolMute` (`atelier_ecrans_lvgl.py`) ; map du bandeau au repos recréée à chaque rafraîchissement — preuve : 2026-12-11, `atelier_ecrans_lvgl.py::_toucher` écrit `tasmota.cmd(..., boolMute)`, `ecranLvgl.be` régénéré (seule la ligne de p3b52 change), `test_atelier_ecrans_lvgl.py` VERT avec le contrôle ajouté (rouge avant) ; bandeau au repos = `ecranDebitsSimulation.REPOS` partagé, `banc_ecran_debits` VERT (319) avec témoin. `banc_ecran_lvgl.py` reste ROUGE (6 échecs, identiques sur le fichier d'avant : description de l'atelier plus riche que la copie figée en mode barre), non traité ici
- [ ] [projet] Mineurs de la relecture de la vue A (2026-11-29) : palette de `debitsVue` comparée à `ecranDebitsFonctions.COULEURS` par un banc ; `banc_ecran_debits` : rien envoyé sur erreur et `retabli("web")` exercés ; q négatif non sommé ; âge en heures au-delà de 120 min ; noms des voies différents entre les deux persists (« Debit 1 » contre « Débit 1 ») ; déchets du GC mesurés sur carte, page ouverte (`ReglageLog serie detail`, lignes `BRY: GC`)
- [ ] [projet] Bancs de l'assistant persist rouges au 2026-11-29 (`test_assistant_persist_modele` 4 échecs, `_fidelite` 18, `_elements` 4, `_generation` 2) : clés du parc absentes du modèle (`diverses.affichageEtatRelais`, `drivers.I2C.environnement`, `relais.alexa`, environnement de l'écran des débits...) ; à recaler avec les chantiers qui les ont ajoutées
- [ ] [projet] Feuille `<style>` à classes courtes (poids divisé par deux, estimé) : à essayer dans Chrome sur la zone des
  capteurs avant de s'y fier
- [ ] [projet] Acquisition maître de tout (id 0, box par l'antenne externe ou l'Ethernet de la Waveshare) : à reprendre seulement si A4 montre le 7B instable avec point d'accès + NAPT ; affichage par MQTT sur le modèle de l'écran de la cave (le découplage des rôles n'est pas faisable, voir Contexte)
- [x] [projet] Fenêtre de mesure transmise par l'acquisition (évite la recopie à la main sur l'écran) : devenue nécessaire, reprise en A6b — preuve : réalisé par l'A6i (100 %) : l'acquisition annonce sa durée de relevé dans les bits 16 à 21 du mot d'états, le 7B la lit et l'affiche (`DEBITS_PAC.md`, puce « Durée de relevé »), relu le 2026-12-11
- [ ] [projet] Défaut de l'ancien chemin `Count` > 1 (`[v, 0, …]`) corrigé pour toutes les cartes, avec la grille du garage
- [ ] [projet] Rétroéclairage gradué automatiquement par une mesure de lumière (ADC de l'expandeur ou GPIO6)
- [ ] [projet] Carte porteuse PCB pour la nourrice (skill `pcb-tasmota`), après le choix de la platine (A1)
- [ ] [projet] Lire la PAC (EKHBRD AAV1/AAY1, d'après la documentation) : passerelle RTD-W en Modbus RS485 ou pont P1P2MQTT, lecture seule
- [x] [projet] `data/fs/discoveryFonctions.be` : 11 fonctions s'appellent par le nom global `discoveryFonctions`, publié seulement par `controleDiscovery_init` ; un maître sans `controleDiscovery` plante à chaque ImAlive (vu sur le 7B le 2026-11-29). `import discoveryFonctions` en tête de ces fonctions (règle des modules solidifiés), banc `test_discovery.be`, recompilation des cartes — preuve : 2026-12-11 (accord de l'utilisateur), `import discoveryFonctions` en tête des 11 fonctions ; `test_discovery.be` section 1 bis (globale absente, `rangeFicheImAlive` levait « 'nil' value has no method 'lisTable' » avant, VERT après, 342 tests) ; `banc_test_modbus` VERT (397) ; `verificateur-solidification` sans bloquant ; blocs TAILLE DU BINOME régénérés (discovery et `modBus_TasmotaSlaveModBus`) ; `banc_demarrage` du 7B VERT, P4 et cuve ROUGES à l'identique sur le `data/fs` d'avant (P3.3 `return` de controleGarage/controleCuve, clé ADS1115) ; cartes à recompiler
- [ ] [projet] Températures départ et retour (DS18B20) pour la puissance par radiateur : P (W) ≈ 1,16 × Q (L/h) × ΔT (K)

## Vérification
- Bancs : `banc_test_modbus.py`, `banc_debits.py`, `banc_ecran_debits.py`, `banc_demarrage.py`, `test_sniffeur_modbus.py` VERT, témoins rouges lus.
- Sur cartes : A3 à A5 mesurés, pas estimés ; aucune impulsion perdue jusqu'à 1 000 Hz par voie (A2).
- Réel : somme des 6 débits cohérente avec le débit de la PAC, circuit chaud ; PAC sans défaut de débit.
- Garage : aucune clé neuve dans ses persists ; grille ModBus sans écart.
