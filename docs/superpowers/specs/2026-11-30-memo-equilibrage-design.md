# Mémo d'équilibrage guidé sur l'écran 7B (dalle et page web)

Conception du 2026-11-30. Plan `tasks/plans/debits-pac-deux-cartes.md`, A9 ; reprend l'étape A5 restante de
`tasks/plans/equilibrage-par-la-carte.md`. Maquettes : `outils_docs/equilibrage_memo/maquettes_memo.html` (`?seul=web-a`,
`?seul=D3`) et son `README.md`. Recherche : `outils_docs/chauffage/RECHERCHE_MEMO_EQUILIBRAGE_2026-11-29.md` (cité « R » + §).

## Intention

L'utilisateur veut équilibrer les 6 départs de la nourrice du chauffage (PAC Daikin Altherma HT 1re génération) avec les
débitmètres déjà en place. Il demande un mémo guidé : des étapes à cocher, les réglages et vérifications préalables, un
conseil « ouvrir » ou « fermer » tel départ d'après les mesures, le repérage des départs favorisés et défavorisés, et plus
tard la loi d'eau avec des thermomètres départ et retour. Le mémo doit vivre sur la dalle du 7B et sur une page web.

Aujourd'hui, la page `/equilibrage` de l'acquisition (`data/bureau/tasmota32s3-serveur-debits-pac/equilibragePage.be`,
`equilibrage.html`, `equilibrage_carte.js`) est un guide à 11 étapes : le navigateur y calcule les cibles et l'estimateur
de puissance, il garde les saisies, et seules les puissances sont enregistrées sur la carte (`/json/equilibrage.json`).
Elle n'a ni λ, ni règle de conseil, ni minuteur, ni case gardée. L'acquisition est derrière le NAPT du 7B : sa page
n'est joignable que par la redirection `192.168.0.51:8080`.

## Choix de l'utilisateur

- 2026-11-29 et 30 : guide et mémo réunis sur le 7B ; liste des étapes à gauche, conseils à droite ; vannes sans
  graduation (le mémo compte lui-même la position en fractions de tour) ; cibles tirées de la puissance des radiateurs ;
  calcul de la puissance d'un radiateur inconnu.
- 2026-11-30 : page web A (tableau de bord) ; dalle D3 (tuiles à mots, étape en cours agrandie, gros bouton Fait) ;
  conseil grisé pendant le minuteur (R8) ; estimateur de puissance aussi sur la dalle ; schéma animé de la nourrice
  abandonné ; approche « le 7B calcule, la page et la dalle affichent » validée.

## Buts

1. Un seul état du mémo, partagé : une case cochée sur la dalle apparaît sur la page au rafraîchissement suivant, et
   inversement en moins de 2 s.
2. Une seule écriture du calcul (λ, règles, minuteur, estimateur), en Berry sur le 7B, vérifiée par un banc avec témoins.
3. Un conseil à la fois, une vanne à la fois, d'un pas de 1/8, 1/4 ou 1/2 tour (règles R0 à R10 ci-dessous).
4. La position de chaque vanne, en huitièmes de tour depuis fermée, suivie par le mémo et gardée.
5. Une simulation en cours (bit 13 du mot d'états, `ecranDebitsFonctions.etats()`) affichée sur le mémo.

## Non-buts

- Le schéma animé de la nourrice (abandonné le 2026-11-30).
- R11 (vitesse dans le tube : il faudrait le diamètre de chaque départ) et R12 à R15 (il faudrait les températures de
  départ et de retour, ou le confort d'une pièce). La phase 5 « Loi d'eau » montre les paramètres Daikin et ses cases à
  cocher, sans conseil automatique ; ces règles viendront avec les thermomètres, dans une étape du plan à part.
- Lire ou écrire les réglages de la PAC (aucune liaison avec elle).
- Un historique des séances : seulement l'état de la séance en cours et deux photos des débits.
- Un clavier sur la dalle, les objets du palier 3 de l'atelier (`checkbox`, `textarea`, `spinbox`).
- Toute modification de `data/fs` (accord de l'utilisateur requis, et inutile ici).

## Anti-buts

- Un conseil sur une mesure invalide (R0), instable (R1) ou pendant l'attente (R8).
- Un conseil qui laisserait moins de 2 départs ouverts, ou « tout fermer » (R9).
- Un conseil présenté comme réel pendant une simulation.
- Un appel HTTP ou une écriture de fichier dans un toucher de la dalle ou dans `web_sensor` : le 7B est aussi le point
  d'accès et le NAPT de l'acquisition, sa boucle ne doit pas bloquer.
- Une écriture sur la flash à chaque appui.

## Contraintes

- Fichiers sous 500 lignes ; logs selon la charte du `CLAUDE.md` (cible `ecranDebits` ou une cible déclarée `memo`).
- Modules dans `data/bureau/tasmota32s3-ecran-debits-pac/`, compilés en `.bec` par `demarrage.compile([...], ...)` de
  l'autoexec du 7B, non solidifiés. Règles du `.bec` : aucune variable nommée comme un builtin, appels préfixés
  `module.fonction`, `import` en tête de fonction (`SOLIDIFICATION_BERRY.md` §4).
- État du mémo hors persist, dans `/json/memoEquilibrage.json` du 7B : exception à `SOLIDIFICATION_BERRY.md` §3 bis
  (décision de l'utilisateur du 2026-11-30). Raison : un envoi du FS par la page Build remplace le persist de la carte par
  celui du dépôt, alors qu'un fichier de `/json` écrit par la carte et absent de l'image survit (la page ne vide jamais le
  FS) ; seul un flash de l'image par câble l'efface.
- Dalle : objets créés une fois depuis `pages.jsonl` (atelier des écrans, paliers 1 et 2, témoin d'écriture par
  `atelier_ecrans_ecriture`) ; le moteur HASPmota peut en changer à chaque seconde `text`, les couleurs, `bg_opa`,
  `hidden` et la position (`ecranHaspmota.ecris`). Le mémo ne marche que sur l'interface HASPmota, celle du 7B
  (`custom_interface_ecran = haspmota`) ; la variante de réserve `ecranLvgl.be` est seulement régénérée par l'atelier et
  doit compiler, ses pages 4 et 7 restant figées (mon choix : la faire marcher demanderait d'étendre le générateur aux
  listes mobiles de D3).
- Barre du bas de D3 : `Débits | Courbes | Réglages | Équilibrage | Système`. La barre suit le numéro des pages : il faut
  donc renuméroter (Équilibrage 4, Système 5, QR code 6 en `"menu": false`). Le numéro de la page Système est lu dans le
  persist du 7B (`modules.ecranSysteme.page`, `data/fs/ecranSysteme.be::page`) : il change avec, par le chemin de
  modification du persist de la carte. Les id `p<n>b<id>` changent : suivre `ecranHaspmota.be`, les bancs et la
  référence de `banc_demarrage`.
- FS du 7B : la taille du html et du js de la page, comparée à `UfsFree` avant l'envoi. RAM : budget Berry de l'ESP32-S3
  de 1 Mo, à confirmer (`puces.ESP32S3.budget` de `modele_persist.json`), tas partagé avec LVGL, le NAPT et le point
  d'accès : mesurer le tas avant et après la première ouverture du mémo (témoin déjà demandé par A5 de
  `equilibrage-par-la-carte`).
- Page web : accès privilégié et page de relais sans donnée pour un favori, comme `/equilibrage` de l'acquisition
  (`equilibragePage.be::route` et `::envoieRelais`) ; entrées POST validées (liste blanche des actions et des champs,
  entiers bornés).

## Approches

| Approche | Pour | Contre |
|---|---|---|
| Le 7B calcule en Berry, la page et la dalle affichent (**choisie le 2026-11-30**) | une seule écriture des règles, un banc ; la dalle n'exécute pas de JavaScript | RAM et FS du 7B à mesurer |
| Règles en JavaScript dans la page, état sur le 7B | réutilise le calculateur actuel | la dalle devrait les recopier en Berry : deux versions à tenir égales |
| Mémo maître sur l'acquisition | elle a déjà la page et les puissances | derrière le NAPT : la dalle ferait un appel HTTP par seconde, la page dépendrait du 8080 |

## Conception

### Modules (noms proposés, découpage interne libre sous 500 lignes)

- `memoCases.be` : la liste des 28 cases, seule source des textes pour la dalle et la page. Chaque case : numéro
  (`"1.1"`...), phase (1 à 5), texte court (dalle), texte long (page), commande éventuelle (`o`, `p`, `f`). Liste et
  textes : constante `PH` de `maquettes_memo.html` (5 phases, 28 cases, dont les cases éclair 2.1 « Ouvrir la séance »,
  2.5 et 3.5 « Photo des débits », 4.4 « Fermer la séance »), et la liste « Avant de débuter » (`AV`) en texte de
  la phase 1.
- `memoEquilibrage.be` : l'état, son fichier, les actions.
- `memoRegles.be` : λ, règles, pas, minuteur, estimateur, et le modèle rendu à la dalle et à la page.
- `memoPage.be` : route `/equilibrage` du 7B et bouton « Équilibrage » de la page d'accueil.
- La partie dalle (pages 4 et 7, voir plus bas) : dans `ecranHaspmota.be` ou un module à part, au choix du bâtisseur.

### L'état : `/json/memoEquilibrage.json`

```
{"v": 1,
 "departs": [{"rads": [{"type": "a22", "h": 600, "l": 800, "e": 10, "p": 1500, "dt": 50}], "pos": 24}, ... x6],
 "cases": ["1.1", "1.2"],            cases cochées
 "chaud": false,                      phase froide ou chaude (minuteur R8)
 "dernier": 0,                        heure (epoch, s) du dernier réglage de vanne, 0 = aucun
 "conseil": null,                     conseil figé : {"depart": 1..6, "sens": -1 | 1, "pas": 1 | 2 | 4, "regle": "R3"}
 "iterations": 0, "sansGain": 0, "ecartPrec": null,   tours de la boucle, tours sans gain, plus grand |e| du tour d'avant
 "photos": {"depart": null, "derniere": null},   {"t": epoch, "q": [6 débits L/min], "l": [6 λ ou null]}
 "seance": {"ouverte": false, "fenetreAvant": 10, "photoAttendue": null},
 "params": {"grandeOuverte": 24, "minFlow": null}}
```

- Lu une fois au démarrage. Absent : valeurs par défaut. Illisible ou de version inconnue : valeurs par défaut, une
  erreur journalisée, le fichier fautif gardé sous un autre nom (jamais écrasé sans trace).
- Écrit en différé : un timer unique repoussé à chaque action, 5 s après la dernière (même principe que
  `ecranFonctions.regle` en différé).
- `pos` : huitièmes de tour depuis fermée ; grande ouverte = `params.grandeOuverte` huitièmes (24 = 3 tours, hypothèse à
  mesurer ; réglable par demi-tour, de 8 à 48). Changer `grandeOuverte` : une vanne qui était grande ouverte le reste, les
  autres gardent leur valeur, ramenée sous le nouveau maximum.
- Puissance d'un départ : la somme de ses radiateurs, jusqu'à 4 (mon choix : un départ peut desservir plusieurs pièces).
  Une puissance connue (plaque, notice, ou somme déjà faite) est un radiateur de type « connu ».
- Reprise des puissances de l'acquisition, une fois, à l'essai sur carte : un script PC jetable lit son
  `/json/equilibrage.json` (valeurs en texte, champs `r<n>-type`, `-h`, `-l`, `-e`, `-p`, `-dt` et `p<n>` de
  `equilibragePage.be::champs`) et écrit les radiateurs du mémo : `r<n>-*` valides donnent le radiateur 1 du départ n ;
  sinon `p<n>` valide donne un radiateur « connu » à ΔT 50. Aucun code permanent sur la carte.

### Les mesures

- Les débits de la dalle : `ecranDebitsFonctions.debits(now)` et les états muet ou imprécis. Une voie muette, imprécise ou
  inconnue est exclue du calcul (λ affiché « ? »). ΣQ et ΣP ne portent que sur les départs retenus.
- Départ à débit nul (mesure valide) : exclu de λ et de ΣP, jamais visé par un conseil. Si sa vanne est fermée par le
  mémo (`pos` = 0), rien n'est signalé ; sinon : « départ sans débit : vanne, tête thermostatique ou air ? ».
- Départ hors plage du capteur (R2) : compté dans ΣQ et ΣP, son λ affiché avec « hors plage », jamais visé par un conseil.
- Un tampon en RAM des relevés des 2 dernières minutes (un point par nouveau relevé) sert à R0 et R1 ; il est vidé à
  chaque réglage de vanne. Le calcul ne se refait qu'à un nouveau relevé ou à une action, jamais à chaque seconde sans
  changement.

### Les règles (recherche §10, seuils repris tels quels)

- λ_i = (Q_i / ΣQ) / (P_i / ΣP). Écart e_i = λ_i - 1.
- Pas d'un réglage : |e| de 10 à 20 % : 1/8 de tour (1 huitième) ; de 20 à 40 % : 1/4 (2) ; au-delà : 1/2 (4).
- R0 : ΣQ nul, ou en baisse de plus de 50 % en moins de 1 min : mesure invalide, aucun conseil, message « ECS,
  dégivrage ou pompe arrêtée ? ».
- R1 : sur 2 min, max/min d'un Q_i au-dessus de 1,05 : « attendre », aucun conseil. Moins de 2 min de relevés : attendre.
- R2 : Q_i sous 2 ou au-dessus de 25 L/min : le départ est signalé « hors plage du capteur », son λ reste affiché.
- R3 : λ_max au-dessus de 1,10 : fermer ce départ d'un pas.
- R4 : λ_min sous 0,90 et sa vanne pas grande ouverte : l'ouvrir d'un pas, avant toute autre action.
- R5 : λ_min sous 0,90, vanne grande ouverte : R3 sur λ_max. Plus aucun λ au-dessus de 1,10 : R7 si ses conditions sont
  remplies ; sinon fermer de 1/8 de tour le départ λ_max (mon choix : la recherche ne couvre pas ce cas, et freiner le
  plus favorisé reste le seul geste qui rend du débit à l'index).
- R6 : tous les |e| ≤ 0,10 : « Équilibré ». Après 2 tours sans gain, ≤ 0,15 suffit. Un tour sans gain : le plus grand
  |e| baisse de moins de 0,02 (mon choix, la recherche ne le chiffre pas). Avec des départs exclus ou hors plage :
  « Équilibré sur N départs », suivi de la liste des autres, à juger au toucher ou au temps de montée.
- R7 : index grand ouvert, λ_min sous 0,85, tous les autres départs fermés d'au moins 1/2 tour depuis grand ouvert :
  « réseau trop résistant sur ce départ » avec les contrôles de la recherche (filtre, air, boues, tés, diamètre).
- R8 : moins de 60 s (froid) ou 5 min (chaud) depuis `dernier` : pas de nouveau conseil ; le conseil reste affiché,
  grisé, avec le compte à rebours.
- R9 : un pas de fermeture qui laisserait moins de 2 départs ouverts (`pos` > 0) n'est jamais proposé. Si `minFlow` est
  connu et que ΣQ est sous `minFlow × 1,1`, aucune fermeture n'est proposée. `minFlow` inconnu : seule la première règle.
- R10 : une branche qui tombe à 0 pendant que les autres montent de moins de 25 % ne déclenche ni R0 ni alerte.
- λ est affiché dans toutes les phases, avec « puissances par défaut » tant que 1.6 n'est pas cochée. Le conseil d'action
  (R3 à R9) n'existe qu'en phase 3.
- Conseil figé : un conseil calculé hors attente est gardé dans `conseil` et ne change plus jusqu'à « Fait » ou jusqu'à
  ce qu'un nouveau relevé le rende caduc (R0, R1, ou départ devenu exclu) ; il est alors effacé avec un message, jamais
  remplacé en silence par un autre.
- Attente après un réglage : le conseil suivant demande à la fois la fin de R8 (60 s ou 5 min depuis `dernier`) et R1
  satisfaite sur les relevés pris depuis le réglage (2 min). À froid, l'attente réelle est donc de 2 min. Le minuteur
  affiche la plus longue des deux, puis « stabilisation des débits » tant que R1 n'est pas satisfaite.
- Simulation : λ et le conseil sont calculés et affichés avec « Simulation : débits fictifs, ne touchez pas aux vannes ».
  « Fait », les cases éclair, les photos et le changement de position sont refusés pendant la simulation (message), pour
  que l'état réel des vannes ne soit jamais faussé ; les cases simples se cochent.

### Le déroulé

- Étape en cours : la première case non cochée, dans l'ordre des phases. La dalle montre la phase de l'étape en cours ;
  les flèches permettent d'en feuilleter une autre sans changer l'étape.
- Cases éclair : 2.1 « Ouvrir la séance » demande un relevé de 30 s à l'acquisition
  (`ecranDebitsAcquisition.demandeFenetre`, A6i) et garde la durée d'avant dans `seance.fenetreAvant` ; 2.5 et 3.5
  « Photo des débits » ; 4.4 « Fermer la séance » redemande la durée d'avant. Une photo se prend au premier relevé qui
  suit l'appui et dont la durée annoncée est 30 s (`seance.photoAttendue`) : jamais sur une mesure de l'ancienne durée.
  La première photo de la séance est « départ », les suivantes remplacent « dernière ».
- Les photos servent à comparer : la page montre, par départ, λ de la photo « départ », de la « dernière » et de
  maintenant. En 4.3 (« une branche se ferme »), le mémo compare λ maintenant à la « dernière » photo et signale chaque
  départ qui bouge de plus de 15 %. La dalle ne les montre pas.
- Phase froide ou chaude : cocher 2.2 ou 4.1 passe en froid, 2.4 ou 4.2 en chaud ; la page permet de le changer.
- Positions : cocher 1.4 (« vannes ouvertes ») met toutes les `pos` à `grandeOuverte`. La page permet de corriger la
  position de chaque vanne par pas de 1/8 de tour (oubli de « Fait », pas différent de celui conseillé) : c'est le seul
  relevé des positions, les vannes n'ayant pas de graduation. Les tuiles de la dalle montrent la position de chaque vanne
  (« 2 t 7/8 »), ce qui sert à 3.7.
- Boucle de réglage (3.3 à 3.6) : le bouton Fait de 3.3 applique le conseil figé à la position de sa vanne, met
  `dernier` à l'heure, vide le tampon des relevés, efface `conseil` et coche 3.3. Sans conseil figé, Fait est grisé
  (« pas de conseil pour l'instant ») ; un second appui ne refait rien. L'étape 3.4 se coche seule à la fin de l'attente
  (R8 et R1). Fait sur 3.5 demande la photo. Ensuite, sans R6, le mémo décoche 3.3 à 3.5, compte un tour (`iterations`,
  `sansGain` d'après `ecartPrec`) ; avec R6, il coche 3.6.
- Bouton « Nouvelle séance » (page web seulement, avec confirmation) : décoche tout, efface conseil et photos, garde
  puissances, positions et paramètres (les vannes, elles, n'ont pas bougé).

### L'estimateur de puissance

- Porté tel quel de `equilibrage.html` : table `TYPES` (acier à panneaux 10, 11, 21, 22, 33 en W par mètre pour 600 mm ;
  fonte 2, 3, 4 colonnes et aluminium en W par élément ; « puissance connue »), `w600 × (h/600)^0,8 × longueur (m) ou
  éléments`, puissance connue ramenée à ΔT 50 K par `(50/dt)^1,3`. Bornes : h 150 à 2200 mm, l 200 à 3500 mm, 1 à 60
  éléments, 50 à 10 000 W.
- Seul le rapport des puissances compte pour λ : le facteur des températures réelles (`(ΔT/50)^1,3`) n'est montré qu'à
  titre indicatif sur la page.

### La page web (vue A)

- `GET /equilibrage` : page html et js du dossier du 7B (rangés en `/sd/html` et `/sd/js` au démarrage), mise en page de
  la maquette web A : en-tête (liaison, relevé, total, séance), 5 phases dépliables à gauche avec leurs cases, à droite
  les 6 barres de λ avec la bande ±10 %, le conseil et le minuteur, dessous l'estimateur et la loi d'eau (paramètres
  `[3-00]` à `[3-03]`, `[A-02]` et leurs valeurs d'usine, recherche §7, en lecture).
- `GET /equilibrage?f=cases` : la liste des cases (une fois). `GET /equilibrage?f=etat` : le modèle, relu toutes les 2 s.
- `POST /equilibrage` : `action` parmi `cocher` (n), `fait`, `radiateur` (départ, rang, champ, valeur), `position`
  (départ, huitièmes), `chaud` (0 ou 1), `parametre` (`grandeOuverte`, `minFlow`), `nouvelle`. Tout le reste : 400, rien
  d'écrit.
- Texte affiché venu de la carte (noms des départs) : échappé comme dans `debitsVue.be::echappe`.

### La dalle (D3)

- Page 4 « Équilibrage », 1024 × 600 :
  - à gauche, le sélecteur de phase (« Phase 3 sur 5 : Réglage, 2/7 faites ») et jusqu'à 7 lignes de cases (phase la plus
    longue : 7) ; la case cochée est un `btn` dont la couleur change ; l'étape en cours est agrandie, avec sa ligne
    d'aide (« Vanne : 3 tours à 2 tours 7/8 ») et le gros bouton Fait ; les lignes d'après descendent d'autant ;
  - à droite, le bandeau du conseil (« Salle de bain : fermer 1/2 de tour »), la ligne du minuteur avec sa barre, grisés
    pendant R8, et 6 tuiles en 3 × 2 : nom, λ en gros, mot (« Trop d'eau », « Bon », « Pas assez »), consigne courte ;
    couleurs de la maquette (orange : λ max, vert : dans ±10 %, bleu : index) ;
  - un bouton « Radiateur ? » vers la page 7.
- Page 7 « Radiateurs » (`"menu": false`) : départ (◀ ▶), radiateur 1 à 4 (◀ ▶), type par liste déroulante, hauteur
  (pas de 50 mm), longueur (pas de 100 mm) ou éléments (pas de 1) par - / +, puissance du radiateur et du départ.
- Page 6 « QR code » hors barre, ouverte par un bouton de la page Système.
- Toucher : comme aujourd'hui, une règle HASPmota appelle une fonction par `tasmota.defer` ; aucune écriture de fichier
  ni appel HTTP dans le toucher (le timer de l'état et `ecranDebitsAcquisition.relaie` s'en chargent).

### Tests

- Banc Berry du mémo (`banc_memo.be` et son enveloppe `.py`, mutants comme `banc_ecran_debits.py`) : λ ; chaque règle
  R0 à R10 avec un cas qui la déclenche et un qui ne la déclenche pas ; seuils des pas ; R8 en froid et en chaud ; R9 (2
  départs ouverts, `minFlow`) ; la boucle 3.3 à 3.6 ; l'écriture différée ; un fichier illisible ; les entrées POST
  refusées ; l'estimateur sur des valeurs calculées à la main depuis la formule ; un départ muet exclu.
- `banc_demarrage.py` (référence du 7B réenregistrée, écart relu), `banc_ecran_debits.py` (renumérotation des pages).
- Page : rendu dans Chrome par une sonde hermétique sur un modèle figé (Chrome arrêté en fin de sonde).
- Essai sur carte : place libre avant l'envoi ; tas avant et après la première ouverture ; une séance courte en vrai
  (ouvrir, photo, un conseil, Fait, attente, fermer).

### Livraison

Base de travail : le lot A6i (durée de relevé, distinction des esclaves) est commité avant la première ligne du mémo
(accord de l'utilisateur du 2026-11-30) ; les fichiers du 7B partent donc d'un état propre. Risque à lever tôt : la liste
déroulante (palier 2) n'a jamais été essayée sur la dalle du 7B (`tasks/plans/atelier-ecrans.md`).

1. Moteur : `memoCases`, `memoEquilibrage`, `memoRegles` et leur banc.
2. Page web : `memoPage`, html et js, bouton d'accueil, sonde.
3. Dalle : pages 4, 6 et 7 par l'atelier, renumérotation et persist, partie HASPmota, variante LVGL.
4. Essai sur carte, reprise des puissances de l'acquisition, puis question à l'utilisateur : retirer ou non la page de
   l'acquisition ; clôture de l'A5 d'`equilibrage-par-la-carte` avec son bilan.

## Laissé au bâtisseur

Noms internes des fonctions, découpage sous 500 lignes, mise en page fine de la page et de la dalle (dans l'esprit des
maquettes), période de relecture de la page si 2 s pèse trop, emplacement de la partie dalle.

## Ce qui reste à mesurer

Tours d'une vanne grande ouverte (3 supposés), `MIN_FLOW` de la PAC (à demander à Daikin), précision réelle des YF-B2,
table des puissances P50 (valeurs d'exemple des catalogues, à remplacer par celles du fabricant si besoin).
