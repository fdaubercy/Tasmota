# Dossier : DNS IPv6 tronqué offert aux clients du Range Extender

Préparé le 28/11/2026, publié le 01/12 (PR amont 25370), fusionné le 02/12 (section « Fusion »). Jamais reproduit sur
carte depuis le 09/11. Les sections datées gardent l'état du jour où elles ont été écrites.
Plan : `tasks/plans/rgx-ethernet-uplink.md`.

## Le défaut en amont, lu dans le code

1. `xdrv_58_range_extender.ino::rngxSetup` (upstream/development au 28/11) lit le DNS principal de la station et le
   recopie sur l'AP sans regarder son type. Le PR 1 ne change que l'interface lue : le défaut reste.
2. ESP-IDF, pour une interface à serveur DHCP : l'adresse entière est copiée (`esp_netif_lwip.c:93`, double pile) puis
   passée à `dhcps_dns_setserver_by_type` (`esp_netif_lwip.c:2069-2076`).
3. Le serveur DHCP ne garde que l'IPv4 : `dhcps->dns_server[type] = *(ip_2_ip4(dnsserver));` (`dhcpserver.c:1572`),
   envoyée en option 6 (`dhcpserver.c:475`). D'une IPv6 il reste les 4 premiers octets.

Sources lues dans le paquet framework-espidf 5.5.4 (les bibliothèques compilées sont en 5.5.5).

## Observation

09/11/2026, ESP32-P4 du fork : les clients de l'AP recevaient `253.15.0.238`, alors que le DNS principal de la
station était `fd0f:ee:b0::1` (octets `fd 0f 00 ee`). Aucun nom ne se résolvait. Source : message du commit `2671a23f0`
du fork. Aucun journal de ce jour n'est joint à ce dossier.

## Correctif du fork, et sa faiblesse

Si le type n'est pas IPv4 : DNS1 enregistré (`ipv4_address[3]` en Wi-Fi, `eth_ipv4_address[3]` en Ethernet), sinon la
passerelle de la liaison montante.

Lu le 28/11 : le premier repli peut valoir 0 justement dans le cas visé.
- `ipv4_address[3]` est écrit au passage à l'état connecté : `(uint32_t)WiFi.dnsIP()` (`support_wifi.ino:1202`, amont).
- `dnsIP()` rend une adresse IPv6 quand le DNS principal en est une (`NetworkInterface.cpp:749-761`, cœur Arduino).
- Sa conversion en `uint32_t` vaut alors 0 (`IPAddress.h:83-84`).

Le DNS1 enregistré n'est donc utile que s'il était en IPv4 à la connexion. Sinon la carte offre sa passerelle, qui ne
répond pas forcément au DNS. On ignore quelle branche a servi le 09/11 : le résultat noté dans le commit (l'adresse de
la box) convient aux deux. Côté Ethernet, l'écriture est dans `xdrv_82_esp32_ethernet.ino:178` (DHCP seulement).

## Correctif proposé pour l'amont

À poser sur le code du PR 1, dans `rngxSetup`, entre `esp_netif_get_dns_info` et `esp_netif_set_dns_info`
(c'est le bloc du fork, commentaire et log réécrits en anglais) :

```cpp
  // The AP DHCP server only offers IPv4: an IPv6 main DNS would reach the clients as its first 4 bytes
  if ((ESP_OK != err) || (ESP_IPADDR_TYPE_V4 != ip_dns.ip.type) || (0 == ip_dns.ip.u_addr.ip4.addr)) {
    esp_netif_ip_info_t ip_uplink;
    uint32_t dns4 = (Wifi.status == WL_CONNECTED) ? Settings->ipv4_address[3] : Settings->eth_ipv4_address[3];
    if ((0 == dns4) && (ESP_OK == esp_netif_get_ip_info(esp_netif_uplink, &ip_uplink))) { dns4 = ip_uplink.gw.addr; }
    AddLog(LOG_LEVEL_INFO, PSTR("RGX: Main DNS is not IPv4, offering %_I to the AP clients"), dns4);
    ip_dns.ip.type = ESP_IPADDR_TYPE_V4;
    ip_dns.ip.u_addr.ip4.addr = dns4;
  }
```

## Reproduction sur carte (jamais faite)

1. Firmware ESP32 avec Range Extender et IPv6, d'abord sans le correctif.
2. Réseau qui donne à la carte un DNS principal en IPv6. Le relever sur la carte le jour de l'essai.
3. Un client sur l'AP (la Wemos) : relever son `DNSServer1` (`Status 5`). Attendu sans correctif : les 4 premiers
   octets de l'IPv6 ; avec : une IPv4, et une résolution de nom qui marche.
4. Relever la ligne `RGX:` et comparer l'adresse offerte au DNS1 enregistré et à la passerelle (chez soi les deux sont
   souvent la box : le résultat ne les départage pas).
5. Carte : le P4 était maître du garage au 23/11, demander avant d'y toucher. Demander aussi pour la carte du grenier ;
   son réseau Ethernet donne-t-il un DNS IPv6 : non vérifié.

## À trancher après la reproduction

- Garder le repli sur le DNS1 enregistré, ou ne garder que ce qui s'est montré utile.
- Voir si le DNS secondaire (`ESP_NETIF_DNS_BACKUP`) contient une IPv4 dans ce cas : non lu, non mesuré.
- Compiler sur l'amont avec le PR 1 fusionné (S3, P4, ESP32 classique, ESP8266).

## Doublons

28/11, `gh search issues --repo arendst/Tasmota --include-prs`, trois requêtes (`range extender DNS IPv6`,
`RgxState DNS IPv6`, `extender clients wrong DNS server`) : aucun résultat. Les discussions sont à rechercher de nouveau
avant de publier.

01/12, Discussions par GraphQL, cinq requêtes (`range extender DNS IPv6`, `RgxState DNS`, `extender clients DNS server
wrong`, `softAP DNS IPv6 DHCP`, `range extender DNS`) : seule la 25280 (la nôtre) parle du Range Extender, les autres
résultats traitent du W5500, de deux interfaces réseau ou d'un journal DNS. Issues et PR, trois requêtes (`range
extender DNS IPv6`, `extender DNS`, `DNS IPv6 DHCP server AP`) : aucun résultat. À relancer juste avant de publier.

## Branche préparée (01/12)

Worktree `Tasmota-pr-rgx-cmd`, branche `rgx-dns-ipv6` créée sur 402cc14cc (tête du PR 25354), auteur noreply
(`config --worktree`, vérifié par `git var`). Le correctif ci-dessus est posé dans `rngxSetup`, avec le type de l'adresse
ajouté au log (`type %d`) pour savoir à la reproduction quel cas a servi. Compilation hors page Build (`compile_dns.sh`,
bilan `%TEMP%/rgx/e1_resume.txt`), 01/12 : `tasmota32s3-rgx` SUCCESS en 1440 s, `tasmota32p4-rgx` SUCCESS en 5937 s, aucune
erreur, seul avertissement sur xdrv_58 le `#warning` habituel de la ligne 75 ; message `Main DNS is not IPv4` trouvé une
fois dans chacun des deux `firmware.bin` (le bloc est bien compilé). Commit `eda3fe2da` sur `rgx-dns-ipv6` (anglais,
noreply, après `controleur-secrets` : un seul bloc de 9 lignes). Sur demande de l'utilisateur (« pousse et publie »,
option « commentaire, ici ou à part ») : branche poussée sur `origin/rgx-dns-ipv6` après `preparateur-push`, puis
commentaire sur le PR 25354 (issuecomment-7300426789) avec le lien du commit et la question « dans ce PR ou à part ».
Reproduction sur carte pas encore faite : le commentaire le dit. Réponse d'arendst le 01/12 à 15:54 : « I'll merge this. Pls
new PR for suggested option. » PR 25354 fusionné en squash (`23da10719` sur `upstream/development`, fichiers du PR
identiques à 402cc14cc). Suite : `git rebase --onto upstream/development 402cc14cc rgx-dns-ipv6` dans le worktree,
compilation, push sur une branche NEUVE (`origin/rgx-dns-ipv6` porte déjà `eda3fe2da` : la réécrire exigerait `--force`),
puis PR au modèle d'arendst, après « oui ».

## PR ouvert (01/12)

Branche `rgx-dns-ipv4` créée sur `upstream/development` (6f62b393e), `cherry-pick` de `eda3fe2da` -> `ef25e961f` (même
patch-id), suivi vers upstream retiré. Compilation S3 non refaite sur cette base : un autre build tournait (garde du
script), le texte dit ce qui a été compilé (S3 et P4 sur le 25354). `preparateur-push` : on peut pousser ; push sur
`origin/rgx-dns-ipv4`. Choix de l'utilisateur : « ouvre le PR maintenant, case décochée » puis « oui » sur le texte.
PR amont 25370 : https://github.com/arendst/Tasmota/pull/25370 (1 fichier, +9, case « testé ESP32 » décochée, CLA cochée),
fil ajouté au suivi. Reste : essai sur le P4 et compte rendu sur le PR, réponse d'arendst.

## Fusion (02/12)

PR amont 25370 fusionné par arendst le 02/12 à 10:55 (heure de Paris), commentaire « Thx. ». Commit `35acbd95f` sur
`upstream/development`, même `patch-id` que `ef25e961f`. Reste : la reproduction sur carte ; un compte rendu sur le PR
fusionné est facultatif.

Relevé du P4 en lecture seule, 02/12 à 19:26 : le DNS principal de la station est en IPv4, le correctif ne s'y
déclencherait donc pas ce jour-là. La reproduction demande un réseau qui donne à la carte un DNS principal en IPv6.

À la synchro du fork, un seul conflit prévu (`git merge-tree`, 02/12) : le bloc DNS de `rngxSetup`. Prendre la version
amont (même logique ; changent les commentaires, le nom d'une variable et le texte du log, que seul ce fichier source
cherche). La ligne `softAP(... RGX_MAX_CLIENTS)`, propre au fork, se fusionne sans conflit.

## Brouillon du texte du PR (remplacé par le texte publié du PR 25370)

Range Extender: offer an IPv4 DNS server when the main DNS is IPv6

`rngxSetup()` copies the main DNS server of the uplink to the DHCP server of the Range Extender AP, whatever its address
type. That DHCP server only handles IPv4: ESP-IDF `dhcps_dns_setserver_by_type()` keeps `ip_2_ip4(dnsserver)`. With an
IPv6 main DNS the clients receive its first four bytes as an IPv4 DNS server (`fd00:1:2::1` becomes `253.0.0.1`) and
cannot resolve names. Seen on a dual stack ESP32-P4.

With this change, when the main DNS is not IPv4, the AP offers the stored IPv4 DNS of the uplink, or the uplink gateway
when none is stored. The gateway is not guaranteed to answer DNS requests.

## Au moment de publier

Nouveau worktree depuis `upstream/development`, avec aussitôt l'adresse noreply (`config --worktree user.email`,
vérifiée par `git var`). Aucun dièse devant un numéro de PR amont dans les messages de commit du fork.
