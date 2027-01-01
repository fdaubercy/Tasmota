# Tasmota (fork personnel) — regles de ce depot

> Ces regles ne valent QUE pour ce depot. Elles completent `~/.claude/CLAUDE.md`
> et, en cas de contradiction, elles priment ici.
>
> **Ce fichier est auto-suffisant.** Il ne suppose PAS que le `~/.claude/CLAUDE.md`
> global soit present : sur un autre poste, il ne le sera pas. Tout ce qui est
> necessaire pour travailler correctement sur ce depot est ici ou pointe d'ici.

## AU DEMARRAGE DE CHAQUE SESSION — a lire avant toute action

Une session demarre **froide** : elle ne se souvient d'aucun echange precedent. Tout ce
qui survit est ecrit dans ces fichiers. Les lire N'EST PAS optionnel — c'est ce qui
remplace la memoire.

1. **`tasks/lessons.md`** — le journal des erreurs deja commises et des regles qui en
   decoulent. Le hook `SessionStart` en injecte la synthese (`tasks/lessons-actives.md`) et les entrees plus recentes ;
   **avant de toucher a un sujet, y chercher par mot-cle** (grep), sans le lire en entier (plus de 230 Ko). Chaque entree
   est une erreur passee a ne pas refaire.
2. **`tasks/reprise-modbus-garage.md`** — ce qui reste du chantier ModBus : cibles = les 3 modules GARAGE (maitre
   P4, cuve, rideau) et le portail de jardin ; le grenier est en sommeil. Lire son encadre « SI TU REPRENDS A FROID ».
   Travail sur **`development`**. L'ancienne reprise (« grenier ») est dans `tasks/archive/`.
3. **`outils_docs/reference_berry/SOLIDIFICATION_BERRY.md`** — le mecanisme complet, les pieges, l'etat reel et la regle des fichiers
   de carte (§3 et §7), a lire des que le sujet Berry/solidification arrive.
4. **`outils_docs/reference_berry/PROTOCOLE_MODBUS.md`** — a lire des que le sujet ModBus arrive : carte
   des registres de la carte 16 relais (§8) et architecture de synchronisation (§9).
5. **`tasks/plans/`** — plans de travail suivis (`statut: actif`, format `tasks/plans/_FORMAT.md`) :
   le mod `suivi-plan` en injecte le resume en debut de conversation ; sans le mod, lire le plan actif.
6. **`outils_docs/INDEX.md`** — l'aiguillage : quelle situation -> quel fichier lire, et rien d'autre. **Non importe : le lire** avant de
   chercher un document, un outil ou une procedure, et avant d'agir sur un sujet qu'aucune ligne ci-dessus ne couvre.

Si le demarrage affiche une ligne `fork : N commit(s) de retard sur upstream/development`,
c'est le hook de detection : voir la section « Synchro du fork » plus bas. **Ne pas lancer
la synchro de sa propre initiative**, et surtout pas dans une branche de chantier.

**Apres chaque correction de l'utilisateur**, ajouter immediatement une entree a
`tasks/lessons.md` au format `[YYYY-MM-DD] | ce qui s'est mal passe | regle a suivre`.
Append uniquement, ne jamais supprimer une entree.

## Graphify : exemption COMPLETE

**`/graphify --update` ne doit PAS etre lance avant un commit sur ce depot, et aucune carte des connaissances
(`graphify-out/`) n'y est creee** : les deux regles globales (pre-commit, « cree la carte si elle n'existe pas ») ne
s'appliquent pas ici. L'aiguillage des documents est `outils_docs/INDEX.md`.

La regle globale l'impose sur mes projets ; ce depot y deroge explicitement (decide le
2026-07-15). Raison : il n'y a **pas de `graphify-out/`** ici, donc rien a mettre a jour ;
et en construire une carte sur un depot de la taille de Tasmota (~15 000 fichiers amont)
serait un chantier sans rapport avec le travail mene.

Ordre de commit sur ce depot : `git add` puis `git commit`. Rien d'autre.

## Synchro du fork : un hook qui DETECTE, une synchro qui reste manuelle

Le hook `SessionStart` (`.claude/hooks/verifie_synchro_fork.sh`, une fois par 24 h) signale le retard de `development`
sur l'amont ; il ne synchronise jamais. **Ne pas lancer la synchro de sa propre initiative, ne jamais merger l'amont dans
une branche de chantier, ne pas faire lancer la synchro par un hook** (decide le 2026-07-24 : timeout = `MERGE_HEAD`
orphelin, questions sans terminal). Sur `development` propre, a la main : `python
outils_docs/scripts_python/maintenance/synchronise_fork_tasmota.py` (« N » ou `--dry-run` = diagnostic), ou la page web
:7500. Detail, raisons et assistant pas a pas : `outils_docs/environnement/SYNCHRO_FORK.md` ; agent `diagnostic-synchro-fork`.

## Fichiers de plus de 500 lignes

Avant de proposer de decouper un fichier de plus de 500 lignes, lire `outils_docs/verification/EXCEPTIONS_500_LIGNES.md` :
une exception qui y figure est une decision de l'utilisateur, ne pas la decouper pour satisfaire le compteur. Nouvelle
exception = une entree datee dans ce fichier, jamais ici.

## Nouveau poste, PermissionError sur tasmota.ino.cpp

Detail : `outils_docs/environnement/NOUVEAU_POSTE.md` (Settings Sync avec `Profiles` coche, PlatformIO, filet
`maintenance/corrige_reglages_vscode.py --verifier`, extension suivi-plan, exclusions Defender). Le PermissionError
intermittent vient de l'indexeur C/C++ : `C_Cpp.files.exclude` ET `C_Cpp.exclusionPolicy` dans le profil VS Code ACTIF,
**jamais** dans `.vscode/settings.json` (suivi par git et present en amont).

## Commits

- Messages **en francais** — titre et corps. Regle explicite du 2026-07-15. Le depot amont
  est anglophone : ce fork ne l'est pas, et ses commits ne remontent pas chez arendst.
  Seuls les prefixes conventionnels (`feat:`, `fix:`, `docs:`, `chore:`) restent en anglais :
  ce sont des etiquettes lues par les outils, pas de la prose.
- Messages **sans accents** (precedent d'encodage casse).
- **Pas** de trailer `Co-Authored-By`.
- **Push** : autorise quand Claude le juge utile (decision du 2026-10-29, confirmee le 2026-11-23), TOUJOURS apres l'agent
  `preparateur-push` (verdict STOP = pas de push), jamais `--force`.
- Ne **jamais** commiter le travail en cours de l'utilisateur sans demande explicite.
- **Avant tout commit ou push** (decide le 2026-11-14) : lancer l'agent `controleur-secrets` (depot public), lire son rapport,
  puis seulement commiter, dans un appel suivant. Si le commit touche un `.be` de `data/`, lancer aussi `verificateur-solidification`
  (le vert des bancs ne prouve pas la solidification, panne du 2026-11-13). Un `.py` d'outil : `relecteur-outils-python`
  est recommande (au jugement). **Avant tout push** : agent `preparateur-push` (appele par `/commite pousse`, verdict STOP = pas de push). Les autres agents de `outils_docs/verification/SOUS_AGENTS.md` restent au jugement. Un agent qui
  signale un « bloquant » arrete le commit jusqu'a decision de l'utilisateur.
- **Fichiers a secrets** (persist, `user_config_override.h`, defines Berry, `tasmota/user_config_secrets.h`) : lus par `python .claude/hooks/garde_lecture.py --lire`
  (valeurs masquees), jamais en clair ; vraies valeurs recopiees : `--cherche-valeurs --diff`, `--public origin/development`.
  Aucun mot de passe dans un fichier suivi (decision du 2026-12-01) : valeurs dans `tasmota/user_config_secrets.h` (ignore,
  gabarit `user_config_secrets_sample.h`), macros `PASS_*` dans le `.h`, marqueurs `@secret:PASS_*` dans les persist,
  substitues dans l'image du FS au build ; defines Berry plus suivis. Detail : plan `tasks/plans/secrets-hors-depot.md`.

## Fichiers a ne jamais toucher sans accord

- `data/fs/*.be` — modules en cours d'ecriture par l'utilisateur.
- `.vscode/settings.json` — suivi par git **et** present en amont : toute modif entrera
  en conflit a chaque synchronisation du fork. Les reglages VS Code personnels vont dans le
  profil actif (`%APPDATA%\Code\User\profiles/<id>/settings.json`), pas ici.

## Vigilances de build

Detail et mesures : `outils_docs/environnement/VIGILANCES_BUILD.md`. A chaque session :
- **Jamais un build en parallele de celui de l'utilisateur** ; aucune cible PlatformIO, meme un outil, pendant un build
  (`pio run` purge `.pio/build` si l'empreinte change) : lancer l'outil par `python outils_docs/scripts_python/outils_pc/<outil>.py`.
- IntelliSense ne se reconstruit jamais pendant un build (`platformio-ide.autoRebuildAutocompleteIndex: false`, profil actif).
- Sortie d'un build redirigee : `PYTHONIOENCODING=utf-8`, sinon toute la sortie est perdue ; ne pas corriger le script
  de l'utilisateur pour ca.
- Un build reecrit `platformio_override.ini` et parfois `tasmota/user_config_override.h` (`CFG_HOLDER`) : a commiter.

## Logs Berry — la charte (decidee le 2026-10-04)

Texte complet : `.claude/rules/logs-berry.md`, charge des qu'un `.be` est lu ou edite ; **le lire avant d'ecrire un log**
(y compris depuis un generateur Python). Essentiel : `logFonctions.log(msg, niveau [, cible])`, jamais `log()` direct.

## Journal des lecons

`tasks/lessons.md` — voir la section « AU DEMARRAGE DE CHAQUE SESSION » en tete de ce
fichier. A interroger par mot-cle avant de toucher a un sujet, a completer apres chaque correction.

## Demandes recurrentes : les outils qui les automatisent (2026-10-18)

Issus de l'audit des conversations du 2026-10-17. Les utiliser plutot que refaire a la main.

- **Commit** : `/commite` (`pousse` en argument pour pousser). Porte les regles de la section « Commits ».
- **Fin de conversation, passation** : `/fin-de-session` (reprise, lecons, memoire, mini-export lu
  par `/reprise-session`). Apres un compactage, un hook le rappelle.
- **Logs des cartes** : skill `logs-cartes` (journal syslog, pages :7200/:7100/:7000/:7600, filtres).
- **Builds** : le hook `garde_build` refuse tout `pio run` pendant un build deja en cours. Un refus
  n'est pas une panne : attendre la fin du build ou lancer l'outil hors PlatformIO. Une cible d'outil
  vivante (annuaire, pont serie... lances par leur cible Custom) n'est pas comptee comme un build.
- **Berry** : chaque `.be` de `data/` edite par Claude est compile aussitot (hook `verifie_berry_edition`) ;
  apres modification, skill `bancs` pour le banc a lancer ; avant commit, agent `relecteur-berry`.
- **Diagnostic** : devant un bug, une erreur ou un comportement inattendu, invoquer
  `superpowers:systematic-debugging` **avant** de proposer une correction (154 demandes de correction
  pour 5 usages mesures).
- **Plans** (2026-10-18) : question complexe -> mode plan + agents. Plan ecrit au format
  `tasks/plans/_FORMAT.md` (`## A<n> — titre` + sous-etapes `- [ ]`), recopie dans `tasks/plans/` a la
  validation par le mod `suivi-plan`, affiche a droite par l'extension. Cocher une etape seulement apres
  verification, avec `— preuve : …`. Commande `/suivi` (`/plan` est une commande integree).
  **Nouveau plan (2026-11-14)** : lui donner dans son en-tete `objectif:` et `famille:` (et `parent:`, `liens:`, `spec:` si
  utile), sinon il n'est pas range dans l'arbre de l'organigramme (`maintenance/organigramme_plans.py`, regenere par le hook a
  chaque edition d'un plan ; publication en ligne : bouton de la tuile ou `--publier`). Format : `tasks/plans/_FORMAT.md`.

## Carte des documents de ce depot

Aiguillage : `outils_docs/INDEX.md`, a lire a la demande (voir en tete de ce fichier). **Une fonctionnalite, un outil ou un document
nouveau = UNE ligne dans INDEX.md**, jamais un paragraphe ici. Un guide par outil :
`outils_docs/guides_outils/<NOM_CIBLE>.md` ; detail technique (modules, bancs) : `outils_docs/CARTE_DOCUMENTS.md`.

Dans les documents durables (ce fichier, `INDEX.md`, `outils_docs/guides_outils/`, `outils_docs/reference_berry/`,
`PROTOCOLE_MODBUS.md`, `CARTE_MODULES_BERRY.md`, `.claude/skills`, `agents`, `commands`), renvoyer au code par
`fichier::fonction`, jamais par numero de ligne. Controle : `python outils_docs/scripts_python/maintenance/verifie_references_docs.py`
(code 1 = renvoi faux). Les documents dates (audits, diagnostics, specs, `ANALYSE_*`) gardent leurs numeros.

Regles tirees de la carte, a garder en tete :
- des scripts Python qui s'importent entre eux restent dans le MEME dossier de `outils_docs/scripts_python/` ;
- modifier un mod de `.claude/mods/` = monter `version` dans son `plugin.json`, puis `marketplace update` et `plugin update` ;
- ne JAMAIS emettre de faux push vers 224.3.0.1:4000 depuis un banc : le vrai maitre le traiterait ;
- outils PC : un mot de passe n'est JAMAIS envoye a une page (recopie cote serveur, `***` a l'ecran) ; le flux TCP brut
  du pont serie reste reserve a ce PC ;
- `reprise_limite.py` ne change jamais de compte et ne lance jamais une session en double.
