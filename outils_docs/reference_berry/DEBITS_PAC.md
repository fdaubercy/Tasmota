# Débits de la nourrice de chauffage

Tiré de `outils_docs/README.md` le 2026-11-23 (plan `binomes-berry`, A20). Aiguillage : `outils_docs/INDEX.md`.

## Les débits de la nourrice de chauffage (carte Serveur Débits PAC)

Carte ESP32-S3 `tasmota32s3-bureau-serveur-debits-pac` (dossier `data/bureau/tasmota32s3-serveur-debits-pac/`), à la
nourrice de la PAC : elle mesure le débit des **6 départs de radiateur** par leurs débitmètres à impulsions (YF-B2,
K = 11 Hz par L/min) et les publie sur sa page web, dans son JSON SENSOR et par ModBus. L'écran est sur une seconde
carte, la carte d'affichage (ci-dessous). Plan `tasks/plans/debits-pac-deux-cartes.md` (fusion, le 2026-11-28, de `debitmetres-chauffage` et `debits-deux-cartes`, clos),
analyse `outils_docs/historique/ANALYSE_DEBITMETRES_CHAUFFAGE_2026-11-08.md`. **Pas encore essayées sur des cartes réelles** (2026-11-11).

**Deux cartes depuis le 2026-11-09** : l'acquisition compte et calcule, la carte d'affichage montre les débits sur son écran.

- **Acquisition** `tasmota32s3-bureau-serveur-debits-pac` : carte Waveshare ESP32-S3-ETH-8DI-8RO (depuis le 2026-11-29 :
  entrées optocouplées DI1 à DI6 = GPIO4 à 9, RS485 isolé RX GPIO18 / TX GPIO17, I2C SDA 42 / SCL 41, LED WS2812 GPIO38
  en voyant d'état ; Ethernet et relais non utilisés). Esclave ModBus id 1, Range Extender id 1, derrière le point
  d'accès de l'affichage (`ECRAN-DEBITS-PAC-GATEWAY`), sans écran (`drivers.ecran` OFF). Elle sert les 6 débits et un
  mot d'états aux registres 4704 à 4710 (`modules.debits.modbus` ON) et les pousse en UDP à chaque fin de fenêtre. Sa
  page et sa page d'équilibrage se joignent depuis le Wi-Fi maison par le relais de l'affichage :
  `http://<ip>:8080/` et `http://<ip>:8080/equilibrage`.
- **Réseau de l'acquisition** (`debitsWifi.be`, plan A5b) : `serveur.wifi.selectSignalFort` OFF (MAISON passait devant le
  point d'accès du 7B), `WifiConfig 5` et `SetOption57 0` envoyés à la carte (hors persist). Sur MAISON, elle demande au 7B
  toutes les 10 min si son point d'accès est actif (`RgxState`) et y revient (`Ap 1`) ; sans Wi-Fi 10 min d'affilée, elle
  passe sur l'autre réseau. Chaque bascule la redémarre. Après une bascule, le port 8080 reste muet tant que la page
  `http://<ip du 7B>/discovery` n'a pas été ouverte une fois (elle repose la redirection) ou que le 7B n'a pas redémarré.
  Banc `berry/banc_debits_wifi.py`.
- **Affichage** `tasmota32s3-bureau-ecran-debits-pac` (dossier `data/bureau/tasmota32s3-ecran-debits-pac/`, IP
  <ip>, topic `chauffage/pac/ecran`) : module Waveshare ESP32-S3-Touch-LCD-7B (écran 7″ 1024 × 600, tactile
  GT911, RS485 intégré), maître ModBus et Range Extender id 0 (`ecranDebitsFonctions.be`, `controleEcranDebits.be`). Il
  relit les 7 valeurs en une requête toutes les 10 s par RS485 (RX GPIO16, TX GPIO15, 19 200 bauds) et reçoit le push.
  Une voie sans nouvelles depuis 2 durées de relevé est affichée « inconnu ». Brochage, expandeur d'E/S, `display.ini` et choix
  HASPmota ou LVGL : fiche `WAVESHARE_ESP32-S3-Touch-LCD-7B.md` du dossier de la carte dans
  `outils_docs/Schémas de branchement - Attribution des PINS des modules/bureau/` (plan `debits-pac-deux-cartes`, A4, en cours).
  Interface de l'écran choisie à la compilation : `custom_interface_ecran = haspmota` (ou `lvgl`) dans la section de
  l'env de `platformio_tasmota_cenv.ini`. Les fichiers de chaque interface sont listés sous `custom_interface_ecran_<nom>`,
  et seuls ceux de l'interface choisie partent sur le LittleFS. Le build l'annonce par une ligne
  « Interface d'ecran : … ; exclus : … » et s'arrête sur une valeur inconnue.
- **Réglages de l'affichage** : `ReglageEcranDebits fenetre <s>` (« Relevé des débits », 2 à 60 s : durée de mesure de
  l'acquisition, que le 7B lui demande par HTTP), `ReglageEcranDebits veille <min>`, `luminosite <%>`,
  `ReglageEcranDebits simulation [rampe|off]` (voir « Simulation » plus bas). La page Réglages de la dalle et la page
  d'accueil du 7B ont les mêmes boutons - / + pour le relevé, la veille et la luminosité (page : `?dbReg=<clé>:<valeur>`).
- **Durée de relevé** (A6i) : l'acquisition est seule à la connaître ; elle l'annonce dans les bits 16 à 21 du mot d'états
  (registre 4710). Le 7B s'en sert pour juger la fraîcheur des voies et l'affiche dans l'en-tête (« relevé il y a 4 s
  sur 10 s »). Un appui - / + l'affiche tout de suite et la demande à l'acquisition 1,5 s après le dernier appui
  (`ReglageDebits fenetre <s>`) ; sans confirmation par le mot d'états sous 30 s, l'écran revient à la durée annoncée.
- **Âge de la mesure** (A6j) : l'acquisition numérote ses mesures (0 à 63, bits 22 à 27 du mot d'états ; un push de réglage
  garde le numéro). Le 7B date une mesure à la réception du relevé qui change ce numéro : « relevé il y a xx s » (dalle et page
  d'accueil) monte jusqu'à la durée de relevé, alors que le 7B relit l'acquisition toutes les 10 s
  (`ecranDebitsAcquisition::ecranDebitsAcquisition_ageMesure`). La pastille et l'état « inconnu » restent jugés sur le dernier
  relevé. Acquisition d'avant (bits à 0) ou 7B qui vient de démarrer : âge du dernier relevé, comme avant, jusqu'au premier
  changement de numéro vu.
  `modules.ecranDebits.fenetre` n'est plus qu'un secours pour une acquisition qui n'annonce rien. Module
  `ecranDebitsAcquisition.be` (relais HTTP commun avec la simulation).
- **Réglages ModBus** : `ReglageModbus PeriodeReleve <s>` sur l'affichage (5 à 300 s, 10 posé ; exacte si elle divise
  60 ; prise en compte au redémarrage) ; `ReglageModbus LectureGroupee ON` sur l'acquisition. Détail du protocole :
  `PROTOCOLE_MODBUS.md` § « Lecture groupée et push multi-valeurs ».
- **Déploiement** : flasher l'acquisition AVANT l'affichage.
- **Sniffeur** sur le bus des débits : `sniffeur_modbus.py --persist affichage`.

**Où changer les noms des voies.**
- Affichage : `data/bureau/tasmota32s3-ecran-debits-pac/_persist.json`, `modules.ecranDebits.environnement.analogiques`,
  `analogique1` à `analogique6`, champ `nom` (« Débit 1 » à « Débit 6 » aujourd'hui), relu par `ecranDebitsFonctions.be`
  à chaque rafraîchissement. Libellés affichés avant le premier rafraîchissement : `pages.jsonl` du même dossier.
- Acquisition : `data/bureau/tasmota32s3-serveur-debits-pac/_persist.json`, `modules.debits.environnement.debitmetres`
  (voies 1-2) et `compteurs` (voies 3-6), champ `nom` : JSON SENSOR, historique, page d'équilibrage. Les `nom` de
  `analogique1` à `analogique7` du même module sont les libellés des registres servis au maître.
- Sur une carte en service : modifier le persist, l'envoyer (page Build, onglet Fichiers), puis `Restart 1`.

**L'acquisition en détail :**

- **Voies** : voies 1-2 = `FlowRateMeter` de Tasmota (GPIO4, GPIO5 ; groupe `debitmetres` du persist, entrées
  `debitmetre1-2`) ; voies 3-6 = compteurs `Counter1-4` (GPIO6 à 9 ; groupe `compteurs`), débit calculé en Berry
  sur une fenêtre glissante (10 s par défaut). Nom et K de chaque voie dans son entrée du persist (`nom`, `k`).
- **Sorties** : bloc `DEBITS` du JSON SENSOR (`D1` à `D6` et `Total` en L/min, `Imprecis` = voies entre 0 et 1 L/min, sous
  la plage du YF-B2 (1 à 25 L/min), en orange sur l'écran ; `Muets`) ; page d'accueil en vue A (une ligne par départ avec
  pastille d'état, débit, barre et part, puis total et âge de la mesure), rendue par `debitsVue.be`, copié à l'identique
  sur l'écran 7B (banc `banc_debits_vue.py`) ; lignes natives masquées par le persist : `diverses.affichageTempESP32` et
  `modules.debits.environnement.debitmetres.affichageWebSensor` à `OFF` (`WebSensor96`, absente = affichées) ; écran : page 1 = 6 barres, débit
  et part du total, page 2 = K de chaque voie (bouton « Détails »). Description de l'écran : `pages.jsonl` de la carte,
  lancée par `ecranHaspmota::ecranHaspmota_demarre` : HASPmota démarre sur `pagesAmorce.jsonl` (page vide), puis lit
  `/json/pages.jsonl` ligne à ligne, avec `tasmota.yield()` et `tasmota.delay(0)` toutes les 20 lignes (sinon la limite
  Berry de 4 s ou le chien de garde de 5 s relancent la carte au démarrage).
- **Capteur muet** : une voie à 0 L/min pendant 10 min (`modules.debits.muet`, en min) est signalée « muet » en rouge sur
  l'écran, « capteur muet ? » sur la page, et par `CAPTEUR_MUET_ERREUR` au journal (au passage seulement). Un départ
  fermé plus de 10 min est donc signalé lui aussi.
- **Simulation** (essais sans eau) : `ReglageDebits simulation <voie|tous> <profil>`, profil = un débit en L/min (25 au
  plus), `rampe` (dent de scie de 0 à 12 L/min, +1 par fenêtre, voies décalées de 2), `arret`, `muet` (muet d'emblée),
  `absent` (voie sans mesure) ou `off`. Les entrées brutes sont remplacées, le calcul reste le vrai. Rien n'est gardé :
  un redémarrage arrête la simulation. Pendant qu'elle dure : bit 13 du mot d'états ModBus, bandeau orange « SIMULATION »
  (éprouvette) en tête de la page et de l'écran, `D1` à `D6` et `Total` à `null` dans le JSON SENSOR avec
  `"Simulation":true` (historique et Pi épargnés), « (simulation) » dans `CAPTEUR_MUET_ERREUR`. Bouton « Simuler les
  débits » sous la vue A (rampe sur les 6 voies, puis off). Sur l'écran 7B : `ReglageEcranDebits simulation [rampe|off]`
  (sans argument, l'inverse de l'état lu) ou le bouton de la page Réglages, relayés par HTTP à l'IP de l'acquisition
  apprise par ModBus. Le SENSOR du 7B omet alors les entrées `ANALOG` de l'acquisition (crochet
  `global.modbusEsclaveFictif` posé par `controleEcranDebits`, lu par `modBus_TasmotaSlaveModBus` dans `json_append`) :
  l'historique du Pi, qui range tout `tele/#`, ne les enregistre pas. Modules `debitsSimulation.be` (acquisition) et
  `ecranDebitsSimulation.be` (7B) ; bancs `banc_debits_simulation.py`, `banc_ecran_debits.py` et `banc_test_modbus.py`.
- **Mesure rapide** (équilibrage des nourrices, A6b) : `ReglageDebits equilibrage on` relève les débits toutes les
  `fenetreEquilibrage` s (défaut 2, réglable par `ReglageDebits equilibrage fenetre <2 à 60>`) au lieu de la fenêtre
  normale, puis revient seule à la fenêtre normale après `dureeEquilibrage` min (défaut 30, `ReglageDebits equilibrage
  duree <1 à 240>`, pris au lancement suivant) ; `off` l'arrête à la main, `on` pendant le mode relance la durée. Les deux
  réglages sont gardés au persist, le mode jamais (un redémarrage repart en fenêtre normale). Pendant le mode : bit 14 du
  mot d'états ModBus, durée annoncée au 7B (bits 16 à 21) = la fenêtre rapide, fraîcheur ModBus à 2 fenêtres rapides ;
  push du mot d'états dès le changement de mode. État et minutes restantes dans la réponse de `ReglageDebits`
  (`equilibrage`), rien dans le JSON SENSOR. Fenêtre courte = moins précise à petit débit sur les voies 3-6 (±2,3 % à
  2 L/min en 2 s contre ±0,5 % en 10 s). Module `debitsEquilibrage.be` ; banc `banc_debits_equilibrage.py`. S'il manque sur
  le FS (`debitsFonctions.be` envoyé seul par la page Build), la mesure et le push continuent sans mesure rapide, avec une
  ligne `DEBITS_ERREUR:` (`debitsFonctions::equilibrage`). L'aide de `ReglageDebits` est dans `debitsAide.be`. Sur l'écran
  7B : `ReglageEcranDebits equilibrage [on|off]` (sans argument, l'inverse de l'état lu), bouton « Lancer / Arrêter la
  mesure rapide » en 6e ligne de la page Réglages de la dalle (lignes resserrées au pas de 88 px), sous la vue A de la
  page d'accueil (`?dbEq=on|off`) et dans la barre du haut du mémo `/equilibrage` (`POST action=rapide`, `v` = `on` ou
  `off` ; en simulation, `on` refusé et `off` accepté) ; ordre relayé par HTTP à l'acquisition comme la simulation, bouton bleu tant que le bit 14
  est lu, libellé « Mesure rapide demandée » entre l'ordre et sa confirmation par le bit 14 (abandonné après 30 s,
  ou dès que l'acquisition refuse l'ordre). Le 7B
  ne connaît pas les minutes restantes. Les liens `?dbEq`, `?dbSimu` et `?dbReg` de la page d'accueil ne sont suivis que si
  le Referer désigne le même hôte que la requête (`controleEcranDebits::memeSite`) : un lien d'un autre site ne les
  déclenche pas. `ecranDebitsAcquisition.be` ; bancs `banc_ecran_debits.py` et `banc_memo.py`.
- **Écran** : le code d'écran de `debitsFonctions.be` (pages, veille `modules.debits.veille`) ne sert plus depuis que
  l'écran est sur la carte d'affichage (`drivers.ecran` OFF sur l'acquisition). Veille de l'écran : `ReglageEcranDebits
  veille` sur l'affichage.
- **Réglages**, tous gardés au persist :

  | Commande | Effet |
  |---|---|
  | `ReglageDebits` | état : fenêtre, veille, voies (nom, K), débits, capteurs muets, durée de la dernière écriture de l'écran (`ecran_ms`) |
  | `ReglageDebits k <voie> <Hz par L/min>` | facteur K d'une voie (0,1 à 1000). Étalonnage : K corrigé = K × débit affiché ÷ débit réel |
  | `ReglageDebits nom <voie> <texte>` | nom du départ (24 caractères au plus), repris par l'écran et la page |
  | `ReglageDebits fenetre <s>` | durée de mesure, 2 à 60 s ; plus longue = plus précise aux petits débits |
  | `ReglageDebits veille <min>` | veille de l'écran, 0 à 120 min, appliquée sans redémarrer |
  | `ReglageDebits aide [sujet]` | aide de la commande |

- **Historique** : actif (relevé toutes les 5 min, 24 h affichées) ; courbes des 6 débits et du total sur `/graphiques`,
  libellés et groupes dans `graphiques.json` de la carte (libellés à refaire si un départ est renommé). Voir
  « Les graphiques des mesures ».
- **Essai de charge** (avant la pose) : un second ESP32 sous Tasmota standard envoie des impulsions sur les 6 entrées ;
  `python outils_docs/scripts_python/outils_pc/essai_charge_debits.py --generateur <ip> --carte <ip>` compte ce que la
  carte a reçu à chaque palier (écart < 0,5 % attendu) ; montage et câblage dans sa docstring (`--help`).
- **Étalonnage à la pose** (plan `debits-pac-deux-cartes`, A7, capteurs posés ; fiche préparée le 2026-12-11, mesures à
  venir). La pompe de l'EKHBRD règle sa vitesse pour tenir le ΔT `[A-02]` : son débit suit la demande. Chaque relevé
  note donc l'heure, le mode (chauffage ou eau chaude) et le ΔT aller-retour de la page 8 du 7B.
  1. **Avant la pose** : débit de la PAC, s'il est affiché. La notice d'installation de l'EKHBRD n'en parle pas : le
     chercher dans les menus de la commande ; sinon noter le ΔT seul.
  2. **K d'une voie, méthode du seau** : vider la voie dans un seau gradué (10 L au moins), chronométrer ; débit réel =
     litres ÷ minutes. K corrigé = K × débit affiché ÷ débit réel, puis `ReglageDebits k <voie> <K>` sur la console de
     l'acquisition (`http://192.168.0.51:8080/cs`, par la redirection du 7B) et relecture par `ReglageDebits`.
  3. **Après la pose**, mêmes conditions qu'en 1 : `Total` (somme des 6 voies, JSON SENSOR et page) contre le débit de la
     PAC. Écart commun aux 6 voies (même modèle de capteur) : K de chaque voie × `Total` ÷ débit de la PAC. Une voie seule
     à part : la reprendre par la méthode du seau.
  4. **Une semaine de marche** : aucun défaut de circulation `A6` sur la PAC (la notice ne chiffre pas de débit minimal).

  | Date, heure | Mode | ΔT (°C) | Débit PAC (L/min) | `Total` (L/min) | Écart (%) |
  |---|---|---|---|---|---|
  | avant la pose | | | | — | — |
  | après la pose | | | | | |

  | Voie | Nom | K avant | Débit affiché | Débit réel (seau) | K corrigé |
  |---|---|---|---|---|---|
  | 1 à 6 | | | | | |
- **Équilibrer la nourrice** : guide `outils_docs/chauffage/EQUILIBRAGE_CHAUFFAGE_NOURRICE.md`, et sa version animée pas
  à pas (estimateur des puissances, calculateur des débits cibles), `data/bureau/tasmota32s3-serveur-debits-pac/equilibrage.html` :
  servie par la carte (bouton « Équilibrage » de l'accueil, `/equilibrage`, débits lus sur la carte), ou ouverte seule
  sur un téléphone ou un PC (débits tapés à la main). Sur la carte, la page reçoit en plus le code
  `equilibrage_carte.js` du même dossier. Avec « Suivre en direct », le schéma animé montre les débits réels, colorés selon
  les cibles du calculateur. Le bouton « Garder les puissances sur la carte » enregistre l'estimateur et les puissances
  dans `/json/equilibrage.json` (hors persist, effacé par un envoi du FS en image : à réenregistrer). Un favori du téléphone
  vers `/equilibrage` fonctionne : sans Referer, la carte renvoie une page vide qui se recharge, et le contrôle d'accès
  habituel s'applique.
- **Mémo d'équilibrage guidé, servi par le 7B** (plan `debits-pac-deux-cartes`, A9 ; conception
  `docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md`) : `http://<IP du 7B>/equilibrage` (bouton
  « Équilibrage » de l'accueil du 7B). Deux pages portent le même nom : celle du 7B (port 80, le mémo) et l'ancienne
  page de l'acquisition, jointe par `http://<IP du 7B>:8080/equilibrage`. Le mémo suit 28 cases en 5 phases, calcule
  λ = (Q/ΣQ) / (P/ΣP) par départ et donne un conseil d'ouverture ou de fermeture en huitièmes de tour (règles R0 à R10).
  Sans débit retenu : « Pas de mesure » si le mot d'états n'est plus frais (acquisition muette), « Aucune circulation »
  s'il l'est (6 départs muets ou sous 1 L/min, circulateur arrêté).
  Modules du dossier du 7B : `memoCases.be` (textes des cases), `memoEquilibrage.be` (état, actions), `memoRegles.be`
  (estimateur, règles, modèle de la page et de la dalle), `memoPage.be` (route), `memo.html` et `memo.js` (rangés sous
  `/sd/html` et `/sd/js` au démarrage). État dans `/json/memoEquilibrage.json` du 7B, **hors persist** (exception datée du
  §3 bis de `SOLIDIFICATION_BERRY.md`) : un envoi du FS par la page Build ne vide jamais le FS, ce fichier survit ; ne
  jamais le supprimer à la main lors d'un ménage, ni son `.tmp` ni son `.illisible` (copie gardée d'un fichier
  illisible). Seul un flash de l'image par câble l'efface. Sur la dalle (A9c) : page 4 « Équilibrage » (cases de la
  phase affichée, étape agrandie avec Fait, conseil, minuteur, 6 tuiles avec la consigne courte de 3.3 à 3.6 et la position
  de la vanne ailleurs ; un avis sans geste s'écrit en petit sur 2 lignes), page 7 « Radiateurs » hors menu (bouton
  « Radiateurs » de la page 4, type par liste déroulante) ; tuiles du menu `Débits | Courbes | Réglages | Équilibrage |
  Système | QR code`, donc page Système en 5 (`modules.ecranSysteme.page` du persist) et QR code en 6. Dessinées par
  `ecranHaspmota::memo` (HASPmota seulement : la variante `ecranLvgl.be` régénérée garde ces deux pages figées). Bancs :
  `banc_memo.py` (moteur, page, témoins), `banc_dalle_memo.py` (pages 4 et 7, toucher par `tasmota.defer`, témoins) et
  `banc_ecran_debits.py` (appel de `memoRegles.suit` chaque seconde, menu).
- **Menu sandwich du 7B** (plan `tasks/plans/menu-sandwich-ecrans.md`, conception
  `docs/superpowers/specs/2026-12-02-menu-sandwich-design.md`) : l'icône en haut à gauche ouvre une grille de 6 tuiles,
  une par page (symbole de la police `mdi-menu.ttf`, nom, page courante en bleu) ; le menu se ferme au choix d'une page,
  par l'icône, par un toucher hors du panneau ou seul après 6 s sans toucher (trait de décompte au bas du panneau). Il
  remplace le pied de page depuis le 2026-12-04, l'en-tête commence à x 96, à droite de l'icône. Module commun `data/fs/ecranMenu.be`
  (`.bec` compilé au démarrage avant l'interface), appelé par `ecranHaspmota::demarre` et `::affiche` ; objets 201 à 236 de
  la page 0 construits par l'atelier des écrans (mode menu de la clé `navigation`). L'interface LVGL pur ne gère pas le
  menu : `ecranLvgl.be` n'est plus régénéré. Bancs : `banc_ecran_menu.py`, `banc_ecran_debits.py`.
- **Pression du circuit sur le 7B** (plan `debits-pac-deux-cartes`, A9e) : le Pi de la cave (flux Node-RED) publie toutes les
  5 min sur `cave/pression` (non retenu) `{"node2": {"capteur1": {"value": 0.72, "error": 0}}}` (47 octets), `value` étant la
  pression en bar. `cave/pression` est `cave/capteurs` réduit à ces deux champs (nœuds `a9e00001.c0ffee` et `a9e00002.c0ffee`
  du flux, branchés sur `b53b13ff.ab945`, ajoutés le 2026-12-05 ; retour arrière :
  `~/.node-red/flows_serveur-cave.json.avant-topic-pression-2026-12-05`). Deux raisons, vues sur la carte : `cave/capteurs`
  fait 2,8 Ko, au-delà du tampon MQTT des cartes (`MQTT_MAX_PACKET_SIZE` 2048), et le 7B coupait sa connexion MQTT à chaque
  message (reconnexion en console à l'heure de publication, `MqttCount` qui monte toutes les 5 min) ; et `timestamp_majCompteur`
  (ms, 13 chiffres) dépasse les entiers de 32 bits de Berry sur l'ESP32 : `json.load` rend `nil` pour tout le message (le banc,
  sur PC en 64 bits, ne le voit pas ; le test du nœud du Pi vérifie qu'aucun entier ne déborde). `node2.capteur1.error` : 0 normal ; 1, 2, 3 panne annoncée par le nœud MySensors
  (écart de plus de 2 bar entre deux mesures, déconnecté, pression nulle) ; 4 alarme de plage du Pi (sous 0,6 ou au-dessus de
  1,8 bar, capteur en état de marche), dont le 7B ne tient pas compte : il juge la valeur lui-même. Capteur muet (aucune
  mesure depuis 5 min, il en envoie une toutes les 10 à 20 s) : le Pi ne republie plus sa vieille valeur, il publie `value`
  null et `error` 2 (nœud `b53b13ff.ab945` « Set msg.payload capteurs_nodes » de l'onglet « Taches planifiées », modifié le
  2026-12-05 ; `capteurs_node2` n'est pas touché ; retour arrière : `~/.node-red/flows_serveur-cave.json.avant-pression-muette-2026-12-05`
  du Pi, puis `sudo systemctl restart nodered`) ; le 7B l'affiche « -,-- » en rouge « erreur capteur ». Le 7B
  s'abonne au démarrage (`pressionCircuit.be` du dossier du 7B, appelé par `controleEcranDebits.init`, logs sur la cible
  `ecranDebits`) ; l'acquisition n'est pas concernée. Affichage : 7e ligne de la page 1 de la dalle sous un trait (objets 70
  à 77 de `ecran.json`, barre de 0 à 1,8 bar pleine au-delà, repère fixe à 1 bar), ligne sous le Total de la page d'accueil
  (`ecranDebitsFonctions::lignesWeb`), pastille, prérequis et bulle de la case 1.3 du mémo web, ligne 1.3 de la dalle
  terminée par « · 0,66 bar (1 à 1,8) ». Couleurs : normale en bleu, sous 1 bar orange « basse », au-dessus de 1,8 bar
  orange « haute », `error` 1 à 3 rouge « erreur capteur », aucun message depuis 15 min (ou avant le premier) gris « -,-- »
  (la perte des messages est journalisée une fois en `erreur` par `pressionCircuit::suit`, appelé chaque seconde même sans
  écran, aussi quand aucun message n'arrive dans les 15 min du démarrage ; l'heure de réception est alors oubliée, pour qu'un
  silence de plus de 24,8 jours ne rende pas la vieille valeur fraîche). Réglages facultatifs, bloc
  `modules.ecranDebits` du persist : `"pression": {"topic", "min", "max", "peremption"}` (min et max en bar, péremption en
  min, à une décimale au plus : la ligne 1.3 de la dalle fait 300 px) ; valeur absente ou invalide = défaut (`cave/pression`,
  1, 1,8, 15). Le repère de la dalle reste à 1 bar sur 1,8. Un échec du module omet sa ligne sans casser la page, la dalle ni
  le mémo (une ligne `PRESSION_CIRCUIT_ERREUR:` par partie et par changement de message, le message oublié après un succès
  de la partie : `ecranDebitsFonctions::echecPression` et `retabliPression`).
  Bancs : `banc_pression_circuit.py` (module, largeur de la ligne 1.3 à la police de l'écran, témoins), plus un cas dans
  `banc_ecran_debits.py`, `banc_dalle_memo.py` et `banc_memo.py`.
- **T° de l'eau aller et retour de la PAC, choix des courbes** (plan `debits-pac-deux-cartes`, A9f, maquettes C1 et P1 de
  `outils_docs/ecran_debits_7B/`) : depuis le 2026-12-08 à 05:16, `cave/pression` porte aussi `node1.capteur0` (aller) et
  `node1.capteur1` (retour), sondes DS18B20 du Pi de la cave, `{"value": °C au dixième, "error"}` (129 octets) ; sonde sans
  mesure depuis 15 min : `value` null, `error` 2, marquée par le nœud `a9e00001.c0ffee` seulement (`cave/capteurs` inchangé).
  Lu par `pressionCircuit.recoit`, qui passe le message à `eauPac.be` (dossier du 7B ; un seul abonnement) ; sans `node1`
  (ancien flux), rien ne change. États : normal, erreur (`error` 1 à 3 ou `value` null, rouge « erreur sonde »), inconnu
  (aucun message depuis 15 min, gris « -,- » ; l'heure de réception est alors oubliée par le suivi de chaque seconde, comme
  pour la pression) ; `error` 4 (alarme de plage du Pi) ignoré. Affichage : page 8 de la dalle
  « T° eau PAC » (tuile du menu, symbole thermomètre `F050F` de `mdi-menu.ttf`) : aller, retour, pression en lignes à barre
  (0 à 60 °C ; pression comme la page 1), écart aller - retour, âge des mesures ; ligne « T° eau PAC aller / retour » sous la
  pression de la page d'accueil web. Page « Courbes » (page 2, `ecranCourbes.be`) : liste déroulante `p2b5` « Débits »
  (durée réglable, puce suivante) ou « Pressions et T° Eau PAC » (5 h : un point toutes les 5 min, 60 points, tenus par `eauPac`
  même quand la liste montre les débits) ; une case par série (`p2b11` à `p2b61`, coche = glyphe MDI `check` de
  `mdi-menu.ttf`) qui masque ou montre sa courbe (`hide_series`) ; °C sur l'axe de gauche (0 à 60), bar sur l'axe secondaire
  (0 à 2, étiquettes `p2b76` à `p2b84` visibles en liste PAC). Liste et cases reviennent à « Débits », tout coché, à chaque
  démarrage de l'interface. Bancs : `banc_eau_pac.py` (module, témoins), cas A9f de `banc_ecran_debits.py` (liste, cases,
  axes, page 8 ; témoins de `ecranCourbes.be`).
- **Durée de la courbe des débits** (plan `debits-pac-deux-cartes`, A9f, maquette B de `outils_docs/ecran_debits_7B/`) :
  `modules.ecranDebits.courbe` en minutes, 30 (défaut, aussi pour une valeur hors liste), 60, 120, 360 ou 720. Réglée par la
  ligne « Courbe des débits » de la page 3 de la dalle (2e ligne, boutons `p3b72` et `p3b74`, valeur `p3b73`), la même ligne
  de la page d'accueil web (`dbReg=courbe:<min>`) ou `ReglageEcranDebits courbe <min>`. 60 points ; un point = moyenne des
  débits lus chaque seconde depuis le point précédent (donc des relevés, pondérés par leur durée), le premier tout de suite ;
  changer la durée vide la courbe. Étiquettes du temps (`p2b72` à `p2b75`) suivant la durée. Tenu par `courbeDebits.be`
  (dossier du 7B, FS seul) : l'historique de `ecranFonctions` (pas fixe de 30 s, solidifié) ne sert plus qu'à l'écran de la
  cave. L'aide de `ReglageEcranDebits` : la liste résumée est dans `ecranDebitsFonctions.be` (lue à chaque commande avec argument), le détail d'un sujet dans `ecranDebitsAide.be`, importé seulement pour lui (comme `debitsAide.be` sur l'acquisition). Bancs : cas
  « courbe des débits » de `banc_ecran_debits.py`, témoins de `courbeDebits.be` et de l'aide.
- **Vérifier** : bancs hors carte `python outils_docs/scripts_python/berry/banc_debits.py` (calcul, JSON, écran, capteur
  muet, réglages, veille ; témoins) et `banc_demarrage.py --carte tasmota32s3-bureau-serveur-debits-pac` (code 0 = vert).

<hr></hr>
