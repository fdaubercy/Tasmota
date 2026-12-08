"""Mots de passe des cartes : fichier local `tasmota/user_config_secrets.h`, ignore par git (plan secrets-hors-depot).

Seule source des valeurs pour le pre-script (refus d'un firmware sans elles), la post-action de l'image littlefs
(`image_secrets.py`), cfg_holder (empreinte) et les outils PC (outils_pc/ l'importe par sys.path explicite, exception
documentee comme autoexec_gardes.py). Le .h suivi n'emploie que les noms de macro, les _persist.json de data/ des
marqueurs `@secret:<macro>`. Aucune fonction n'affiche une valeur ni ne la met dans un message d'erreur.

  chemin(racine)            Path du fichier local
  valeurs(racine)           {macro: valeur decodee} des `#define PASS_* "..."` ; {} si le fichier manque
  manquantes(racine)        macros attendues (MACROS) absentes ou vides, et toute PASS_* vide ; [] = complet
  message_refus(racine)     None si complet, sinon le message du refus d'un firmware (pre_utilitaires_platformio.py)
  resout(nom, vals)         "PASS_X" ou "@secret:PASS_X" -> valeur ; KeyError(nom) si inconnue ou vide
  substitue(texte, vals, json_=False)   (texte, [macros non resolues]) ; json_=True echappe la valeur pour une
                            chaine JSON (persist), sinon valeur brute (autoexec.bat)
  marqueurs(texte)          noms des macros citees par des marqueurs @secret:
  nettoie_defines(racine)   retire des defines Berry generes les lignes qui citent une macro ou une valeur du fichier
Banc : test_secrets_locaux.py.
"""
import json
import re
from pathlib import Path

MACROS = ("PASS_WIFI_MAISON", "PASS_WIFI_CAVE_GATEWAY", "PASS_MQTT", "PASS_FTP", "PASS_RGX", "PASS_WEB", "PASS_IPHONE")
DEFINE = re.compile(r'^\s*#\s*define\s+(PASS_\w+)\s+"((?:[^"\\]|\\.)*)"', re.M)
MARQUEUR = re.compile(r"@secret:(PASS_\w+)")


def chemin(racine):
    return Path(racine) / "tasmota" / "user_config_secrets.h"


def _decode_c(litteral):
    return re.sub(r'\\(.)', r'\1', litteral)          # \" et \\ : les seuls echappements d'un mot de passe


def valeurs(racine):
    try:
        texte = chemin(racine).read_text(encoding="utf-8")
    except OSError:
        return {}
    return {nom: _decode_c(v) for nom, v in DEFINE.findall(texte)}


def manquantes(racine):
    vals = valeurs(racine)
    return sorted({m for m in MACROS if not vals.get(m)} | {m for m, v in vals.items() if not v})


def message_refus(racine):
    """None si le fichier local est complet ; sinon le message (noms seuls) qui fait refuser un firmware au pre-script."""
    manque = manquantes(racine)
    if not manque:
        return None
    return (f"Mots de passe des cartes : {', '.join(manque)} absent(s) ou vide(s) dans tasmota/user_config_secrets.h "
            "(gabarit : tasmota/user_config_secrets_sample.h) : firmware refusé, il partirait sans Wi-Fi ni MQTT "
            "au prochain changement de CFG_HOLDER.")


def resout(nom, vals):
    nom = nom[len("@secret:"):] if nom.startswith("@secret:") else nom
    if not vals.get(nom):
        raise KeyError(nom)
    return vals[nom]


def substitue(texte, vals, json_=False):
    non_resolus = []

    def remplace(m):
        if not vals.get(m.group(1)):
            non_resolus.append(m.group(1))
            return m.group(0)
        return json.dumps(vals[m.group(1)], ensure_ascii=False)[1:-1] if json_ else vals[m.group(1)]
    return MARQUEUR.sub(remplace, texte), non_resolus


def marqueurs(texte):
    return MARQUEUR.findall(texte)


DEFINES_BERRY = ("tasmota_defines_for_berry.h", "tasmota_defines_for_berry.be")


def nettoie_defines(racine, vals=None):
    """Retire des defines Berry generes (pio-tools/dump-defines.py, gen-berry-defines.py) toute ligne qui cite une macro
    du fichier local ou porte une de ses valeurs (decodee ou echappee C) ; {fichier: lignes retirees}. Ecriture
    atomique, fichier absent ignore. Appelee par post_secrets.py apres les scripts post de l'amont."""
    vals = valeurs(racine) if vals is None else vals
    if not vals:
        return {}
    nom = re.compile(r"\b(?:" + "|".join(map(re.escape, vals)) + r")\b")
    formes = {f for v in vals.values() if v for f in (v, v.replace("\\", "\\\\").replace('"', '\\"'))}
    res = {}
    for fichier in DEFINES_BERRY:
        p = Path(racine) / "tasmota" / fichier
        try:
            lignes = p.read_text(encoding="utf-8").splitlines(keepends=True)
        except OSError:
            continue
        gardees = [l for l in lignes if not nom.search(l) and not any(f in l for f in formes)]
        if len(gardees) != len(lignes):
            tmp = p.with_name(p.name + ".tmp")
            tmp.write_text("".join(gardees), encoding="utf-8", newline="")
            tmp.replace(p)
            res[fichier] = len(lignes) - len(gardees)
    return res
