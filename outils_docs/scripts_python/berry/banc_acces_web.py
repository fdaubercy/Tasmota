"""Banc du controle d'acces des routes web Berry (plan acces-web-cartes, A1, A2) : /modules, /json, /discovery, /leds,
/leds_data refusees sans acces privilegie, cles mdp* masquees dans /json.
UTILISATION
    python outils_docs/scripts_python/berry/banc_acces_web.py [--sans-mutants] [--sources <dossier des modules>]
Depuis n'importe quel dossier. Code de sortie 0 = vert : les vrais modules (data/fs) passent banc_acces_web.be ET chaque
mutant (copie d'un module avec une garde ou le masquage retires) le fait echouer. Ne teste ni le vrai webserver ni
l'authentification HTTP de Tasmota (essais sur carte, plan A5).
"""
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import argparse
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from banc_coprocesseur import trouve_berry, trouve_racine  # noqa: E402  (meme dossier : module voisin)

OK = "BANC_ACCES_WEB: OK"
MODULES = ["controleWeb.be", "webFonctions.be", "discoveryFonctions.be", "ledsPanelFonctions.be", "configGlobal.be"]
GARDE8 = "        if (!webserver.check_privileged_access())    return nil    end\n"
GARDE4 = "    if (!webserver.check_privileged_access())    return nil    end\n"
# (module, nom, texte, remplacement) : chaque mutant retire une regle que le banc doit voir
MUTANTS = [
    ("controleWeb.be", "/json sans garde", "import diversFonctions\n" + GARDE8, "import diversFonctions\n"),
    ("controleWeb.be", "/modules sans garde", "import persist\n" + GARDE8, "import persist\n"),
    ("controleWeb.be", "mdp* envoyes en clair", '                if (v != nil && v != "" && string.find(str(cle), "mdp") == 0)    v = "***"    end\n', ""),
    ("discoveryFonctions.be", "/discovery sans garde", "import re\n" + GARDE4, "import re\n"),
    ("ledsPanelFonctions.be", "/leds sans garde", GARDE4 + "\n    webserver.content_open(200", "\n    webserver.content_open(200"),
    ("ledsPanelFonctions.be", "/leds_data sans garde", GARDE4 + "\n    try\n        var geo", "\n    try\n        var geo"),
    ("configGlobal.be", "marqueur de secret pose tel quel", 'if (string.find(mdp, "@secret") == 0)', "if (false)"),
    ("configGlobal.be", "sequence du marqueur dans le fichier (gardes des outils)", 'if (string.find(mdp, "@secret") == 0)',
     'if (string.find(mdp, "@secret' + ':") == 0)'),
    ("configGlobal.be", "mauvais type sans erreur", 'if (type(mdp) != "string")\n\t\tlogFonctions.log(',
     'if (type(mdp) != "string")\n\t\treturn false\n\t\tlogFonctions.log('),
    ("configGlobal.be", "WebPassword2 non muet (valeur dans le log CMD)", 'tasmota.cmd("WebPassword2 " + mdp, true)',
     'tasmota.cmd("WebPassword2 " + mdp)'),
    ("configGlobal.be", "valeur journalisee", '"CONTROLE_GENERAL: Commande WebPassword2 envoyee (utilisateur admin) !"',
     '"CONTROLE_GENERAL: Commande WebPassword2 envoyee : " + mdp'),
    ("configGlobal.be", "jamais appele au demarrage", '\tconfigGlobal.motDePasseWeb(serveur.find("web"))\n', ""),
]


def lance(berry, racine, sources):
    with tempfile.TemporaryDirectory() as sortie:
        r = subprocess.run([str(berry), str(Path(__file__).with_suffix(".be")), Path(sortie).as_posix(), str(sources)],
                           cwd=str(racine), capture_output=True, text=True, encoding="utf-8", errors="replace")
    return (r.stdout or "") + (r.stderr or "")


def main():
    ap = argparse.ArgumentParser(description="Banc du controle d'acces des routes web Berry")
    ap.add_argument("--sans-mutants", action="store_true")
    ap.add_argument("--sources", help="dossier des quatre modules a eprouver (defaut : data/fs)")
    args = ap.parse_args()
    racine = trouve_racine()
    berry = trouve_berry(racine)
    sources = Path(args.sources).resolve() if args.sources else racine / "data" / "fs"
    sortie = lance(berry, racine, sources.as_posix())
    print(sortie, end="" if sortie.endswith("\n") else "\n")
    vert = OK in sortie
    if not args.sans_mutants:
        for module, nom, avant, apres in MUTANTS:
            source = (sources / module).read_text(encoding="utf-8")
            if source.count(avant) != 1:
                print(f"KO   mutant '{nom}' : texte a muter introuvable ou repete dans {module} (module modifie ?)")
                vert = False
                continue
            with tempfile.TemporaryDirectory() as tmp:
                for m in MODULES:
                    shutil.copy(sources / m, Path(tmp) / m)
                (Path(tmp) / module).write_text(source.replace(avant, apres), encoding="utf-8")
                rouge = OK not in lance(berry, racine, Path(tmp).as_posix())   # ECHEC ou plantage
            print(("OK   " if rouge else "KO   ") + f"mutant '{nom}' : banc rouge")
            vert = vert and rouge
    print("\n" + ("VERT" if vert else "ROUGE"))
    return 0 if vert else 1


if __name__ == "__main__":
    sys.exit(main())
