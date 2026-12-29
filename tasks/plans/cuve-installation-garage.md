---
chantier: cuve-installation-garage
titre: Installer les capteurs de la cuve, module ESP32-S3 au garage
objectif: Mesurer le niveau et la température de la cuve enterrée avec l'ESP32-S3 posé au garage, relié au Pi du garage par Wi-Fi et MQTT
statut: actif
cree: 2026-12-29
maj: 2026-12-29
famille: modbus-reseau
parent: modbus-garage
liens: ruban-cuve, jauges-cuve, modbus-garage, voie-mqtt
---
# Installer les capteurs de la cuve, module ESP32-S3 au garage

## Contexte

Synthèse d'une conversation du 2026-12-29. Rien n'a encore été modifié dans le code, acheté ou câblé.

**Pour démarrer dans VS Code** : récupérer la branche qui porte ce fichier, ouvrir une conversation Claude Code dans le
dossier Tasmota et envoyer : « Suis le plan `tasks/plans/cuve-installation-garage.md`, commence par A0 ».
`/suivi suivre cuve-installation-garage` rattache la conversation au plan si la vue de droite ne le montre pas.

### Faits établis
- La cuve est enterrée sous 50 cm de terre, à 10 m du garage. Dimensions du persist : 340 x 180 cm, hauteur 110 cm.
- Sonde de niveau : voir « Sonde de niveau et étalonnage » ci-dessous.
- Ruban prévu : 131 LED (`nbLeds`). L'utilisateur parle d'un ruban 5 V ; la carte `carte_cuve` v0.3 est dessinée pour du WS2815 12 V.
- Le code existe déjà : `cuveFonctions.be`, `controleCuve.be`, page `/cuve`, historique, ruban AUTO/MANUEL.
- Le réseau du Pi du garage (type de partage, nom, réglages) est décrit dans le dépôt privé `serveurs-pi` : le lire avant A3
  et A4 (ses plans et ses scripts), ne rien en recopier ici, ce dépôt est public.
- Le MQTT de la carte vise déjà une adresse du réseau maison (`serveur.mqtt.hote` du persist) : à garder.
- État de départ à relever : carte cuve et P4 en ligne ou non, capteur câblé ou non.

### Sonde de niveau et étalonnage
Référence donnée par l'utilisateur (annonce AliExpress, boutique « QD Sensor Store », 48,53 €, relevée le 2026-12-29) :

| Caractéristique | Valeur de l'annonce |
|---|---|
| Désignation | capteur / transmetteur de niveau de liquide, sonde immergée inox, variante « 0-10V range 3M » |
| Alimentation | 12 à 28 V continu : le 24 V convient |
| Sortie de la variante | 0-10 V (l'annonce propose aussi 4-20 mA, 1-5 V et RS485) |
| Plage | 3 m d'eau, soit 33,3 mV/cm à la sortie de la sonde |
| Non indiqué | longueur du câble (« 3M » est la plage), précision, couleurs des fils, tube d'air |

- `conversion_mV_cm` s'applique à la tension **à l'entrée de l'ADS1115**, donc après le pont
  (`cuveFonctions.be`, calcul de `hauteurEau`). Avec le pont 24 kΩ / 10 kΩ (rapport 3,4), la valeur théorique est
  33,3 / 3,4 = **9,8**. Le 31 du persist correspond à une sonde branchée sans pont : il afficherait environ 35 cm pour 110.
- Cuve pleine (110 cm) : environ 3,67 V à la sonde et 1,08 V à l'entrée de l'ADS1115.

### Architecture retenue
- ESP32-S3 au garage, au sec. Seuls les câbles des sondes vont à la cuve : aucune électronique sous terre.
- Matériel (choix de l'utilisateur, 2026-12-29) : le DevKit ESP32-S3 actuel enfiché sur la carte à bornier **eletechsup DNS3485**
  (44 broches, 7-30 V, sortie 5 V d'au moins 0,5 A, boîtier rail DIN en option), un module ADS1115 et le pont 24 kΩ / 10 kΩ
  **soudé** sur une petite plaque à trous. Aucun circuit imprimé à faire fabriquer.
- La DNS3485 prend RX, TX et IO1 pour son RS485 : la cuve ne s'en sert pas. Elle reçoit le même 24 V que la sonde. Son 5 V
  n'alimente que l'ESP32, jamais le ruban ; ne pas brancher l'USB en même temps sans avoir vérifié que les deux 5 V sont séparés.
- L'ESP32 mesure, calcule et pilote le ruban ; le Pi archive, affiche et alerte. Échange en MQTT par le Wi-Fi du Pi.
- La carte garde son propre point d'accès (Range Extender) pour un accès direct, sans adresse 192.168.0.x sur le réseau maison.

### Câbles et affectation des fils

**Variante retenue : ESP32-S3 au garage.** Seules les sondes vont à la cuve, plus le 24 V du ruban s'il est là-bas.

| Câble | Usage | Longueur | Condition |
|---|---|---|---|
| Câble d'origine de la sonde de niveau | +24 V, 0 V, signal 0-10 V, sans raccord | 15 m, à préciser à la commande | toujours, s'il est assez long |
| Cat6 F/UTP d'extérieur, gaine PE, 23 AWG monobrin, 100 % cuivre | DS18B20 et paires de réserve | 15 m | toujours |
| U-1000 R2V 2 x 1,5 mm², étiqueté « 24 V continu » aux deux bouts | 24 V du ruban | 15 m | ruban près de la cuve |

Affectation du Cat6 (couleurs et broches T568B). Les paires orange et bleue restent en réserve si la sonde de niveau
arrive au garage par son propre câble :

| Paire | Broches | Fil de couleur | Fil blanc-couleur | Arrivée au garage |
|---|---|---|---|---|
| Orange | 2 et 1 | +24 V sonde | 0 V sonde | alimentation 24 V, par le fusible |
| Bleue | 4 et 5 | signal 0-10 V | 0 V mesure | pont 24 kΩ / 10 kΩ, puis A0 de l'ADS1115 |
| Verte | 6 et 3 | données DS18B20 | 0 V DS18B20 | GPIO18, rappel de 4,7 kΩ vers 3,3 V |
| Marron | 8 et 7 | +3,3 V DS18B20 | réserve | 3,3 V de l'ESP32 |

- Borniers et non RJ45. Tous les 0 V se rejoignent au garage ; écran à la terre côté garage seulement.
- Raccord éventuel : boîte étanche en haut du regard, jamais au milieu du tube. Gel d'étanchéité admis, sauf autour du tube
  d'air de la sonde, qui débouche par un évent étanche.
- Aucun câble 230 V dans le tube. À éviter : CCA (aluminium cuivré), cordons souples, câble téléphonique d'intérieur.

**Variante de repli : un seul câble Ethernet, ESP32-S3 près de la cuve** en boîtier étanche, hors de la cuve. Elle ne sert que si
aucun autre câble ne peut passer.

| Paire | Broches | Usage |
|---|---|---|
| Orange | 1 et 2, réunies | +24 V |
| Verte | 3 et 6, réunies | 0 V puissance |
| Bleue | 4 et 5 | RS485 A et B |
| Marron | 7 et 8, réunies | référence 0 V du RS485 |

Les paires bleue et marron suivent `PROTOCOLE_MODBUS.md` §8. Ce document interdit d'y faire passer le 12 V des bobines de
relais : ici il s'agit d'un 24 V continu filtré, protégé et limité à 1 A. Terminaison de 120 Ω aux deux extrémités du bus.

**Ce que peut porter ce câble Ethernet pour les 131 LED 5 V** (calcul, Cat5e cuivre 24 AWG, 10 m, 2 fils par pôle, abaisseur
à 90 %, limite de 1 A au total soit 0,5 A par fil) :

| Usage | Courant LED sous 5 V | Courant dans le câble en 24 V | Verdict |
|---|---|---|---|
| Couleur, luminosité moyenne | 2 A | 0,5 A | oui |
| Couleur vive | 4 A | 1 A | limite, ruban seul sur le câble |
| Blanc à 100 % | 7,9 A | 2 A | non : prendre le 2 x 1,5 mm² (environ 0,5 V de perte) |

Si l'ESP32 et la sonde partagent le câble, limiter le ruban à 3 A. Alimentation 24 V de 1,5 A, fusible 1,25 A temporisé, abaisseur
5 V 5 A près du ruban. Ne jamais envoyer le 5 V dans ce câble.

**Piège du 0 V partagé** : avec le ruban et la sonde sur le même 0 V et l'ESP32 au garage, 1 A dans le câble décale la mesure
d'environ 0,5 V, soit 15 cm d'eau à 33,3 mV/cm, et l'erreur suit la luminosité. Parades : câble séparé pour le ruban (retenu),
mesure faite près de la cuve, ou sonde 4-20 mA.

### Règles à respecter
- Ne pas proposer de modifier le point d'accès de la carte (192.168.4.1/24) : décision de l'utilisateur, voir `tasks/lessons.md`
  (2026-10-03 et 2026-10-17). La carte joint les services par leur adresse 192.168.0.x, jamais par 192.168.4.1, déjà prise
  par son propre point d'accès.
- Le point d'accès de la carte ne s'ouvre qu'après une première connexion Wi-Fi réussie
  (`xdrv_58_range_extender.ino::RgxUplinkUp`). Pi éteint au démarrage : passer par `reseau2`.
- Un seul maître par bus ModBus. Le Pi n'interroge pas le bus du P4.
- Mots de passe : marqueurs `@secret:PASS_*` dans le persist, valeurs dans `tasmota/user_config_secrets.h`, jamais dans ce fichier.
- Toute action sur un Pi suit le `CLAUDE.md` de `serveurs-pi` : un oui de l'utilisateur par action.
- 24 V continu TBTS uniquement vers la cuve. Aucun 230 V dans la gaine. Ne jamais entrer dans la cuve, même vide.

### Options écartées
| Option | Raison |
|---|---|
| ESP32 dans la cuve ou à côté | condensation, accès difficile, inutile à 10 m |
| 5 V ou PoE dans le câble | 5 V : trop de pertes ; PoE : 48 à 57 V, au-dessus des 30 V continus admis en zone immergée |
| Tout sur le Pi | code à refaire en Python, Pi exposé aux surtensions du câble enterré |
| KinCony B4M (70 $) | bon choix si le DevKit est abandonné : ADS1115, 1-Wire, 12-24 V ; isolation du RS485 non précisée |
| Waveshare ESP32-S3-RS485-WLED (23,99 $) | sortie ruban égale à la tension d'entrée, niveau lu sans ADS1115 donc moins précis |
| Module 0-25 V tout fait (30 kΩ / 7,5 kΩ) | l'utilisateur préfère souder le pont ; le code suppose le pont 24 kΩ / 10 kΩ |
| Module analogique vers RS485 | utile seulement près de la cuve ; la carte est esclave ModBus, il faudrait un second bus dont elle serait maître |
| DNDINS3 (même bornier sans alimentation ni RS485) | demanderait une alimentation 5 V à part pour l'ESP32 |
| WLED séparé | utile seulement si le ruban est près de la cuve ; sinon `ledsFonctions` le pilote déjà |

## A0 : Décisions de l'utilisateur
- [x] Décision : DevKit ESP32-S3 sur carte à bornier DNS3485, ADS1115 et pont à souder — preuve : message de l'utilisateur du 2026-12-29
- [ ] Décision : ruban au garage (recommandé) ou près de la cuve, et sa tension réelle lue sur le ruban (5 V ou 12 V)
- [ ] Décision : la carte cuve rejoint le Wi-Fi du Pi en changeant `reseau1` de son persist (recommandé), ou le Pi reprend le nom du réseau du P4
- [ ] Décision : avenir du P4 au garage (voir les plans de `serveurs-pi`)
- [ ] Confirmer que la cuve a un regard accessible, et si un fourreau existe déjà (pompe, aspiration)
- [x] Référence de la sonde de niveau donnée — preuve : capture de l'annonce du 2026-12-29, voir « Sonde de niveau et étalonnage »
- [ ] Confirmer la longueur du câble de la sonde, les couleurs de ses fils et la présence d'un tube d'air
- [ ] Confirmer que le DevKit a 2 x 22 broches et mesurer l'écart entre rangées : la DNS3485 accepte 25,4 ou 28 mm

## A1 : Achats
- [ ] Sonde de niveau avec 15 m de câble, si celle en place est trop courte (10 m de trajet, plus la descente et le garage)
- [ ] DS18B20 étanche, câble de 15 m ou rallonge
- [ ] Cat6 F/UTP d'extérieur, gaine PE, 23 AWG monobrin, 100 % cuivre (jamais CCA), 15 m
- [ ] Tube polyéthylène de 32 mm, ou 40 mm si le ruban est près de la cuve, avec grillage avertisseur et presse-étoupes
- [ ] Carte eletechsup DNS3485 avec boîtier rail DIN (carte seule relevée à 17,69 € : https://fr.aliexpress.com/item/1005013245854984.html ; pas trouvée sur Amazon.fr)
- [ ] Plaque à trous d'environ 5 x 7 cm et borniers à vis pour le pont
- [ ] ADS1115, résistances 24 kΩ et 10 kΩ à 1 %, 4,7 kΩ et 2,2 kΩ, condensateurs 100 nF
- [ ] Alimentation 24 V TBTS classe II pour la sonde et la DNS3485, avec un fusible sur le départ de la sonde
- [ ] Protections contre les surtensions (TVS) pour chaque fil venant de la cuve, choisies d'après la fiche de la sonde
- [ ] Alimentation du ruban, d'après A0. Au garage : 5 V 10 A pour 131 LED WS2812B, 74AHCT125 et 330 Ω (`CABLAGE_RUBAN_LED.md`)
- [ ] Si le ruban est près de la cuve : U-1000 R2V 2 x 1,5 mm² de 15 m, alimentation 24 V 60 W, fusible 3 A, abaisseur 5 V 10 A en boîtier étanche, WLED

## A2 : Essai sur table, avant de creuser
- [ ] Souder le pont sur la plaque à trous : 24 kΩ entre le signal de la sonde et A0, 10 kΩ et 100 nF entre A0 et GND
- [ ] Enficher le DevKit sur la DNS3485, sens de l'USB et repères des bornes vérifiés avant de mettre le 24 V
- [ ] Contrôler au multimètre la sortie 5 V de la DNS3485, puis le 3,3 V
- [ ] Câbler l'ADS1115 en 3,3 V (SDA GPIO9, SCL GPIO8), 0 V commun avec le 24 V
- [ ] Câbler le DS18B20 sur GPIO18 avec 4,7 kΩ vers 3,3 V
- [ ] Contrôler au multimètre, sonde débranchée de l'ADS1115 : jamais plus de 3 V après le pont pour 10 V à l'entrée
- [ ] Relever sur la carte : `I2CScan` montre 0x48, `Status 10` montre le DS18B20, `ReglageAna cablage` annonce A0 en 0-10 V
- [ ] Essai de la sonde dans un seau ou un tube à hauteurs mesurées : relever la tension à deux hauteurs au moins
- [ ] Remplacer `conversion_mV_cm` (31 aujourd'hui) dans le persist de la cuve par la valeur mesurée à l'entrée de l'ADS1115, attendue vers 9,8, puis relancer `banc_cuve.py` et `banc_cuve_page.py` (ce dernier vérifie 31 en dur : adapter ce contrôle)
- [ ] Essai de 24 h des deux sondes avec leurs câbles de pleine longueur, sans lecture perdue

## A3 : Raccorder la carte au Wi-Fi du Pi
- [ ] Vérifier qu'aucun build ne tourne, puis modifier `serveur.wifi.reseau1` du persist de la cuve avec un marqueur `@secret:PASS_*`
- [ ] Accord de l'utilisateur sur la publication du nom du réseau du Pi dans ce dépôt public ; sinon, renommer le réseau côté Pi
- [ ] Vérifier ce que devient `serveur.rangeExtender.ipMaitre` (adresse du P4) quand la carte ne passe plus par lui : UDP, ImAlive, boutons
- [ ] Contrôles avant commit : `controleur-secrets`, `banc_cuve.py`, `banc_cuve_page.py`
- [ ] Flash de la carte cuve par la page Build (:7700), persist du dépôt à jour
- [ ] Essai sur la carte : connexion au Pi, adresse reçue du Pi, messages `tele/jardin/cuve/SENSOR` reçus par le serveur MQTT
- [ ] Essai sur la carte : point d'accès direct joignable, page ouverte sur 192.168.4.1
- [ ] Essai sur la carte : Pi redémarré, la carte se reconnecte seule et la mesure continue pendant la coupure

## A4 : Accès à la page depuis la maison
- [ ] Accord de l'utilisateur, puis réglage côté Pi selon le dépôt `serveurs-pi` (rien à noter ici)
- [ ] Vérifier depuis le PC : page d'accueil, boutons et page `/cuve` répondent, après saisie des identifiants

## A5 : Passer les câbles jusqu'à la cuve
- [ ] Repérer les réseaux enterrés et faire la déclaration préalable aux travaux si elle s'applique
- [ ] Tracer le trajet au cordeau, courbes larges, hors passage de voitures (sinon 50 cm au moins sous gaine TPC)
- [ ] Enfiler les câbles et une ficelle de réserve dans le tube, à plat, en partant du côté cuve
- [ ] Ouvrir une fente à la bêche de 25 à 30 cm sur sol humide, poser le tube au fond, grillage avertisseur 10 cm au moins au-dessus
- [ ] Prendre des photos avec un mètre, puis refermer et arroser
- [ ] Entrer par la rehausse du regard, au-dessus du trop-plein, avec presse-étoupe ; ne pas percer la paroi
- [ ] Boucher l'extrémité du tube côté garage contre l'humidité

## A6 : Raccordement final au garage
- [ ] Poser les protections contre les surtensions à l'arrivée des câbles
- [ ] Raccorder les fils selon « Câbles et affectation des fils », étiqueter chaque paire aux deux bouts
- [ ] Contrôler au multimètre, avant de brancher la carte : continuité, polarité du 24 V, aucun 24 V sur les fils du DS18B20
- [ ] Relier l'écran du Cat6 à la terre côté garage seulement
- [ ] Faire déboucher au sec le tube d'air du câble de la sonde, s'il existe, sans le pincer
- [ ] Séparer le 0 V du ruban de celui des sondes jusqu'à l'alimentation (un retour partagé peut fausser le niveau de plusieurs centimètres)
- [ ] Si le DS18B20 est instable sur la longueur : passer le rappel de 4,7 kΩ à 2,2 kΩ
- [ ] Mettre la carte et les alimentations en boîtier, 230 V à part

## A7 : Mise en service
- [ ] Comparer sur la carte le niveau affiché à une mesure à la jauge dans la cuve, à deux niveaux différents
- [ ] Régler `ReglageAna seuilMin A0` pour détecter une sonde débranchée, puis essai en la débranchant
- [ ] Vérifier sur la carte la page `/cuve`, l'historique et la couleur du ruban selon le niveau
- [ ] Vérifier que les lecteurs MQTT de la cuve acceptent `tele/jardin/cuve/SENSOR` (publié par la carte) en plus de `tele/garage/SENSOR` (publié par le P4)
- [ ] Suivi de 7 jours : pas de trou de mesure, pas de redémarrage inexpliqué

## Améliorations restantes
- [ ] [projet] Alerte de niveau bas par MQTT
- [ ] [projet] Carte porteuse `carte_cuve` v0.3 : pas utilisée ici, l'utilisateur ne veut pas faire fabriquer de circuit (2026-12-29). Pour un autre usage : elle est prévue en 12 V ; un passage en 24 V demande au moins une autre TVS que la P6KE18CA, C1 en 50 V et la revue de la protection des voies 4-20 mA
- [ ] [projet] Mettre à jour `outils_docs/materiel/modules_conseilles/` : B4M et DM4 absentes, prix relevés le 2026-12-29

## Vérification
Étapes sur carte : ligne de log horodatée (syslog :7200, pont série :7000) ou message MQTT relevé. Étapes de code : bancs
`banc_cuve.py` et `banc_cuve_page.py`. Étapes de câblage : mesure au multimètre ou photo. Aucun flash sans accord.
Câblage de référence : `outils_docs/Electronique/ADS1115/CABLAGE_ADS1115.md` et `CABLAGE_RUBAN_LED.md`.
Brochage : `data/garage/tasmota32s3-capteurs-cuve-modbus/_persist.json`, à confirmer avec `inventaire_materiel.py`.

Sources des cartes (relevées le 2026-12-29) : https://www.kincony.com/esp32-smart-controller-b4m-4ch-mosfet.html,
https://docs.waveshare.com/ESP32-S3-RS485-WLED. DNS3485 : `outils_docs/materiel/modules_conseilles/peripheriques.json`.
