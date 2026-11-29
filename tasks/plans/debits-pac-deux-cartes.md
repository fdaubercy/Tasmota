---
chantier: debits-pac-deux-cartes
titre: Débits de la PAC sur deux cartes, acquisition esclave et écran 7B maître, liaison RS485 et push UDP
objectif: Mettre en service les 6 débits de la nourrice sur deux ESP32-S3 (acquisition esclave id 1, écran Waveshare 7B maître id 0, reliés par RS485 et push UDP), puis poser et étalonner les capteurs
statut: actif
cree: 2026-11-28
maj: 2026-11-29
famille: debits-energie
liens: debitmetres-chauffage, debits-deux-cartes, atelier-ecrans, historique-debits, equilibrage-par-la-carte, ecran-cave-vues-commandes, envs-grenier-rdc-sonoff-cave
spec: 2026-11-09-debits-deux-cartes-design.md, 2026-11-29-debits-vue-a-design.md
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
- [ ] Commande Berry personnalisée `ReglageDebits simulation <voie|tous> <L/min|rampe|arret|muet|off>` (sous-commande de la commande de la carte, `tasmota.add_cmd`, lancée depuis la console, la page web ou MQTT) dans `debitsFonctions.be` : comptages fictifs par voie à la place des compteurs (débit fixe en L/min, rampe, arrêt, voie muette), `off` pour revenir au réel ; jamais écrite au persist (un redémarrage rend les vraies mesures) ; mode signalé dans le JSON et sur l'écran pour ne jamais confondre avec une vraie mesure (bit 13 du mot d'états, conception en A6b)
- [ ] Banc `banc_debits.py` : chaque profil vérifié, avec témoins ; mode absent après redémarrage
- [ ] Essai sur les deux cartes : chaque profil vu sur l'écran (valeurs, « arrêt », « inconnu » pour la voie muette), puis `off`

## A3 — Compilation et premier flash des deux cartes
- [x] `banc_demarrage.py` des deux variantes d'interface de l'écran (`custom_interface_ecran` = haspmota et lvgl), `ecranHaspmota.be` et `ecranLvgl.be` existant tous deux — preuve : (2026-11-29) haspmota = `banc_demarrage.py --carte tasmota32s3-bureau-ecran-debits-pac` VERT contre sa référence (`/ecranHaspmota.bec` compilé) ; lvgl = `--dossier data/bureau/tasmota32s3-ecran-debits-pac --env tasmota32s3-bureau-ecran-debits-pac --cenv <copie du cenv, option à lvgl>` VERT, `/ecranLvgl.bec` compilé, 0 erreur, 0 exception ; témoin rouge : sans aucune interface sur le FS → `ECRAN_ERREUR: aucune interface d'ecran sur le FS`, ROUGE. Le banc retire lui-même les fichiers de l'interface non choisie (`preparation_boot.be::autresInterfaces`) : une variante s'essaie par le cenv, pas en retirant des fichiers à la main
- [x] Compilation des deux envs par la page Build, SUCCESS lu en fin de journal, flash de l'acquisition < 80 % ; `ecranFonctions` solidifié vu dans le firmware de l'écran — preuve : (2026-11-29) page Build, après les commits b543ddc30 et f75b57ea4 : `tasmota32s3-bureau-serveur-debits-pac SUCCESS 01:44:02`, Flash 74,3 % (2 970 855 / 3 997 696 octets), `ledsFonctions` et `controleLeds` solidifiés ; `tasmota32s3-bureau-ecran-debits-pac SUCCESS 01:40:49`, Flash 91,5 % (3 655 975 octets), « Will solidify ecranFonctions.be » au journal
- [x] Avant le premier flash de l'écran (demande de l'utilisateur du 2026-11-29) : programme d'usine sauvegardé (16 Mo lus par esptool sur l'USB-C « UART1 », lecture vérifiée par la puce), rangé dans `outils_docs/sauvegardes_cartes/` (ignoré par git) ; réglage de luminosité cherché dans ce programme (textes du binaire) — preuve : (2026-11-29) `outils_docs/sauvegardes_cartes/tasmota32s3-ecran-debits-pac/usine_7B_2026-11-29.bin`, 16 777 216 octets, sha256 d7bf42cd28e659fd9c8444b86e4893a66a71c59bcbc93375e15b4cde7d236baa, `verify-flash` « Verification successful (digest matched) » ; partitions nvs, phy_init, factory 8 Mo ; application `14_lvgl_ui` du 9 mai 2025 (IDF 5.4) ; textes « Sliding to change brightness », `DEV_SET_PWM` ; COM7, SW1 dans la position trouvée par essai, `PYTHONIOENCODING=utf-8`. Restauration : `esptool --chip esp32s3 --port COM7 write-flash 0 <fichier>`
- [x] Acquisition flashée en premier (USB, « Effacer puis téléverser »), puis l'écran — preuve : (2026-11-29) ordre inversé : l'écran flashé d'abord (essais de A4), l'acquisition ensuite, sur la carte du grenier RDC réutilisée (COM6, MAC 44:B1:76:A8:4E:38, ordre de l'utilisateur « flashe la quand meme ») ; page Build `erase_upload` `tasmota32s3-bureau-serveur-debits-pac SUCCESS 00:33:25`, « Hash of data verified » sur les 6 zones, système de fichiers compris ; console USB à 18 h 22 : `Status 1` BootCount 1, démarrée à 18 h 19 ; `Status 5` IP 192.168.4.2, passerelle 192.168.4.1 (point d'accès du 7B), hôte SERVEUR-DEBITS-PAC ; `Status 4` tas 207 Ko, PSRAM libre 5 106 Ko ; `ReglageDebits` répond (fenêtre 10, K 11 sur les 6 voies, débits 0) ; `tasmota._drivers` = les 11 drivers de la référence de `banc_demarrage` (CONTROLE_Debits, _MODBUS, _UDP ×2, _LEDS, _RANGE_EXTENDER, _DISCOVERY, _GENERAL, _WEB, HISTORIQUE_WEB, QRCODE_PAGE) et `tasmota._ccmd` = ses 8 commandes

## A4 — Écran 7B sur la carte
- [x] Image, couleurs, tactile, rétroéclairage ; adresse 0x5D du GT911 ; sens du PWM de luminosité (registre 0x05 de l'expandeur, `ReglageEcranDebits pwmInverse OFF` si l'écran s'assombrit quand la luminosité monte). Acquis le 2026-11-29 (essais sur la dalle, à 14 h) : PWM haut = sombre (`pwmInverse` ON juste), EXIO2 éteint, GT911 en 0x5D après `Restart 1` ; une écriture du registre 0x03 annule le PWM, d'où `ecranFonctions::lumiere` corrigé (sorties d'abord, PWM en dernier, 100 % = 0), banc `banc_ecran_debits.py` VERT avec 3 témoins ; CH32 bloqué deux fois, débloqué par coupure d'alimentation (fiche du 7B § 3). Après le flash du 2026-11-29 (page Build SUCCESS) : `ReglageEcranDebits luminosite 30` puis `100` vus deux fois sur la dalle. Scintillement à 17,5 Hz (16 MHz, marges de la démo) : marges réduites essayées (`:V,1,16,4,16,1,3,2,13,1`, 24,4 Hz), écran noir puis image décalée au bout de quelques minutes, abandonnées ; marges de la démo gardées, léger scintillement jugé tolérable par l'utilisateur (2026-11-29). Couleurs justes (utilisateur, 2026-11-29) ; boutons 4 et 5 de la barre jamais surlignés : `ecranHaspmota::affiche` corrigé (tous les boutons de `NAV`), banc VERT (160 vérifications, 2 témoins), vu au doigt sur la dalle — preuve : essais du 2026-11-29 décrits ici, `banc_ecran_debits.py` VERT
- [x] Veille vue sur la dalle : 10 % après `veille` min sans toucher, éteint `extinction` min plus tard, un toucher rend la luminosité réglée sans actionner le bouton touché (voile) ; luminosité de service à 100 % (demande de l'utilisateur du 2026-11-29 ; persist `modules.ecranDebits.luminosite` passé de 80 à 100 le 2026-11-29, accord de l'utilisateur). Essais du 2026-11-29 (veille 1 min, extinction 1 min) : gradation à 60 s et extinction à 120 s vues sur la dalle, voile posé, le « − » touché au réveil n'a pas joué ; réveil SANS effet (écran resté noir) : trames I2C collées, la première perdue (mesuré : 16 sur 20), pause de 10 ms ajoutée à `ecranFonctions::lumiere` et `preinit.be`, bancs VERTS. Après le flash (page Build SUCCESS, 17 h 15) : 3 cycles sur 3 réussis à 17 h 21-17 h 29 (gradation à 60-65 s, extinction à 120-130 s, réveil à pleine luminosité depuis l'extinction deux fois et depuis 10 % une fois, le « − » touché au réveil sans effet, GT911 resté en 0x5D) ; veille 5 et extinction 30 remises — preuve : suivi console de `ecranFonctions.etatVeille` et observations de l'utilisateur du 2026-11-29, `banc_ecran_debits.py` et `banc_preinit_7b.py` VERTS
- [ ] Stabilité avec le Wi-Fi : point d'accès + NAPT + LVGL sur une journée, tas et PSRAM notés ; si le 7B ne tient pas, revenir sur la décision du maître (Contexte). En fin de journée : `Status 1` (`RestartReason`) et contrôle du CH32 (veille vue sur la dalle, ou `03 ← 0xDD` qui doit faire disparaître le GT911) : un plantage suivi d'une veille inerte relierait les deux
- [ ] Écran de la cave (`data/cave/tasmota32s3-ecran/display.ini`, toujours à 30 MHz et marges de la démo) : passer à 16 MHz en gardant les marges de la démo (retenu sur le 7B des débits le 2026-11-29 ; marges réduites instables) avant son premier essai sur carte (plantages à 30 MHz, CH32 bloqué ensuite). Fait au dépôt le 2026-11-29 (accord de l'utilisateur) : 16 MHz, pause I2C de 10 ms dans son `preinit.be` (banc `banc_preinit_7b.be` VERT sur ce fichier, ROUGE sur l'ancien), navigation sans animation dans `ecranCaveHaspmota.be` (`banc_ecran_cave.py` VERT, 121 contrôles, 4 témoins faits à la main ROUGES ; topic du banc lu dans le persist, il figeait `-v2`), `banc_demarrage.py` VERT (référence de la cave réenregistrée : + `ecranCaveHaspmota_navigue`). Reste : essai sur la carte
- [ ] Polices TTF sous `/sd/polices` AVEC et SANS carte SD : chemin vu par LVGL, RAM et PSRAM de FreeType (4 tailles), rendu, place en flash pendant le premier rangement sans SD (~290 Ko)
- [ ] Interface LVGL pur (`ecranLvgl.be` généré par l'atelier) compilée et vue sur la dalle, banc `berry/banc_ecran_lvgl.py` VERT
- [ ] Modèle `outils_docs/schemas/modele_persist.json` : nouvelles clés d'écran (luminosité, gradation de la veille) ajoutées par « Mettre à jour le modèle » de la page 7900 quand le pilote les crée

## A5 — Liaison RS485 + push UDP sur les deux cartes
- [ ] Câble RS485 posé : A sur A (7B : J7 broche 1), B sur B (J7 broche 2) ; J7 n'a pas de GND : masse de référence prise sur une borne GND du 7B (POWER, GPIO, I2C ou UART2) et reliée au GND du RS485 isolé de l'acquisition s'il a une borne ; terminaison 120 Ω aux deux bouts (7B : inverseur « RS-485 » de SW2 sur ON, « CAN » sur OFF ; acquisition : cavalier 120 Ω) ; fiche `WAVESHARE_ESP32-S3-Touch-LCD-7B.md` § 1
- [ ] RS485 seul (Wi-Fi de l'acquisition coupé) : les 6 débits sur l'écran au rythme du relevé ; push seul (câble débranché) : écran à jour ≤ 2 s après la fin d'une fenêtre ; les deux coupés : « inconnu » après 2 fenêtres. Push seul acquis le 2026-11-29 (sans câble, acquisition sur le point d'accès du 7B) : pastille verte vue par l'utilisateur ; console du 7B (COM7) relevée chaque seconde pendant 25 s : `derniersSeq` de l'esclave 1 passe de 39 à 42, un push toutes les 10 s, et `ecranDebitsFonctions.age` retombe à 0 ou 1 s à chaque push (maximum 10 s) ; aucun relevé 0x04 vu entre deux push dans ces 25 s. Restent RS485 seul et les deux coupés
- [ ] Écran redémarré : l'acquisition revient seule sur le point d'accès, sans redémarrer, compteurs continus ; durée de la coupure réseau de l'acquisition notée ; tas des deux cartes mesuré avant et après une heure. Essai fortuit du 2026-11-29 (redémarrage du 7B après son OTA, 20:38 à 20:39:37) : NON conforme. L'acquisition a redémarré seule vers 20:42:19 (`Software reset CPU`, BootCount 2, cause non lue : plus de syslog pendant la coupure), puis s'est reconnectée au Wi-Fi maison (192.168.0.68, plus derrière le NAPT) en ouvrant son propre point d'accès `ACQUISITION-DEBITS-PAC-GATEWAY` ; l'écran a refusé ses envois vers 192.168.4.2 (`POMPE_QUEUE`), déclaré l'esclave 1 muet (20:40:45), puis appris la route 192.168.0.68 (20:42:39) : liaison rétablie seule, environ 4 min de coupure. Lu ensuite sur la carte : AP1 `ECRAN-DEBITS-PAC-GATEWAY`, AP2 `MAISON` ; au redémarrage de l'envoi FS (21:2x, point d'accès de l'écran présent), l'acquisition rejoint encore `MAISON` (192.168.0.68). À diagnostiquer (choix de l'AP au démarrage, cause du redémarrage du 20:42) avant de cocher
- [ ] Téléphone sur `SERVEUR-DEBITS-PAC-GATEWAY` : Internet par le NAPT ; page d'équilibrage par `http://192.168.0.51:8080/equilibrage` depuis le Wi-Fi maison ; MQTT des deux cartes reçu
- [x] Fiche ImAlive de l'acquisition rangée dans `/json/discovery.json` du 7B. Constat du 2026-11-29 : table du 7B vide (`{}`) alors que la fiche `esclave1` de l'acquisition existe (192.168.4.2, `voieCommandes` Serial) ; `ReglageUDP forceEnvoiParams ON` sur l'acquisition : la fiche arrive au 7B, puis `BRY: Exception> 'attribute_error' - 'discoveryFonctions' undeclared` dans `discoveryFonctions_rangeFicheImAlive`, appelée par `udpFonctions_reglageUDP`. Cause lue : les fonctions de `discoveryFonctions` (11 sur le fichier) s'appellent par le nom GLOBAL `discoveryFonctions`, publié seulement par `controleDiscovery.be::controleDiscovery_init` ; l'autoexec du 7B ne charge pas `controleDiscovery` et son persist a `serveur.discovery.activation` OFF. Effets : pas de routage :8080 vers l'acquisition, pas d'IP ni de voie pour les commandes ModBus (« TERMINE_EN_VOL: abandon ... (esclave 1) » vu au journal du 7B), `/discovery` vide. Remèdes : découverte activée sur le 7B (persist + ligne `demarrage.charge(["controleDiscovery"], "serveur.discovery")` dans son autoexec, comme l'acquisition), ou `import discoveryFonctions` en tête des fonctions appelées hors du driver (`data/fs`, recompilation). Choix de l'utilisateur (2026-11-29) : « il faut activer discovery sur l'ecran et l'acquisition » ; l'acquisition l'avait déjà (clé ON, autoexec qui charge `controleDiscovery`, driver vu sur la carte) ; `discoveryFonctions.be` et `controleDiscovery.be` sont déjà dans `berry_commun.socle`, solidifiés par les deux envs (« Will solidify » au journal de l'écran) : rien à recompiler — preuve : (2026-11-29) écran : `serveur.discovery.activation` ON dans le fichier du dépôt et sur la carte (par `Br` puis `persist.save()`, réglages de la carte gardés), ligne `demarrage.charge(["controleDiscovery"], "serveur.discovery")` ajoutée à son autoexec ; `banc_demarrage.py --carte tasmota32s3-bureau-ecran-debits-pac` ROUGE avant (écart : + `CONTROLE_DISCOVERY`, + règles Eth, Mqtt, Wifi, + `ReglageDiscovery`, rien d'autre), référence réenregistrée, VERT ; FS reconstruit et `autoexec.be` envoyé par la page Build (onglet Fichiers, OTA, redémarrage) ; sur la carte : `CONTROLE_DISCOVERY` dans `tasmota._drivers`, `global.discoveryFonctions` présent ; `forceEnvoiParams` de l'acquisition sans exception, fiche `esclave1` Online (192.168.4.2, voie Serial, port 8080) dans une table de 16 cartes ; routage créé seulement au `System#Boot` du maître, donc lancé une fois à la main (`RoutageRangeExtender` → `RgxPort tcp, 8080, 192.168.4.2, 80`, Succès) ; `http://192.168.0.51:8080/` (« Serveur Débits de PAC ») et `/equilibrage` répondent 200 depuis le PC
- [ ] Si le câble manque à la pose : `voieCommandes` de l'esclave 1 passé en UDP, relevé et push par le point d'accès essayés comme ci-dessus ; sinon cette étape est cochée « sans objet » avec la preuve du câble posé. Le 2026-11-29 (demande de l'utilisateur) : `ReglageModbus VoieCommandes UDP` sur l'acquisition (réponse « voieCommandes=UDP, OK », fiche republiée, `drivers.ModBus.voieCommandes` UDP au persist du dépôt) ; la fiche du 7B dit UDP, mais le relevé 0x04 de 4704 part encore en série (`MBS: MBR Recv timed out`, message en vol `voie Serial`, `TERMINE_EN_VOL` toutes les 20 s, aucun `ROUTE_ESCLAVE`). Cause lue : le persist de l'écran déclare `Conn16channel1` inactif avec l'id 1, et `modbusFonctions::estConn16` ne regarde pas l'activation, donc `voieDe(1)` rend « Serial » et `annonceRoute` sort sans rien dire. Correction à choisir par l'utilisateur (code de `estConn16` ou persist de l'écran)
- [ ] Garage : grille ModBus repassée (`testeur_udp`, onglet « Grille ModBus ») après le prochain flash d'une carte du garage, aucun écart

## A6 — Page web de l'acquisition
- [ ] 6 lignes nommées (`web_sensor`) ; lignes natives des compteurs bruts et du `FlowRateMeter` jugées sur la vraie page avec l'utilisateur (gardées ou masquées)
- [x] Présentation de la zone des capteurs choisie parmi les maquettes A, B, C de `outils_docs/debits_page_web/` : vue A, lignes à barre — preuve : `outils_docs/debits_page_web/README.md` § Choix de l'utilisateur (choix du 2026-11-29)
- [x] Vue A réalisée sur la page de l'acquisition (actions A6c à A6h, conception `2026-11-29-debits-vue-a-design.md` ; demande de l'utilisateur du 2026-11-29 : « embellir »), puis reproduite sur la page web de l'écran 7B (même demande) ; lignes natives masquées par le persist : `diverses.affichageTempESP32` OFF, et une clé `affichageWebSensor` à ajouter au bloc `debitmetres` (`WebSensor96 0`) ; banc avec témoins, vue dans Chrome et sur les deux cartes — preuve : (2026-11-29) étapes A6c à A6h cochées : `banc_debits_vue.py` (17 contrôles, identité des deux copies, 9 témoins), `banc_debits.py` et `banc_ecran_debits.py` VERTS ; FS envoyé aux deux cartes (séries 29620 et 29934 de la page Build) ; pages d'accueil des deux cartes vues dans Chrome le 2026-11-29 à 21:23 (vue A, `WebSensor96` = `!96`, `SetOption146` OFF)

## A6b — Mode équilibrage : mesures plus fréquentes pendant le réglage des nourrices
Demande et choix de l'utilisateur du 2026-11-29 : fenêtre de 2 s, réglable ; arrêt automatique après 30 min et à la main ;
interrupteur sur la page `/equilibrage` et sur l'écran 7B, en plus de la commande. Fenêtre courte = moins précise à faible
débit sur les voies 3-6 (à 2 L/min : ±2,3 % en 2 s contre ±0,5 % en 10 s), voies 1-2 (`FlowRateMeter`) inchangées.

**Conception de la liaison pour A2b et A6b (proposition du 2026-11-29, lecture seule, à valider avant de coder).**
- Mot d'états (registre 4710, uint32, `debitsFonctions::publieModbus`) : bits 0-12 inchangés, bits 13 à 31 libres. Ajouts :
  bit 13 = simulation active (A2b, bandeau « SIMULATION » sur l'écran et la page) ; bit 14 = équilibrage actif ; bits 16-21 =
  fenêtre en cours en s (2 à 60 ; 0 = acquisition d'avant, l'écran garde son réglage). Tout reste sous 2^28 : loin de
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
- [ ] Commande Berry `ReglageDebits equilibrage ON|OFF` sur l'acquisition : fenêtre `fenetreEquilibrage` (défaut 2 s, bornes 2 à 60, au persist) au lieu de `fenetre` ; arrêt seul après `dureeEquilibrage` min (défaut 30, au persist) ; mode jamais écrit au persist (un redémarrage repart en fenêtre normale) ; état et minutes restantes dans la réponse et le JSON ; fraîcheur ModBus redéclarée à chaque changement (`debitsFonctions::declareModbus`)
- [ ] Fenêtre en cours transmise à l'écran dans la liaison (remplace la recopie à la main de « Améliorations restantes ») : l'écran ne marque plus « périmé » au retour de 2 à 10 s
- [ ] Page `/equilibrage` : interrupteur « Mesure rapide » (état et minutes restantes relus, relecture de la page au rythme de la fenêtre en cours), anti-CSRF comme les autres envois de la carte
- [ ] Écran 7B : interrupteur sur la page Réglages, commande envoyée à l'acquisition (ModBus UDP tant qu'il n'y a pas de câble RS485), état relu dans la liaison (un arrêt par la page web ou par la minuterie se voit sur l'écran)
- [ ] Bancs `banc_debits.py` et `banc_ecran_debits.py` (marche, arrêt à la main, arrêt à 30 min, redémarrage, fenêtre transmise, avec témoins), puis essai sur les deux cartes : bascule depuis la page et depuis l'écran, arrêt seul vu après une durée raccourcie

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
- [ ] Sur demande de l'utilisateur : agents `controleur-secrets`, `verificateur-solidification` et `relecteur-berry` sur
  le lot, puis `/commite`
- [x] Cocher en A6 l'étape « Vue A réalisée » avec la preuve — preuve : (2026-11-29) étape A6 « Vue A réalisée » cochée avec ses preuves (bancs, séries 29620 et 29934, captures Chrome)

## A7 — Pose, étalonnage et documentation
- [ ] Débit affiché par la PAC relevé AVANT la pose des capteurs (référence)
- [ ] Pose sur la nourrice, 6 voies affichées et nommées sur l'écran et la page de l'acquisition
- [ ] Débit de la PAC relevé APRÈS la pose : au-dessus de son minimum constructeur, aucun défaut de débit sur une semaine
- [ ] Contrôle de cohérence : somme des 6 débits contre le débit de la PAC, K corrigé par `ReglageDebits` si besoin
- [ ] Mode d'emploi `outils_docs/reference_berry/DEBITS_PAC.md` complété par l'étalonnage réel ; `verifie_references_docs.py` 0 défaut
- [ ] Commit par `/commite`

## A8 — Plans rattachés
- [ ] `tasks/plans/atelier-ecrans.md` réalisé et clos (preuve attendue : essai réel de son A20 sur l'écran des débits)
- [ ] `tasks/plans/historique-debits.md` : son A4 (essai sur l'acquisition)
- [ ] `tasks/plans/equilibrage-par-la-carte.md` : son A5 (FS envoyé, bouton « Équilibrage » depuis le téléphone, favori vers `/equilibrage`, tas mesuré avant et après)

## Améliorations restantes
- [ ] [projet] Mineurs de la relecture de la vue A (2026-11-29) : palette de `debitsVue` comparée à `ecranDebitsFonctions.COULEURS` par un banc ; `banc_ecran_debits` : rien envoyé sur erreur et `retabli("web")` exercés ; q négatif non sommé ; âge en heures au-delà de 120 min ; noms des voies différents entre les deux persists (« Debit 1 » contre « Débit 1 ») ; déchets du GC mesurés sur carte, page ouverte (`ReglageLog serie detail`, lignes `BRY: GC`)
- [ ] [projet] Bancs de l'assistant persist rouges au 2026-11-29 (`test_assistant_persist_modele` 4 échecs, `_fidelite` 18, `_elements` 4, `_generation` 2) : clés du parc absentes du modèle (`diverses.affichageEtatRelais`, `drivers.I2C.environnement`, `relais.alexa`, environnement de l'écran des débits...) ; à recaler avec les chantiers qui les ont ajoutées
- [ ] [projet] Feuille `<style>` à classes courtes (poids divisé par deux, estimé) : à essayer dans Chrome sur la zone des
  capteurs avant de s'y fier
- [ ] [projet] Acquisition maître de tout (id 0, box par l'antenne externe ou l'Ethernet de la Waveshare) : à reprendre seulement si A4 montre le 7B instable avec point d'accès + NAPT ; affichage par MQTT sur le modèle de l'écran de la cave (le découplage des rôles n'est pas faisable, voir Contexte)
- [ ] [projet] Fenêtre de mesure transmise par l'acquisition (évite la recopie à la main sur l'écran) : devenue nécessaire, reprise en A6b
- [ ] [projet] Défaut de l'ancien chemin `Count` > 1 (`[v, 0, …]`) corrigé pour toutes les cartes, avec la grille du garage
- [ ] [projet] Rétroéclairage gradué automatiquement par une mesure de lumière (ADC de l'expandeur ou GPIO6)
- [ ] [projet] Carte porteuse PCB pour la nourrice (skill `pcb-tasmota`), après le choix de la platine (A1)
- [ ] [projet] Lire la PAC (EKHBRD AAV1/AAY1, d'après la documentation) : passerelle RTD-W en Modbus RS485 ou pont P1P2MQTT, lecture seule
- [ ] [projet] `data/fs/discoveryFonctions.be` : 11 fonctions s'appellent par le nom global `discoveryFonctions`, publié seulement par `controleDiscovery_init` ; un maître sans `controleDiscovery` plante à chaque ImAlive (vu sur le 7B le 2026-11-29). `import discoveryFonctions` en tête de ces fonctions (règle des modules solidifiés), banc `test_discovery.be`, recompilation des cartes
- [ ] [projet] Températures départ et retour (DS18B20) pour la puissance par radiateur : P (W) ≈ 1,16 × Q (L/h) × ΔT (K)

## Vérification
- Bancs : `banc_test_modbus.py`, `banc_debits.py`, `banc_ecran_debits.py`, `banc_demarrage.py`, `test_sniffeur_modbus.py` VERT, témoins rouges lus.
- Sur cartes : A3 à A5 mesurés, pas estimés ; aucune impulsion perdue jusqu'à 1 000 Hz par voie (A2).
- Réel : somme des 6 débits cohérente avec le débit de la PAC, circuit chaud ; PAC sans défaut de débit.
- Garage : aucune clé neuve dans ses persists ; grille ModBus sans écart.
