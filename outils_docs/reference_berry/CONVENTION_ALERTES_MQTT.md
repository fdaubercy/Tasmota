# Convention d'alerte MQTT (cartes Tasmota)

Convention commune à tous les dépôts, choisie par l'utilisateur le 19/12/2026. La référence complète (niveaux,
exemples, réception, droits du broker) est dans le dépôt serveurs-pi : `C:/Users/fdaub/Documents/Github/serveurs-pi/docs/convention-alertes-mqtt.md`. Toute modification se fait là-bas ;
ce fichier n'en garde que l'essentiel.

- Sujet : `alerte/<appareil>/<type>` ; `<type>` en minuscules, chiffres et `_`, nommé d'après la cause.
- Charge : `{"etat":"ON|OFF","niveau":"info|attention|critique","type":"<type>","message":"<phrase courte, sans secret>","ts":<secondes UTC>}`.
- Toujours retenue, à `ON` comme à `OFF` ; la fin d'alerte est un `OFF` sur le même sujet.
- Au démarrage, republier l'état de chaque type connu (`OFF` si tout va bien).
- L'état détaillé reste sous `tele/` ; le LWT ne change pas (le récepteur commun le traduit en `alerte/<appareil>/hors_ligne`).

## Dans ce dépôt

- `<appareil>` = le `%topic%` de la carte, barres comprises (`cave/serveur-rly-cave`, `garage`).
- Carte sans Berry : règle `Publish2` (retenu), firmware inchangé ; `%topic%` et `%utctime%` sont des variables de règle :
  `ON Switch1#State=1 DO Publish2 alerte/%topic%/niveau_haut {"etat":"ON","niveau":"critique","type":"niveau_haut","message":"Niveau haut atteint","ts":%utctime%} ENDON`
- Carte avec Berry : une fonction commune à créer dans `data/fs/logFonctions.be` (plan `alertes-communes` A5 de serveurs-pi),
  sujet construit depuis `tasmota.cmd("Topic")`, publication retenue ; `mqtt.publish` n'a que la QoS 0 (accepté) ;
  `ts` en secondes (entiers de 32 bits).
- À migrer : `tele/cave/serveur-rly-cave/ALERTE_POMPE` (non retenu, sans fin) devient `alerte/cave/serveur-rly-cave/pompe_defaut` ;
  `COPROCESSEUR` et `INCLINAISON<id>` restent sous `tele/` pour le détail et lèvent en plus une alerte. Ancien sujet gardé
  jusqu'à vérification du nouveau.

