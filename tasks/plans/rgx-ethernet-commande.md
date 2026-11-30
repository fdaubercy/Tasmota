---
chantier: rgx-ethernet-commande
titre: PR 2 du Range Extender, commande RgxEthernet pour couper la liaison montante Ethernet
objectif: Couper par une commande la bascule du Range Extender sur Ethernet, en un second PR amont après la fusion du premier
statut: clos
cree: 2026-11-28
maj: 2026-11-30
famille: modbus-reseau
parent: rgx-ethernet-uplink
spec: 2026-11-28-rgx-ethernet-commande-design.md
---
# Commande RgxEthernet : plan de réalisation

> Pour l'exécutant : exécution native, choisie par l'utilisateur le 28/11 (skill `superpowers:executing-plans`, un
> relecteur à la fin). Lire d'abord la conception, `docs/superpowers/specs/2026-11-28-rgx-ethernet-commande-design.md`.

## Contexte
**But :** `RgxEthernet 0|1` (1 par défaut) coupe ou rétablit l'Ethernet comme liaison montante du Range Extender.
**Principe :** un bit de `Settings` stocké à l'envers, deux tests de ce bit, une commande. 2 fichiers C++ :
`tasmota/include/tasmota_types.h` et `tasmota/tasmota_xdrv_driver/xdrv_58_range_extender.ino`.
**Plan précédent :** `tasks/plans/rgx-ethernet-uplink.md`. **Y revenir à la fin de celui-ci (A6).** Un retour de
relecture sur le PR 1 s'y traite dès son arrivée, sans attendre.

**Contraintes**
- Commande à 1 : aucun écart de comportement avec le PR 1.
- Commande et table sous `#if defined(ESP32) && defined(USE_ETHERNET)`.
- Redémarrage seulement quand la valeur passe de 1 à 0 (confirmé par l'utilisateur le 28/11).
- Ne pas modifier `support_wifi.ino`, `CHANGELOG.md` ni `RELEASENOTES.md`.
- Ne jamais afficher l'en-tête du `.ino` (environ lignes 1 à 95, mot de passe d'exemple) : lire à partir de la ligne 96,
  et voir le paragraphe du PR 1 par `git diff -U0`. Ne jamais lancer `Rgx`, `RgxSSID`, `RgxPassword` ni `RgxAddress`
  sans filtrer la sortie.
- Commits en anglais, sans `Co-Authored-By`, sur demande, après `controleur-secrets`. Rien de publié sans « oui ».
- Pas de banc pour ce C++ : la preuve vient des compilations et de la carte.

**À surveiller à la relecture**
1. Table et chaîne des commandes décalées : une commande `Rgx` appelle la mauvaise fonction. Ajouter à la fin des deux.
2. Carte jamais réglée : `RgxEthernet` doit répondre `ON` (A4).
3. `RgxEthernet 0` rejoué par une règle de démarrage : aucun second redémarrage (A4).
4. Commande envoyée depuis un client de l'AP, à 0 : l'AP disparaît, la carte doit rester joignable par l'Ethernet (A4).
5. À 0 avec la station connectée : l'AP démarre par la station et `RgxPort` annonce son adresse (A4).

## A1 — Branche et worktree
- [x] Depuis le dépôt principal : `git worktree add ../Tasmota-pr-rgx-cmd -b rgx-ethernet-commande rgx-ethernet-uplink` — preuve : `git worktree list`, `Tasmota-pr-rgx-cmd` sur 6667f137e [rgx-ethernet-commande]
- [x] Adresse noreply AVANT tout commit, sans l'afficher (commandes ci-dessous) ; résultat attendu : `1` — preuve : sortie `1`, adresse identique à celle du worktree du PR 1
- [x] Copier sans l'afficher `platformio_override.ini` (ignoré par git, envs `*-rgx`) depuis `../Tasmota-pr-rgx` ; `git status` reste propre — preuve : 6 envs `*-rgx` présents, `git status --porcelain` = 0 ligne. Oublié par le plan, copié aussi : `tasmota/user_config_override.h` (ignoré par git, 2 `#define` du Range Extender, sans lui le pilote n'est pas compilé)

```bash
NR=$(git log --all -i --author=fdaubercy --format='%ae' | grep -m1 -E '^[0-9]+\+fdaubercy@users\.noreply\.github\.com$')
[ -n "$NR" ] && git -C ../Tasmota-pr-rgx-cmd config --worktree user.email "$NR"
git -C ../Tasmota-pr-rgx-cmd var GIT_AUTHOR_IDENT | grep -c 'users\.noreply\.github\.com'
```

## A2 — Code C++ (dans le worktree)
Noms à respecter : `Settings->sbflag1.range_extender_no_eth` (0 = bascule active), `void CmndRgxEthernet(void)`.

- [x] `tasmota_types.h`, `SBitfield1` : vérifier que le bit 16 est encore `spare16`, puis le remplacer (version = `TASMOTA_VERSION` du jour, 16.0.0.7 au 28/11) — preuve : `spare16` lu à la ligne 285 du worktree avant remplacement ; `TASMOTA_VERSION = 0x10000007` dans `tasmota_version.h` :
  `uint32_t range_extender_no_eth : 1;    // bit 16 (v16.0.0.7) - CMND_RGXETHERNET - Disable the Ethernet uplink of the Range Extender`
- [x] `xdrv_58_range_extender.ino::RgxEthernetUp` — preuve : `git diff rgx-ethernet-uplink` :
  `return !Settings->sbflag1.range_extender_no_eth && EthernetHasIPv4() && !TasmotaGlobal.global_state.eth_down;`
- [x] `xdrv_58_range_extender.ino::RgxUplinkIP` — preuve : `git diff rgx-ethernet-uplink` :
  `if ((Wifi.status != WL_CONNECTED) && !Settings->sbflag1.range_extender_no_eth) { return (uint32_t)EthernetLocalIP(); }`
- [x] Ajouter `Ethernet` après `Subnet` dans `kDrvRgxCommands` et `&CmndRgxEthernet` en dernier dans `DrvRgxCommand`, chacun sous la garde (à la fin : les rangs de `Address` et `Subnet` ne bougent pas). Le `;` de `"Subnet";` passe APRÈS le `#endif`, sinon rien ne compile (premier bloc ci-dessous) — preuve : `git diff rgx-ethernet-uplink`, `;` seul après le `#endif`, `&CmndRgxEthernet` après le second `&CmndRgxAddresses`
- [x] Écrire `CmndRgxEthernet` après `CmndRgxState`, sous la même garde (code ci-dessous : le bit est à l'envers) — preuve : `git diff rgx-ethernet-uplink`, code du plan recopié tel quel
- [x] Dans le paragraphe du PR 1 en tête du `.ino`, ajouter : `Command RgxEthernet 0 stops using Ethernet as the uplink (default 1). Turning it off restarts the device.` — preuve : phrase ajoutée en fin de paragraphe, coupée en deux lignes comme le reste de l'en-tête (`git diff -U0`)
- [x] Relire `git diff rgx-ethernet-uplink` : 2 fichiers ; bit à 0, les deux conditions valent ce qu'elles valaient — preuve : `--stat` 2 fichiers, +32/−4 ; `!0 && X` = `X`. Aucun autre test de l'Ethernet dans le pilote : les deux appels de `rngxSetup` (et son DNS pris sur l'Ethernet) sont gardés par `RgxUplinkUp()`, `support_wifi.ino` ne lit que `RgxApUp()`

```cpp
                                       "Subnet"
#if defined(ESP32) && defined(USE_ETHERNET)
                                       "|"
                                       "Ethernet"
#endif
                                       ;
// et dans DrvRgxCommand, après le dernier &CmndRgxAddresses :
#if defined(ESP32) && defined(USE_ETHERNET)
    &CmndRgxEthernet,
#endif
```

```cpp
#if defined(ESP32) && defined(USE_ETHERNET)
void CmndRgxEthernet(void)
{
  if ((XdrvMailbox.payload >= 0) && (XdrvMailbox.payload <= 1))
  {
    if (Settings->sbflag1.range_extender_no_eth == XdrvMailbox.payload)  // Stored inverted: equal means changed
    {
      Settings->sbflag1.range_extender_no_eth = !XdrvMailbox.payload;
      if (0 == XdrvMailbox.payload)
      { // Turn off: the AP may be running on Ethernet, restart as RgxState does
        TasmotaGlobal.restart_flag = 2;
      }
    }
  }
  ResponseCmndStateText(!Settings->sbflag1.range_extender_no_eth);
}
#endif
```

## A3 — Compilations
Aucun autre build en cours. Décidé par l'utilisateur le 28/11 : compiler le worktree **hors de la page Build**, comme
pour le PR 1 (exception à l'usage pour ce worktree ; une recherche rapide n'a montré aucun choix de dossier sur la
page). Au lancement, le prévenir et lui donner le chemin du journal. Le fork de A4 se compile par la page.

- [x] `tasmota32s3-rgx` et `tasmota32-rgx` : SUCCESS, `CmndRgxEthernet` présent dans la map — preuve : 29/11, `%TEMP%/rgx/c1_resume.txt` : S3 SUCCESS (flash 72,6 %) et ESP32 SUCCESS (76,1 %), 0 ligne d'erreur, map `CmndRgxEthernet=1 EthernetInit=1 rngxSetup=2` pour les deux
- [x] `tasmota32-rgx` sans `USE_ETHERNET` (retrait temporaire, puis fichier restauré) : SUCCESS, `CmndRgxEthernet` absent — preuve : 29/11, `c1_resume.txt` : SUCCESS, map `CmndRgxEthernet=0 EthernetInit=0 rngxSetup=2` ; `#undef` temporaire avant le post-traitement `CONFIG_ETH_ENABLED`, fichier restauré à l'octet près (`cmp` et `git diff` vides)
- [x] `tasmota-rgx` (ESP8266) : SUCCESS, `CmndRgxEthernet` absent — preuve : 29/11, `c1_resume.txt` : SUCCESS, map `CmndRgxEthernet=0 rngxSetup=6`, flash 661 341 octets comme le PR 1
- [x] Commit dans le worktree, sur demande et après `controleur-secrets` : `Add command RgxEthernet to disable the Range Extender Ethernet uplink` — preuve : commit 402cc14cc de `rgx-ethernet-commande` (2 fichiers, +32/−4), `controleur-secrets` « OK pour commiter » le 29/11, `%ae` et `%ce` en noreply, aucun `Co-Authored-By`

## A4 — Essais sur la carte du grenier (accord demandé avant de commencer)
Elle est en voie Ethernet avec l'AP `-GATEWAY`. Relever avant : `BootCount`, `Wifi`, `IPAddress1`, `WebLog`.

- [x] Témoin qui échoue, avant le nouveau firmware : `RgxEthernet` répond `Unknown` — preuve : 29/11 03:54:08, `{"Command":"Unknown","Input":"RGXETHERNET"}` sur le firmware du PR 1 (BuildDateTime 2026-11-28T12:45:54). Relevé de départ : BootCount 184, `Wifi` OFF, `Ethernet` ON, `IPAddress1` 192.168.0.46, `WebLog` 2, `WifiConfig` 2, `RgxState` et `RgxNAPT` ON. Carte injoignable de 00:05 à 03:53 (dernier syslog 00:05:10 après le redémarrage programmé de 00:00), revenue après rebranchement (« Vbat power on reset ») : coupure de courant, sa prise est pilotée par le module Tasmota de la télévision, programmé pour s'éteindre à minuit (dit par l'utilisateur le 29/11), pas une panne du firmware
- [x] Porter le même diff dans le fork (2 fichiers, dépôt partagé), compiler par la page Build, sauvegarder la configuration, envoyer sans effacement — preuve : 29/11, `git apply --reject` du diff 6667f137e..402cc14cc, seul le morceau d'en-tête refusé (le fork n'a pas le paragraphe de doc du PR 1) ; fork contre worktree : `tasmota_types.h` identique, `.ino` = en-tête + bloc DNS IPv6 du fork ; page Build : compilation SUCCESS 603 s (map `CmndRgxEthernet=1`, `CFG_HOLDER inchangé`), sauvegarde `20261129-035447_manuelle.dmp`, OTA `upload` SUCCESS 275 s ; `Status 2` BuildDateTime 2026-11-29T03:55:32, BootCount 185, CfgHolder 1612
- [x] Sans rien régler : `RgxEthernet` répond `ON`, l'AP est là — preuve : 29/11 04:06:28 `{"RgxEthernet":"ON"}` ; syslog `RGX: WiFi Extender AP Enabled` 04:05:52 puis `RGX: NAPT Enabled` ; `-GATEWAY` au scan du PC
- [x] Wemos : bail et DNS par l'AP (sans rien régler, puis après `RgxEthernet 1`). Le `-GATEWAY` a été remis par l'utilisateur en emplacement 2 de la Wemos (sa page web) le 29/11 vers 04:40 ; emplacement 1 = réseau de la maison — preuve : 29/11, `RgxEthernet` ON : `AP 2` 04:41:34, bail 192.168.4.2 dans `RgxClients` à 04:41:45 ; par `RgxPort tcp,8099,192.168.4.2,80` (`OK TCP 192.168.0.46:8099`), `Status 5` de la Wemos : passerelle 192.168.4.1, DNSServer1 192.168.0.254 ; ses lignes syslog arrivent avec la source 192.168.0.46 (NAPT par l'Ethernet). Point 4 de « À surveiller » : `WebSend [192.168.4.1] RgxEthernet 0` envoyé PAR la Wemos à 04:42:46 -> `{"WebQuery":{"RgxEthernet":"OFF"}}`, BootCount 188 -> 189, carte joignable par l'Ethernet, aucune ligne RGX au tampon de console du démarrage, `-GATEWAY` absent du scan dès 04:45:32 ; Wemos repliée seule sur l'emplacement 1 sans redémarrer. Puis `RgxEthernet 1` 04:46:21 : `ON`, BootCount 189 constant, `RGX: WiFi Extender AP Enabled` 04:46:22.506 ; `AP 2` 04:46:56, bail 192.168.4.2 à 04:47:08, même passerelle et même DNS. Wemos renvoyée par `AP 1` à 04:47:33 (192.168.0.106)
- [x] `RgxEthernet 0` : `OFF`, `BootCount` + 1 ; ensuite aucune AP du Range Extender au scan, carte joignable par l'Ethernet — preuve : 29/11 04:09:17 `OFF`, BootCount 185 -> 186 à 04:09:33 (« Software reset CPU ») ; aucune ligne `RGX:` au syslog depuis la commande ; `-GATEWAY` absent du scan de 04:10:38 à 04:11:56 (encore vu à 04:09:54, cache de Windows) ; `Status 1`, `Ethernet` ON par HTTP
- [x] `RgxEthernet 0` renvoyé : `BootCount` inchangé — preuve : 29/11 04:12:10 `OFF`, BootCount 186 et uptime continu (2:46 -> 3:18) après 30 s
- [x] Aussitôt après, `RgxEthernet 1` : `ON`, `BootCount` inchangé, l'AP revient sur l'Ethernet — preuve : 29/11 04:12:56 `ON` ; syslog depuis 192.168.0.46 : `RGX: WiFi Extender AP Enabled` 04:12:57.434, `RGX: NAPT Enabled` 04:12:58.469 ; BootCount 186 jusqu'à 04:14:43 ; `-GATEWAY` au scan. Partie Wemos : voir la case Wemos ci-dessus
- [x] En dernier : `RgxEthernet 0` (redémarrage), puis comme l'essai 5 du PR 1 `IPAddress1 0.0.0.0` et `Wifi 1` : l'AP démarre par la station, `RgxPort` annonce l'adresse de la station — preuve : 29/11 04:15:22 `OFF`, BootCount 187, aucune ligne `RGX:` au démarrage ; `Wifi 1` 04:16:20 : `WIF: Connecté` 04:16:27.660, `RGX: WiFi Extender AP Enabled` 04:16:28.504, `RGX: NAPT Enabled` 04:16:29.481 (syslog parti alors de 192.168.0.68), BootCount 187 constant ; `RgxPort tcp,8099,192.168.4.2,80` -> `stat/rdc/grenier/RESULT = OK TCP 192.168.0.68:8099 -> 192.168.4.2:80` (la station, pas l'Ethernet 192.168.0.46)
- [x] Remise en état : `Wifi 0`, `IPAddress1` d'origine, `RgxEthernet 1`, `Restart 1` ; valeurs relevées au départ relues — preuve : 29/11 04:18:49-04:19:30 ; le redémarrage est venu du pilote (`RGX: WiFi mode is 0 not 3. Restart...` 04:18:51, juste après `Wifi 0` avec l'AP ouverte par la station : test de `Xdrv58` cas `RGX_CONFIGURED`, qui ne lit pas le bit de `RgxEthernet`), `Restart 1` arrivé pendant le redémarrage ; BootCount 188, `RgxEthernet` ON, `Wifi` OFF, `Ethernet` ON, `IPAddress1` 192.168.0.46, `WebLog` 2, `WifiConfig` 2, `RgxState` et `RgxNAPT` ON, `RuleTimer` à 0 ; AP rouverte sur l'Ethernet (`RGX: NAPT Enabled` 04:18:56.945 au tampon de console, avant que le syslog soit prêt ; `-GATEWAY` au scan à 04:21:38) ; stable à 04:22 (uptime 3:07). Wemos laissée sur le réseau de la maison (emplacement 1), son état d'avant A4. Firmware du PR 2 laissé sur la carte

## A5 — Publication (après la fusion du PR 1, sur accord explicite)
Décidé par l'utilisateur le 29/11 (« Préparer, publier après ») : tout préparer maintenant, push et PR seulement après la
fusion du PR 1 et un « oui ». Relevé du 29/11 04:58 : amont inchangé depuis la base du PR 1 (`upstream/development` =
4b7991798, vérifié par `git ls-remote`), bit 16 encore `spare16`, version 16.0.0.7 ; les compilations de A3 portent donc
sur ce même code, à refaire seulement si l'amont change avant la fusion. Le PR 25354 avait 0 commentaire, 0 relecture,
68 contrôles verts. Brouillon du texte : section « Brouillon du texte du PR 2 », en fin de plan.

**Changement du 30/11 : plus de PR 2.** arendst a répondu sur le PR 25354 le 30/11 à 09:16 UTC : « use current `spare16`
in `SBitfield1`. So pls add the command in the PR. » Le bit choisi en A2 est celui-là. Sur « oui, publie avec le titre
étendu » de l'utilisateur, `402cc14cc` a été ajouté au PR 1 (avance rapide de `rgx-ethernet-uplink`), sa description
réécrite à partir du brouillon du PR 2. Amont relu le 30/11 (`upstream/development` = 3d3808725, 8 commits depuis la
base du PR 1) : aucun des 4 fichiers touché, `spare16` libre, version 16.0.0.7, compilations de A3 toujours valables.
- [ ] `git fetch upstream`, rebase de la branche sur `upstream/development` sans les commits du PR 1 déjà fusionnés ; bit 16 encore libre, version du commentaire à jour ; compilations de A3 refaites — sans objet depuis le 30/11 (commande ajoutée au PR 1, pas de rebase) : à classer « abandonnée » au bilan
- [x] Texte du PR en anglais avec traduction (skill `poste-message-github`), demandant à Theo si le bit 16 de `sbflag1` convient ; validé par l'utilisateur — preuve : 29/11, section « Brouillon du texte du PR 2 » en fin de plan (aucun doublon trouvé dans les PR et issues de l'amont, 3 jeux de mots) ; traduction montrée, réponse « Oui, texte validé » le 29/11 ; à relire avant publication (version du bit, ligne du core ESP32 du modèle, retours du PR 1)
- [x] `controleur-secrets` puis `preparateur-push` ; push puis PR après « oui » ; la case CLA est à l'utilisateur — preuve : 30/11, `controleur-secrets` « OK pour pousser et publier » (commit et 2 textes), `preparateur-push` « on peut pousser » (1 commit, avance rapide, noreply) ; push `6667f137e..402cc14cc -> rgx-ethernet-uplink`, tête du PR 25354 relue = 402cc14cc (4 commits) ; titre « Range Extender: allow Ethernet as the uplink on ESP32, add command RgxEthernet » et description publiés 18:17:01Z, relus identiques au brouillon `pr1_corps_v2.md` ; réponse publiée (issuecomment-7287627831) ; case CLA laissée cochée comme l'utilisateur l'avait publiée au PR 1 ; worktree `Tasmota-pr-rgx` avancé à 402cc14cc
- [x] Fil ajouté au suivi (`fils-github`) ; aucun dièse devant un PR amont dans les messages de commit du fork — preuve : 30/11, `fils_github.py --etat` : arendst/Tasmota#25354 suivi (le PR 2 n'existe pas, aucun fil à ajouter) ; message de 402cc14cc sans dièse (controleur-secrets)

## A6 — Retour au plan précédent (à la fin de celui-ci)
- [x] Revenir à `tasks/plans/rgx-ethernet-uplink.md` (`/suivi suivre rgx-ethernet-uplink`) et y cocher, avec preuve, l'amélioration « commande Rgx (PR 2) » — preuve : 30/11, case cochée dans « Améliorations restantes » du plan parent (preuve : push 402cc14cc, issuecomment-7287627831), et le changement noté dans son « Contexte » ; `maj: 2026-11-30`
- [ ] Y reprendre ce qui reste ouvert (au 28/11 : essai ESP32-P4, et correctif DNS IPv6, dossier `tasks/pr-amont-rgx-dns-ipv6.md`) ; relire les retours sur le PR amont 25354 — retours relus le 30/11 (un commentaire d'arendst, traité en A5) ; le reste est reporté vers le plan parent, voir le bilan
- [x] Quand un plan n'a plus rien à faire, le clore avec son `## Bilan` (cases restantes reportées ou abandonnées, jamais cochées pour fermer) — preuve : 30/11, `statut: clos` et section `## Bilan` en fin de plan

## Vérification
Compilations de A3 et essais de A4, journaux `RGX:` de la carte. Si le PR 1 change à la relecture, rebaser d'abord cette
branche sur sa nouvelle version.

## Brouillon du texte du PR 2 (29/11, à valider ; publié seulement après la fusion du PR 1)
À relire avant publication : la version du commentaire du bit (16.0.0.7), le numéro du PR 1, la case CLA (à
l'utilisateur), et tout ce qui aurait changé à la relecture du PR 1.

Titre : `Range Extender: add command RgxEthernet to disable the Ethernet uplink`

```markdown
## Description:

Follow-up to #25354. On ESP32 built with `USE_ETHERNET`, the new command `RgxEthernet 0|1` turns off (0) or back on (1, default) the use of Ethernet as the Range Extender uplink. With 0, the AP waits for a connected WiFi station again, as before #25354.

In #25354 I asked where you would like this setting to be stored. I used bit 16 of `Settings->sbflag1` (`spare16`, renamed `range_extender_no_eth`). It is stored inverted, so a device that never ran the command keeps the behaviour of #25354. Theo, is this bit fine with you, or would you rather have it somewhere else?

What changes (2 files):
- `tasmota_types.h`: the bit.
- `xdrv_58_range_extender.ino`: the command, added at the end of the command table, and the bit checked in `RgxEthernetUp()` and `RgxUplinkIP()`. With the bit at 0, both return what they returned before. The command and its table entry are compiled only on ESP32 with `USE_ETHERNET`.
- `RgxEthernet 0` restarts the device when the value changes, as `RgxState` does, because the AP may be running on Ethernet. Sending 0 again does not restart. `RgxEthernet 1` does not restart: when the station is not connected, the AP starts on Ethernet within 2 seconds.
- Header comment.

`RgxEthernet 0` does not change routing: with the station and Ethernet both up, AP client traffic is still routed by lwIP as described in #25354. This is read in the code, not tested.

**How it was checked, on hardware** (ESP32-S3 with W5500, core 3.3.12, Platform 2026.11.51; an ESP8266 board as the AP client). The firmware was built from my fork, which has this change without the header comment, plus the IPv6 DNS block mentioned in #25354.

<details><summary>Tests</summary>

- Device that never ran the command: `RgxEthernet` answers `ON` and the AP starts on Ethernet.
- `RgxEthernet 0` from the LAN: `OFF`, one restart, no AP after the restart, and the device stays reachable over Ethernet.
- `RgxEthernet 0` sent again: no restart.
- `RgxEthernet 0` sent by the AP client (`WebSend` to the AP address): the client got `OFF`, then the device restarted once, the AP was gone and the client moved to its other network.
- `RgxEthernet 1`: `ON`, no restart, and the AP is back on Ethernet within 2 seconds. The client gets an address, the AP as gateway and the DNS server of the Ethernet link, and its traffic leaves through Ethernet.
- With 0, then a DHCP station turned on with `Wifi 1`: the AP starts once the station connects, without a restart, and `RgxPort` maps on the station address.

</details>

Compile tested: ESP32-S3 and ESP32 with Range Extender and Ethernet (the command is in the map), ESP32 with Range Extender without Ethernet, and ESP8266 with Range Extender (the command is absent; the ESP8266 binary has the same size as with #25354). No new warning.

**Related issue (if applicable):** none (follow-up to #25354, discussion #25280)

## Checklist:
  - [x] The pull request is done against the latest development branch
  - [x] Only relevant files were touched
  - [x] Only one feature/fix was added per PR and the code change compiles without warnings
  - [ ] The code change is tested and works with Tasmota core ESP8266 V.2.7.8
  - [x] The code change is tested and works with Tasmota core ESP32 V.3.3.12-3 from Platform 2026.11.51
  - [ ] I accept the [CLA](https://github.com/arendst/Tasmota/blob/development/CONTRIBUTING.md#contributor-license-agreement-cla).

_NOTE: The code change must pass CI tests. **Your PR cannot be merged unless tests pass**_

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```

## Bilan

**Ce qui a marché**
- Le diff tient en 2 fichiers et compile sur les 4 envs de A3 (`c1_resume.txt`, 4 SUCCESS). La commande est absente de
  l'ESP8266, dont le binaire garde la même taille.
- Les essais de A4 sur la carte du grenier couvrent la valeur par défaut, les deux sens de la commande, le renvoi de 0,
  la commande envoyée depuis un client de l'AP et la station Wi-Fi allumée après coup.
- Le bit choisi en A2 (`spare16` de `SBitfield1`) est celui qu'arendst a proposé le 30/11. La branche partait de la tête
  du PR 1 : quand il a demandé la commande dans ce PR, un push en avance rapide a suffi, sans rebase ni recompilation.

**Ce qui a raté**
- Nuit du 29/11 : la carte du grenier a disparu de 00:05 à 03:53 et j'ai cherché du côté du firmware, alors que sa prise
  est coupée à minuit par le module de la télévision (dit par l'utilisateur).
- L'étape de rebase et le texte d'un PR séparé n'ont pas servi : le mainteneur a demandé la commande dans le PR 1. Le texte
  a été repris dans la description du PR 1.
- `git apply` refusait le morceau d'en-tête du `.ino` : passé par `--reject`, `.rej` supprimé.

**Règle retenue**
- Carte muette à heure fixe : demander d'abord comment elle est alimentée (`tasks/lessons.md`, 29/11 ; mémoire
  `project-grenier-prise-tv-minuit`).
- Suite d'un PR amont pas encore fusionné : bâtir la branche sur la tête de ce PR et demander au mainteneur, dans le
  premier PR, s'il la veut là ou à part. Ajoutée à l'amélioration « Skill `poste-message-github` » du plan parent.

**Cases ouvertes**
- A5, rebase sur `upstream/development` : abandonnée le 30/11, la commande est entrée dans le PR 1 et il n'y a rien à
  rebaser.
- A6, reprendre ce qui reste ouvert : reportée vers `rgx-ethernet-uplink` (essai ESP32-P4 en A3, correctif DNS IPv6 et
  skill `poste-message-github` dans ses améliorations, suivi du PR 25354 jusqu'à sa fusion).
