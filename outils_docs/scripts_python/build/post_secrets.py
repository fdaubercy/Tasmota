"""Mots de passe des cartes, cote build (plan secrets-hors-depot, A2 et A3) : script `post:` du fork.

Charge APRES ${esp32_defaults.extra_scripts} dans platformio_override.ini, donc apres les scripts post de l'amont :
1. pio-tools/dump-defines.py et gen-berry-defines.py viennent d'ecrire tasmota/tasmota_defines_for_berry.h et .be, qui
   recopient toute macro chaine, donc les PASS_* du fichier local tasmota/user_config_secrets.h : ces lignes sont
   retirees (secrets_locaux.nettoie_defines). Aucun code Berry ne lit ces macros.
2. pio-tools/post_esp32.py vient d'enregistrer esp32_create_combined_bin en post-action de firmware.bin (image du FS
   construite depuis custom_files_upload, donc avec les persist a marqueurs @secret:, fusionnee dans le factory.bin) :
   image_secrets.apres_factory, enregistree ici, passe APRES elle.
3. Les envs ESP8266 (env:tasmota-base-1M du cenv) ne chargent pas pre_utilitaires_platformio.py : le refus d'un
   firmware sans fichier local (ou a macro vide) est refait ici. Pour un ESP32, le pre-script a deja refuse.
pio-tools/ n'est pas touche (amont). Bancs : test_secrets_locaux.py, test_image_secrets.py.
"""
Import("env")  # noqa: F821  (SCons)

import sys
from os.path import join

from colorama import Fore, Style
from SCons.Script import COMMAND_LINE_TARGETS

sys.path.insert(0, join(env.subst("$PROJECT_DIR"), "outils_docs", "scripts_python", "build"))  # noqa: F821
import cfg_holder  # noqa: E402
import image_secrets  # noqa: E402
import secrets_locaux  # noqa: E402

if cfg_holder.construit_firmware(COMMAND_LINE_TARGETS):
    refus = secrets_locaux.message_refus(env.subst("$PROJECT_DIR"))  # noqa: F821
    if refus:
        print(Fore.RED + "✗ " + refus + Style.RESET_ALL)
        env.Exit(1)  # noqa: F821

retirees = secrets_locaux.nettoie_defines(env.subst("$PROJECT_DIR"))  # noqa: F821
if retirees:
    print(Fore.GREEN + "✔ Defines Berry : mots de passe retires ("
          + ", ".join(f"{f} : {n} ligne(s)" for f, n in retirees.items()) + ")" + Style.RESET_ALL)

env.AddPostAction("$BUILD_DIR/${PROGNAME}.bin", image_secrets.apres_factory)  # noqa: F821
