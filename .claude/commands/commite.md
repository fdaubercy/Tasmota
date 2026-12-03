---
description: Commite le travail en cours selon les regles du depot Tasmota (et pousse avec l'argument « pousse » ou quand c'est utile, apres preparateur-push)
argument-hint: "[pousse] [precision sur le perimetre ou le message]"
---

Commite le travail demande dans ce depot, selon ses regles. Arguments : `$ARGUMENTS`
(`pousse` = pousser apres le commit ; tout autre texte precise le perimetre ou le message).

Regles sources, a ne pas contredire : `CLAUDE.md` du depot (section « Commits ») et `tasks/lessons.md`
(entrees du 2026-09-29 et du 2026-10-12 sur les commits).

## 1. Etat des lieux — lecture seule

1. `git status --porcelain` et `git diff --stat HEAD` ; lire le diff des fichiers du perimetre.
2. Classer chaque fichier modifie ou nouveau :
   - **Travail de cette session** (ou designe dans les arguments) : a commiter.
   - **Reecrits par le build** — `platformio_override.ini`, `tasmota/user_config_override.h`,
     `lib/libesp32/berry_custom/src/modules.h` : **toujours inclus** (lecon du 2026-09-29), ne pas
     proposer de les exclure.
   - **`tasmota/tasmota_defines_for_berry.be` et `.h`, `tasmota/user_config_secrets.h`** : JAMAIS ajoutes
     (plan secrets-hors-depot : defines plus suivis, fichier local des mots de passe ignore ; jamais `git add -f`).
   - **`data/fs/*.be`, `.vscode/settings.json`, ou tout fichier qu'on n'a pas touche dans cette session** :
     ne pas les ajouter sans accord ; les lister et demander.
3. Si un nouveau dossier est ajoute : `git check-ignore -v <dossier>/x` (un nom generique comme `build`
   est ignore par l'amont).

## 2. Controle de secrets — une porte, pas un log

Dans un appel **SEUL**, jamais enchaine au commit, sur les fichiers qui seront ajoutes (hors
`tasmota_defines_for_berry.*`) :

```
git diff HEAD -- <fichiers> | grep -n -i -E "pass(word)?|pwd|secret|token|api[_-]?key|STA_PASS" | sed 's/"[^"]*"/"***"/g'
```

Lire le resultat. Une valeur nouvelle qui ressemble a un secret → s'arreter et demander. Depuis le plan
secrets-hors-depot (decision du 2026-12-01), aucun mot de passe en clair dans un fichier suivi : le `.h` n'emploie
que les macros `PASS_*`, les persist des marqueurs `@secret:PASS_*` ; un litteral de mot de passe → s'arreter.

Puis lancer en PLUS, avant de commiter (lecture seule, leur rapport se lit avant le commit ; un « bloquant » arrete) :
- `controleur-secrets` sur les fichiers retenus, toujours ;
- `verificateur-solidification` si un `.be` de `data/` est dans le lot ; `relecteur-berry` pour les `.be`, `relecteur-outils-python` pour
  les `.py` d'outils, `relecteur-pages-web` pour les pages, au jugement.
Plusieurs sessions travaillent dans les memes fichiers : ne commiter que SES passages. Pour un fichier partage (`CLAUDE.md`,
`outils_docs/INDEX.md`, guides, plans), indexer par hunks (`git diff -U0` filtre puis `git apply --cached --unidiff-zero --recount`), pas
par fichier entier, et le dire dans le compte rendu.

## 3. Commit

- `git add` des fichiers retenus, **nommes un par un** — jamais `git add -A` ni `git add .`.
- Message **en francais, sans accents**, titre avec prefixe conventionnel (`feat:`, `fix:`, `docs:`,
  `chore:`, `refactor:`, `test:`, portee optionnelle `fix(modbus):`), corps qui dit le pourquoi.
- **Pas de trailer `Co-Authored-By`** (regle du depot, prioritaire).
- Un seul commit par appel d'outil. Plusieurs commits thematiques → plusieurs appels, en verifiant
  le resultat de chacun ; ne jamais les chainer par `&&`.
- Passer le message par un heredoc **bash** (`git commit -F - <<'EOF' ... EOF`) dans l'outil Bash,
  ou par une here-string `@'...'@` dans l'outil PowerShell — jamais l'une dans l'autre.
- Pas de `/graphify --update` : ce depot y deroge.

## 4. Push — avec l'argument `pousse`, ou quand Claude le juge utile

- Push autorise sur ce depot (decision du 2026-10-29, confirmee le 2026-11-23) : avec `pousse`, ou sans argument si le
  pousser est utile (le dire en une ligne). Sans push, le rappeler en une ligne.
- Avant tout push : lancer d'abord l'agent `preparateur-push` (plage complete, secrets, branche, retard d'origin). Verdict « STOP » =
  ne pas pousser, dire pourquoi. Verdict « on peut pousser » : pousser avec la commande qu'il donne (`git push origin <sha>:development`,
  sha relu). Jamais `--force` (refuse par les regles `deny`). Hors `/commite`, meme regle : `preparateur-push` avant tout push demande.

## 5. Compte rendu

Hash et titre du ou des commits, fichiers inclus, fichiers laisses de cote et pourquoi (dont les deux
`tasmota_defines_for_berry.*`), etat du push.
