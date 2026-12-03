#!/usr/bin/env python3
"""Banc de image_secrets.py (plan secrets-hors-depot, A3) : marqueurs @secret: remplaces dans l'image littlefs.

Vraie image LittleFS (geometrie et version 2.0 de la plateforme, aides de test_interface_ecran.py), valeurs
factices : persist JSON et autoexec.bat de la racine substitues, autres fichiers intacts ; temoin sans marqueur
(image inchangee octet pour octet) ; marqueur sans valeur (image inchangee, puis supprimee par la post-action et build
arrete) ; branchement de production dans pre_utilitaires_platformio.py. Puis chaque mutant doit rendre le banc rouge.

    C:/Users/fdaub/.platformio/penv/Scripts/python.exe outils_docs/scripts_python/build/test_image_secrets.py

Code de sortie 0 = vert, 1 = rouge. Rien du depot n'est ecrit.
"""
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import contextlib
import io
import json
import os
import re
import sys
import tempfile
import types
from pathlib import Path

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
from test_interface_ecran import image, lit_image  # noqa: E402

SOURCE = (ICI / "image_secrets.py").read_text(encoding="utf-8")
PRE_SCRIPT = (ICI / "pre_utilitaires_platformio.py").read_text(encoding="utf-8")
VALS = {"PASS_RGX": "rgx-3", "PASS_MQTT": 'a"b\\c', "PASS_WIFI_MAISON": "maison-1"}
PERSIST = ('{"serveur": {"wifi": {"reseau1": {"mdpWifi": "@secret:PASS_RGX"}}, "mqtt": {"mdp": "@secret:PASS_MQTT"},\n'
           ' "autre": "inchange"}}\n')
AUTOEXEC = "; commentaire\nBacklog Password1 @secret:PASS_WIFI_MAISON\n"
MUTANTS = {
    "marqueur sans valeur ecrit quand meme": ("if manques or not nouveaux:", "if not nouveaux:"),
    "image a marqueurs non supprimee": ("os.remove(image)", "pass"),
    "persist non echappe en JSON": ('json_=nom.endswith(".json")', "json_=False"),
    "autoexec ignore": ('FICHIERS = ("_persist.json", "autoexec.bat")', 'FICHIERS = ("_persist.json",)'),
    "build non arrete": ('image du FS supprimee, build arrete.")\n        env.Exit(1)', 'image du FS supprimee, build arrete.")\n        pass'),
    "exception : image du FS laissee": ("        _supprime(image)\n", "        pass\n"),
    "factory non mis a jour": ("donnees[pos:pos + len(avant)] = apres", "pass"),
    "factory a marqueurs gardee": ('        os.remove(factory)\n        return "supprime"', '        return "supprime"'),
    "montage name_max 64": ("name_max=255", "name_max=64"),
    "copie build_output oubliee": ('                _ecrit(copie, open(factory, "rb").read())', "                pass"),
    "copie build_output a marqueurs gardee": ("                _supprime(copie)", "                pass"),
    "exception : images laissees": ("disque\n        _supprime(image, factory, copie)", "disque\n        pass"),
}


def lit_image_255(donnees):
    """lit_image de test_interface_ecran.py, mais avec name_max 255 : une image de post_esp32 refuse 64."""
    from littlefs import LittleFS, UserContext
    fs = LittleFS(context=UserContext(buffer=bytearray(donnees)), block_count=len(donnees) // 4096, mount=False,
                  block_size=4096, read_size=1, prog_size=1, cache_size=4096, lookahead_size=32, name_max=255,
                  disk_version=0)
    fs.mount()
    contenus = {}
    for n in fs.listdir("/"):
        with fs.open(n, "rb") as f:
            contenus[n] = f.read()
    return contenus


def module(source):
    m = types.ModuleType("image_secrets_essai")
    m.__dict__["__file__"] = str(ICI / "image_secrets.py")
    exec(compile(source, "image_secrets.py", "exec"), m.__dict__)
    return m


class FauxEnv:
    def __init__(self, racine, build=""):
        self.racine, self.build = racine, build

    def subst(self, s):
        return {"$PROJECT_DIR": self.racine, "$BUILD_DIR": self.build, "${PROGNAME}": "firmware"}.get(s, s)

    def Exit(self, code):
        raise SystemExit(code)


def cas(m):
    resultats = []

    def verifie(nom, ok):
        resultats.append((nom, bool(ok)))

    with tempfile.TemporaryDirectory() as d:
        bin_ = os.path.join(d, "littlefs.bin")
        fichiers = {"_persist.json": PERSIST.encode(), "autoexec.bat": AUTOEXEC.encode(),
                    "notes.txt": b"@secret:PASS_RGX", "sd/_persist.json": b'{"x": "@secret:PASS_RGX"}'}
        with open(bin_, "wb") as f:
            f.write(image(fichiers))
        faits, manques = m.substitue_image(bin_, VALS)
        contenus, version = lit_image(open(bin_, "rb").read())
        verifie("persist et autoexec reecrits", faits == ["_persist.json", "autoexec.bat"] and manques == {})
        p = json.loads(contenus["_persist.json"].decode("utf-8"))
        verifie("persist : JSON valide, vraies valeurs (echappement compris)",
                p["serveur"]["wifi"]["reseau1"]["mdpWifi"] == "rgx-3" and p["serveur"]["mqtt"]["mdp"] == 'a"b\\c'
                and p["serveur"]["autre"] == "inchange")
        verifie("autoexec : valeur brute", contenus["autoexec.bat"] == b"; commentaire\nBacklog Password1 maison-1\n")
        verifie("autres fichiers intacts (hors racine ou autre nom)",
                contenus["notes.txt"] == b"@secret:PASS_RGX" and contenus["sd/_persist.json"] == b'{"x": "@secret:PASS_RGX"}')
        verifie("version disque gardee (2.0)", version == 0x00020000)

        with open(bin_, "wb") as f:
            f.write(image({"_persist.json": b'{"mdp": ""}', "autoexec.bat": b"Backlog x"}))
        avant = open(bin_, "rb").read()
        verifie("temoin sans marqueur : rien a faire", m.substitue_image(bin_, VALS) == ([], {}))
        verifie("temoin sans marqueur : image inchangee", open(bin_, "rb").read() == avant)

        with open(bin_, "wb") as f:
            f.write(image({"_persist.json": PERSIST.replace("PASS_MQTT", "PASS_INCONNU").encode()}))
        avant = open(bin_, "rb").read()
        verifie("marqueur sans valeur : signale, image inchangee",
                m.substitue_image(bin_, VALS) == ([], {"_persist.json": ["PASS_INCONNU"]}) and open(bin_, "rb").read() == avant)
        with open(bin_, "wb") as f:
            f.write(image({"_persist.json": PERSIST.replace("PASS_MQTT", "PASS_INCONNU").encode(), "autoexec.bat": AUTOEXEC.encode()}))
        avant = open(bin_, "rb").read()
        verifie("persist sans valeur, autoexec resolu : rien n'est ecrit",
                m.substitue_image(bin_, VALS) == ([], {"_persist.json": ["PASS_INCONNU"]}) and open(bin_, "rb").read() == avant)

        racine = os.path.join(d, "depot")
        os.makedirs(os.path.join(racine, "tasmota"))
        with open(os.path.join(racine, "tasmota", "user_config_secrets.h"), "w", encoding="utf-8") as f:
            f.write('#define PASS_RGX "rgx-3"\n#define PASS_MQTT "m"\n')
        sortie = io.StringIO()
        try:
            with contextlib.redirect_stdout(sortie):
                m.substitue_secrets([bin_], [], FauxEnv(racine))
            arrete = False
        except SystemExit:
            arrete = True
        verifie("post-action : marqueur sans valeur -> build arrete, image supprimee", arrete and not os.path.exists(bin_))
        verifie("post-action : message sans valeur", "PASS_INCONNU" in sortie.getvalue() and "rgx-3" not in sortie.getvalue())
        with open(bin_, "wb") as f:
            f.write(image({"_persist.json": b'{"m": "@secret:PASS_RGX"}'}))
        with contextlib.redirect_stdout(io.StringIO()):
            m.substitue_secrets([bin_], [], FauxEnv(racine))
        verifie("post-action : valeurs du fichier local du depot posees",
                json.loads(lit_image(open(bin_, "rb").read())[0]["_persist.json"]) == {"m": "rgx-3"})
        with open(bin_, "wb") as f:
            f.write(b"\x00" * 8192)                     # image illisible : exception de littlefs
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                m.substitue_secrets([bin_], [], FauxEnv(racine))
            arrete = False
        except SystemExit:
            arrete = True
        verifie("post-action : exception -> build arrete, image supprimee", arrete and not os.path.exists(bin_))

        # Image factory : construite comme pio-tools/post_esp32.py (reglages par defaut, name_max 255), fusionnee
        from littlefs import LittleFS

        def image_post_esp32(contenu):
            fs = LittleFS(block_size=4096, block_count=64, disk_version=0x00020000, mount=True)
            with fs.open("_persist.json", "wb") as f:
                f.write(contenu)
            return bytes(fs.context.buffer)
        ancienne = image_post_esp32(b'{"m": "@secret:PASS_RGX"}')
        factory = os.path.join(d, "firmware.factory.bin")
        copie = os.path.join(d, "build_output-variante.factory.bin")   # celle de pio-tools/name-firmware.py
        m._copie_build_output = lambda env: copie

        def prepare(contenu_factory):
            with open(bin_, "wb") as f:
                f.write(ancienne)
            for f_ in (factory, copie):                 # name-firmware.py a copie le factory AVANT la substitution
                with open(f_, "wb") as f:
                    f.write(contenu_factory)
        prepare(b"\xff" * 8192 + ancienne + b"\x00" * 64)
        with contextlib.redirect_stdout(io.StringIO()):
            m.apres_factory([], [], FauxEnv(racine, d))
        nouvelle = open(bin_, "rb").read()
        verifie("factory : littlefs.bin de post_esp32 substitue",
                json.loads(lit_image_255(nouvelle)["_persist.json"]) == {"m": "rgx-3"})
        verifie("factory : nouvelle image reportee a sa place dans factory.bin",
                open(factory, "rb").read() == b"\xff" * 8192 + nouvelle + b"\x00" * 64)
        verifie("factory : copie build_output = factory substitue", open(copie, "rb").read() == open(factory, "rb").read())
        prepare(b"\xff" * 64 + b"@secret:PASS_RGX")
        with contextlib.redirect_stdout(io.StringIO()):
            m.apres_factory([], [], FauxEnv(racine, d))
        verifie("factory : image introuvable mais marqueur present -> factory.bin et sa copie supprimes",
                not os.path.exists(factory) and not os.path.exists(copie))
        prepare(b"\xff" * 64)
        with contextlib.redirect_stdout(io.StringIO()):
            m.apres_factory([], [], FauxEnv(racine, d))
        verifie("factory : sans image ni marqueur -> factory.bin et sa copie gardes",
                open(factory, "rb").read() == b"\xff" * 64 and open(copie, "rb").read() == b"\xff" * 64)
        prepare(b"")
        with open(bin_, "wb") as f:
            f.write(image_post_esp32(b'{"m": "@secret:PASS_XXX"}'))
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                m.apres_factory([], [], FauxEnv(racine, d))
            arrete = False
        except SystemExit:
            arrete = True
        verifie("factory : marqueur sans valeur -> build arrete, littlefs.bin, factory.bin et copie supprimes",
                arrete and not any(os.path.exists(f) for f in (bin_, factory, copie)))
        prepare(b"\xff" * 64 + b"@secret:PASS_RGX")
        with open(bin_, "wb") as f:
            f.write(b"\x00" * 8192)                     # image illisible : exception de littlefs
        try:
            with contextlib.redirect_stdout(io.StringIO()) as sortie:
                m.apres_factory([], [], FauxEnv(racine, d))
            arrete = False
        except SystemExit:
            arrete = True
        verifie("factory : exception -> build arrete, littlefs.bin, factory.bin et copie supprimes",
                arrete and not any(os.path.exists(f) for f in (bin_, factory, copie)))
        verifie("factory : aucun .tmp laisse", not any(n.endswith(".tmp") for n in os.listdir(d)))

    # Branchement de production : post_secrets.py enregistre apres_factory sur firmware.bin, et il est charge APRES les
    # scripts post de l'amont (dont post_esp32.py) dans chaque section de platformio_override.ini qui charge le pre-script
    post = (ICI / "post_secrets.py").read_text(encoding="utf-8")
    verifie("post_secrets : apres_factory en post-action de firmware.bin",
            'env.AddPostAction("$BUILD_DIR/${PROGNAME}.bin", image_secrets.apres_factory)' in post)
    ini = (ICI.parents[2] / "platformio_override.ini").read_text(encoding="utf-8")
    blocs = [b for b in re.split(r"^extra_scripts\s*=", ini, flags=re.M)[1:] if "pre_utilitaires_platformio.py" in b.split("\n\n")[0]]
    verifie("platformio_override.ini : post_secrets.py apres ${esp32_defaults.extra_scripts} dans chaque section",
            blocs and all("post_secrets.py" in b.split("\n\n")[0].split("${esp32_defaults.extra_scripts}", 1)[-1] for b in blocs))

    # Branchement de production : post-action de littlefs.bin apres retire_exclus, image dependante du fichier local
    apres = PRE_SCRIPT.split("interface_ecran.retire_exclus)", 1)[-1]
    verifie("pre-script : substitue_secrets en post-action de littlefs.bin, apres retire_exclus",
            "image_secrets.substitue_secrets)" in apres and "littlefs.bin" in apres.split("image_secrets.substitue_secrets)")[0])
    verifie("pre-script : littlefs.bin depend de user_config_secrets.h", "user_config_secrets.h" in apres and "Depends(" in apres)
    return resultats


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    echecs = 0
    for nom, ok in cas(module(SOURCE)):
        echecs += 0 if ok else 1
        print(("OK " if ok else "KO ") + nom)
    for nom, (avant, apres) in MUTANTS.items():
        if avant not in SOURCE:
            echecs += 1
            print(f"KO mutant « {nom} » : motif introuvable dans image_secrets.py")
            continue
        try:
            tues = [n for n, ok in cas(module(SOURCE.replace(avant, apres, 1))) if not ok]
        except (Exception, SystemExit) as e:                        # noqa: BLE001 - un mutant qui plante ou sort est tue
            tues = [f"exception {type(e).__name__}"]
        echecs += 0 if tues else 1
        print(("OK " if tues else "KO ") + f"mutant « {nom} » " + (f"tue par : {tues[0]}" if tues else "SURVIT"))
    print("VERT" if echecs == 0 else f"ROUGE : {echecs} echec(s)")
    return 0 if echecs == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
