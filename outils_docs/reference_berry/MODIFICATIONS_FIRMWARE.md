# Modifications du firmware amont (C++ en dur)

Ce fork garde le firmware d'`arendst/Tasmota` tel quel, sauf ce qui est listé ici. Chaque ligne modifiée dans un fichier de l'amont est un piège à la synchro du fork : une modification locale et un changement de l'amont sur les mêmes lignes donnent un conflit (voir `CLAUDE.md` § Synchro du fork et `outils_docs/HISTORIQUE_SYNCHRO_FORK.md`). Après chaque synchro, relancer la recherche indiquée et vérifier que la modification est toujours là.

État vérifié le 2026-11-23 par lecture du fichier et comparaison avec `upstream/development`.

## Pied de page de la WebUI

Fichier : `tasmota/tasmota_xdrv_driver/xdrv_01_9_webserver.ino`. Retrouver : `git grep "Au Bonheur des Asturies" tasmota/`.

Deux lignes diffèrent de l'amont, toutes deux autour de la constante `HTTP_END` :

1. La constante `HTTP_END` (pied de page de chaque page). Amont :

   ```
   "...<a href='https://github.com/arendst/Tasmota' target='_blank' style='color:#aaa;'>Tasmota %s %s " D_BY " Theo Arends</a></div>"
   ```

   Fork (un seul `%s` pour la version, plus de nom d'image, signature de l'auteur du fork) :

   ```
   "...<a href='https://github.com/arendst/Tasmota' target='_blank' style='color:#aaa;'>Tasmota %s " D_BY " Au Bonheur des Asturies</a><div>"
   ```

   Le fork se termine par `<div>` là où l'amont écrit `</div>` : balise jamais refermée, sans effet visible, à corriger si la ligne est retouchée.

2. L'appel unique à `HTTP_END`, dans `WSContentStop` (l'ancien texte parlait de « deux appels » : il n'y en a qu'un). Amont : `WSContentSend_P(HTTP_END, TasmotaGlobal.version, TasmotaGlobal.image_name);` ; fork : `WSContentSend_P(HTTP_END, TasmotaGlobal.version);`. Les deux changements vont ensemble : le nombre d'arguments doit correspondre au nombre de `%s` de la constante, sinon l'affichage est faux ou le firmware plante à l'exécution.

Après une synchro, si l'amont a retouché `HTTP_END` ou `WSContentStop`, refaire les deux modifications ensemble.

## Pile de la boucle des firmwares LVGL (2026-12-01)

Fichier : `tasmota/include/tasmota_configurations_ESP32.h`, bloc `#ifdef FIRMWARE_LVGL`. Retrouver : `git grep -n "ne fait que monter la pile" tasmota/`.

Amont : `#undef SET_ESP32_STACK_SIZE` puis `#define SET_ESP32_STACK_SIZE (24 * 1024)`, sans condition. Ce fichier est lu après `user_config_override.h` (`tasmota_globals.h` l'inclut après `my_user_config.h`) : toute carte construite avec `-D FIRMWARE_LVGL` (env `tasmota32s3-base-N16R8` et ses dérivés) avait donc 24 Ko, quoi que dise sa section.

Fork : les deux lignes sont entourées de `#if SET_ESP32_STACK_SIZE < (24 * 1024)` ... `#endif`. Le bloc ne fait plus que monter la pile à 24 Ko, comme le post-traitement de `my_user_config.h`. Une section de `user_config_override.h` peut alors fixer davantage. Les cartes à 24 Ko ou sans réglage ne changent pas.

Pourquoi : FreeType pose 16 Ko sur la pile à chaque rendu de glyphe (`ftgrays.c`, `FT_RENDER_POOL_SIZE`). Sur l'écran 7B des débits, il ne restait que 1,8 Ko libres au plus bas à 24 Ko (`tasmota.memory()["stack_low"]`), contre 9,8 Ko à 32 Ko, pour 8 Ko de tas interne en moins. Sa section fixe 32 Ko (plan `debits-pac-deux-cartes`, A9d). C'est une marge de sécurité : la pile n'était pas la cause du plantage au démarrage des pages 4 et 7, qui se produit encore à 32 Ko. Contrôle sur la carte : `Br tasmota.memory()['stack_size']` doit rendre la valeur de la section.

Après une synchro, si l'amont a retouché ce bloc, remettre la condition.

## Nombre de clients du point d'accès du Range Extender (2026-11-29)

Fichier : `tasmota/tasmota_xdrv_driver/xdrv_58_range_extender.ino`. Retrouver : `git grep -n "RGX_MAX_CLIENTS" tasmota/`.

Amont : `WiFi.softAP(SettingsText(SET_RGX_SSID), SettingsText(SET_RGX_PASSWORD));`, donc le maximum d'Arduino, 4 clients.

Fork : deux changements.
1. Un bloc `#ifndef RGX_MAX_CLIENTS` / `#define RGX_MAX_CLIENTS 4` / `#endif`, juste après `NAPT_PORT`.
2. L'appel devient `WiFi.softAP(SettingsText(SET_RGX_SSID), SettingsText(SET_RGX_PASSWORD), 1, 0, RGX_MAX_CLIENTS);`. Le canal 1 et le SSID visible sont les valeurs par défaut d'Arduino, inchangées.

Le défaut reste 4. Une carte qui veut plus de clients définit `RGX_MAX_CLIENTS` dans sa section de `user_config_override.h`. Le maître du garage (`FIRMWARE_ESP32P4_GARAGE_SERVEUR_MODBUS`) en a 6 : la cuve, le rideau, la future carte des plateformes et des stations de passage (plan `garage-interieur-plateformes`, A0). L'appel est commun à l'ESP32 et à l'ESP8266, qui prennent tous deux le nombre maximum de clients en 5e argument. Sur le P4, le Wi-Fi passe par le coprocesseur C6 (esp-hosted). Personne n'a encore vérifié sur la carte que le C6 applique ce maximum.

Après une synchro, si l'amont a retouché l'appel `WiFi.softAP` ou les defines `NAPT`, remettre le bloc et les trois arguments.
