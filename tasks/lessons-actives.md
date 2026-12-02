<!-- lessons-actives source_lignes=304 date=2026-11-30 -->
# Leçons actives Tasmota (détail : lessons.md)
Chaque thème a 3 récidives ou plus : à la suivante, proposer un contrôle mécanique (hook ou banc).

## Berry solidifié et chargement sur carte
- Aucune variable nommée comme un builtin, pas de `{n,m}` en regex, appel par `xxxFonctions.nom`, `import` en tête, globale dans `globs`, module dans `custom_berry_solidify` de chaque env ; un controleXxx déclare sa globale par `var` ; `demarrage.leds()` exige "ledsFonctions" dans `importe`. Seuls berry.exe strict, verificateur-solidification, la page Build et le journal de démarrage de la carte font foi | dernier incident 2026-11-29 | récidives 22## Affirmer seulement ce qui est lu
- Commande, runtime, clé, rôle, blocage, origine d'un fichier : relire la fonction dans le tour (appelants, lecteur, garde, `stat`), jamais le bon sens, une doc, un sous-agent ou un résumé de compactage ; lire la fin d'un journal avant de le citer | dernier incident 2026-11-29 | récidives 21## Cadrer avant d'agir
- Demander carte, env, journal visé, référence du matériel, cotes, architecture (cartes, écran, liaison) avant de coder ou compiler ; lister les tâches d'abord ; choix visuel sur image ; appliquer aussitôt la lecture de l'utilisateur sans argumenter | dernier incident 2026-11-29 | récidives 19
## Preuve et faux vert
- Un vert montre la ligne qui l'a rendu vert : témoin qui DOIT échouer, mutant, données copiées sur l'écrivain réel. Lancer le banc et lire son code de sortie ; relancer les bancs qui lisent un fichier modifié avant de cocher ; un banc à faux client ne prouve pas le chemin | dernier incident 2026-11-30 | récidives 19## Sessions parallèles et git
- `git commit -- <chemins>`, relire `git show --stat HEAD`, pousser `<sha>:development`, jamais stash/checkout/reset ni `git add -A`. Fichier ou commit inconnu = autre session ; après une limite ou une reprise : ListAgents, journal reprise_limite, état réel de la carte avant d'écrire | dernier incident 2026-11-28 | récidives 18## Builds et pio
- Tester l'absence de pio/scons DANS la commande qui édite `data/` ou lance un outil lourd, abandon sinon, filtre par nom d'exécutable. Compiler par la page Build (:7700). `PYTHONIOENCODING=utf-8` pour tout outil Python de PlatformIO redirigé (pio, esptool) | dernier incident 2026-11-29 | récidives 17
## Secrets
- Jamais afficher un dict serveur/wifi/mqtt/ftp, un `#define` de mot de passe, un contexte `-A/-B`, la sortie d'une commande Rgx* ou d'un outil PC (jeton) : clés nommées une à une, numéros de ligne, ou filtre `pass|pwd|mdp|key|token|jeton` en dernier. Sous-agent : pas de diff en clair du .h ni des persists. controleur-secrets seul, commit au message suivant ; accord avant de modifier ces fichiers | dernier incident 2026-11-30 | récidives 17
## Commits
- Inclure override.ini, user_config_override.h, modules.h ; aucun Co-Authored-By ; PR amont : noreply dès le 1er commit, pas de `#N` nu dans un message du fork ; ne rien exclure en silence | dernier incident 2026-11-28 | récidives 15
## Persist et cartes en ligne
- Changer un persist : supprimer persist et autoexec, redémarrer, renvoyer, relire, puis les pages métier. Réduire un bloc exige activation OFF. `Topic`/`Hostname` en dernier. Avant flash : CFG_HOLDER, AdcParam, réglages de la carte réelle | dernier incident 2026-11-26 | récidives 13
## Essais réseau sur cartes
- Avant WebQuery, Br à socket, esptool ou appel esclave vers maître : identifier la carte sans reset, vérifier la cible, essayer le chemin une fois depuis la position réelle (console série). Témoin jugé par l'autre bout, client pilotable par le PC d'abord. Ne jamais proposer de toucher l'AP du Range Extender | dernier incident 2026-11-30 | récidives 12
## Pages web et sondes
- Voir la page dans Chrome (mesures) ; sondes qui attendent une condition ; relancer l'outil avant l'essai utilisateur | dernier incident 2026-11-14 | récidives 10
## FS OTA
- Comparer UfsFree et l'identité de l'image avant l'envoi ; supprimer les fichiers absents de l'image | dernier incident 2026-11-23 | récidives 5
## Écriture et langue
- `\b`, `\n`, `\\` via heredoc se corrompent : outil Edit, puis grep des caractères de contrôle. Message final en français | dernier incident 2026-11-15 | récidives 8
