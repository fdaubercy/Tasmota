"""Banc de la vue interieure du garage cote P4 : vrPages.be (plan garage-interieur-plateformes, A1).

UTILISATION
    python outils_docs/scripts_python/berry/banc_garage_interieur.py [--sans-mutants] [--sources <dossier de vrPages.be>]
Depuis n'importe quel dossier. Code de sortie 0 = vert : le vrai vrPages.be passe banc_garage_interieur.be ET chaque
mutant (copie du module avec une regle retiree) le fait echouer. Ne teste ni le dessin (test_volets_interieur.mjs) ni la
page reelle (sonde outils_pc/test_volets_interieur_chrome.py).
"""
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import argparse
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from banc_coprocesseur import trouve_berry, trouve_racine  # noqa: E402  (meme dossier : module voisin)

OK = "BANC_GARAGE_INTERIEUR: OK"
# (nom, texte du module, remplacement) : chaque mutant retire une regle que le banc doit voir
MUTANTS = [
    ("interieur jamais charge", '"interieur": f.find("interieur")', '"interieur": nil'),
    ("voletsInterieur.js envoye meme OFF", 'interieur.find("activation", "OFF") == "ON"', "true"),
    ("voletsInterieur.js lu a la racine (range dans /sd/js au demarrage)", 'ContentSend("/sd/js/voletsInterieur.js")',
     'ContentSend("/voletsInterieur.js")'),
    ("led ignoree", 'var led = vrPages.etatAppareil("led")', "var led = nil"),
    ("crochet appele meme absent", "if (crochet == nil)", "if (false)"),
    ("led au feminin", 'cle != "camera"', 'cle == "lampe"'),
    ("une ligne d'erreur par rafraichissement", 'if (!suivi.find("pfEnPanne", false))', "if (true)"),
    ("ordre de plateforme non filtre", 'elif (ordrePf != "monte" && ordrePf != "descend" && ordrePf != "arret")', "elif (false)"),
    ("GET sans controle d'acces", "    if (!webserver.check_privileged_access())    return nil    end\n\n    try\n", "\n    try\n"),
    ("POST sans controle d'acces", "    if (!webserver.check_privileged_access())    return nil    end\n\n    var ouverte", "\n    var ouverte"),
]


def lance(berry, racine, sources):
    r = subprocess.run([str(berry), str(Path(__file__).with_suffix(".be")), str(sources)], cwd=str(racine),
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    return (r.stdout or "") + (r.stderr or "")


def main():
    ap = argparse.ArgumentParser(description="Banc de la vue interieure du garage (vrPages.be)")
    ap.add_argument("--sans-mutants", action="store_true")
    ap.add_argument("--sources", help="dossier de vrPages.be a eprouver (defaut : data/fs)")
    args = ap.parse_args()
    racine = trouve_racine()
    berry = trouve_berry(racine)
    sources = Path(args.sources).resolve() if args.sources else racine / "data" / "fs"
    sortie = lance(berry, racine, sources.as_posix())
    print(sortie, end="" if sortie.endswith("\n") else "\n")
    vert = OK in sortie
    if not args.sans_mutants:
        source = (sources / "vrPages.be").read_text(encoding="utf-8")
        for nom, avant, apres in MUTANTS:
            if source.count(avant) != 1:
                print(f"KO   mutant '{nom}' : texte a muter introuvable (module modifie ?)")
                vert = False
                continue
            with tempfile.TemporaryDirectory() as tmp:
                (Path(tmp) / "vrPages.be").write_text(source.replace(avant, apres), encoding="utf-8")
                rouge = OK not in lance(berry, racine, Path(tmp).as_posix())   # ECHEC ou plantage
            print(("OK   " if rouge else "KO   ") + f"mutant '{nom}' : banc rouge")
            vert = vert and rouge
    print("\n" + ("VERT" if vert else "ROUGE"))
    return 0 if vert else 1


if __name__ == "__main__":
    sys.exit(main())
