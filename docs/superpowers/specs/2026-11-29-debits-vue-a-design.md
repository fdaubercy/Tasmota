# Vue A des débits sur les pages web de l'acquisition et de l'écran 7B

Conception courte du 2026-11-29. Plan `tasks/plans/debits-pac-deux-cartes.md`, A6. Maquette :
`outils_docs/debits_page_web/maquettes_page_web.html?m=A` (choix de l'utilisateur dans le `README.md` du même dossier).

## Intention

La page d'accueil de l'acquisition (`tasmota32s3-bureau-serveur-debits-pac`) affiche aujourd'hui six lignes de texte
brut, plus les lignes natives du firmware. L'utilisateur veut une présentation plus lisible, la vue A, et la même sur la
page d'accueil de l'écran 7B (`tasmota32s3-bureau-ecran-debits-pac`), qui n'affiche aucun débit aujourd'hui.

Vue A : une ligne par voie (pastille d'état, nom, débit, barre relative à la plus forte voie, part du total ou ce qui ne
va pas), puis le total et l'âge de la mesure.

## Buts, non-buts

- But : pour les mêmes valeurs, les deux cartes envoient le même HTML.
- But : les lignes natives (température de l'ESP32, FlowRateMeter) masquées par le persist ; la télémétrie MQTT ne change pas.
- Non-buts : vues B et C, page `/equilibrage`, dessin de l'écran tactile, solidification, feuille `<style>` (styles en
  ligne seulement, comme la maquette : une feuille de style n'a pas été essayée dans la zone des capteurs).
- Anti-buts : un nom de voie qui casse le tableau de l'accueil (`<`, `{m}`), un `web_sensor` qui lève une exception à
  chaque rafraîchissement de la page.

## Approches

| Approche | Pour | Contre |
|---|---|---|
| Copie identique dans chaque dossier de carte, banc d'identité (**choisie le 2026-11-29**) | précédent `controlePompeVideCave.be` des deux cartes de la cave ; ne touche ni `data/fs` ni les autres envs | deux copies à tenir égales : le banc le vérifie |
| Module commun dans `data/fs` | une seule source, solidifiable | accord pour `data/fs`, une ligne d'exclusion dans chaque autre env (règle du 2026-10-31) |
| Une fonction par carte (`debitsFonctions`, `ecranDebitsFonctions`) | rien de nouveau à charger | logique écrite deux fois sous deux formes, dérive la plus probable |

## Conception

1. Un fichier `debitsVue.be` (module `debitsVue`), copié octet pour octet dans les deux dossiers de carte. Il porte la
   palette de l'écran 7B (celle de `ecranDebitsFonctions.COULEURS` et de la maquette), la règle d'état
   (inconnu, muet, arrêt, imprécis, normal, la même que les deux `etatVoie` actuels) et une fonction qui reçoit les
   valeurs brutes : six voies `{"nom", "q", "muet", "imprecis"}`, la fenêtre et l'âge de la mesure. Elle calcule total,
   plus forte voie, part et barre, écrit les nombres avec une virgule, échappe les noms (`&`, `<`, `{`) et rend une
   chaîne par ligne du tableau, envoyées une à une par `tasmota.web_send` (environ 700 octets par ligne, 4,4 Ko en tout,
   mesuré sur la maquette).
2. Chaque `autoexec.be` le compile avec les modules de sa carte : `demarrage.compile([..., "debitsVue"], "modules.debits")`
   sur l'acquisition, `[..., "debitsVue"], "modules.ecranDebits"` sur l'écran. Le dossier de carte part déjà entier sur
   le LittleFS (`custom_files_upload`).
3. Acquisition : `controleDebits.web_sensor` remplit les six voies depuis `debitsFonctions` (débits, muets, imprécis,
   noms), l'âge depuis `releve["t"]` et la fenêtre depuis `fenetre()`. `debitsFonctions.lignesWeb` disparaît.
4. Écran : `controleEcranDebits` gagne un `web_sensor`, protégé comme ses autres callbacks (`echec`, `retabli`), qui
   remplit les voies depuis `ecranDebitsFonctions` (`debits`, `etats`, `entree`, `age`, réglage `fenetre`).
5. Lignes natives, trois changements de persist (soumis à l'accord de l'utilisateur avec cette conception) :
   - acquisition : `diverses.affichageTempESP32` de `ON` à `OFF` ;
   - acquisition : nouvelle clé `modules.debits.environnement.debitmetres.affichageWebSensor` à `OFF`, lue par
     `controleDebits.init` qui envoie `WebSensor96` (clé absente = `ON`, l'affichage actuel) ;
   - écran : `diverses.affichageTempESP32` de `ON` à `OFF`.
   Envoi sur les cartes par la procédure habituelle : supprimer persist et autoexec, redémarrer, renvoyer, relire.

## Preuves attendues

- Banc des débits (`banc_debits.py`) : les deux copies de `debitsVue.be` identiques, avec un témoin (copie modifiée qui
  doit sortir rouge) ; HTML des cinq états ; nom contenant `<` et `{m}` échappé ; mutant de la règle d'état.
- Banc de l'écran (`banc_ecran_debits.py`) : le `web_sensor` de l'écran rend les mêmes lignes que l'acquisition pour les
  mêmes valeurs.
- `banc_demarrage.py` des deux envs, instantané ré-enregistré après lecture du diff (écart voulu : `debitsVue` compilé).
- Rendu vu dans Chrome sans tête (jamais pendant un build), puis la page d'accueil des deux cartes après l'envoi du FS.

## Laissé au constructeur

Noms exacts des fonctions, mention « partiel » du total quand une voie n'a pas de mesure (proposée : comme l'écran 7B),
place des contrôles dans les bancs existants.
