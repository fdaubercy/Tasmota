---
chantier: debits-pac-deux-cartes
titre: Débits de la PAC sur deux cartes, acquisition esclave et écran 7B maître, liaison RS485 et push UDP
objectif: Mettre en service les 6 débits de la nourrice sur deux ESP32-S3 (acquisition esclave id 1, écran Waveshare 7B maître id 0, reliés par RS485 et push UDP), puis poser et étalonner les capteurs
statut: actif
cree: 2026-11-28
maj: 2026-11-29
famille: debits-energie
liens: debitmetres-chauffage, debits-deux-cartes, atelier-ecrans, historique-debits, equilibrage-par-la-carte, ecran-cave-vues-commandes, envs-grenier-rdc-sonoff-cave
spec: 2026-11-09-debits-deux-cartes-design.md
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
- [ ] Raccordement des YF-B2 aux entrées optocouplées : alimentation des capteurs (5-15 V ; une alimentation 12 V commune avec la carte, 7-36 V, est à confirmer), mode NPN (passif) ou actif, câblage du commun ; schéma de la carte ou notice lus, sinon essai sur une voie ; signal vu par l'ESP32 (sens inversé ou non) noté
- [ ] Facteur K confirmé (référence lue sur l'étiquette du capteur ; volume connu passé dans un capteur : impulsions / litres × 60)
- [ ] PAC Daikin Altherma haute température : modèle exact lu sur la plaque, débit minimal de la notice et ΔT réglé ; plage du capteur reconfirmée (part de chaque radiateur × débit minimal ≥ 1 L/min), guide `outils_docs/chauffage/EQUILIBRAGE_CHAUFFAGE_NOURRICE.md` § 2.1 bis et ter

## A2 — Essai de charge sur banc (acquisition seule, avant l'achat des 5 autres capteurs)
- [ ] Générateur : second ESP32 en `PwmFrequency` sur 6 sorties câblées aux entrées de l'acquisition (script prêt : `outils_pc/essai_charge_debits.py`). Entrées optocouplées 5-36 V : une sortie 3,3 V ne les attaque pas directement, il faut un transistor NPN par voie (mode passif) ou le montage retenu en A1
- [ ] Fréquence maximale des entrées optocouplées mesurée (non donnée par Waveshare) : aucune impulsion perdue à 1 000 Hz par voie
- [ ] Paliers 11, 55, 275 Hz (1, 5 et 25 L/min), puis 1 000 et 2 000 Hz par voie : impulsions comptées contre envoyées (écart < 0,5 %)
- [ ] Voies 1-2 (`FlowRateMeter`, période lissée par le pilote) contre voies 3-6 (`Counter`, moyenne sur la fenêtre Berry) à la même fréquence : écart < 1 % en débit stable, puis en débit haché (marche 2 s, arrêt 2 s) ; `CounterDebounce` lu (0 attendu, sinon sous la période de 25 L/min, 3,6 ms)
- [ ] Résultats reportés au § 6 ter de l'analyse (estimation remplacée par la mesure)

## A3 — Compilation et premier flash des deux cartes
- [x] `banc_demarrage.py` des deux variantes d'interface de l'écran (`custom_interface_ecran` = haspmota et lvgl), `ecranHaspmota.be` et `ecranLvgl.be` existant tous deux — preuve : (2026-11-29) haspmota = `banc_demarrage.py --carte tasmota32s3-bureau-ecran-debits-pac` VERT contre sa référence (`/ecranHaspmota.bec` compilé) ; lvgl = `--dossier data/bureau/tasmota32s3-ecran-debits-pac --env tasmota32s3-bureau-ecran-debits-pac --cenv <copie du cenv, option à lvgl>` VERT, `/ecranLvgl.bec` compilé, 0 erreur, 0 exception ; témoin rouge : sans aucune interface sur le FS → `ECRAN_ERREUR: aucune interface d'ecran sur le FS`, ROUGE. Le banc retire lui-même les fichiers de l'interface non choisie (`preparation_boot.be::autresInterfaces`) : une variante s'essaie par le cenv, pas en retirant des fichiers à la main
- [ ] Compilation des deux envs par la page Build, SUCCESS lu en fin de journal, flash de l'acquisition < 80 % ; `ecranFonctions` solidifié vu dans le firmware de l'écran
- [ ] Acquisition flashée en premier (USB, « Effacer puis téléverser »), puis l'écran

## A4 — Écran 7B sur la carte
- [ ] Image, couleurs, tactile, rétroéclairage ; adresse 0x5D du GT911 ; sens du PWM de luminosité (registre 0x05 de l'expandeur, `ReglageEcranDebits pwmInverse OFF` si l'écran s'assombrit quand la luminosité monte)
- [ ] Stabilité avec le Wi-Fi : point d'accès + NAPT + LVGL sur une journée, tas et PSRAM notés ; si le 7B ne tient pas, revenir sur la décision du maître (Contexte)
- [ ] Polices TTF sous `/sd/polices` AVEC et SANS carte SD : chemin vu par LVGL, RAM et PSRAM de FreeType (4 tailles), rendu, place en flash pendant le premier rangement sans SD (~290 Ko)
- [ ] Interface LVGL pur (`ecranLvgl.be` généré par l'atelier) compilée et vue sur la dalle, banc `berry/banc_ecran_lvgl.py` VERT
- [ ] Modèle `outils_docs/schemas/modele_persist.json` : nouvelles clés d'écran (luminosité, gradation de la veille) ajoutées par « Mettre à jour le modèle » de la page 7900 quand le pilote les crée

## A5 — Liaison RS485 + push UDP sur les deux cartes
- [ ] RS485 seul (Wi-Fi de l'acquisition coupé) : les 6 débits sur l'écran au rythme du relevé ; push seul (câble débranché) : écran à jour ≤ 2 s après la fin d'une fenêtre ; les deux coupés : « inconnu » après 2 fenêtres
- [ ] Écran redémarré : l'acquisition revient seule sur le point d'accès, sans redémarrer, compteurs continus ; durée de la coupure réseau de l'acquisition notée ; tas des deux cartes mesuré avant et après une heure
- [ ] Téléphone sur `SERVEUR-DEBITS-PAC-GATEWAY` : Internet par le NAPT ; page d'équilibrage par `http://192.168.0.51:8080/equilibrage` depuis le Wi-Fi maison ; MQTT des deux cartes reçu
- [ ] Si le câble manque à la pose : `voieCommandes` de l'esclave 1 passé en UDP, relevé et push par le point d'accès essayés comme ci-dessus ; sinon cette étape est cochée « sans objet » avec la preuve du câble posé
- [ ] Garage : grille ModBus repassée (`testeur_udp`, onglet « Grille ModBus ») après le prochain flash d'une carte du garage, aucun écart

## A6 — Page web de l'acquisition
- [ ] 6 lignes nommées (`web_sensor`) ; lignes natives des compteurs bruts et du `FlowRateMeter` jugées sur la vraie page avec l'utilisateur (gardées ou masquées)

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
- [ ] [projet] Acquisition maître de tout (id 0, box par l'antenne externe ou l'Ethernet de la Waveshare) : à reprendre seulement si A4 montre le 7B instable avec point d'accès + NAPT ; affichage par MQTT sur le modèle de l'écran de la cave (le découplage des rôles n'est pas faisable, voir Contexte)
- [ ] [projet] Fenêtre de mesure transmise par l'acquisition (évite la recopie à la main sur l'écran)
- [ ] [projet] Défaut de l'ancien chemin `Count` > 1 (`[v, 0, …]`) corrigé pour toutes les cartes, avec la grille du garage
- [ ] [projet] Rétroéclairage gradué automatiquement par une mesure de lumière (ADC de l'expandeur ou GPIO6)
- [ ] [projet] Carte porteuse PCB pour la nourrice (skill `pcb-tasmota`), après le choix de la platine (A1)
- [ ] [projet] Lire la PAC (EKHBRD probable) : passerelle RTD-W en Modbus RS485 ou pont P1P2MQTT, lecture seule
- [ ] [projet] Températures départ et retour (DS18B20) pour la puissance par radiateur : P (W) ≈ 1,16 × Q (L/h) × ΔT (K)

## Vérification
- Bancs : `banc_test_modbus.py`, `banc_debits.py`, `banc_ecran_debits.py`, `banc_demarrage.py`, `test_sniffeur_modbus.py` VERT, témoins rouges lus.
- Sur cartes : A3 à A5 mesurés, pas estimés ; aucune impulsion perdue jusqu'à 1 000 Hz par voie (A2).
- Réel : somme des 6 débits cohérente avec le débit de la PAC, circuit chaud ; PAC sans défaut de débit.
- Garage : aucune clé neuve dans ses persists ; grille ModBus sans écart.
