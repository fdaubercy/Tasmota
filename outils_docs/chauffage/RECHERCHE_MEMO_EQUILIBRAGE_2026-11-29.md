# Recherche documentaire : mémo d'équilibrage hydraulique guidé (PAC Daikin Altherma HT 1re génération, nourrice à 6 départs)

Date de la recherche : 2026-11-29 (document daté : il garde ses chiffres et ses pages de l'époque). Sert la conception du mémo d'équilibrage, plan `tasks/plans/debits-pac-deux-cartes.md` A9.

Étiquettes utilisées après les chiffres :
- (S1 p.23) : source de la liste en fin de fichier, avec la page imprimée du document.
- (calcul) : calcul de l'agent, refaisable à la main ou par le script de la section 3.
- (proposition) : choix de conception de l'agent, non sourcé, à valider par l'utilisateur.
- (extrait) : chiffre lu seulement dans le résumé d'une recherche, page non ouverte. À re-vérifier avant d'en dépendre.

## 0. Constats qui changent la conception du mémo

1. La pompe interne de ce module est à vitesse variable et elle tient elle-même un écart départ-retour réglable. Réglage [A-02], 10 K par défaut, plage 5 à 15 K (S1 p.23 et p.31). Le débit total n'est donc pas constant : il suit la puissance demandée. Le mémo doit comparer des parts de débit entre branches, pas des L/min absolus.
2. Le seul moyen de figer la pompe est le réglage [E-04]=2 : pompe seule, vitesse haute, sans chauffe (S1 p.24 et p.32). C'est une phase « à froid » utile pour la répartition (les débits se stabilisent en quelques secondes, proposition). Elle ne remplace pas une vérification à chaud, car la proportionnalité n'est vraie que près des valeurs de calcul (S2 p.12).
3. Le départ et le retour de la PAC sont déjà lisibles sur la télécommande, par le « mode de lecture des températures » (maintenir la touche 5 s) (S1 p.32). Les sondes à venir servent surtout pour les branches.
4. Sur ce module, la loi d'eau est [3-00] à [3-03]. Les réglages [1-xx] sont l'horaire de stockage ECS (S1 p.30). Ne pas reprendre la numérotation des Altherma 3 ([1-00] à [1-03]).
5. Débit minimal en L/min du module AAV1 : introuvable. Le manuel d'installation (texte anglais, pages 1 à 40) ne donne ni débit minimal ni courbe de pression disponible. Voir 2.5.
6. Les réglages d'usine perturbent les mesures : abaissement de nuit 23:00 à 5:00 avec départ abaissé de 5 K, stockage ECS à 1:00, désinfection le vendredi à 23:00 (S1 p.30, p.20 et p.22).
7. Tolérance : TA donne ±10 % pour un réseau 80/60 (S2 p.14). La même formule donne environ ±18 % pour 70/60 (calcul). Cible proposée ±10 %, ±15 % acceptable (proposition).

## 1. Méthodes d'équilibrage quand on mesure le débit de chaque branche

### 1.1 Méthode proportionnelle (TA Hydronics, devenue IMI)

Procédure du manuel TA n°2, chapitre 4 (S2 p.15 et p.16) :
1. Vanne de branche ouverte à fond, mesurer le débit de chaque terminal.
2. Pour chacun, rapport = débit mesuré / débit de calcul. Le plus faible est « l'unité index ».
3. Régler la vanne du dernier terminal (référence) pour que son rapport égale le rapport minimal, puis la bloquer.
4. Régler le terminal voisin pour qu'il ait le même rapport. Si ce réglage change de plus de 5 % le débit de la référence, le refaire (S2 p.16).
5. Remonter ainsi vers la pompe, puis répéter pour les autres branches.

Limite écrite par TA : la méthode n'est valable que si les rapports restent proches de 1 (S2 p.16). Raison : les pertes de charge des tubes suivent q^1,87 et celles des vannes q^2 (S2 p.12). À bas débit, l'écoulement devient laminaire et la perte devient linéaire (S2 p.12).

TA précise aussi que la loi de proportionnalité ne vaut que pour une perturbation extérieure au module. Pour une perturbation interne (fermer un terminal), les autres ne varient pas dans la même proportion (S2 p.11).

### 1.2 Méthode compensée (TA, IMI)

Principe : une vanne de référence sur le terminal le plus éloigné de la pompe, une vanne partenaire sur le débit total de la branche. Chaque vanne n'est réglée qu'une fois (S2 p.17 à p.19). Il faut deux appareils de mesure (S2 p.20).

Non transposable telle quelle ici : il n'y a pas de vanne partenaire sur la nourrice et la pompe fait varier le débit total. On retient de TA l'idée de travailler par modules (S2 p.10 à p.12) : d'abord les terminaux d'une branche entre eux, puis les branches entre elles, la branche étant vue comme une boîte noire.

### 1.3 Méthode par écart de température (ΔT)

- Guides pour chaudière : viser environ 12 °C entre entrée et sortie du radiateur (S9). Un autre guide donne 11 à 12 °C (Screwfix, extrait, E5).
- Heat Geek : ΔT cible d'environ 30 % de la température de départ. Exemples donnés : 70 °C de départ pour 21 K, 50 °C pour 15 K. Un écart de 10 à 20 % sur ce ΔT est jugé sans importance à ce stade (S8).
- La mesure du retour est celle qui porte la plus grande marge d'erreur (S8). La méthode est longue (S8).
- Ordre de Heat Geek : fixer le ΔT du générateur par la pompe, robinets thermostatiques au maximum, égaliser les températures de retour, revérifier le générateur, puis finir pièce par pièce (S8).

Pour cette PAC, la cible de ΔT radiateur est la valeur de [A-02], pas 12 K ni 30 % du départ.

### 1.4 Ordre conseillé des opérations

1. Par modules (S2 p.10 à p.12) : d'abord les radiateurs d'une branche entre eux avec leurs tés de réglage, ensuite les 6 branches entre elles à la nourrice, enfin une vérification à chaud. Faire la nourrice d'abord puis les tés défait le réglage de la nourrice (proposition, fondée sur S2 p.9 : chaque réglage perturbe les autres).
2. TA : partir de la vanne la plus éloignée de la pompe et remonter vers elle (S2 p.15, p.16, p.19).
3. Guides grand public : commencer par le radiateur qui chauffe en premier, le freiner, puis suivre l'ordre de montée en température (S9). Les deux visent le même effet : freiner les favorisés, ne jamais étrangler le plus défavorisé, qui reste grand ouvert.
4. Sur une nourrice courte, « le plus loin » n'a pas de sens. On prend comme index la branche au rapport λ le plus faible (définition en 4.1). TA l'admet : si les pertes de charge diffèrent, n'importe quel terminal peut avoir le rapport le plus bas (S2 p.15).

### 1.5 Critère d'arrêt

Formule TA : x = ±100 (tsc - tic) / ((tsc - trc)(tic - tec - aic)), pour ±0,5 K sur la température de pièce à pleine charge. tsc départ, trc retour, tic pièce, tec extérieur de base, aic apport interne. Exemple TA en chauffage 80/60, 20 °C, -10 °C, 2 K : ±10 % (S2 p.14). TA juge sans justification technique les exigences de +0 à +5 % (S2 p.14).

Application à cette installation, avec tic 20, tec -10, aic 2 (calcul avec la formule S2 p.14) :

| Départ / retour | Tolérance |
|---|---|
| 80 / 60 (exemple TA) | ±10,7 % |
| 70 / 60 (radiateurs HT, ΔT 10) | ±17,9 % |
| 65 / 55 | ±16,1 % |
| 55 / 45 | ±12,5 % |
| 55 / 50 | ±25 % |
| 45 / 35 | ±8,9 % |

Proposition : cible ±10 %, ±15 % accepté après deux tours sans gain. Raison : l'erreur de mesure du capteur s'ajoute (précision du YF-B2 non vérifiée).

TA ajoute qu'un sous-débit ne se rattrape pas par la régulation, alors qu'un sur-débit se rattrape en théorie. Un sur-débit sur une branche prive les autres (S2 p.14). Il faut donc limiter les deux.

## 2. Débit nominal de chaque branche, ΔT, débit minimal

### 2.1 Formule

Q (L/h) = P (W) / (1,163 × ΔT (K)). Danfoss donne la forme équivalente : L/h = (W/m²) × m² × 0,86 / ΔT, avec 0,86 = 1/1,163 (S4 p.2). Exemple Danfoss : 55 W/m² × 40 m² × 0,86 / 20 K = 94,6 L/h (S4 p.2). La constante 1,163 Wh/(kg·K) est la chaleur massique de l'eau, connaissance générale non citée par une page lue.

Débits en L/min par puissance de branche (calcul) :

| P branche | ΔT 5 K | ΔT 7 K | ΔT 10 K |
|---|---|---|---|
| 500 W | 1,43 | 1,02 | 0,72 |
| 1000 W | 2,87 | 2,05 | 1,43 |
| 1500 W | 4,30 | 3,07 | 2,15 |
| 2000 W | 5,73 | 4,09 | 2,87 |
| 3000 W | 8,60 | 6,14 | 4,30 |

Repère capteur : 1 L/min (bas de plage du YF-B2) équivaut à environ 700 W à ΔT 10 K et 350 W à ΔT 5 K (calcul). Une branche d'1 kW à ΔT 10 K donne 1,43 L/min, près du plancher du capteur.

### 2.2 ΔT à retenir pour cette PAC

- Daikin AAV1 : pour des radiateurs, départ conseillé 65 °C avec ΔT 10 K, retour vers 55 °C (S1 p.23).
- Annexe du même manuel : ΔT 10 K pour radiateurs haute température (défaut), ΔT 5 K pour plancher, radiateurs basse température et ventilo-convecteurs (S1 p.37, vérifié sur la page rendue).
- Plage de [A-02] : 5 à 15 K, pas de 1 K (S1 p.31).
- Danfoss : 10 à 15 K typique pour une PAC (S4 p.2, document de 2014).
- SuisseEnergie : ΔT supérieur à 5 K à 0 °C extérieur. Valeur optimale 6 K pour radiateurs basse température (moins de 50 °C), vers 2 °C extérieur (S5 p.1 et p.2). Si le ΔT est plus faible que le conseillé, le débit est trop élevé (S5 p.1).
- Conclusion : la règle « 5 à 7 K » vaut pour une PAC basse température. Pour ce module haute température, prendre comme ΔT nominal la valeur de [A-02] lue sur la machine (10 K par défaut).

### 2.3 Puissance des radiateurs

- Les puissances nominales d'un fabricant sont données à ΔT 50 K entre eau moyenne et pièce. Correction : puissance × (ΔT/50)^n avec n d'environ 1,3 pour un radiateur panneau. À ΔT 30 on obtient environ 50 % et à ΔT 20 environ 30 % (S10).
- Cette correction est commune à tous les radiateurs d'une même installation. Pour les parts P_i/ΣP, les puissances nominales suffisent (proposition).
- Si les déperditions des pièces sont connues, elles valent mieux. TA donne l'ordre de grandeur : un terminal surdimensionné de 25 % demande environ 40 % de débit en moins (S2 p.14).
- Écart de la loi à ΔT 50 pour les bas débits : REHVA mesure environ 10 % d'écart avec EN 442 (extrait, E2). Ne pas viser plus fin que cela.

### 2.4 Débit total attendu

Nominal à ΔT 10 K (calcul, capacités nominales 11,2 / 14 / 16 kW de S1 p.36) : 16,1 / 20,1 / 22,9 L/min. À ΔT 5 K : 32,1 / 40,1 / 45,9 L/min. Les courbes ADV17 vont de 15 à 47 L/min (S12), ce qui est cohérent. Autre suffixe que AAV1, donc seulement un repère.

### 2.5 Débit minimal exigé

Non trouvé pour EKHBRD011/014/016 AAV1/AAY1. Faits établis :
- Le manuel AAV1 liste « débit d'eau trop faible » comme cause de manque de capacité (S1 p.34) et indique les erreurs A6 (pompe) et E3 (haute pression) avec « s'assurer que l'eau peut circuler, filtre non bouché » (S1 p.35).
- Il exige 20 L d'eau minimum hors volume interne, à conserver même si toutes les vannes sont fermées (S1 p.11).
- Les courbes de pression disponible de la gamme ADV17 commencent à 15 L/min (S12). Ce n'est pas un débit minimal garanti.
- Autres Daikin : 12 L/min (Altherma 3 R F), 20 L/min (Altherma 3 H F), 6 L/min en chauffage (Altherma 3 M) (extrait, E7). Autre génération, ne pas transposer.
- Où le chercher : fiche technique « Débit d'eau minimal » du module (Daikin France, ou revendeur). Ne pas inventer de valeur dans le mémo : prévoir un paramètre MIN_FLOW à renseigner.

## 3. Mécanique des fluides à vulgariser

### 3.1 La loi carrée

- Perte de charge d'une vanne ou d'un coude : z = ξ · ρ · v²/2, donc proportionnelle au carré de la vitesse et du débit (S11, formule 7 du cahier, pertes singulières). Danfoss le dit simplement : la perte de charge croît comme le carré du débit (S3 PDF p.2).
- Forme pratique : ΔP = k · Q² ou Q = √(ΔP / k). Doubler la différence de pression ne double pas le débit, il le multiplie par 1,41 (calcul).
- Coefficient Kv : débit en m³/h pour 1 bar de perte (fiche de vanne d'équilibrage, extrait). Forme Caleffi : Δp (kPa) = (0,01 · Q (L/h) / Kv)² (extrait). Contrôle de cohérence : Q = 1000 L/h et Kv = 1 donnent 100 kPa, soit 1 bar (calcul).
- Tubes : exposant 1,87 au lieu de 2 (S2 p.12).

### 3.2 Autorité d'une vanne

Autorité = perte de charge de la vanne ouverte / (perte de la vanne + perte du circuit qu'elle règle). Cible usuelle 0,5. Plage 0,3 à 0,5 acceptable, 0,25 en dessous de laquelle le réglage est faible (extrait, E1). La définition simple est jugée incomplète par le manuel TA n°1 (extrait, E1).

Traduction pour le particulier : un té de réglage d'un radiateur proche de la nourrice, sur un réseau peu résistant, agit peu au début de sa course et beaucoup près de la fermeture. Les premiers tours ne servent presque à rien (explication de l'agent à partir de la définition).

### 3.3 Pourquoi un circuit « vole » le débit

Les branches en parallèle sur la nourrice voient la même différence de pression. Chacune prend Q_i = √(ΔP / k_i). Une branche deux fois moins résistante prend 1,41 fois le débit de sa voisine. Une branche quatre fois moins résistante en prend 2 fois (calcul).

Dans un réseau à deux tubes, la différence de pression est nettement plus forte aux premiers robinets qu'au dernier (S3 PDF p.2).

### 3.4 Un robinet thermostatique se ferme : le report de pression

- Avec une pompe à vitesse fixe, la pression croît quand le débit baisse (Grundfos et Xylem, extrait, E8).
- Danfoss mesure sur un radiateur éloigné, robinet statique : à demi-charge, la pression passe de 10,2 à 18,0 kPa (pompe en pression proportionnelle) et le débit grimpe de 33 %. En pression constante, de 10,2 à 27,3 kPa, débit +46 % (S3 PDF p.4). Autre exemple Danfoss : 37 L/h nécessaires, +0,2 bar de pression, 62 L/h obtenus (+67 %) (S3 PDF p.3). Le +33 % est cohérent avec la loi carrée (√(18/10,2) = 1,33, calcul).
- TA, figure 3.3 : on ferme le terminal 3 sur 5. Les autres passent à 102,8 %, 105,4 %, 109,7 % et 109,7 % du débit initial (S2 p.11). L'effet est amorti par les pertes de charge des tuyaux.

### 3.5 Courbe du circulateur et point de fonctionnement

Le débit réel est à l'intersection de la courbe de la pompe H(Q) et de la courbe du réseau H = k_réseau · Q². Quand des branches se ferment, k_réseau monte et le point glisse vers le haut et la gauche : moins de débit total, plus de pression, plus de débit par branche restante. Plus la courbe de pompe est raide, plus l'effet est fort. Ici la pompe module sa vitesse pour tenir un ΔT : les courbes publiées sont les courbes à vitesse maximale (S12 : « valid at maximum pump rpm ») et le manuel ADV17 trace aussi les limites de pression à ΔT 5 K et 10 K (S12).

### 3.6 Exemple chiffré : de combien bougent les autres si on referme une branche

Hypothèses (calcul, modèle jouet, non mesuré) : 6 branches identiques à 4 L/min (24 L/min au total), 20 kPa à la nourrice, tronc commun (PAC, filtre, tuyaux) de 12 kPa à 24 L/min, courbe de pompe H = 55 - 0,0399·Q² en kPa passant par le point de calcul. Courbe de pompe inventée : ce n'est pas celle de Daikin.

| Branches fermées | Pompe à courbe fixe | Pompe qui tient le débit total (ΔT régulé, charge inchangée) | Pompe à pression constante |
|---|---|---|---|
| 1 sur 6 | +11 % (4,46 L/min) | +20 % (4,80) | +6 % |
| 2 sur 6 | +24 % (4,97) | +50 % (6,00) | +12 % |
| 3 sur 6 | +38 % (5,53) | +100 % (8,00) | +18 % |

Formules : débit total tenu, q' = q × N / (N - m) avec N branches et m fermées. Courbe fixe, Q² = H0 / (a + k_tronc + 1/G²) avec G = Σ 1/√k_i des branches ouvertes.

Lecture : les trois sources (TA +3 à +10 %, Danfoss +33 %, ce modèle +6 à +20 % pour une branche sur 6) donnent le même ordre de grandeur. Avec les thermostats qui se ferment, 10 à 20 % de débit en plus sur les autres branches est normal. Prévoir une vérification de l'équilibrage dans cet état au moins une fois, et ne pas déclencher d'alerte sous 25 % de report (proposition).

### 3.7 Vitesse dans un tube

v (m/s) = 21,2 × Q (L/min) / d² (mm), d étant le diamètre intérieur (calcul). Débits pour 0,5 et 1,0 m/s (calcul) :

| d intérieur | 0,5 m/s | 1,0 m/s |
|---|---|---|
| 10 mm | 2,4 L/min | 4,7 L/min |
| 13 mm | 4,0 | 8,0 |
| 16 mm | 6,0 | 12,1 |
| 20 mm | 9,4 | 18,9 |
| 25 mm | 14,7 | 29,5 |

Seuils : réseaux de chauffage entre 0,5 et 1,5 m/s, et 0,4 m/s pour DN20 et moins quand le bruit compte (extrait, E3 et E4, sites non normatifs). Les valeurs du DTU 60.11 vues dans le document Caleffi 08615 concernent le bouclage d'eau chaude sanitaire, pas le chauffage : non utilisées. Seuil de bruit d'un robinet thermostatique en kPa : non trouvé.

## 4. Repérer les circuits favorisés et défavorisés

### 4.1 Indicateur indépendant de la vitesse de pompe

Avec une pompe qui module son débit total, comparer des L/min bruts n'a pas de sens. Calculer, pour chaque branche i :
- part mesurée s_i = Q_i / ΣQ,
- part nominale n_i = P_i / ΣP,
- λ_i = s_i / n_i.

λ_i = 1 : la branche reçoit sa juste part. λ_i supérieur à 1,10 : favorisée. λ_i inférieur à 0,90 : défavorisée. Le λ le plus faible désigne l'index (proposition, dérivée du rapport mesuré/calcul de S2 p.15). Débit nominal d'une branche à la même échelle : Q_nom,i = ΣQ × n_i.

Exemple fictif (calcul) : P = 2000, 1500, 3000, 1000, 2500, 1500 W (ΣP = 11,5 kW). Q mesurés = 5,0, 3,0, 5,5, 2,5, 4,0, 2,0 L/min (ΣQ = 22,0).

| Branche | P (W) | Q (L/min) | Q nominal à même ΣQ | λ |
|---|---|---|---|---|
| 1 | 2000 | 5,0 | 3,83 | 1,31 |
| 2 | 1500 | 3,0 | 2,87 | 1,05 |
| 3 | 3000 | 5,5 | 5,74 | 0,96 |
| 4 | 1000 | 2,5 | 1,91 | 1,31 |
| 5 | 2500 | 4,0 | 4,78 | 0,84 |
| 6 | 1500 | 2,0 | 2,87 | 0,70 |

Branches 1 et 4 favorisées, branche 6 index. Le débit total 22 L/min dépasse de 33 % le nominal à ΔT 10 K (16,5 L/min), soit un ΔT réel d'environ 7,5 K si les 11,5 kW sont émis (calcul).

### 4.2 Autres indices

- Temps de montée en température : les branches qui chauffent en premier sont les favorisées. L'ordre de montée sert de classement (S9). Aucun chiffre de durée trouvé dans les sources ; l'enregistrer en minutes depuis le démarrage.
- ΔT par branche (avec les sondes à venir) : un ΔT supérieur à celui de la PAC indique un sous-débit, un ΔT plus faible un sur-débit (S5 p.1, S6 cas B). Sans sondes, pas d'automatisme.
- Radiateur au toucher (S6) :
  - haut plus chaud que le bas de 10 à 20 °C par grand froid : normal, bon débit ;
  - aussi chaud en haut qu'en bas : trop de débit ;
  - haut froid, bas chaud : de l'air, à purger ;
  - froid sur la plus grande partie, robinet grand ouvert, les autres chauds : pas assez d'eau (obstruction ou déséquilibre, trop d'eau près de la chaufferie).
- Le cas « tiède en haut, froid en bas » demandé n'est pas dans la grille S6. Interprétation : un gradient de 10 à 20 K est normal (S6). Un bas froid avec un haut seulement tiède indique un sous-débit. Un site grand public attribue « chaud en haut, froid en bas » aux boues (extrait, E6), ce qui est une source commerciale à prendre avec précaution. Mesurer avec un thermomètre plutôt qu'au toucher.

## 5. Règle d'ajustement à proposer automatiquement

Tout ce qui suit est une proposition de l'agent, hors la tolérance (S2 p.14) et les attentes tirées de S5 et S9.

1. Un seul réglage par tour. Chaque réglage perturbe les autres (S2 p.9).
2. Mesurer sur une fenêtre de 2 minutes, après stabilisation. Les débits sont acceptés si max/min sur la fenêtre est inférieur à 5 % pour chaque capteur.
3. Cible : tous les λ dans [0,90 ; 1,10].
4. Si λ_max est supérieur à 1,10 : conseiller de fermer la branche au λ le plus élevé. Pas selon l'écart :

   | Écart de λ_max | Pas conseillé |
   |---|---|
   | 10 à 20 % | 1/8 de tour (ou une graduation) |
   | 20 à 40 % | 1/4 de tour (même pas que S9 pour un té de radiateur) |
   | plus de 40 % | 1/2 tour |

5. La branche index (λ_min) reste entièrement ouverte. Jamais étrangler la plus défavorisée. Si elle n'est pas grande ouverte et λ_min < 0,90, l'ouvrir d'un pas avant d'étrangler les autres.
6. Après chaque pas, noter la sensibilité observée (variation de λ par pas) pour dimensionner le suivant. On ne connaît pas la courbe de réglage de ces vannes.
7. Attente avant de remesurer :
   - phase froide, pompe seule ([E-04]=2) : 60 s (proposition ; aucune source, les débits d'eau se stabilisent en quelques secondes) ;
   - phase chaude : 5 min pour les débits. SuisseEnergie attend une demi-heure entre deux itérations de ΔT (S5 p.1) ; S9 donne « quelques minutes » après un pas, 10 à 15 min sans thermomètre, puis 30 à 60 min avant de juger au toucher.
   - Les installations de chauffage réagissent lentement. On ne règle pas en quelques minutes ou quelques heures (S5 p.1).
8. Arrêt :
   - succès : tous les |λ - 1| inférieurs ou égaux à 10 % ;
   - acceptable : inférieurs ou égaux à 15 % après deux tours sans gain ;
   - échec : l'index est grand ouvert et λ_min reste sous 0,85 après avoir freiné toutes les autres branches d'au moins 1/2 tour : réseau trop résistant sur cet index (filtre, air, boues, tés, diamètre, longueur) ou pompe à son maximum. Dans ce cas conseiller de baisser [A-02] pour augmenter le débit total (S1 p.23), de nettoyer le filtre (S1 p.33), ou d'appeler l'installateur.
9. Branches de moins de 2 à 3 L/min : le capteur est près de son plancher de 1 L/min. Juger ces branches au ΔT ou au temps de montée.
10. Niveau radiateur : fermer à fond le té du radiateur le plus rapide, le rouvrir d'un quart de tour, mesurer l'écart d'entrée/sortie, ajuster par petits pas, attendre quelques minutes entre chaque (S9).

## 6. Réglages et vérifications AVANT d'équilibrer

### 6.1 Purge et pression

- Purge, procédure SuisseEnergie : chauffer à fond, arrêter la pompe, attendre une heure, rallumer la pompe, robinets thermostatiques sur 5, purger du radiateur le plus bas au plus haut, refermer dès que l'eau sort sans air, puis contrôler la pression (S7 p.1). Environ 45 min pour 10 radiateurs (S7 p.1).
- Ouvrir tous les robinets thermostatiques pendant la purge (S1 p.32). L'option [E-04]=1 (pompe lente) ou 2 (pompe rapide) aide à chasser l'air (S1 p.24 et p.32).
- Pression : remplir vers 2,0 bar environ (S1 p.13). Elle varie avec la température et doit rester au-dessus de 0,3 bar à froid pour ne pas faire entrer d'air (S1 p.13 et p.34). Au contrôle périodique, vérifier qu'elle dépasse 1 bar (S1 p.33). Maximum 4 bar, soupape à 3 bar (S1 p.11 et p.36). Vase d'expansion de 12 L, prégonflage 1 bar par défaut (S1 p.11).
- Volume d'eau minimum de l'installation : 20 L hors module, même toutes vannes fermées (S1 p.11).

### 6.2 Réseau

- Filtre : nettoyer le filtre du module (S1 p.33). Un filtre bouché ou un robinet fermé fait baisser le débit (S1 p.34). Pot à boue : non couvert par les sources lues.
- Robinets thermostatiques au maximum ou têtes retirées. Tés de réglage entièrement ouverts au départ (S9).
- Noter la position de chaque vanne avant toute modification (tours). Le manuel prévoit des colonnes pour noter les réglages installateur modifiés (S1 p.30).

### 6.3 Pompe

- Pas de mode « vitesse fixe » sélectionnable sur ce module : la pompe est « à moteur DC, pilotée par inverter » (S1 p.36) et tient le ΔT de [A-02] (S1 p.23).
- Phase froide : [E-04]=2, pompe seule à vitesse haute, sans chauffe. Ne pas oublier de remettre [E-04] à 0 (S1 p.24).
- Phase chaude : ne pas toucher [A-02] pendant tout l'équilibrage. Si un ΔT autre que 10 K est souhaité, le choisir avant et recalculer les débits nominaux.
- Ne jamais faire tourner avec des vannes fermées : « Operating the system with closed valves will damage the pump » (S1 p.18).

### 6.4 Demande de chauffe et ECS

- Thermostat d'ambiance réglé haut pour forcer la demande : même démarche que S9 avec une chaudière. Le chauffage peut être demandé tant que la température ambiante (extérieure, d'après le contexte du manuel) est sous 20 °C + [9-02], et il est impossible au-dessus de 24 °C + [9-02] (S1 p.23). Équilibrer par temps frais (sous 15 °C extérieur, proposition).
- ECS : le chauffage de l'eau sanitaire ne peut pas tourner en même temps que le chauffage (S1 p.24). Par défaut stockage de nuit à 1:00, désinfection le vendredi à 23:00 (S1 p.30). Désactiver l'ECS avec la touche ECS de la télécommande (schéma ECS de l'annexe S1 p.38). Manipulation à valider sur la machine.
- Abaissement automatique actif par défaut de 23:00 à 5:00, départ abaissé de 5 K ([5-02]) (S1 p.20, p.22, p.30). Ne pas mesurer dans cette plage.
- Quand les mesures s'effondrent ensemble, c'est l'ECS, un dégivrage ou un arrêt de pompe, pas un défaut du réseau (règle R0 en section 10).

### 6.5 Loi d'eau pendant l'équilibrage

Proposition : relever la consigne de départ que la loi donne à la température extérieure du jour (lecture télécommande, S1 p.32), puis la figer (loi d'eau coupée) le temps de l'équilibrage, pour ne pas faire bouger le ΔT sous les mesures. L'utilisateur peut décaler la loi d'eau de ±5 K (S1 p.21). Son arrêt par la télécommande dépend du niveau de permission [0-00] (S1 p.19, à vérifier sur la machine). Remettre la loi d'eau à la fin.

## 7. Loi d'eau de la Daikin Altherma HT 1re génération (EKHBRD AAV1/AAY1)

### 7.1 Paramètres (S1 p.21 et p.30)

| Réglage | Nom | Défaut | Plage |
|---|---|---|---|
| [3-00] | température extérieure basse, Lo_A | -10 °C | -20 à 5 °C |
| [3-01] | température extérieure haute, Hi_A | 15 °C | 10 à 20 °C |
| [3-02] | consigne de départ à Lo_A, Lo_Ti | 70 °C | 25 à 80 °C |
| [3-03] | consigne de départ à Hi_A, Hi_Ti | 45 °C | 25 à 80 °C |

- Lo_Ti doit rester supérieur à Hi_Ti. Si [3-03] est réglé plus haut que [3-02], c'est [3-03] qui est toujours utilisé (S1 p.21).
- Décalage utilisateur : plus ou moins 5 K sur la consigne calculée (S1 p.21).
- Limites de sécurité : [C-00] départ maximal, défaut 80 °C, plage 37 à 80 ; [C-01] départ minimal, défaut 25 °C, plage 25 à 37 (S1 p.31).
- Chauffage possible tant que T_ext < 20 °C + [9-02] (S1 p.23).
- Le manuel conseille la loi d'eau : consommation plus basse qu'avec un départ fixe, moins de marche/arrêt avec un thermostat (S1 p.21).

### 7.2 Représentation graphique

Courbe en deux paliers reliés par une droite (figure S1 p.21, relue sur la page rendue) :
- T_ext ≤ Lo_A : consigne = Lo_Ti.
- T_ext ≥ Hi_A : consigne = Hi_Ti.
- Entre les deux : Tt = Lo_Ti - (Lo_Ti - Hi_Ti) × (T_ext - Lo_A) / (Hi_A - Lo_A), plus le décalage.

Exemple aux défauts, à 0 °C extérieur : 70 - 25 × 10/25 = 60 °C (calcul). Tracer cette courbe avec la bande ±5 K, puis le point de fonctionnement réel (T_ext, T_départ lue).

### 7.3 Exemples de l'annexe du manuel (S1 p.37)

Lecture faite sur la page rendue du PDF (la mise en page du texte extrait est ambiguë). [3-00] = -10 et [3-01] = 15 dans tous les cas.

| Émetteur | ΔT [A-02] | Loi d'eau [3-02] / [3-03] | Départ fixe |
|---|---|---|---|
| Plancher chauffant | 5 K | 40 / 25 | 35 °C |
| Radiateurs haute température | 10 K (défaut) | 70 / 45 | 65 °C |
| Radiateurs basse température | 5 K | 55 / 40 | 50 °C |
| Ventilo-convecteurs | 5 K | 50 / 35 | 45 °C |

### 7.4 Ce que départ et retour permettent de conseiller

Le module lit déjà départ et retour (S1 p.32). Interprétations de l'agent (la pompe tient [A-02] d'après S1 p.23 et S12) :
- ΔT mesuré proche de [A-02], pièces confortables : réglage cohérent. Tenter d'abaisser la courbe d'un cran.
- ΔT durablement supérieur à [A-02] : la pompe ne suit plus (vitesse maximale) ou le réseau est trop résistant. Contrôler filtre, air, vannes fermées (S1 p.34). Ne pas monter la courbe pour compenser.
- ΔT durablement inférieur à [A-02] : débit trop fort pour la charge (S5 p.1), ou charge très faible.
- Abaisser la courbe tant que les pièces restent confortables : baisser [3-02] et [3-03] ou le décalage par pas de 1 à 2 K, attendre au moins un à deux jours (proposition ; S5 p.1 rappelle l'inertie). Une courbe plus basse améliore le rendement d'une PAC (S5 p.2, extrait pour le rendement).
- Remonter d'un cran si une pièce reste froide alors que sa branche a λ dans la tolérance.

## 8. Pièges classiques et sécurité

- Ne jamais fermer tous les départs avec la PAC en marche. Risques : pompe endommagée avec des vannes fermées (S1 p.18), erreurs A6 et E3 (S1 p.35), manque d'eau en circulation (S1 p.34). Les schémas du manuel prévoient une vanne de by-pass fournie sur site avec plusieurs boucles (S1 p.11). Vérifier qu'elle existe ici (non vérifié sur place). Certains manuels Daikin récents règlent le by-pass à débit minimal + 2 L/min (extrait, E7, autre génération).
- Toujours garder au moins une branche entièrement ouverte pendant les essais (règle R9).
- Le sifflement ou le bruit d'eau vient d'une vitesse trop forte ou d'une pression trop forte sur un robinet. SuisseEnergie le relie à un débit trop élevé (S5 p.1). Vitesse : voir 3.7. Seuil de pression sur un robinet thermostatique : non trouvé.
- Radiateur froid avec robinet grand ouvert alors que les autres sont chauds : manque d'eau ou boue, pas un défaut de thermostat (S6 cas D). Un désembouage se confie à un professionnel (extrait, E6).
- Les turbines YF-B2 ajoutent une perte de charge, valeur inconnue (non vérifié). Les laisser en place en régime normal pour que l'équilibrage reste vrai.
- Eau très chaude à la purge, surtout sur une installation ancienne : gants (S7 p.1). Départ jusqu'à 80 °C (S1 p.36).
- Réglages marqués « non applicables, ne pas changer » : ne pas y toucher (S1 p.18 et p.30). Noter toute valeur modifiée.
- Un thermostat qui bat (marche/arrêt rapide) rend les mesures instables : le mémo doit attendre la stabilité (règle R1).
- Précision des mesures : le YF-B2 est donné pour 1 à 25 L/min. Sa précision et le facteur K sont à confirmer avant l'équilibrage (étape A1 du plan).

## 9. Proposition de déroulé en étapes à cocher (24 étapes)

### Phase 1. Préparation
- [ ] 1.1 Choisir un jour où l'extérieur est sous 15 °C, hors fenêtre de 23:00 à 5:00 et hors vendredi soir (abaissement, stockage ECS, désinfection par défaut).
- [ ] 1.2 Étalonner les 6 YF-B2 (facteur K, zéro) et noter l'incertitude. Fixer le seuil de bas débit (2 à 3 L/min).
- [ ] 1.3 Purger les radiateurs (pompe seule possible avec [E-04]), robinets thermostatiques ouverts. Contrôler la pression (plus de 1 bar) et nettoyer le filtre du module.
- [ ] 1.4 Têtes thermostatiques au maximum ou retirées, tés de réglage et vannes de nourrice entièrement ouverts. Noter chaque position.
- [ ] 1.5 Noter les réglages d'origine : [A-02], [3-00] à [3-03], décalage, [C-00], [C-01]. Désactiver l'ECS à la télécommande.
- [ ] 1.6 Saisir la puissance P_i de chaque branche (somme des radiateurs, nominale ou déperditions). Fixer ΔT nominal = valeur de [A-02].

### Phase 2. Mesures de départ
- [ ] 2.1 Phase froide : [E-04]=2, attendre 60 s, relever Q_i. Vérifier que ΣQ n'est pas nul (sinon la vanne trois voies est sur l'ECS).
- [ ] 2.2 Remettre [E-04]=0 (cocher la remise à zéro).
- [ ] 2.3 Phase chaude : thermostat haut, attendre 30 à 60 min. Relever Q_i, ΣQ, départ, retour, T_ext. Éliminer toute mesure où ΣQ s'est effondré.
- [ ] 2.4 Calculer λ_i. Désigner la branche favorisée (λ max) et l'index (λ min). Classer l'ordre de montée en température.

### Phase 3. Réglage
- [ ] 3.1 Si besoin, régler d'abord les radiateurs d'une même branche (ΔT ou température), tés fermés puis rouverts d'un quart de tour pour le plus rapide.
- [ ] 3.2 Laisser la branche index entièrement ouverte.
- [ ] 3.3 Fermer d'un pas la branche λ max (1/8, 1/4 ou 1/2 tour selon l'écart) et noter la position.
- [ ] 3.4 Attendre la stabilisation (60 s à froid, 5 min à chaud).
- [ ] 3.5 Relire Q_i, recalculer λ_i et appliquer les règles de la section 10.
- [ ] 3.6 Répéter 3.3 à 3.5, une vanne à la fois, jusqu'à |λ - 1| ≤ 10 % (15 % accepté après deux tours sans gain).
- [ ] 3.7 Noter les positions finales de toutes les vannes (tours).

### Phase 4. Vérification
- [ ] 4.1 Nouvelle phase froide ([E-04]=2) pour confirmer λ, puis remettre [E-04]=0.
- [ ] 4.2 Remettre les têtes thermostatiques en service et mesurer à chaud après 1 à 2 h.
- [ ] 4.3 Essai « une branche se ferme » : fermer une seule branche, jamais plus, et vérifier que les autres restent dans ±15 % de leur λ et que ΣQ reste au-dessus du seuil MIN_FLOW.
- [ ] 4.4 Contrôler les pièces à 24 h et noter les écarts de température.

### Phase 5. Loi d'eau
- [ ] 5.1 Enregistrer 3 à 7 jours : T_ext, consigne, départ, retour, ΔT, pièces.
- [ ] 5.2 Si ΔT proche de [A-02] et pièces confortables : baisser la courbe de 1 à 2 K (décalage ou [3-02] et [3-03]), attendre 1 à 2 jours.
- [ ] 5.3 Si une pièce manque de chaleur : contrôler d'abord le λ de sa branche, puis seulement remonter la courbe d'un cran.
- [ ] 5.4 Remettre la loi d'eau et l'ECS dans leur état de service, consigner la configuration finale.

## 10. Règles de conseil automatique

Entrées : Q_i (L/min) de chaque branche, P_i (W), ΣQ, ΣP, ΔT_nominal = [A-02], T_départ et T_retour de la PAC (télécommande), T_ext.
Calculs : s_i = Q_i/ΣQ, n_i = P_i/ΣP, λ_i = s_i/n_i, Q_nom,i = ΣQ × n_i, Q_total_nominal = ΣP / (1,163 × ΔT × 60).
Seuils proposés (propositions) : voir les valeurs entre crochets, à rendre paramétrables.

| Règle | Si | Alors |
|---|---|---|
| R0 validité | ΣQ chute de plus de 50 % en moins de 1 min, ou ΣQ nul | Invalider la mesure : ECS, dégivrage ou arrêt de pompe. Ne rien conseiller. |
| R1 stabilité | Sur 2 min, max/min d'un Q_i supérieur à 5 % | Message « attendre », aucun conseil. |
| R2 plage capteur | Q_i < 2 L/min ou Q_i > 25 L/min | « Hors plage utile du capteur, juger cette branche par le ΔT ou le temps de montée. » |
| R3 favorisée | λ_max > 1,10 et mesure stable | Conseiller de fermer d'un pas la branche concernée : 1/8 tour si l'écart est de 10 à 20 %, 1/4 de 20 à 40 %, 1/2 au-delà. Une seule branche par tour. |
| R4 défavorisée non ouverte | λ_min < 0,90 et sa vanne n'est pas grande ouverte | Conseiller de l'ouvrir d'un pas, avant toute autre action. |
| R5 défavorisée ouverte | λ_min < 0,90, vanne grande ouverte | Appliquer R3 à la branche λ_max. Si plus aucune branche ne dépasse 1,10, passer à R7. |
| R6 arrêt | Tous les \|λ - 1\| ≤ 0,10 | « Équilibré. » Noter les positions. Accepter ≤ 0,15 après 2 tours sans gain. |
| R7 échec | Index grand ouvert, λ_min < 0,85 après que toutes les autres aient été freinées d'au moins 1/2 tour | « Réseau trop résistant sur la branche k. » Contrôler filtre, air, boues, tés, diamètre. Option : baisser [A-02] pour augmenter le débit total. |
| R8 attente | Dernier réglage depuis moins de 60 s (froid) ou 5 min (chaud) | Pas de nouveau conseil. |
| R9 sécurité | Le pas proposé laisserait moins de 2 branches ouvertes, ou ΣQ estimé sous MIN_FLOW | Ne pas proposer. Jamais de consigne « tout fermer ». MIN_FLOW est inconnu : demander la valeur Daikin. |
| R10 report normal | Une branche fermée par ses thermostats et les autres montent de moins de 25 % | Aucune alerte (report attendu, voir 3.6). |
| R11 vitesse | Vitesse calculée v = 21,2 × Q_i/d² supérieure à 1 m/s, ou à 0,5 m/s pour d ≤ 13 mm | Alerte « risque de bruit » (seuils non normatifs). |
| R12 ΔT PAC haut | ΔT (départ - retour) > [A-02] + 1,5 K pendant plus de 15 min | « La pompe ne suit plus ou réseau trop résistant : filtre, air, vannes. » Ne pas monter la courbe. |
| R13 ΔT PAC bas | ΔT < [A-02] - 2 K pendant plus de 15 min, branches équilibrées | « Débit trop fort pour la charge ou charge faible. » |
| R14 courbe | ΔT proche de [A-02], pièces confortables | « Courbe abaissable de 1 à 2 K. » Attendre 1 à 2 jours avant de recommencer. |
| R15 inconfort | Une pièce sous consigne et λ de sa branche dans [0,90 ; 1,10] | « Remonter la courbe d'un cran. » Si λ hors tolérance : appliquer d'abord R3 ou R4. |

## Annexe A. Ce que je n'ai pas pu vérifier

- Débit minimal en L/min du module EKHBRD011/014/016 AAV1/AAY1. Non présent dans le manuel d'installation anglais (pages 1 à 40). Le texte français et les manuels ABV1/ADV17 n'ont pas été relus ligne à ligne pour ce chiffre. À demander à Daikin ou au revendeur.
- Courbe de pression disponible de l'AAV1 : absente du manuel. Les courbes lues (S12) sont celles de l'ADV17/ADY17. Autre suffixe.
- La touche ECS précise pour couper l'ECS : lue sur le schéma d'annexe, non essayée. [E-04]=2 non essayé sur la machine : on ignore dans quelle position la vanne trois voies se trouve alors.
- Si le module est équipé d'un by-pass fourni sur site : à vérifier sur place.
- Précision, facteur K et perte de charge du YF-B2 : fiche constructeur non consultée.
- Courbes de réglage (tours en fonction de Kv) des vannes de la nourrice et des tés : types inconnus, donc pas en tours précis.
- Seuil de bruit en kPa d'un robinet thermostatique : non trouvé (la recherche n'a pas confirmé les 20 kPa souvent cités).
- Seuils de vitesse pour le chauffage dans le DTU 65.11 : non trouvés. Les valeurs données viennent de sites non normatifs (extrait).
- Délais de stabilisation thermique chiffrés : peu de sources. Les durées de 5 min, 30 min et 1 à 2 jours sont des propositions de l'agent, étayées par S5 et S9 mais pas mesurées sur cette installation.
- Sources en « extrait » (E1 à E8) : lues seulement dans le résumé de la recherche, pages non ouvertes.
- Les sources des sites 403 (Xpair, manualshive, Danfoss HPBV) n'ont pas pu être lues.
- Les puissances de l'exemple en 3.6 et 4.1 sont des données inventées pour illustrer. Le modèle de pompe en 3.6 n'est pas celui de Daikin.
- Lecture de l'annexe S1 p.37 : confirmée sur l'image rendue de la page. Les numéros de page sont ceux imprimés dans le manuel (page PDF moins 3).

## Annexe B. Sources

Lues (page ouverte ou PDF téléchargé et lu) :
- S1 Daikin, manuel d'installation EKHBRD011~016AAV1+Y1, réf. 4PW54465-1C, anglais. https://www.daikin.ch/content/dam/document-library/installation-manuals/heat/air-to-water-heat-pump-high-temperature/ekhbrd-av1/EKHBRD011-016AAVY1_4PWEN54465-1C_Installation%20manuals_English.pdf
- S2 TA Hydronics (IMI), « Balancing of Distribution Systems », manuel n°2. https://inspectapedia.com/heat/Balancing-of-Distribution-Systems.pdf
- S3 Danfoss et Grundfos, « New ways of balancing two-pipe systems ». https://assets.danfoss.com/documents/latest/46025/AM175286404746en-010201.pdf
- S4 Danfoss, note technique VFGWG114 « Guide d'optimisation du débit et de la pression différentielle » (08/2014), copie Richardson. https://www.richardson.fr/files/richardson/technical_document/cdf/790277_doc131186404734.pdf
- S5 SuisseEnergie (OFEN), « Optimiser le débit volumique » (11.2021). https://pubdb.bfe.admin.ch/fr/publication/download/9974
- S6 energie-environnement.ch, « Comment savoir si un radiateur fonctionne bien ? » (10.2010). https://www.energie-environnement.ch/fichiers/info_pdf/ausculter_les_radiateurs.pdf
- S7 SuisseEnergie, « Purger les radiateurs en automne » (11.2021). https://pubdb.bfe.admin.ch/fr/publication/download/9981
- S8 Heat Geek, « Balancing heating systems: the ultimate guide ». https://www.heatgeek.com/articles/balancing-heating-systems-the-ultimate-guide
- S9 tado, « How to balance radiators ». https://www.tado.com/en/blog/how-to-balance-radiators
- S10 Expertsure, « Heat pump radiators ». https://www.expertsure.com/uk/heat-pumps/heat-pump-radiators/
- S11 Caleffi, cahier Hydraulique 2, « Les pertes de charge dans les installations ». https://www.caleffi.com/sites/default/files/media/external-file/Hydraulique_2_FR_Les%20pertes%20de%20charge%20dans%20les%20installations.pdf
- S12 Daikin EKHBRD ADV17/ADY17 : manuel 4PEN402191-1B (courbes de pression disponible, pompe qui tient un ΔT fixe) https://www.daikin.co.uk/content/dam/document-library/installation-manuals/heat/air-to-water-heat-pump-high-temperature/ekhbrd-adv17/EKHBRD011-014-016ADV17,DY17_4PEN402191-1B_Installation%20manual_English.pdf et schéma 3D097345 https://www.daikin.es/content/dam/MDM/TechnicalDrawings/HEATING/EKHBRD-ADY17/EN/EKHBRD-ADY17_statpres_3D097345_EN.pdf
- S13 Forum OpenEnergyMonitor, « Daikin Altherma 3 pump limitation » (Altherma 3, témoignages, valeur faible, non citée pour un chiffre). https://community.openenergymonitor.org/t/daikin-altherma-3-pump-limitation/29714

En extrait seulement (résumé de recherche, page non ouverte) :
- E1 Autorité de vanne. https://www.engineeringtoolbox.com/control-valve-authority-d_1066.html ; manuel TA n°1 (extrait via Scribd).
- E2 REHVA, EN 442. https://www.rehva.eu/rehva-journal/chapter/can-we-still-trust-in-en-442-new-operating-definitions-for-radiators-part-1-measurements-and-simulations
- E3 abcclim, vitesses dans les réseaux. https://www.abcclim.net/estimation-diametre-tuyauterie.html
- E4 enseignons.be, vitesse et acoustique. https://www.enseignons.be/preparation/download/65418
- E5 Screwfix, équilibrage des radiateurs. https://www.screwfix.com/guides/heating-plumbing/radiators/how-to-balance-radiators
- E6 jechange.fr, chaud en haut froid en bas. https://www.jechange.fr/energie/gaz/news/radiateur-chaud-en-haut-froid-en-bas-circuit-encrasse-15-pourcent-gaz
- E7 Débits minimaux d'autres Daikin. https://manualshive.com/en/manual/daikin/altherma-3-r-f/501217?page=36 et https://manualshive.com/en/manual/daikin/altherma-3-h-f/3231459?page=26
- E8 Grundfos et Xylem, courbe de pompe et vannes thermostatiques. https://www.xylem.com/en-uk/resources/tip-sheets/how-to-choose-the-correct-speed-control-for-heating-systems/
