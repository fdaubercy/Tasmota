#!/usr/bin/env python3
# -*- coding: utf-8 -*-
# pyright: reportUndefinedVariable=false, reportMissingModuleSource=false
"""
Script PlatformIO pre-build — utilitaires automatiques avant chaque compilation.

Déclenché automatiquement par PlatformIO via `extra_scripts = pre:...` dans platformio.ini.
S'appuie sur l'environnement actif (`$PIOENV`) pour adapter dynamiquement la configuration
du projet. Regroupe les fonctions suivantes :

ADAPTATION DU PROJET (adapteParametresPlatformio_override)
    À chaque build, déduit le chemin `data_dir` depuis le nom de l'environnement actif
    (ex. `garage-tasmota32p4-serveur-modbus` → `data/garage/tasmota32p4-serveur-modbus`),
    met à jour `platformio_override.ini` en préservant commentaires et indentation,
    et crée le dossier cible s'il n'existe pas. Un backup `.bak` est créé avant modification.

SYNCHRONISATION IDF55 (update_idf55_platform_packages)
    Uniquement pour ESP32-P4 (environnement contenant `32p4`) avec le flag
    `UPDATE_IDF55_PLATFORM` dans les build_flags : délègue la synchronisation du
    framework IDF55 au script externe `update_idf55_framework.py` afin d'éviter les
    conflits de cache entre framework S3 et P4.

INCRÉMENT CFG_HOLDER (increment_config_holder)
    Incrémente automatiquement la valeur de `CFG_HOLDER` dans `user_config_override.h`
    pour forcer Tasmota à recharger sa configuration SECTION1 depuis la flash.
    Sans effet si `CFG_HOLDER` est déjà fixé dans les build_flags. Cycle 0–65535.

COPIE TEMPORAIRE DES FICHIERS GÉNÉRIQUES (copy_fs_image / remove_backup_data)
    Avant la construction du filesystem (buildfs/uploadfs/upload/erase_upload),
    copie les dossiers génériques partagés (`data/fs`, `data/json`, `data/sd`) dans
    le dossier `data_dir` du module courant — les fichiers de `data/fs` sont posés
    directement à la racine. Après le build (via `atexit`), tous les fichiers temporaires
    ainsi copiés sont supprimés, laissant uniquement les fichiers propres au module.

AFFICHAGE DE LA VERSION TASMOTA (afficher_version_tasmota)
    Lit `tasmota/include/tasmota_version.h` et affiche la version courante de Tasmota
    (format `X.Y.Z.W` et valeur hex) dans la console au démarrage du build.

UTILITAIRES INI (apply_rules_to_section / apply_rules_to_entire_file / ...)
    Moteur générique de modification de fichiers `.ini` par règles (`replace`, `append`,
    `remove`). Préserve commentaires inline, indentation et alignement d'origine.
"""

Import("env")  # type: ignore[name-defined]  # SCons/PlatformIO global, injected at runtime
platform = env["PIOPLATFORM"]  # type: ignore[name-defined]

import configparser
import re
import shutil
import os
import sys
import subprocess
import json
from os.path import isfile, join
from enum import Enum
from colorama import Back, Fore, Style, deinit, init
import atexit
from SCons.Script import GetBuildFailures

# Initialise colorama
# init(autoreset=True)

# ============================================================
# ✨ CLASS VARIABLES GLOBALES ...
# ============================================================
class Global:
    environnement = env.subst('$PIOENV')
    liste_fichiers_exclus = None                    # Fichiers déjà présents avant la copie ; None = copy_fs_image n'a pas tourné
    ignore_dirs = ["fs"]                            # Dossier pour lequel les fichiers sont copiés à la racine
    dossiers_a_copier = ["fs", "json", "sd"]        # Dossiers globaux à copie temporairement avant upload
    build_success = False

# Détection environnement safeboot — désactive les fonctions non pertinentes
is_safeboot = "-safeboot" in Global.environnement
if is_safeboot:
    print(Fore.CYAN + Style.BRIGHT + f"ℹ Environnement safeboot détecté ('{Global.environnement}') :")
    print(Fore.CYAN + "  → adapteParametresPlatformio_override  : ignorée")
    print(Fore.CYAN + "  → update_idf55_platform_packages       : ignorée")
    print(Fore.CYAN + "  → increment_config_holder              : ignorée")
    print(Fore.CYAN + "  → copy_fs_image / remove_backup_data   : ignorées")
    print(Fore.CYAN + "  → afficher_version_tasmota             : active")
    print(Fore.CYAN + "  → USE_CONFIG_OVERRIDE                  : supprimé")
    build_flags = env.get("BUILD_FLAGS", [])
    filtered = [f for f in build_flags if "USE_CONFIG_OVERRIDE" not in f]
    env.Replace(BUILD_FLAGS=filtered)

# ============================================================
# ✨ OUTILS DE BACKUP, GESTION DES INDENTATIONS ...
# ============================================================
def create_backup(file, fileBackup):
    """Crée une sauvegarde .bak du fichier original."""
    if os.path.exists(file):
        shutil.copyfile(file, fileBackup)
        print(Fore.GREEN + f"✔ Sauvegarde créée : {fileBackup}")

def load_ini_with_comments(path):
    with open(path, "r", encoding="utf-8") as f:
        raw_lines = f.readlines()

    parser = configparser.ConfigParser(inline_comment_prefixes=(";", "#"))
    parser.optionxform = str
    parser.read(path, encoding="utf-8")

    return raw_lines, parser

def detect_indent(line):
    return re.match(r"(\s*)", line).group(1)

def format_aligned_option(line, key, values, comment):
    m = re.match(r"(\s*)(" + re.escape(key) + r")(\s*)=(\s*)(.*)", line)

    if not m:
        indent = detect_indent(line)
        return [f"{indent}{key} = {values[0]} {comment}".rstrip() + "\n"] + \
               [f"{indent}{v}\n" for v in values[1:]]

    indent_before = m.group(1)
    key_part = m.group(2)
    spaces_before_eq = m.group(3)
    spaces_after_eq = m.group(4)

    formatted = [
        f"{indent_before}{key_part}{spaces_before_eq}={spaces_after_eq}{values[0]} {comment}".rstrip() + "\n"
    ]

    indent_next = indent_before + \
        " " * (len(key_part) + len(spaces_before_eq) + 1 + len(spaces_after_eq))

    for v in values[1:]:
        formatted.append(f"{indent_next}{v}\n")

    return formatted

def remove_parameter_from_option(line, key, values_to_remove, following_lines):
    m = re.match(r"(\s*)(" + re.escape(key) + r")(\s*)=(\s*)(.*)", line)
    if not m:
        return [line] + [l + "\n" for l in following_lines]

    indent_before = m.group(1)
    key_part = m.group(2)
    spaces_before_eq = m.group(3)
    spaces_after_eq = m.group(4)
    first_value = m.group(5).strip().split(";", 1)[0]

    values = [first_value] + [l.strip() for l in following_lines]
    filtered = [v for v in values if v not in values_to_remove]
    if not filtered:
        filtered = [""]

    formatted = [
        f"{indent_before}{key_part}{spaces_before_eq}={spaces_after_eq}{filtered[0]}\n"
    ]

    indent_next = indent_before + \
        " " * (len(key_part) + len(spaces_before_eq) + 1 + len(spaces_after_eq))

    for v in filtered[1:]:
        formatted.append(f"{indent_next}{v}\n")

    return formatted

def apply_rules_to_section(section_name, lines, rules):
    new_lines = []
    in_section = False
    options_done = {opt: False for opt in rules}

    i = 0
    while i < len(lines):
        line = lines[i]

        sec_match = re.match(r"\s*\[(.+?)\]\s*", line)
        if sec_match:
            current = sec_match.group(1)

            if in_section and current != section_name:
                new_lines.extend(insert_missing_options(rules, options_done))
                in_section = False

            in_section = (current == section_name)
            new_lines.append(line)
            i += 1
            continue

        if in_section and "=" in line and not line.strip().startswith(("#", ";")):
            key = line.split("=", 1)[0].strip()

            if key in rules:
                rule = rules[key]
                options_done[key] = True

                indent = detect_indent(line)

                # Commentaire inline
                comment = ""
                if ";" in line:
                    comment = ";" + line.split(";", 1)[1].rstrip("\n")

                # lignes multi-lignes
                following = []
                j = i + 1
                while (
                    j < len(lines)
                    and lines[j].startswith(indent + " ")
                    and not re.match(r"\s*\[", lines[j])
                ):
                    following.append(lines[j].rstrip("\n"))
                    j += 1

                if "replace" in rule:
                    new_lines.extend(format_aligned_option(line, key, rule["replace"], comment))

                elif "append" in rule:
                    current_val = [line.split("=", 1)[1].split(";", 1)[0].strip()]
                    merged = current_val + following + rule["append"]
                    new_lines.extend(format_aligned_option(line, key, merged, comment))

                elif "remove" in rule:
                    new_lines.extend(remove_parameter_from_option(line, key, rule["remove"], following))

                i = j
                continue

        new_lines.append(line)
        i += 1

    if in_section:
        new_lines.extend(insert_missing_options(rules, options_done))

    return new_lines

def insert_missing_options(rules, options_done):
    out = []
    indent = "    "
    for key, done in options_done.items():
        if not done:
            rule = rules[key]
            if "replace" in rule:
                vals = rule["replace"]
            elif "append" in rule:
                vals = rule["append"]
            else:
                continue

            out.append(f"{indent}{key}           = {vals[0]}\n")
            for v in vals[1:]:
                out.append(f"{indent}{v}\n")
    return out

def apply_rules_to_entire_file(lines, rules):
    for section, opts in rules.items():
        lines = apply_rules_to_section(section, lines, opts)
    return lines

# Crée le chemin d'accès au dossier data spécifique à chaque module à partir de l'environnement
# ex Transforme 'garage-tasmota32p4-serveur-modbus' -> 'data/garage/tasmota32p4-serveur-modbus'
def transform_name(name: str) -> str:
    # Vérifie qu'il y a au moins 2 segments
    parts = name.split("-")
    if len(parts) < 2:
        raise ValueError("Le nom doit contenir au moins un tiret.")

    first = parts[0]          # tasmota32p4
    second = parts[1]         # garage
    rest = parts[2:]          # ['serveur', 'modbus']

    # Reconstruit "tasmota32p4-serveur-modbus"
    new_tail = "-".join([first] + rest) if rest else first

    return f"data/{second}/{new_tail}"

# Vérifie si chaque dossier du chemin donné en paramétre existe.
# Sinon, il le crée
def ensure_path(path: str) -> None:
    """
    Vérifie si chaque dossier du chemin existe.
    Si non, il le crée.
    """
    # Supprime un éventuel slash final
    normalized = path.rstrip("/")

    # Création récursive
    if not os.path.exists(normalized):
        print(Fore.GREEN + f"✔ Création du chemin : {normalized}")
        os.makedirs(normalized, exist_ok=True)
    else:
        print(Fore.YELLOW + f"⚠ Le chemin existe déjà : {normalized}")


def adapteParametresPlatformio_override():
    # Uniquement pour les environnements au format "module-type-..." (avec tiret)
    parts = Global.environnement.split("-")
    if len(parts) < 2:
        print(Fore.YELLOW + f"⚠ Environnement '{Global.environnement}' sans tiret : adaptation platformio_override ignorée.")
        return

    # Fichier INI unique
    FILE = "platformio_override.ini"
    BACKUP = FILE + ".bak"
    create_backup(FILE, BACKUP)

    # Crée le répertoire s'il n'existe pas
    # repertoire = os.path.dirname(ini_path)
    new_data_dir = transform_name(Global.environnement)
    ensure_path(new_data_dir)
    # PlatformIO a lu platformio_override.ini AVANT ce pre-script : sans cette ligne, le lancement en cours garde le
    # data_dir du lancement precedent, et un buildfs seul construit l'image avec le dossier d'un AUTRE env (P4 avec
    # le FS de la cuve le 2026-10-26). La plateforme lit PROJECT_DATA_DIR apres les pre-scripts (DataToBin de son
    # main.py). Banc : build/test_data_dir.py.
    env.Replace(PROJECT_DATA_DIR=os.path.join(env.subst("$PROJECT_DIR"), new_data_dir))
    print(Fore.GREEN + f"✔ La valeur de 'data_dir' mise à jour à '{new_data_dir}' dans '{FILE}'.")

    # ============================================================
    # CONFIGURATION DES RÈGLES
    # ============================================================
    RULES = {
        "env:tasmota32_base": {
            # "extra_scripts": {
                # "replace": ["${esp_defaults.extra_scripts}","pre:mon_nouveau_script.py"],
                # "remove": ["pre:outils_docs/scripts_python/utilitaires_upload.py"],
                # "append": ["pre:ajout_auto.py"]
            # }
        },
        "platformio": {
            "data_dir": {
                "replace": [new_data_dir],
                # "remove": ["pre:outils_docs/scripts_python/utilitaires_upload.py"],
                # "append": ["pre:ajout_auto.py"]
            }
        }
    }
    # ============================================================

    raw_lines, parser = load_ini_with_comments(FILE)

    updated = apply_rules_to_entire_file(raw_lines, RULES)

    with open(FILE, "w", encoding="utf-8") as f:
        f.writelines(updated)

    print(Fore.GREEN + f"✔ Modifications appliquées avec succès dans {FILE}")

# Synchronise platform_packages IDF55: Si c'est un ESP32-P4) et que le flag 'UPDATE_IDF55_PLATFORM' est défini
# dans platformio_tasmota32.ini. Évite le conflit de cache entre framework S3 et P4.
# Note : si la valeur est modifiée, elle sera effective au prochain build.
def update_idf55_platform_packages():
    script = os.path.join(env.subst("$PROJECT_DIR"), "outils_docs", "scripts_python", "build", "update_idf55_framework.py")
    if not os.path.isfile(script):
        print(Fore.YELLOW + f"⚠ Script introuvable, synchronisation IDF55 ignorée : {script}")
        return
    result = subprocess.run(
        [sys.executable, script],
        cwd=env.subst("$PROJECT_DIR"),
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    if result.stdout:
        print(result.stdout, end="")
    if result.returncode != 0 and result.stderr:
        print(Fore.RED + result.stderr, end="")

# ============================================================
# ✨ FONCTIONS PERSONNALISEES ...
# ============================================================
# Fonction chargée d'incrémenter le paramètre CONFIG_HOLDER dans le fichier user_config_override.h
def increment_config_holder():
    # Vérifie si CFG_HOLDER est déjà défini dans les build_flags
    for flag in env.get("BUILD_FLAGS"):
        match = re.match(r"-D\s*CFG_HOLDER=(\d+)", flag)
        if match:
            cfg_holder_value = int(match.group(1))
            print(Fore.RED + f"Paramètre CFG_HOLDER (valeur={cfg_holder_value}) trouvé dans les build_flags")
            return

    user_config_path = os.path.join(env.subst("$PROJECT_SRC_DIR"), "user_config_override.h")

    if not os.path.isfile(user_config_path):
        print(Fore.RED + "Le fichier user_config_override.h n'existe pas dans le répertoire source du projet.")
        return

    with open(user_config_path, "r") as file:
        lines = file.readlines()

    config_holder_line_index = None
    for index, line in enumerate(lines):
        if "#define CFG_HOLDER" in line:
            config_holder_line_index = index
            break

    if config_holder_line_index is None:
        print(Fore.RED + "La ligne #define CFG_HOLDER n'a pas été trouvée dans user_config_override.h.")
        return

    current_value_match = re.search(r"#define CFG_HOLDER\s+(\d+)", lines[config_holder_line_index])
    if not current_value_match:
        print(Fore.RED + "Impossible d'extraire la valeur actuelle de CFG_HOLDER.")
        return

    current_value = int(current_value_match.group(1))
    # CFG_HOLDER est un uint16 : a 65535, on reboucle a 1 (audit E5/P2.3 : new_value n'etait pas affecte,
    # UnboundLocalError cassait le build). Toute valeur differente de la precedente suffit a recharger SECTION1.
    if current_value >= 65535:
        new_value = 1
        print(Fore.RED + "La valeur de CFG_HOLDER a atteint la limite maximale de 65535 : retour a 1.")
    else:
        new_value = current_value + 1
    lines[config_holder_line_index] = f"\t\t#define CFG_HOLDER \t\t{new_value}\t\t\t// [Reset 1] Change this value to load SECTION1 configuration parameters to flash\n"

    with open(user_config_path, "w") as file:
        file.writelines(lines)

    print(Fore.GREEN + f"✔ Le paramètre 'CFG_HOLDER' incrémenté de {current_value} à {new_value} dans user_config_override.h.")
    return True

"""    
    Les differntes possibilités de récupération des build_flags: 
    env.get("BUILD_FLAGS", [])
    env.get("$PLATFORMIO_BUILD_FLAGS")
    env.subst(env.get("BUILD_FLAGS"))
    env.GetProjectOption("build_flags")
    print(env.GetProjectOption("build_flags"))

    Ajouter un build_flag pour tester
    env.Append(BUILD_FLAGS=["-D DYNAMIC_FLAG=1"]) 
"""

# Liste les fichiers déjà présent dans le dossier avant ajout des fichiers génériques
def list_files_recursive(folder):
    files_list = []

    for root, dirs, files in os.walk(folder):
        for file in files:
            full_path = os.path.join(root, file)
            relative_path = os.path.relpath(full_path, folder)
            files_list.append(relative_path)

    return files_list

def _noms_fichiers_option(nom_option):
    """Noms de base (sans chemin) des fichiers listés dans une option d'env multi-lignes.

    Option absente : GetProjectOption lève, on renvoie set() — c'est le cas courant, et
    c'est ce que fait aussi pio-tools/solidify-from-url.py:154.
    """
    try:
        brut = env.GetProjectOption(nom_option)
    except Exception:
        return set()
    if not brut:
        return set()
    lignes = brut.splitlines() if isinstance(brut, str) else list(brut)
    return {os.path.basename(l.strip()) for l in lignes if l.strip()}


def modules_solidifies():
    """Noms de fichiers déclarés dans `custom_berry_solidify` pour CET environnement.

    Ces modules-là sont compilés DANS le firmware (structures C en flash). Les envoyer
    aussi sur le LittleFS ne sert à rien :
      - `import` sert le module natif et ignore le fichier
        (lib/libesp32/berry/src/be_module.c::be_module_load_nocache : load_native avant load_package) ;
      - mais `gestionFileFolder.compileModule()` compilerait quand même le .be en .bec
        au démarrage — du temps de boot et des écritures flash pour rien.

    En ne copiant pas le fichier, `compileModule` devient un no-op silencieux
    (data/fs/gestionFileFolder.be::compileModule : `else return true` si le .be est absent).
    Aucune ligne de Berry à modifier, aucune double comptabilité : la déclaration
    `custom_berry_solidify` de l'env commande tout.
    """
    return _noms_fichiers_option("custom_berry_solidify")


def modules_exclus():
    """Liste noire explicite : fichiers listés dans `custom_files_exclude`.

    Complément de `custom_berry_solidify` : ces .be NE sont PAS solidifiés mais l'utilisateur
    choisit malgré tout de ne pas les embarquer sur le LittleFS (bibliothèque data/fs/ trop
    large pour la partition, module en sommeil, etc.). Contrairement à l'exclusion des
    solidifiés, c'est un choix explicite : il s'applique TOUJOURS, sans garde opt-in.
    """
    return _noms_fichiers_option("custom_files_exclude")


def copy_fs_image(source, target, env):
    # print(Fore.BLUE + ">>>>>>>>>>>>>>>>> copy_fs_image")
    # Ne faire la suite que si la target est compris dans ce tableau
    optimized_targets = ["buildfs", "uploadfs", "erase_upload", "upload"]
    argv_string = " ".join(sys.argv)

    is_optimized_targets = any(target in argv_string for target in optimized_targets)
    # Accrochee a firmware.bin ET a littlefs.bin : une seule copie par build (audit E6/P2.6, 2026-10-25).
    # Un second inventaire, pris APRES la copie, ferait passer les copies temporaires pour des fichiers
    # de la carte : remove_backup_data les laisserait alors dans son dossier.
    if is_optimized_targets and Global.liste_fichiers_exclus is not None:
        print(Fore.CYAN + "ℹ Fichiers temporaires deja copies pour ce build : rien a refaire")
        return
    if is_optimized_targets:
        try:
            source_dir = "data"
            source_dir = os.path.abspath(source_dir)

            # Liste les fichiers déjà présents dans 'dest_dir'
            dest_root = transform_name(Global.environnement)
            dest_dir = os.path.abspath(dest_root)

            Global.liste_fichiers_exclus = list_files_recursive(dest_dir)

            # Crée le dossier destination s'il n'existe pas
            os.makedirs(dest_dir, exist_ok=True)

            for item in Global.dossiers_a_copier:
                source_dir_path = os.path.join(source_dir, item)
                dest_dir_path = os.path.join(dest_dir, item)

                # Ignorer un dossier si demandé
                if os.path.isdir(source_dir_path) and item in Global.ignore_dirs :
                    print(Fore.GREEN + f"✔ Dossier ignoré (mais fichiers copiés à la racine) : {source_dir_path}")

                    # Modules déjà dans le firmware : inutile de les envoyer aussi sur le FS.
                    # + liste noire explicite (custom_files_exclude) : .be non solidifiés
                    #   que l'utilisateur choisit malgré tout de ne pas embarquer.
                    solidifies = modules_solidifies()
                    exclus = modules_exclus()

                    # Copier uniquement les fichiers directement dans ce dossier
                    for subitem in os.listdir(source_dir_path):
                        sub_src = os.path.join(source_dir_path, subitem)

                        if os.path.isfile(sub_src):
                            if subitem in solidifies:
                                print(Fore.CYAN + f"  → Solidifié dans le firmware, non copié sur le LittleFS : {subitem}")
                                continue
                            if subitem in exclus:
                                print(Fore.CYAN + f"  → Liste noire (custom_files_exclude), non copié sur le LittleFS : {subitem}")
                                continue

                            flat_dst = os.path.join(dest_root, subitem)
                            print(Fore.GREEN + f"  → Copie du fichier temporaire ignoré : {sub_src} → {flat_dst}")

                            # S'assurer que le dossier racine existe
                            os.makedirs(dest_dir, exist_ok=True)

                            # Copie
                            shutil.copy2(sub_src, flat_dst)

                    continue  # on n'entre pas dans le dossier pour copie standard

                # Copier les dossiers
                if os.path.isdir(source_dir_path):
                    print(Fore.GREEN + f"  → Copie du dossier temporaire : {source_dir_path} → {dest_dir_path}")
                    # La liste noire (custom_files_exclude) vaut aussi pour data/sd et data/json, par nom de
                    # fichier : ex. ECharts (data/sd/js) n'est embarqué que sur les S3/P4 (2026-10-18)
                    exclus = modules_exclus()
                    def ignore_exclus(dossier, noms):
                        ignores = [n for n in noms if n in exclus and os.path.isfile(os.path.join(dossier, n))]
                        for n in ignores:
                            print(Fore.CYAN + f"  → Liste noire (custom_files_exclude), non copié sur le LittleFS : {n}")
                        return ignores
                    shutil.copytree(source_dir_path, dest_dir_path, dirs_exist_ok=True, ignore=ignore_exclus)

                # Copier les fichiers à la racine
                elif os.path.isfile(source_dir_path):
                    print(Fore.GREEN + f"  → Copie du fichier temporaire : {source_dir_path} → {dest_dir_path}")
                    shutil.copy2(source_dir_path, dest_dir_path)

        except Exception as e:
            print(Fore.RED + f"✗ Erreur lors de la copie: {e}")
            # Relancer : avaler l'erreur laisserait construire ET flasher un LittleFS incomplet,
            # sans autre signe que cette ligne noyée dans le log. L'échec fait tomber la cible
            # SCons ; le nettoyage reste assuré par atexit (remove_backup_data).
            raise

def remove_backup_data(source, target, env):
    # Ne faire la suite que si la target est compris dans ce tableau
    optimized_targets = ["buildfs", "uploadfs", "erase_upload", "upload", "factory_flash", "sortie_script"]
    argv_string = " ".join(sys.argv)

    is_optimized_targets = any(target in argv_string for target in optimized_targets)
    if is_optimized_targets:
        try:
            if Global.liste_fichiers_exclus is None:
                # copy_fs_image n'a pas tourné (firmware.bin déjà à jour -> pas de PreAction) :
                # aucune copie temporaire à retirer. Surtout NE RIEN supprimer : sans inventaire
                # préalable, tout le dossier du module (_persist.json, autoexec.be…) passerait
                # pour temporaire.
                print(Fore.CYAN + "ℹ Aucune copie temporaire effectuée : rien à nettoyer")
            else:
                # Normaliser les chemins (séparateurs, .., etc.) des fichiers à conserver
                keep_set = {os.path.normpath(p) for p in Global.liste_fichiers_exclus}

                dest_dir = transform_name(Global.environnement)
                for root, dirs, files in os.walk(dest_dir, topdown=False):
                    root_rel = os.path.relpath(root, dest_dir)

                    # === 1. Suppression des fichiers ===
                    for f in files:
                        file_rel = os.path.normpath(os.path.join(root_rel, f)) if root_rel != "." else f
                        if file_rel not in keep_set:
                            full_path = os.path.join(root, f)
                            print(Fore.GREEN + f"✔ Suppression du fichier temporaire : {full_path}")
                            os.remove(full_path)

                    # === 2. Suppression des dossiers vides ===
                    # On supprime un dossier s’il n’est pas nécessaire pour un élément dans keep_list
                    if root_rel != ".":
                        # Vérifier si un chemin gardé se trouve dans ce dossier
                        needs_folder = any(
                            k.startswith(root_rel + os.sep) or k == root_rel
                            for k in keep_set
                        )

                        if not needs_folder:
                            print(Fore.GREEN + f"✔ Suppression dossier temporaire : {root}")
                            shutil.rmtree(root, ignore_errors=True)

                print(Fore.GREEN + "✔ Fichiers temporaires nettoyés")

        except Exception as e:
            print(Fore.RED + f"✗ Erreur lors de la suppression: {e}")

        # Appelée par atexit, donc AUSSI après un échec : le statut réel se lit dans SCons,
        # pas dans le simple fait d'arriver ici (sinon « réussi » juste avant [FAILED]).
        echecs = GetBuildFailures()
        Global.build_success = not echecs
        if echecs:
            for e in echecs:
                print(Fore.RED + f"✗ Build/upload en ÉCHEC : {e.node} -> {e.errstr}")
        else:
            print(Fore.GREEN + "✔ Build/upload réussi")


# ============================================================
# ✨ VERSION TASMOTA ...
# ============================================================
def afficher_version_tasmota():
    """Lit et affiche la version Tasmota depuis tasmota/include/tasmota_version.h."""
    version_file = os.path.join(env.subst("$PROJECT_DIR"), "tasmota", "include", "tasmota_version.h")
    if not os.path.isfile(version_file):
        print(Fore.YELLOW + "⚠ tasmota_version.h introuvable, version non affichée.")
        return

    with open(version_file, "r", encoding="utf-8") as f:
        content = f.read()

    # Format attendu : TASMOTA_VERSION = 0x0F040001;   // 15.4.0.1
    m = re.search(r'TASMOTA_VERSION\s*=\s*(0x[0-9A-Fa-f]+)\s*;\s*//\s*([\d.]+)', content)
    if m:
        hex_val = m.group(1)
        version_str = m.group(2)
    else:
        # Fallback : décode le hex sans commentaire
        m = re.search(r'TASMOTA_VERSION\s*=\s*(0x([0-9A-Fa-f]{8}))', content)
        if not m:
            print(Fore.YELLOW + "⚠ Version Tasmota introuvable dans tasmota_version.h.")
            return
        hex_val = m.group(1)
        val = int(m.group(2), 16)
        version_str = f"{(val >> 24) & 0xFF}.{(val >> 16) & 0xFF}.{(val >> 8) & 0xFF}.{val & 0xFF}"

    print(Fore.CYAN + f"✔ Version Tasmota : {version_str}  ({hex_val})")

afficher_version_tasmota()

# ============================================================
# 🔌 CIBLE « PONT SERIE » (pioarduino > Project Tasks > <env> > Custom)
# ============================================================
from SCons.Script import COMMAND_LINE_TARGETS
sys.path.insert(0, join(env.subst("$PROJECT_DIR"), "outils_docs", "scripts_python", "build"))
import cible_pont_serie
cible_pont_serie.enregistre(env)
# 🛰 CIBLE « SNIFFEUR MQTT » (meme menu Custom) : ecoute / publie sur le broker MQTT
import cible_sniffeur_mqtt
cible_sniffeur_mqtt.enregistre(env)
# 📜 CIBLE « SERVEUR SYSLOG » (meme menu Custom) : recoit les logs UDP des modules (SYS_LOG_HOST)
import cible_syslog_tasmota
cible_syslog_tasmota.enregistre(env)
# 🔀 CIBLE « SNIFFEUR MODBUS » (meme menu Custom) : ecoute le bus RS485 par le convertisseur USB-RS485
import cible_sniffeur_modbus
cible_sniffeur_modbus.enregistre(env)
# 🔍 CIBLE « SNIFFEUR I2C » (meme menu Custom) : ecoute un bus I2C par l'ESP32-S3 dedie (firmware_sniffeur_i2c)
import cible_sniffeur_i2c
cible_sniffeur_i2c.enregistre(env)
# 📡 CIBLE « TESTEUR UDP » (meme menu Custom) : teste l'UDP unicast / multicast maitre <-> esclave par leurs ports serie
import cible_testeur_udp
cible_testeur_udp.enregistre(env)
# 🔄 CIBLE « SYNCHRO DU FORK » (meme menu Custom) : page web de la synchro du fork avec l'amont (merge / rebase)
import cible_synchro_fork
cible_synchro_fork.enregistre(env)
# 🧭 CIBLE « ANNUAIRE DES OUTILS » (meme menu Custom) : page d'accueil des outils PC (ouvre la page s'il tourne deja)
import cible_annuaire
cible_annuaire.enregistre(env)

import cible_build_web
cible_build_web.enregistre(env)
# 🗂 CIBLE « FICHIERS BERRY PAR ENV » (meme menu Custom) : fichiers Berry de chaque env et creation d'env
import cible_fichiers_berry
cible_fichiers_berry.enregistre(env)
# 🧩 CIBLE « ASSISTANT PERSIST » (meme menu Custom) : creation guidee du persist d'une nouvelle carte
import cible_assistant_persist
cible_assistant_persist.enregistre(env)
# CIBLE ATELIER DES GRAPHIQUES (meme menu Custom) : pages de graphiques des cartes S3/P4
import cible_atelier_graphiques
cible_atelier_graphiques.enregistre(env)
# CIBLE ATELIER DES ECRANS (meme menu Custom) : ecrans HASPmota / LVGL des cartes
import cible_atelier_ecrans
cible_atelier_ecrans.enregistre(env)
# CIBLE ETIQUETTES QR CODE (meme menu Custom) : QR code d'identite des cartes, etiquettes et planches
import cible_etiquettes_qr
cible_etiquettes_qr.enregistre(env)
# CIBLE FABRIQUE D'EXTENSIONS (meme menu Custom) : creer, verifier, fabriquer et envoyer un .tapp
import cible_tapp
cible_tapp.enregistre(env)
# CIBLE MENAGE DU DEPOT (meme menu Custom) : audit de rangement du depot, en lecture seule
import cible_menage
cible_menage.enregistre(env)
# CIBLE TACHES PLANIFIEES (meme menu Custom) : etat et gestes des compilations de nuit PC et GitHub
import cible_taches_planifiees
cible_taches_planifiees.enregistre(env)
# CIBLE SONDES EN COURS (meme menu Custom) : bancs et sondes Chrome en cours sur ce PC, avancement reel
import cible_sondes
cible_sondes.enregistre(env)
# CIBLE CARTES SIMULEES (meme menu Custom) : cartes hors ligne rejouees par leurs modules Berry
import cible_cartes_simulees
cible_cartes_simulees.enregistre(env)
# CIBLE ATELIER DES VISUELS (meme menu Custom) : visuel d'accueil des cartes (fond, points chauds)
import cible_atelier_visuels
cible_atelier_visuels.enregistre(env)
# CIBLE CATALOGUE D'ICONES (meme menu Custom) : glyphes du firmware, PNG et sites, en lecture seule
import cible_icones_catalogue
cible_icones_catalogue.enregistre(env)
# CIBLE NAVIGATEUR FTP DES CARTES (meme menu Custom) : fichiers d'une carte par FTP, allume a la demande
import cible_ftp_cartes
cible_ftp_cartes.enregistre(env)

# Cibles qui ne sont PAS des builds : ne pas incrementer CFG_HOLDER, ne pas reecrire
# platformio_override.ini ni copier d'image FS (bloc suivant).
#   - pont_serie      : lancement du pont serie ;
#   - sniffeur_mqtt   : lancement du sniffeur MQTT ;
#   - syslog_tasmota  : lancement du serveur syslog ;
#   - sniffeur_modbus : lancement du sniffeur ModBus ;
#   - testeur_udp     : lancement du testeur UDP maitre/esclave ;
#   - synchro_fork    : lancement de la page de synchro du fork ;
#   - annuaire        : lancement (ou ouverture) de l'annuaire des outils PC ;
#   - build_web       : lancement detache (ou ouverture) de la page Build et televersement ;
#   - fichiers_berry  : lancement detache (ou ouverture) de la page Fichiers Berry par env ;
#   - assistant_persist : lancement detache (ou ouverture) de la page Assistant persist ;
#   - atelier_graphiques : lancement detache (ou ouverture) de la page Atelier des graphiques ;
#   - etiquettes_qr : lancement detache (ou ouverture) de la page Etiquettes QR code ;
#   - atelier_ecrans : lancement detache (ou ouverture) de la page Atelier des ecrans ;
#   - menage : lancement detache (ou ouverture) de la page Menage du depot ;
#   - taches_planifiees : lancement detache (ou ouverture) de la page Taches planifiees ;
#   - sondes : lancement detache (ou ouverture) de la page Sondes en cours ;
#   - cartes_simulees : lancement detache (ou ouverture) de la page Cartes simulees ;
#   - atelier_visuels : lancement detache (ou ouverture) de la page Atelier des visuels ;
#   - icones_catalogue : lancement detache (ou ouverture) de la page Catalogue d'icones ;
#   - ftp_cartes : lancement detache (ou ouverture) de la page Navigateur FTP des cartes ;
#   - __idedata      : rafraichissement IntelliSense / Project Tasks par pioarduino
#                       ('pio project init'), lance tout seul par VS Code.
CIBLES_HORS_BUILD = (cible_pont_serie.NOM_CIBLE, cible_sniffeur_mqtt.NOM_CIBLE, cible_syslog_tasmota.NOM_CIBLE,
                     cible_sniffeur_modbus.NOM_CIBLE, cible_testeur_udp.NOM_CIBLE, cible_synchro_fork.NOM_CIBLE,
                     cible_annuaire.NOM_CIBLE, cible_build_web.NOM_CIBLE, cible_fichiers_berry.NOM_CIBLE,
                     cible_assistant_persist.NOM_CIBLE, cible_atelier_graphiques.NOM_CIBLE, cible_atelier_ecrans.NOM_CIBLE, cible_etiquettes_qr.NOM_CIBLE, cible_tapp.NOM_CIBLE, cible_menage.NOM_CIBLE, cible_taches_planifiees.NOM_CIBLE, cible_sondes.NOM_CIBLE, cible_cartes_simulees.NOM_CIBLE, cible_atelier_visuels.NOM_CIBLE, cible_icones_catalogue.NOM_CIBLE, cible_ftp_cartes.NOM_CIBLE, "__idedata")
hors_build = any(cible in COMMAND_LINE_TARGETS for cible in CIBLES_HORS_BUILD)

# ============================================================
# ✨ FONCTIONS ACTIVES UNIQUEMENT HORS SAFEBOOT ...
# ============================================================
# tasmota.ino.cpp identique d'un build a l'autre, sinon il n'est jamais repris du cache (ino_stable.py).
# Un defaut ici ne bloque jamais le build : il redevient seulement plus long.
try:
    import ino_stable
    from platformio.builder.tools.pioino import ConvertInoToCpp
    env.AddMethod(ino_stable.enveloppe(ConvertInoToCpp, env["PIOENV"]), "ConvertInoToCpp")
except Exception as e:                               # noqa: BLE001
    print(Fore.YELLOW + f"⚠ tasmota.ino.cpp : nom temporaire aleatoire conserve ({e})" + Style.RESET_ALL)

# Un fichier a la meme date n'est pas relu pour calculer son empreinte (mesure : plan temps-compilation, A11).
env.Decider("content-timestamp")
SetOption("implicit_cache", 1)

if not is_safeboot and not hors_build:
    # Avant le scan des dependances : un lib_ignore qui ignore une bibliotheque utilisee arrete le build ici.
    # Un defaut du controle lui-meme (module illisible...) ne bloque jamais le build.
    try:
        import verifie_lib_ignore
    except Exception as e:                           # noqa: BLE001
        print(Fore.YELLOW + f"⚠ lib_ignore : controle indisponible ({e}), build laisse continuer")
    else:
        verifie_lib_ignore.controle(env, COMMAND_LINE_TARGETS)

    adapteParametresPlatformio_override()

    # Interface d'ecran choisie dans le cenv (custom_interface_ecran) : les fichiers des autres interfaces rejoignent
    # custom_files_exclude, relu par copy_fs_image et post_esp32 ; valeur inconnue -> arret (interface_ecran.py)
    import interface_ecran
    interface_ecran.applique(env)

    # Etiquette QR : qrcode.json de la carte recalcule contre le persist et le .h du moment, avant l'image du FS
    # (qrcode_build.py ; jamais d'arret du build, une ligne seulement s'il y a quelque chose a dire)
    try:
        import qrcode_build
        lignes = [qrcode_build.regenere(env.subst("$PROJECT_DIR"), env["PIOENV"]),
                  qrcode_build.fiche(env.subst("$PROJECT_DIR"), env["PIOENV"])]   # fiche en ligne a republier (A11)
    except Exception as e:                           # noqa: BLE001
        lignes = [f"⚠ QR code : contrôle indisponible ({e})"]
    for ligne in filter(None, lignes):
        print((Fore.YELLOW if ligne.startswith("⚠") or "à republier" in ligne else Fore.GREEN) + ligne + Style.RESET_ALL)

    if ("32p4" in Global.environnement) and (any("UPDATE_IDF55_PLATFORM" in f for f in env.get("BUILD_FLAGS", []))):
        print(Fore.CYAN + "⚠ Synchronisation IDF55 en cours... (ESP32-P4 détecté et flag 'UPDATE_IDF55_PLATFORM' présent)")
        update_idf55_platform_packages()
    else:
        print(Fore.YELLOW + "⚠ Synchronisation IDF55 ignorée (non applicable pour cet environnement ou flag non défini)")

    # CFG_HOLDER : seulement pour un pio run qui compile le firmware, et si user_config_override.h a change depuis le
    # dernier increment (cfg_holder.py, plan temps-compilation A1). Avant, il changeait a chaque run : tasmota.ino.cpp
    # et tout Berry (berry_conf.h inclut ce .h) n'etaient jamais repris du cache objet.
    import cfg_holder
    if cfg_holder.construit_firmware(COMMAND_LINE_TARGETS):
        # Mots de passe des cartes (plan secrets-hors-depot) : le .h n'emploie que les macros PASS_* du fichier local
        # ignore ; sans elles le .h compile (macros vides), mais ce firmware ne doit pas partir
        import secrets_locaux
        refus = secrets_locaux.message_refus(env.subst("$PROJECT_DIR"))
        if refus:
            print(Fore.RED + "✗ " + refus + Style.RESET_ALL)
            env.Exit(1)
        chemin_h = os.path.join(env.subst("$PROJECT_SRC_DIR"), "user_config_override.h")
        noms = cfg_holder.defines(env.get("BUILD_FLAGS", []))
        incrementer, motif = cfg_holder.doit_incrementer(chemin_h, env["PIOENV"], noms)
        if not incrementer:
            print(Fore.YELLOW + f"⚠ CFG_HOLDER inchangé : {motif}.")
        else:
            # Carte avec sa section dans le .h : SON CFG_HOLDER, les autres cartes ne rechargent pas SECTION1
            par_section = None if "CFG_HOLDER" in noms else cfg_holder.incremente_section(chemin_h, noms)
            if par_section:
                print(Fore.GREEN + f"✔ CFG_HOLDER de cet env incrémenté de {par_section[0]} à {par_section[1]} : {motif}.")
            elif increment_config_holder():
                print(Fore.GREEN + f"✔ CFG_HOLDER incrémenté : {motif}.")
                par_section = True
            if par_section:
                cfg_holder.enregistre(chemin_h, env["PIOENV"], noms)

        # pio-tools/post_esp32.py reconstruit littlefs.bin et joint le FS a l'upload serie dans une post-action de
        # firmware.bin (esp32_create_combined_bin) : firmware.bin a jour ou repris du cache, elle ne tournerait pas.
        # On force donc sa refabrication (conversion elf -> bin seulement, l'edition des liens suit ses dependances).
        # Chemin absolu : un chemin relatif designerait ici un noeud du dossier de ce script, sans effet sur le vrai fichier
        # (seul AddPreAction, enveloppe par PlatformIO, le resout depuis le projet). Pas de ${PROGNAME} : la plateforme ne
        # le pose qu'apres les pre-scripts.
        firmware_bin = os.path.join(env.subst("$BUILD_DIR"), "firmware.bin")
        env.AlwaysBuild(firmware_bin)
        env.NoCache(firmware_bin)

        # firmware.map nait de l'edition des liens et n'est pas dans le cache objet : un firmware.elf repris du cache (retour
        # sur un env apres la purge de .pio/build) le laisse absent, et pio-tools/name-firmware.py echoue sans message.
        firmware_elf = os.path.join(env.subst("$BUILD_DIR"), "firmware.elf")
        env.NoCache(firmware_elf)
        if os.path.isfile(firmware_elf) and not os.path.isfile(os.path.join(env.subst("$BUILD_DIR"), "firmware.map")):
            os.remove(firmware_elf)

    atexit.register(remove_backup_data, "", "sortie_script", "")

    env.AddPreAction(os.path.join(".pio", "build", Global.environnement, "firmware.bin"), copy_fs_image)
    env.AddPreAction(os.path.join(".pio", "build", Global.environnement, "littlefs.bin"), copy_fs_image)
    # DataToBin emballe tout le data_dir : les fichiers exclus du dossier de la carte sont retires ensuite de l'image
    env.AddPostAction(os.path.join(".pio", "build", Global.environnement, "littlefs.bin"), interface_ecran.retire_exclus)
    # Mots de passe des cartes (plan secrets-hors-depot) : les marqueurs @secret: des persist sont remplaces dans l'IMAGE,
    # jamais dans data/ ; marqueur sans valeur = image supprimee, build arrete (image_secrets.py). L'image suit le
    # fichier local : sans cette dependance, une image non reconstruite garderait un ancien mot de passe. Depends est du
    # SCons brut : chemins absolus (un chemin relatif designerait un noeud du dossier de ce script).
    import image_secrets
    env.AddPostAction(os.path.join(".pio", "build", Global.environnement, "littlefs.bin"), image_secrets.substitue_secrets)
    secrets_h = os.path.join(env.subst("$PROJECT_DIR"), "tasmota", "user_config_secrets.h")
    if os.path.isfile(secrets_h):
        env.Depends(os.path.join(env.subst("$BUILD_DIR"), "littlefs.bin"), secrets_h)

print(Fore.GREEN + "✔ Script pre-utilitaires_platformio.py chargé")
