# Vue intérieure du garage et plateformes motorisées (P4 du garage, esclave des plateformes)

Date : 2026-11-29. Maquette validée par l'utilisateur : `outils_docs/volets_visuels/maquette_garage_interieur.html`
(planche des mouvements : ouvrir la page avec `#planche`). Plan : à créer, `tasks/plans/garage-interieur-plateformes.md`.
Consignes des visuels d'accueil : `outils_docs/visuels_accueil/CONSIGNES_VISUELS.md`. Référence du dessin existant :
`outils_docs/reference_berry/VOLETS_FACADE.md`.

## 1. Pourquoi

Le garage reçoit deux plateformes de rangement suspendues au plafond, montées et descendues par des moteurs tubulaires
de volet roulant (une première existe déjà : plateau OSB avec un carré LED dessous ; la seconde viendra de l'autre côté
de la poutre). Elles descendent jusqu'à 10 cm du sol, au-dessus de la zone où se garent la moto et où l'on circule.

L'utilisateur veut voir l'intérieur du garage sur la page d'accueil du P4, comme il voit déjà la façade : la porte, les
deux plateformes qui montent et descendent, la caméra et le projecteur de façade, et les commander depuis le dessin.
Il veut surtout voir la position réelle d'une plateforme avant de la faire bouger, et pouvoir l'arrêter.

## 2. Objectifs, non-objectifs, anti-objectifs

Objectifs :
- sur l'accueil du P4, une bascule Extérieur / Intérieur dans le cadre de la façade actuelle ; l'intérieur est une
  coupe de côté à l'échelle (maquette validée) ;
- la porte du garage (VR1 du P4) dessinée en coupe : lames sur deux rails qui montent puis se couchent sous le plafond,
  avec ses deux fins de course (mêmes couleurs que la façade) ;
- deux plateformes dont la position suit celle de leurs Shutters réels, avec une zone hachurée dessous pendant le
  mouvement ;
- la caméra (relais 4) et le projecteur (relais 5) de façade, dehors sous le débord, avec voyant et cône quand ils sont
  allumés ;
- le carré LED sous la plateforme 1, mis sur un relais (aujourd'hui il n'en a pas) ;
- commande par clic avec confirmation sur la porte, chaque plateforme, la LED, la caméra et le projecteur ; un clic
  pendant un mouvement l'arrête, sans confirmation ;
- une carte esclave dédiée aux plateformes : deux Shutters en mode 1 avec interverrouillage, boutons muraux, relais
  de la LED, reliée au P4 par le ModBus du garage (ordres de volet par la file du maître, positions poussées en UDP
  et relevées toutes les 30 s).

Non-objectifs :
- pas de voile de nuit sur l'intérieur : les cônes de la caméra et du projecteur s'affichent dès que l'appareil est
  allumé (validé avec la maquette ; écart avec `CONSIGNES_VISUELS.md` § 4 et § 6, où les cônes ne paraissent que la
  nuit, à consigner daté dans le journal de ce fichier) ;
- aucun pourcentage sur l'image (règle du 2026-11-15, toutes façades) ;
- pas d'ordre « aller à x % » depuis le dessin : monter, descendre, arrêter ;
- pas de capteur de fin de course sur les plateformes : les moteurs tubulaires ont leurs butées internes (des entrées
  restent libres pour en ajouter plus tard) ;
- pas d'interverrouillage entre la porte et les plateformes (une poutre sépare le rail de la porte de la plateforme 1) ;
- le mode des Shutters du P4 ne change pas (3, impulsion : rideau et portail) ;
- pas de vue intérieure sur la carte des plateformes elle-même (ses curseurs natifs suffisent).

Anti-objectifs (échec même si « ça marche ») :
- une plateforme qui part sans confirmation, ou dans le sens inverse de celui affiché ;
- les deux relais d'un même moteur fermés en même temps ;
- une position dessinée qui n'a pas été atteinte, ou une valeur périmée montrée comme fraîche (esclave muet = plateforme
  grisée « inconnue », ordres de mouvement refusés, l'arrêt restant possible) ;
- un ordre du P4 renvoyé en boucle après que l'esclave a arrêté son moteur en fin de course ;
- un changement de comportement de la façade, du rideau ou du portail ; du code de dessin intérieur envoyé à d'autres
  cartes que le P4.

## 3. Contraintes

- **Mode des Shutters unique par carte.** `xdrv_27_esp32_shutter.ino` garde un seul `ShutterGlobal.position_mode`,
  réglé une fois depuis la clé `mode` du driver (`vrFonctions.be`, commande `ShutterMode`). Le P4 est en mode 3 (une
  impulsion par volet : rideau, portail). Deux relais maintenus par moteur exigent le mode 1 : d'où la carte dédiée.
- **Taille des fichiers.** `data/sd/js/volets.js` fait déjà plus de 970 lignes (exception accordée,
  `outils_docs/verification/EXCEPTIONS_500_LIGNES.md`). La vue intérieure va dans un fichier à part, chargé seulement
  quand le persist du P4 la déclare, et envoyé au seul P4.
- **Solidification.** Toute modification de `vrPages.be` ou `vrFonctions.be` impose de recompiler les envs qui les
  embarquent (P4, grenier du RDC, grenier du 2e étage ; le rideau exclut `vrPages.be`, liste d'exclusion de son env dans
  `platformio_tasmota_cenv.ini`) par la page Build, après les agents `verificateur-solidification` et
  `relecteur-berry`. Un `.js` ou une clé de persist seuls ne demandent qu'un envoi du FS.
- **Charte des logs Berry** (CLAUDE.md) pour tout `.be` ajouté ou modifié.
- **Persists et secrets** : lus par `.claude/hooks/garde_lecture.py` ; changer le persist d'une carte = supprimer
  persist et autoexec, redémarrer, renvoyer, relire.
- **Builds** : par la page Build (:7700), jamais en parallèle d'un build de l'utilisateur ; aucun faux push vers
  224.3.0.1:4000 depuis un banc.
- **Ordre réel** : aucun ordre réel aux plateformes, au rideau ou au portail sans l'accord explicite de l'utilisateur
  (sécurité physique) ; le P4 n'a pas de mot de passe web, risque accepté par l'utilisateur (ne pas le reproposer).

## 4. Approches considérées

| Question | Retenu (par l'utilisateur) | Écarté, et pourquoi |
|---|---|---|
| Point de vue | Coupe de côté à l'échelle | Vue depuis la porte (montée des plateformes peu lisible) ; plan vu de dessus (hauteur seulement par une jauge) |
| Emplacement | Bascule Extérieur / Intérieur dans le cadre actuel | Second dessin sous la façade (page plus longue) ; page `/garage` à part |
| Commande | Clic avec confirmation, clic en mouvement = arrêt | Affichage seul |
| Pilotage des moteurs | Carte esclave dédiée, Shutters en mode 1 | Boîtier séquentiel en mode 3 sur le P4 (sens perdu sans capteur : la plateforme peut descendre quand le P4 la croit montante) ; Berry sur les relais libres du P4 (réécrire le Shutter, sans page de réglage) |
| Liaison avec le P4 | ModBus du garage (ordres par la file du maître, positions poussées en UDP) | MQTT (dépend du broker du Pi : broker coupé, plus d'arrêt depuis la page ; garde MQTT limitée à `Power`) ; HTTP à chaque rafraîchissement (bloquerait la page et la file ModBus du P4) |
| Matériel | Waveshare ESP32-S3-ETH-8DI-8RO (variante RS485) | Carte 4 relais (pas de relais pour la LED ni d'entrées pour les boutons) |
| Raccordement réseau | Wi-Fi du point d'accès du P4, plafond de clients relevé (§ 7.4) | Ethernet de la carte (proposé, non retenu) ; 4e client sans relever le plafond (point d'accès plein, plus de place pour un PC de diagnostic) ; RS485 pour les ordres (les positions passeraient toujours par le Wi-Fi) |
| Position après un redémarrage de l'esclave | « Inconnue » seulement si la carte a redémarré pendant une course, jusqu'à une montée complète | Inconnue après tout redémarrage (une montée à chaque fois) ; dernière position enregistrée (fausse après une coupure en course) |
| Boutons et sécurité 230 V | Quatre poussoirs neufs basse tension ; l'inverseur mural actuel est retiré ; interverrouillage logiciel | Câblage de la descente par le contact NC du relais de montée (proposé, non retenu) |

Ordre de réalisation retenu (chaque étape se flashe et s'essaie seule) : (0) l'essai du plafond de clients du point
d'accès du P4 (§ 7.4), avant d'acheter et de câbler la carte ; (1) la vue intérieure sur le P4 avec ce qui
existe (porte, fins de course, caméra, projecteur), plateformes et LED grisées « non raccordées » ; (2) la carte des
plateformes, réglée seule ; (3) la liaison ModBus et les clics des plateformes et de la LED.

## 5. La vue intérieure (P4)

### 5.1 Le dessin

Reprendre la maquette validée (`maquette_garage_interieur.html`), fonctions `decor`, `organes`, `z900`, `velo`,
`surRail` : coupe à l'échelle 1 m = 100 u, regard vers le mur de gauche en entrant, rue à gauche, établi au fond.

- Dehors : débord du toit, caméra (boîtier blanc, voyant gris ou vert), projecteur (lanterne, globe gris ou jaune
  `#ffd54a`), cônes bleu `#38bdf8` et jaune `#fde047` quand ils sont allumés.
- Porte : lames sur un rail vertical, un quart de cercle, puis un rail horizontal sous le plafond qui s'arrête avant la
  première poutre ; barre basse foncée ; deux pastilles de fin de course, « fermeture » en bas du rail vertical,
  « ouverture » au bout du rail horizontal (vert = contact fermé, rouge = ouvert, gris = inconnu ; clignote comme sur
  la façade si la position les contredit plus de 6 s).
- Plateformes : axe (tube) et moteur tubulaire sous la dalle, deux sangles, plateau OSB et cadre, tampons noirs,
  cartons posés ; rangées entre les poutres, plateau contre le plafond ; au plus bas, dessous du cadre à 10 cm du sol.
  Zone hachurée orange sous la plateforme pendant tout mouvement, flèche du sens.
- Carré LED (60 cm) sous la plateforme 1 ; allumé : cône de lumière jusqu'au sol.
- Décor fixe d'après les photos : mur de parpaings, dalle, deux poutres, colonnes de tiroirs, vélo Lapierre Sensium 500
  accroché au mur, Kawasaki Z900 (cotes constructeur), armoires vitrées, grue d'atelier, meuble à tiroirs, panneau
  d'outils, établi, fenêtre du fond, barre d'échelle « 1 m ».

### 5.2 Les cotes, dans le persist du P4

Les cotes sont des réglages, pour que l'utilisateur corrige ses mesures sans recompiler (envoi du FS seul). Nouvelle clé
`drivers.voletRoulants.facade.interieur` du P4 (et entrée dans `outils_docs/schemas/modele_persist.json`) :

| Clé | Valeur | Origine |
|---|---|---|
| `activation` | `"ON"` | absent ou `"OFF"` : ni bascule ni fichier chargé |
| `longueur`, `hauteur` | 10, 2.30 (m) | données par l'utilisateur |
| `porte` | `{"hauteur": 2.0, "finRail": 2.2}` (m) | **estimées**, à mesurer |
| `poutres` | `[[2.30, 2.50], [5.00, 5.20]]` (m depuis le mur de la porte), retombée 0.25 | **estimées**, à mesurer |
| `plateformes` | deux entrées `{"x0": 2.60, "x1": 4.90}`, `{"x0": 5.30, "x1": 7.60}`, `"bas": 0.10` | longueur 2,3 m et bas donnés ; positions **estimées** |
| `plateformes[n].tempsMontee`, `tempsDescente` | s, recopiées du persist de l'esclave | vitesse de la poursuite du dessin (le P4 n'a pas les Shutters) |
| `led`, sources des plateformes | voir § 7 | étape 3 |

La porte, la caméra, le projecteur et les fins de course gardent leurs clés actuelles (`facade.camera`, `facade.lampe`,
`facade.finsDeCourse` du VR1) : rien à dupliquer.

### 5.3 Les données et les clics

- Porte : même source que la façade (curseur `s27<n>` du VR1, poursuite à la vitesse du volet par
  `volets.js::poursuit`) ; fins de course et caméra, projecteur : réponse actuelle de `GET /volets?f=capteurs`.
- Plateformes et LED : nouvelles entrées dans la même réponse (§ 7), lues au même rythme (`WebRefresh`), sans requête
  de plus. Le dessin rejoint la dernière position lue à la vitesse de la plateforme, sans jamais la dépasser (même règle
  que `poursuit`).
- Clics : les actions existantes `camera` et `lampe` de `POST /volets` ; la porte, comme sur la façade (action `volet`,
  `vrPages::commandeVolet` ouvre ou ferme selon la position pour le type `garage`) ; nouvelles actions `led` et `plateforme` (`n`, `ordre` = `monte`,
  `descend` ou `arret`), avec le même contrôle d'accès (`webserver.check_privileged_access`) et une réponse
  `{"ok": ..., "message": ...}`.
- Confirmation : texte qui nomme ce qui va bouger ; pour une plateforme, « Vérifiez que rien ni personne n'est sous la
  plateforme ». Arrêt sans confirmation. Esclave muet : tout ordre de mouvement est refusé. Position inconnue (§ 6.4) : la
  descente est refusée, la montée reste permise car c'est elle qui recale la position (confirmation qui le dit).
  L'arrêt n'est jamais refusé (il part même esclave réputé muet).
- Bascule : bouton du même style que Auto / Jour / Nuit, retenu par le navigateur (`localStorage`), Extérieur par défaut.

## 6. La carte des plateformes (esclave)

### 6.1 Identité et matériel

- Carte : Waveshare ESP32-S3-ETH-8DI-8RO, variante RS485 (pas la « -C », qui a du CAN). Relais derrière un TCA9554
  (I2C 0x20, SDA 42, SCL 41), 1 NO + 1 NC chacun ; entrées optocouplées DI1 à DI5 sur GPIO 4 à 8 ; RS485 RX 18, TX 17 ;
  alimentation 7 à 36 V DC.
- Modèle de configuration le plus proche : `data/rdc/tasmota32s3-grenier` (env `tasmota32s3-rdc-grenier`) : même carte,
  Shutters en mode 1, relais `"virtuel": "I2C_TCA9554"` de type 224, `tca9554.dat`, boutons sur DI (type 32).
- Nommage (convention du garage) : dossier `data/garage/tasmota32s3-plateformes-garage-modbus`, env
  `tasmota32s3-garage-plateformes-garage-modbus`, define `FIRMWARE_ESP32S3_PLATEFORMES_GARAGE_MODBUS`.
- ModBus : id 5 (pris : 0 P4, 1 carte 16 relais, 2 cuve, 3 rideau, 4 portail) ; `drivers.ModBus.id`,
  `serveur.udp.id` et `serveur.rangeExtender.id` égaux à 5 (`incoherenceId`) ; client du point d'accès du P4 ; page web
  joignable par le P4 au port 8084 (`rangeExtenderFonctions::redirige`, `RgxPort tcp 8084 <ip> 80`).
- Solidification : comme les autres esclaves du garage (`socle`, `modbus`, `historique`, `leds`), plus
  `vrFonctions` et `controleVoletRoulants`, à retirer de la liste d'exclusion de cet env ; liste `volets_pages` envoyée
  (page de réglage des durées). Module propre à la carte `controlePlateformes.be` dans le dossier de l'env (modèle
  `controlePortail.be`), globale déclarée par `var` (leçon du 2026-11-29).

### 6.2 Affectation des sorties et entrées

| Sortie / entrée | Rôle |
|---|---|
| Relais 1, 2 | Plateforme 1 : montée, descente (VR1, `relais1` 1) |
| Relais 3, 4 | Plateforme 2 : montée, descente (VR2, `relais1` 3) |
| Relais 5 | Carré LED de la plateforme 1 |
| Relais 6 à 8 | libres |
| DI1, DI2 | Boutons muraux plateforme 1 : monter, descendre |
| DI3, DI4 | Boutons muraux plateforme 2 : monter, descendre |
| DI5 et au-delà | libres (fins de course éventuelles plus tard) |

Boutons : quatre poussoirs neufs à contact momentané, basse tension (12 ou 24 V pris sur l'alimentation de la carte),
câblés sur DI1 à DI4. L'inverseur mural 230 V qui commande aujourd'hui la plateforme 1 est retiré avant de raccorder le
moteur à la carte : rien ne reste en parallèle des relais (cela contournerait l'interverrouillage et fausserait la
position estimée).

### 6.3 Les Shutters

- Bloc `drivers.voletRoulants` du persist : `mode` 1 ; VR1 et VR2 avec `relais1` 1 et 3 ; `vrFonctions.be` envoie alors
  `Interlock 1,2 3,4` puis `Interlock ON` en une commande (`vrFonctions::configVRByJson`).
- Boutons : `boutons.bouton2` (`up`) et `bouton3` (`down`) de chaque VR, ids des DI ; `ShutterButton<id>` par
  `vrFonctions::configBoutons`. Un appui pendant la course l'arrête (comportement natif à confirmer sur la carte).
- Durées `tempsMontee`, `tempsDescente` : à mesurer (course d'environ 2 m), par la page « Réglage des volets » de la
  carte (`/volets`, joignable par le port 8084 du P4), puis recopiées dans le persist du dépôt.
- `inverse` : à régler pour que 100 % = plateforme rangée en haut (le défaut du driver vaut 1).
- Sécurité des deux sens : interverrouillage logiciel (`Interlock`) seulement. Le câblage de la descente par le contact
  NC du relais de montée a été proposé et non retenu par l'utilisateur (2026-11-29). L'essai au banc puis sur carte
  (§ 8) vérifie que les deux relais d'un moteur ne sont jamais fermés ensemble, y compris lors d'un changement de sens et
  d'un appui simultané sur les deux poussoirs.

### 6.4 Ce que la carte publie et exécute (`controlePlateformes.be`)

- **Positions** : deux valeurs analogiques (type 4704, ids 1 et 2), une par plateforme, codées `position + 1000 × sens`
  (sens 0 arrêtée, 1 montée, 2 descente ; position 0 à 100). Modèle : `debitsFonctions::publieModbus` (écrire `value`,
  `noteMesure`, puis `pousseEtat`). Une valeur par push (registre = `StartAddress`, pas besoin de `lectureGroupee`).
  Rythme : à chaque changement, au plus une fois par seconde pendant la course ; sinon toutes les 10 s pour rester
  « fraîche » (`declareMesure`). Source : les événements de position du Shutter (règle Berry sur `Shutter<n>#Position`
  ou lecture de `ShutterPosition<n>`), au choix du constructeur.
- **Position inconnue après une coupure en course** : la carte note « en mouvement » au départ d'une course et l'efface à
  l'arrêt, dans une mémoire qui survit à une coupure de courant (une écriture par course au plus). Si elle démarre avec ce
  repère présent, elle publie la plateforme « inconnue » (sentinelle `0x7FFFFFFF`) jusqu'à une montée complète en butée
  (position 100 atteinte par le Shutter), puis efface le repère. Après un redémarrage normal, la position enregistrée par
  Tasmota reste valide.
- **Ordres reçus** : voir § 7.2.

## 7. La liaison ModBus

### 7.1 Côté P4 : la fiche et les entrées recopiées

- Fiche `drivers.ModBus.environnement.TasmotaSlaveModBus.TasmotaSlaveModBus4` =
  `{"activation": "ON", "name": "Plateformes Garage ModBus", "id": 5}`.
- `modules.garage.environnement.analogiques` : deux entrées `{"type": 4704, "virtuel": "ModBus_TasmotaSlaveModBus4",
  "idModBus": 1 | 2, "value": 0}` (positions codées). Ne pas utiliser la famille `capteurs` : elle est lue mais jamais
  rangée (`modBus_TasmotaSlaveModBus.be::recupereReponseModBus`).
- `modules.garage.environnement.relais` : une entrée pour la LED (`type` 224, `virtuel` `ModBus_TasmotaSlaveModBus4`,
  `idModBus` 5), relais 27 du P4 (26 utilisés sur 32). La LED n'est commandée que par le P4 : recopier son relais ne pose
  pas le problème des moteurs.
- Lecture par le P4 : `value`, `etatConstate` (`valide`, `defaillant`, `inconnu`) et `constateA` de chaque analogique ;
  lecteur modèle `ecranDebitsFonctions::valeur`. Relevé périodique `releveEsclaves` (30 s) plus les push.

### 7.2 Les ordres de volet

Les relais des moteurs ne sont pas recopiés sur le P4 : l'esclave coupe lui-même son relais en fin de course, alors
que le P4 garde l'état commandé (`etat`) ; un nouvel ordre dans le même sens ne partirait pas. Les ordres sont des ordres
de volet, portés par un nouveau registre sur le modèle du registre 1376 du ruban WS2812 (PROTOCOLE_MODBUS § 9,
« Ruban WS2812 d'un esclave ») :

- écriture 0x06 du P4 à l'adresse `base + n − 1` (n = plateforme), valeur 1 = monter, 2 = descendre, 0 = arrêter ;
  base à choisir parmi les adresses libres (prises : 32, 160, 224, 256, 352, 1216, 1312, 1376, 4704) ;
- l'esclave exécute `ShutterOpen<n>`, `ShutterClose<n>` ou `ShutterStop<n>` dans un crochet de `controlePlateformes.be`,
  appelé depuis `modbusFonctions::executeCmdModbus` par une seule ligne de renvoi : ce module partagé est solidifié sur
  tous les envs ModBus, dont l'ESP32 sans PSRAM du portail, il ne doit pas grossir ; une valeur ou un `n` inconnu est
  refusé et journalisé en `erreur` ;
- départ par la file du maître (`envoiMsgModbus`, accusé `termineEnVol`), sur la voie de commandes de la fiche discovery
  de l'esclave (`voieCommandes` = `UDP`, § 7.4) ;
- aucun renvoi automatique d'un ordre de mouvement : la règle « commande différente du constaté : renvoi » de
  PROTOCOLE_MODBUS § 9 vise les états ; rejouer un « monter » après un arrêt au bouton mural ferait repartir la plateforme ;
  un délai dépassé est journalisé en `erreur` et affiché, sans nouvel essai ;
- l'arrêt ne doit pas attendre derrière une file bloquée par un esclave muet : le constructeur évalue de le passer en
  tête de la file du maître sans changer les trames existantes (témoins de `banc_test_modbus.be`) ;
- documenté dans `PROTOCOLE_MODBUS.md` et décodé par le sniffeur (`decodeur_modbus.py`).

### 7.3 Ce que renvoie `GET /volets?f=capteurs` (ajouts)

`"led": "ON" | "OFF"` et `"plateformes": [{"p": 0..100 | null, "sens": 0 | 1 | 2, "etat": "valide" | "inconnu"}, ...]`.
`p` vaut `null` et `etat` `inconnu` si l'analogique n'est pas `valide` (sentinelle comprise) ou si `constateA` a plus de 3 périodes de relevé
(clause « jamais faux en silence », PROTOCOLE_MODBUS § 9). Sans source déclarée (étape 1), les plateformes sont dessinées
grisées « non raccordées ». La plateforme 2 n'existe pas encore : sa source reste non déclarée jusqu'à sa pose, elle est
grisée sur la page et essayée au banc seulement.

### 7.4 Le plafond de clients du point d'accès du P4

`xdrv_58_range_extender.ino` appelle `WiFi.softAP(ssid, mdp)` sans maximum : le défaut d'Arduino est 4 clients
(`WiFiAP.h`, `max_connection = 4`). Cuve, rideau et portail en prennent 3 ; la carte des plateformes serait la 4e.
Décision de l'utilisateur : relever ce plafond.

- Changement minimal dans le fichier amont : passer un maximum à `WiFi.softAP`, tiré d'un define (par exemple
  `RGX_MAX_CLIENTS`) dont la valeur par défaut reste 4 (comportement amont inchangé), réglé plus haut pour le P4 dans
  `tasmota/user_config_override.h`.
- **Essai préalable (étape 0)** : le Wi-Fi du P4 passe par le coprocesseur C6, bloqué en 2.6.6 (mise à jour OTA
  impossible). Régler le maximum à 5 ou plus, connecter une cinquième station (un téléphone suffit) en plus des trois
  esclaves et vérifier qu'elle entre. Si le C6 ignore ce maximum, la décision revient à l'utilisateur (repli proposé et
  refusé jusqu'ici : l'Ethernet de la carte).
- Le noter dans `outils_docs/reference_berry/MODIFICATIONS_FIRMWARE.md` (piège de synchro du fork).
- Même fichier que le plan `tasks/plans/rgx-ethernet-uplink.md` (contribution amont en préparation) : se coordonner
  avec ce plan avant de toucher le fichier. Proposer le changement en amont reste une proposition à faire à
  l'utilisateur, jamais seul (skill `poste-message-github`).
- Voie des ordres de la nouvelle carte : `UDP`, comme les autres esclaves du garage.

## 8. Bancs et preuves

- Dessin : fonctions pures du nouveau fichier ajoutées à `node outils_docs/scripts_python/outils_pc/test_volets.mjs`
  (position sur le rail, décodage `position + 1000 × sens`, poursuite sans dépassement, refus si inconnu) ; scénario
  « intérieur » dans `test_volets_chrome.py` (bascule, clics, confirmations, plateforme grisée), avec un témoin qui doit
  échouer.
- `vrPages.be` : banc des routes (`f=capteurs`, actions `led` et `plateforme`, refus sans accès privilégié), modèle
  `banc_rideau_facade.py`, avec mutants.
- ModBus : témoins de `banc_test_modbus.be` inchangés (trames existantes octet pour octet) ; nouveaux cas pour le registre
  d'ordre (valeurs 0, 1, 2, valeur inconnue, `n` inconnu).
- Esclave : `banc_demarrage.py` sur le nouvel env ; banc de `controlePlateformes.be` (codage des positions, rythme des
  push, exécution des ordres) ; `verifie_manifeste.py --verifier`.
- RAM : bloc « TAILLE DU BINOME » à jour (`outils_docs/scripts_python/berry/mesure_binomes.py --verifier`) et budget
  par puce (`outils_pc/budget_ram_berry.py`), pour le P4, la nouvelle carte et les envs qui embarquent `modbusFonctions`.
- Documents : `PROTOCOLE_MODBUS.md` (registre d'ordre), `VOLETS_FACADE.md` (vue intérieure, clés `facade.interieur`),
  `MODIFICATIONS_FIRMWARE.md` (plafond de clients), une ligne dans `outils_docs/INDEX.md`, entrée datée au journal de
  `CONSIGNES_VISUELS.md`.
- Avant commit : `verificateur-solidification`, `relecteur-berry`, `relecteur-pages-web`, `controleur-secrets`.
- Sur carte, avec l'utilisateur et son accord : interverrouillage (les deux relais jamais ensemble), boutons muraux,
  arrêt par clic, esclave débranché (plateformes grisées), durées mesurées.

## 9. Questions ouvertes et part du constructeur

Reste à mesurer par l'utilisateur (réglages du persist, sans recompiler) : position des deux poutres, hauteur de
l'ouverture de la porte, fin du rail.

Laissé au constructeur :

- mémoire du repère « en mouvement » (§ 6.4) et valeur du plafond de clients (§ 7.4), dans les bornes données ;
- nom du nouveau fichier JS et mécanisme d'envoi au seul P4 (liste du cenv ou dossier de l'env) ;
- base d'adresse du registre d'ordre (adresse libre, documentée) ;
- source de la position sur l'esclave (règle ou lecture) et rythme exact des push dans les bornes du § 6.4 ;
- découpage en étapes du plan, dans l'ordre du § 4.
