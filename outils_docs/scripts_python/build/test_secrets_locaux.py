#!/usr/bin/env python3
"""Banc de secrets_locaux.py (plan secrets-hors-depot, A1) : lecture du fichier local des mots de passe, marqueurs.

Fichiers factices dans un dossier temporaire, valeurs factices (jamais une vraie). Le vrai fichier local est seulement
compte (macros presentes), jamais affiche. Puis chaque mutant du module doit faire echouer au moins un cas.

    python outils_docs/scripts_python/build/test_secrets_locaux.py

Code de sortie 0 = vert, 1 = rouge.
"""
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import json
import re
import sys
import tempfile
import types
from pathlib import Path

ICI = Path(__file__).resolve().parent
RACINE = ICI.parents[2]
SOURCE = (ICI / "secrets_locaux.py").read_text(encoding="utf-8")
FICHIER = ('/* entete */\n#define PASS_WIFI_MAISON  "maison-1"   // commentaire\n'
           '  #define PASS_MQTT "a\\"b\\\\c"\n#define PASS_FTP "ftp-2"\n#define PASS_RGX "rgx-3"\n#define PASS_WEB "web-4"\n'
           '#define PASS_WIFI_CAVE_GATEWAY "cave-5"\n#define PASS_IPHONE "iphone-6"\n'
           '// #define PASS_COMMENTE "x"   (une ligne commentee ne compte pas : le prefixe // precede #define)\n'
           '#define STA_PASS1 PASS_WIFI_MAISON\n')
MUTANTS = {
    "fichier absent = exception": ("except OSError:\n        return {}", "except ZeroDivisionError:\n        return {}"),
    "echappements C non decodes": ("return {nom: _decode_c(v)", "return {nom: (v)"),
    "macro vide acceptee": ("| {m for m, v in vals.items() if not v}", "| set()"),
    "macro attendue absente ignoree": ("{m for m in MACROS if not vals.get(m)}", "set()"),
    "valeur JSON non echappee": ("if json_ else vals", "if False else vals"),
    "marqueur inconnu non signale": ("non_resolus.append(m.group(1))", "pass"),
    "resout sans prefixe @secret:": ('nom = nom[len("@secret:"):] if', 'nom = nom if'),
    "resout accepte une valeur vide": ("if not vals.get(nom):", "if nom not in vals:"),
    "aucun refus du firmware": ("    if not manque:\n        return None", "    if True:\n        return None"),
    "defines : valeur seule non filtree": ("and not any(f in l for f in formes)]", "]"),
    "defines : forme echappee C oubliee": ('(v, v.replace("\\\\", "\\\\\\\\").replace(\'"\', \'\\\\"\'))', "(v,)"),
    "defines : nom partiel filtre": ('r"\\b(?:" + "|".join(map(re.escape, vals)) + r")\\b"', '"(?:" + "|".join(map(re.escape, vals)) + ")"'),
}


def module(source):
    m = types.ModuleType("secrets_locaux_essai")
    exec(compile(source, "secrets_locaux.py", "exec"), m.__dict__)
    return m


def ecrit(dossier, texte):
    p = Path(dossier) / "tasmota" / "user_config_secrets.h"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(texte, encoding="utf-8")


def cas(s):
    resultats = []

    def verifie(nom, ok):
        resultats.append((nom, bool(ok)))

    with tempfile.TemporaryDirectory() as d:
        verifie("fichier absent : valeurs() vide", s.valeurs(d) == {})
        verifie("fichier absent : les 7 macros manquent", s.manquantes(d) == sorted(s.MACROS))
        ecrit(d, FICHIER)
        v = s.valeurs(d)
        verifie("7 macros lues, la ligne commentee et la reference STA_PASS1 ignorees", sorted(v) == sorted(s.MACROS))
        verifie("echappements C decodes", v.get("PASS_MQTT") == 'a"b\\c')
        verifie("fichier complet : rien ne manque", s.manquantes(d) == [])
        ecrit(d, FICHIER.replace('"ftp-2"', '""'))
        verifie("macro vide signalee", s.manquantes(d) == ["PASS_FTP"])
        ecrit(d, FICHIER + '#define PASS_RGX_CAVE ""\n')
        verifie("macro supplementaire vide signalee", s.manquantes(d) == ["PASS_RGX_CAVE"])
        ecrit(d, FICHIER.replace('#define PASS_RGX "rgx-3"\n', ""))
        verifie("macro attendue absente signalee", s.manquantes(d) == ["PASS_RGX"])
        refus = s.message_refus(d)
        verifie("refus du firmware : macro nommee, aucune valeur", refus and "PASS_RGX" in refus and "maison-1" not in refus)
        ecrit(d, FICHIER)
        verifie("temoin : fichier complet, aucun refus", s.message_refus(d) is None)

    vals = {"PASS_RGX": "rgx-3", "PASS_MQTT": 'a"b\\c', "PASS_VIDE": ""}
    verifie("resout : nom nu", s.resout("PASS_RGX", vals) == "rgx-3")
    verifie("resout : marqueur", s.resout("@secret:PASS_RGX", vals) == "rgx-3")
    for nom in ("PASS_INCONNU", "@secret:PASS_VIDE"):
        try:
            s.resout(nom, vals)
            verifie(f"resout refuse {nom}", False)
        except KeyError as e:
            verifie(f"resout refuse {nom} (KeyError sans valeur)", "rgx" not in str(e))
    persist = '{"mdpWifi": "@secret:PASS_RGX", "mdp": "@secret:PASS_MQTT", "x": "@secret:PASS_INCONNU"}'
    _, manque = s.substitue(persist, vals, json_=True)
    verifie("persist : marqueur inconnu signale", manque == ["PASS_INCONNU"])
    texte2, _ = s.substitue(persist.replace(', "x": "@secret:PASS_INCONNU"', ""), vals, json_=True)
    verifie("persist : JSON valide, valeurs exactes apres decodage",
            json.loads(texte2) == {"mdpWifi": "rgx-3", "mdp": 'a"b\\c'})
    texte3, manque3 = s.substitue("Backlog MqttPassword @secret:PASS_MQTT; x", vals)
    verifie("autoexec : valeur brute", texte3 == 'Backlog MqttPassword a"b\\c; x' and manque3 == [])
    verifie("texte sans marqueur intact", s.substitue("aucun", vals) == ("aucun", []))
    verifie("marqueurs() liste les noms", s.marqueurs(persist) == ["PASS_RGX", "PASS_MQTT", "PASS_INCONNU"])
    # Defines Berry generes : lignes des macros du fichier local et lignes portant une de ses valeurs retirees
    with tempfile.TemporaryDirectory() as d:
        t = Path(d) / "tasmota"
        t.mkdir()
        (t / "tasmota_defines_for_berry.h").write_text(
            '#define USE_X 1\n#define PASS_RGX "rgx-3"\n#define STA_PASS1 PASS_RGX\n#define AUTRE "rgx-3"\n'
            '#define ECHAPPE "a\\"b\\\\c"\n#define PASS_RGXX "garde"\n', encoding="utf-8", newline="")
        (t / "tasmota_defines_for_berry.be").write_text(
            "import preproc\npreproc.define('PASS_RGX', \"rgx-3\")\npreproc.define('USE_X', 1)\n", encoding="utf-8", newline="")
        res = s.nettoie_defines(d, vals)
        h_ = (t / "tasmota_defines_for_berry.h").read_text(encoding="utf-8")
        be = (t / "tasmota_defines_for_berry.be").read_text(encoding="utf-8")
        verifie("defines .h : seules USE_X et PASS_RGXX (autre nom) restent",
                h_ == '#define USE_X 1\n#define PASS_RGXX "garde"\n')
        verifie("defines .be : la ligne PASS_RGX retiree", be == "import preproc\npreproc.define('USE_X', 1)\n")
        verifie("defines : comptes rendus", res == {"tasmota_defines_for_berry.h": 4, "tasmota_defines_for_berry.be": 1})
        verifie("defines : second passage sans effet", s.nettoie_defines(d, vals) == {})
        verifie("defines : fichier local vide, rien touche", s.nettoie_defines(d, {}) == {})
    # Branchement de production : le pre-script refuse le firmware AVANT tout increment de CFG_HOLDER
    pre = (ICI / "pre_utilitaires_platformio.py").read_text(encoding="utf-8")
    bloc = pre.split("if cfg_holder.construit_firmware(COMMAND_LINE_TARGETS):", 1)[-1].split("doit_incrementer(", 1)[0]
    verifie("pre-script : message_refus appele puis env.Exit(1) avant doit_incrementer",
            "secrets_locaux.message_refus(" in bloc and "env.Exit(1)" in bloc)
    # ESP8266 : pas de pre-script, le refus vient de post_secrets.py, charge par env:tasmota-base-1M du cenv
    post = (ICI / "post_secrets.py").read_text(encoding="utf-8")
    bloc = post.split("if cfg_holder.construit_firmware(COMMAND_LINE_TARGETS):", 1)[-1] if "construit_firmware" in post else ""
    verifie("post_secrets : message_refus puis env.Exit(1) si le firmware est construit",
            "secrets_locaux.message_refus(" in bloc and "env.Exit(1)" in bloc)
    cenv = (ICI.parents[2] / "platformio_tasmota_cenv.ini").read_text(encoding="utf-8")
    base = cenv.split("[env:tasmota-base-1M]", 1)[-1].split("\n\n", 1)[0]
    verifie("cenv : env:tasmota-base-1M (ESP8266) charge post_secrets.py", "post_secrets.py" in base)
    # un env qui redefinit extra_scripts perd l'heritage des bases (override.ini) : il doit charger post_secrets.py lui-meme
    blocs = [b.split("\n\n", 1)[0] for b in re.split(r"^extra_scripts\s*=", cenv, flags=re.M)[1:]]
    verifie("cenv : chaque extra_scripts redefini charge post_secrets.py", all("post_secrets.py" in b for b in blocs))
    return resultats


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    echecs = 0
    for nom, ok in cas(module(SOURCE)):
        echecs += 0 if ok else 1
        print(("OK " if ok else "KO ") + nom)
    reel = module(SOURCE)
    print(f"info : fichier local du depot : {len(reel.valeurs(RACINE))} macro(s), manquantes : {reel.manquantes(RACINE)}")
    for nom, (avant, apres) in MUTANTS.items():
        if avant not in SOURCE:
            echecs += 1
            print(f"KO mutant « {nom} » : motif introuvable dans secrets_locaux.py")
            continue
        try:
            tues = [n for n, ok in cas(module(SOURCE.replace(avant, apres, 1))) if not ok]
        except Exception as e:                                      # noqa: BLE001 - un mutant qui plante est tue
            tues = [f"exception {type(e).__name__}"]
        echecs += 0 if tues else 1
        print(("OK " if tues else "KO ") + f"mutant « {nom} » " + (f"tue par : {tues[0]}" if tues else "SURVIT"))
    print("VERT" if echecs == 0 else f"ROUGE : {echecs} echec(s)")
    return 0 if echecs == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
