---
chantier: rgx-ethernet-commande
titre: PR 2 du Range Extender, commande RgxEthernet pour couper la liaison montante Ethernet
objectif: Couper par une commande la bascule du Range Extender sur Ethernet, en un second PR amont après la fusion du premier
statut: actif
cree: 2026-11-28
maj: 2026-11-28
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
- [ ] Depuis le dépôt principal : `git worktree add ../Tasmota-pr-rgx-cmd -b rgx-ethernet-commande rgx-ethernet-uplink`
- [ ] Adresse noreply AVANT tout commit, sans l'afficher (commandes ci-dessous) ; résultat attendu : `1`
- [ ] Copier sans l'afficher `platformio_override.ini` (ignoré par git, envs `*-rgx`) depuis `../Tasmota-pr-rgx` ; `git status` reste propre

```bash
NR=$(git log --all -i --author=fdaubercy --format='%ae' | grep -m1 -E '^[0-9]+\+fdaubercy@users\.noreply\.github\.com$')
[ -n "$NR" ] && git -C ../Tasmota-pr-rgx-cmd config --worktree user.email "$NR"
git -C ../Tasmota-pr-rgx-cmd var GIT_AUTHOR_IDENT | grep -c 'users\.noreply\.github\.com'
```

## A2 — Code C++ (dans le worktree)
Noms à respecter : `Settings->sbflag1.range_extender_no_eth` (0 = bascule active), `void CmndRgxEthernet(void)`.

- [ ] `tasmota_types.h`, `SBitfield1` : vérifier que le bit 16 est encore `spare16`, puis le remplacer (version = `TASMOTA_VERSION` du jour, 16.0.0.7 au 28/11) :
  `uint32_t range_extender_no_eth : 1;    // bit 16 (v16.0.0.7) - CMND_RGXETHERNET - Disable the Ethernet uplink of the Range Extender`
- [ ] `xdrv_58_range_extender.ino::RgxEthernetUp` :
  `return !Settings->sbflag1.range_extender_no_eth && EthernetHasIPv4() && !TasmotaGlobal.global_state.eth_down;`
- [ ] `xdrv_58_range_extender.ino::RgxUplinkIP` :
  `if ((Wifi.status != WL_CONNECTED) && !Settings->sbflag1.range_extender_no_eth) { return (uint32_t)EthernetLocalIP(); }`
- [ ] Ajouter `Ethernet` après `Subnet` dans `kDrvRgxCommands` et `&CmndRgxEthernet` en dernier dans `DrvRgxCommand`, chacun sous la garde (à la fin : les rangs de `Address` et `Subnet` ne bougent pas). Le `;` de `"Subnet";` passe APRÈS le `#endif`, sinon rien ne compile (premier bloc ci-dessous)
- [ ] Écrire `CmndRgxEthernet` après `CmndRgxState`, sous la même garde (code ci-dessous : le bit est à l'envers)
- [ ] Dans le paragraphe du PR 1 en tête du `.ino`, ajouter : `Command RgxEthernet 0 stops using Ethernet as the uplink (default 1). Turning it off restarts the device.`
- [ ] Relire `git diff rgx-ethernet-uplink` : 2 fichiers ; bit à 0, les deux conditions valent ce qu'elles valaient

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

- [ ] `tasmota32s3-rgx` et `tasmota32-rgx` : SUCCESS, `CmndRgxEthernet` présent dans la map
- [ ] `tasmota32-rgx` sans `USE_ETHERNET` (retrait temporaire, puis fichier restauré) : SUCCESS, `CmndRgxEthernet` absent
- [ ] `tasmota-rgx` (ESP8266) : SUCCESS, `CmndRgxEthernet` absent
- [ ] Commit dans le worktree, sur demande et après `controleur-secrets` : `Add command RgxEthernet to disable the Range Extender Ethernet uplink`

## A4 — Essais sur la carte du grenier (accord demandé avant de commencer)
Elle est en voie Ethernet avec l'AP `-GATEWAY`. Relever avant : `BootCount`, `Wifi`, `IPAddress1`, `WebLog`.

- [ ] Témoin qui échoue, avant le nouveau firmware : `RgxEthernet` répond `Unknown`
- [ ] Porter le même diff dans le fork (2 fichiers, dépôt partagé), compiler par la page Build, sauvegarder la configuration, envoyer sans effacement
- [ ] Sans rien régler : `RgxEthernet` répond `ON`, l'AP est là, la Wemos reçoit un bail et son DNS
- [ ] `RgxEthernet 0` : `OFF`, `BootCount` + 1 ; ensuite aucune AP du Range Extender au scan, carte joignable par l'Ethernet
- [ ] `RgxEthernet 0` renvoyé : `BootCount` inchangé
- [ ] Aussitôt après, `RgxEthernet 1` : `ON`, `BootCount` inchangé, l'AP revient sur l'Ethernet ; renvoyer la Wemos sur l'AP (`AP 1` : partie sur son réseau de secours), puis elle reçoit bail et DNS
- [ ] En dernier : `RgxEthernet 0` (redémarrage), puis comme l'essai 5 du PR 1 `IPAddress1 0.0.0.0` et `Wifi 1` : l'AP démarre par la station, `RgxPort` annonce l'adresse de la station
- [ ] Remise en état : `Wifi 0`, `IPAddress1` d'origine, `RgxEthernet 1`, `Restart 1` ; Wemos renvoyée par `AP 1` ; valeurs relevées au départ relues

## A5 — Publication (après la fusion du PR 1, sur accord explicite)
- [ ] `git fetch upstream`, rebase de la branche sur `upstream/development` sans les commits du PR 1 déjà fusionnés ; bit 16 encore libre, version du commentaire à jour ; compilations de A3 refaites
- [ ] Texte du PR en anglais avec traduction (skill `poste-message-github`), demandant à Theo si le bit 16 de `sbflag1` convient ; validé par l'utilisateur
- [ ] `controleur-secrets` puis `preparateur-push` ; push puis PR après « oui » ; la case CLA est à l'utilisateur
- [ ] Fil ajouté au suivi (`fils-github`) ; aucun dièse devant un PR amont dans les messages de commit du fork

## A6 — Retour au plan précédent (à la fin de celui-ci)
- [ ] Revenir à `tasks/plans/rgx-ethernet-uplink.md` (`/suivi suivre rgx-ethernet-uplink`) et y cocher, avec preuve, l'amélioration « commande Rgx (PR 2) »
- [ ] Y reprendre ce qui reste ouvert (au 28/11 : essai ESP32-P4, et correctif DNS IPv6, dossier `tasks/pr-amont-rgx-dns-ipv6.md`) ; relire les retours sur le PR amont 25354
- [ ] Quand un plan n'a plus rien à faire, le clore avec son `## Bilan` (cases restantes reportées ou abandonnées, jamais cochées pour fermer)

## Vérification
Compilations de A3 et essais de A4, journaux `RGX:` de la carte. Si le PR 1 change à la relecture, rebaser d'abord cette
branche sur sa nouvelle version.
