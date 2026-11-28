# Conception : commande `RgxEthernet` (PR 2 du Range Extender)

Le 28/11/2026, « ok pour les deux » : le nom, et un redémarrage « à chaque 0, comme `RgxState 0` ». Les deux moitiés
se contredisaient : Claude a retenu le comportement réel de `RgxState`, confirmé ensuite par l'utilisateur le même jour.
Plan : `tasks/plans/rgx-ethernet-commande.md`.

## But
Le PR 1 (PR amont 25354) démarre l'AP du Range Extender dès que l'Ethernet a une IP. Le mainteneur a écrit le 16/11
qu'une commande `Rgx` qui coupe cette bascule rendrait le tout plus utile (discussion 25280).

## Objectifs et limites
- Couper et rétablir l'Ethernet comme liaison montante du Range Extender, par une commande, réglage conservé.
- Les cartes en service gardent le comportement du PR 1 sans rien faire.
- Hors sujet : choisir l'interface de sortie du NAPT, modifier `support_wifi.ino`, ajouter un autre réglage.
- Échec même si ça marche : un écart avec le PR 1 quand la commande vaut 1.

## Contraintes
Branche issue de celle du PR 1 ; rien de publié avant sa fusion et un accord. ESP32 avec `USE_ETHERNET` pour la
commande ; les builds sans Ethernet et ESP8266 compilent toujours.

## Approches
| Approche | Ce qu'elle coûte | Choix |
|---|---|---|
| Commande `RgxEthernet`, bit 16 de `sbflag1` à l'envers | un bit libre de `Settings`, à faire accepter | retenue (choix de l'utilisateur, 28/11) |
| Troisième valeur de `RgxState` | `RgxState` tient sur un bit et son sens changerait | écartée par Claude, non soumise |
| `SetOption` ou option de compilation | le mainteneur a parlé d'une commande `Rgx` ; une option demande de recompiler | écartée par Claude, non soumise |

## Décisions
- `RgxEthernet 0|1`, 1 par défaut. Réponse `{"RgxEthernet":"ON"}` ou `"OFF"`, comme les autres commandes `Rgx`.
- Stockage `sbflag1.range_extender_no_eth` (bit 16, `spare16`) : 0 = bascule active. La ligne de ce bit n'a pas changé
  sur l'amont depuis sa création (commit 86ec4af6c, 2021) ; `sbflag1` est remis à zéro pour des réglages antérieurs à
  9.4.0.2. La question du stockage sera posée à Theo dans le texte du PR 2.
- À 0 : ni `RgxEthernetUp()` ni `RgxUplinkIP()` n'utilisent l'Ethernet. Deux tests, car la seconde n'appelle pas la
  première ; l'y faire appeler changerait le cas à 1 (IP fixe, câble débranché : `RgxPort` perdrait l'adresse).
- Redémarrage quand la valeur passe de 1 à 0, aucun à 1 : comportement de `RgxState` (`CmndRgxState` ne redémarre que
  si la valeur change). Écartés : redémarrer à chaque 0 (boucle avec une règle de démarrage) ; redémarrer seulement si
  l'AP tourne sans station (une condition de plus). La proposition présentée disait « à chaque 0, comme `RgxState` » :
  les deux moitiés se contredisaient, corrigé le 28/11 après relecture du code.
- Repasser à 1 ouvre l'AP sans redémarrage s'il n'a pas été ouvert depuis le démarrage. S'il l'a été par la station,
  `Wifi 0` ne remet pas son statut à « non configuré » (`RgxCheckConfig` n'est appelée que par les commandes de
  configuration et par `rngxSetup`) : le PR 2 n'y change rien.
- `support_wifi.ino` inchangé : la ligne du PR 1 préserve un AP déjà ouvert, même à 0.

## Laissé à la réalisation
La version écrite dans le commentaire du bit (celle de l'amont au moment du PR) et la phrase ajoutée en tête du `.ino`.
