# Débits de la PAC : maquettes de la page web

Maquettes du 2026-11-29 pour la zone des capteurs de la page d'accueil Tasmota de la carte d'acquisition
`tasmota32s3-bureau-serveur-debits-pac`. La présentation choisie sera reproduite sur la page web de la carte d'écran
`tasmota32s3-bureau-ecran-debits-pac` (demande de l'utilisateur du 2026-11-29). Plan `tasks/plans/debits-pac-deux-cartes.md`, A6.

- Code : `maquettes_page_web.html`, à ouvrir dans un navigateur (`?m=A`, `?m=B` ou `?m=C` pour une seule maquette).
- Images : `modele-A.png` à `modele-C.png`, rendues par Chrome sans tête (`--window-size=440,900 --screenshot`).
- Données communes : six voies dont une imprécise (< 1 L/min) et une muette, total 13,50 L/min, mesure toutes les 10 s.

## Contraintes tirées de la carte

- La zone des capteurs est un tableau que la page recharge toutes les 2 s : on y met des lignes `<tr><td colspan=2>`,
  du HTML et du SVG avec des styles en ligne, **sans script**. Le fragment est construit en Berry à chaque
  rafraîchissement : son poids (affiché sous chaque maquette) compte pour la RAM. Mesuré le 2026-11-29 avec des styles
  en ligne : A 4,4 Ko, B 2,7 Ko, C 4,8 Ko ; une feuille de style `<style>` en tête du fragment, avec des classes courtes,
  devrait en retirer la moitié environ (estimation, à mesurer à la réalisation).
- Couleurs de la page relevées sur la carte (variables `--c_*` de Tasmota, fond `#252525`, texte `#eaeaea`), bloc de
  340 px de large au minimum. Couleurs des états : celles de l'écran 7B (`ecranDebitsFonctions.COULEURS`), pour que la
  page et la dalle disent la même chose. États : normal, imprécis (orange), muet (rouge), arrêt, inconnu (gris).
- Données disponibles des deux côtés : débit, état et nom de chaque voie, total, fenêtre de mesure. Sur l'acquisition :
  `debitsFonctions::etatVoie` ; sur l'écran : `ecranDebitsFonctions::modele` (valeurs reçues par ModBus).

| | Disposition | Technique | Proche de |
|---|---|---|---|
| A | Six lignes : pastille d'état, nom, débit, barre relative à la plus forte voie, part du total | HTML et CSS | page « Débits » de l'écran 7B (modèle A retenu le 2026-11-11) |
| B | Six tuiles 3 × 2, gros chiffre, liseré de la couleur de l'état | HTML et CSS (grille) | modèle B de l'écran 7B |
| C | Six demi-cercles de 0 à 10 L/min, puis une barre de répartition du total par voie | SVG (jauge H de `outils_docs/jauges/`) | modèle C de l'écran 7B |

Toutes finissent par le total et l'âge de la mesure.

## Lignes natives du firmware à masquer

| Lignes | Réglage du persist | Effet |
|---|---|---|
| Température de l'ESP32 | `diverses.affichageTempESP32` à `OFF` (existe, à `ON` sur l'acquisition) | `SetOption146 0` (`configGlobal.be`) |
| Compteurs des voies 3 à 6 | `compteurs.affichageWebSensor` à `OFF` (déjà fait) | `WebSensor1 0` (`configDevices.be`) |
| FlowRateMeter des voies 1 et 2 (débit, quantité et durée du jour) | aucune clé aujourd'hui : `affichageWebSensor` à ajouter au bloc `debitmetres`, sur le modèle des compteurs | `WebSensor96 0` (`xsns_96_flowratemeter.ino`, capteur 96) |

`WebSensor` ne retire que l'affichage : les valeurs restent dans la télémétrie MQTT.

## Choix de l'utilisateur

**Vue A** (lignes à barre), choisie le 2026-11-29, pour la page de l'acquisition et celle de l'écran 7B. Les maquettes B et
C restent ici comme trace du choix.
