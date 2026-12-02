# Passation : Range Extender sur Ethernet (PR amont et commande), 28/11/2026
Branche : development · Dernier commit : b084119d4 docs(rgx): conception et plan de la commande RgxEthernet, dossier DNS IPv6 (poussé)
Non commités, de cette conversation : `tasks/plans/rgx-ethernet-uplink.md` (une amélioration ajoutée) et ce fichier.
Non commités, PAS de cette conversation : `outils_docs/` (organigramme, DEBITS_PAC.md), six autres plans,
`debits-pac-deux-cartes.md`, des lignes de `tasks/README.md` et `tasks/lessons.md`. Defines Berry : à l'utilisateur.

Consigne de l'utilisateur pour ce chantier : expliquer précisément chaque modification en la montrant, pour apprendre.

| # | Demande | Statut | Preuve | Reste à faire |
|---|---|---|---|---|
| 1 | Analyser la discussion 25280, planifier, coder le PR 1 | ✅ | commits 633d47d91, ebea4d42e, 6667f137e | rien |
| 2 | Compiler et essayer sur cartes | 🔶 | `rgx-ethernet-uplink.md`, A2 et A3 | essai ESP32-P4 (demander) ; essai B abandonné |
| 3 | Publier le PR 1, puis le commentaire et l'adresse noreply par worktree | ✅ | PR amont 25354 ; commentaire 19985274 | relectures à leur arrivée (aucune après le push du soir) |
| 4 | Suivre les réponses, relectures et remarques comprises | ✅ | 5911e7a39, banc 25/25 ; « on coche » dans b084119d4 | rien |
| 5 | Commits et push | ✅ | jusqu'à b084119d4, `origin` égal | rien |
| 6 | « fais les améliorations » | 🔶 | b084119d4 : commande préparée, dossier DNS écrit, `esp_netif_set_default_netif` abandonné | coder la commande ; reproduire puis publier le DNS |
| 7 | Rappel de retour au plan précédent | ✅ | `rgx-ethernet-commande.md`, A6 et en-tête | rien |
| 8 | « ok pour les trois » | ✅ | plan et conception (b084119d4) | redémarrage au passage à 0, compilation hors page Build, exécution native |
| 9 | `/fin-de-session` et nouvelle conversation | ✅ | ce fichier ; onglet : voir le compte rendu | envoyer les deux messages ci-dessous |
| 10 | Réaliser A1 à A3 | ❌ | plan à 0/29 | dans la nouvelle conversation |

## Actions interrompues
Aucune. Aucun build lancé depuis la rédaction des plans, aucun processus pio ou scons au dernier contrôle.

## Prochaine action (une seule, précise)
Envoyer `/suivi suivre rgx-ethernet-commande`, puis « réalise A1 à A3 en exécution native ».
Préalables vérifiés le 28/11 : `extensions.worktreeConfig=true`, ni branche `rgx-ethernet-commande` ni dossier
`../Tasmota-pr-rgx-cmd`, base `rgx-ethernet-uplink` à 6667f137e, worktree du PR 1 propre.

## À lire en premier (dans l'ordre)
1. `tasks/plans/rgx-ethernet-commande.md`
2. `docs/superpowers/specs/2026-11-28-rgx-ethernet-commande-design.md`
3. Mémoire `feedback_pr_amont_changelog.md`

## État des cartes (relevé pendant les essais du PR 1, non relu depuis)
Carte du grenier : firmware du fork, voie Ethernet, Wi-Fi client coupé, AP `-GATEWAY`. Wemos d'essai revenue sur son
réseau d'avant les essais. Demander avant de toucher à une carte, le P4 (maître du garage) en particulier.

## En attente d'un accord
Mise à jour de la skill `poste-message-github` (amélioration `[projet]` du plan du PR 1).

## Pièges rencontrés
- En-tête de `xdrv_58_range_extender.ino` (environ lignes 1 à 95) : mot de passe d'exemple, ne pas l'afficher.
  `Rgx`, `RgxSSID`, `RgxPassword`, `RgxAddress` : jamais sans filtrer la sortie.
- Un résumé de compactage avait perdu la condition de `CmndRgxState` : relire la fonction avant de proposer un choix.
- Un dièse devant un PR amont dans un message de commit du fork crée une référence publique chez le projet.
- Adresse noreply à régler dans chaque nouveau worktree de PR, avant le premier commit, sans l'afficher.
- Dépôt partagé : indexer par morceaux `lessons.md` et `README.md` (index des plans régénéré dans un dossier
  temporaire à partir de HEAD et de ses seuls plans). Jamais `git add -A`, `stash` ni `--force`.
- Un motif d'adresse MAC trop large prend une plage horaire (`hh:mm:ss-hh:mm:ss`) pour une adresse.
