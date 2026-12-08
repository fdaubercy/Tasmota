"""Banc des commandes Berry qui portent ou renvoient un mot de passe (plan rotation-secrets-cartes, A1, P0-18) :
RgxSSId, RgxPassword, RgxAddress, RgxSubnet (bloc Rgx, mot de passe de l'AP en clair) et Password1/2 doivent partir
prefixees "_" (pas de publication sur stat/<topic>/RESULT), muettes, jamais par Backlog, en Password3/4 pour le Wi-Fi.
UTILISATION
    python outils_docs/scripts_python/berry/banc_commandes_secretes.py [--sans-mutants] [--sources <dossier des modules>]
Depuis n'importe quel dossier. Code de sortie 0 = vert : les vrais modules (data/fs) passent banc_commandes_secretes.be
ET chaque mutant (copie d'un module avec une regle retiree) le fait echouer. Ne prouve pas que la capture de
tasmota.cmd marche avec "_" sur une vraie carte (essai sur carte, plan A1).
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

OK = "BANC_COMMANDES_SECRETES: OK"
R = "rangeExtenderFonctions.be"
C = "configGlobal.be"
# (module, nom, texte, remplacement) : chaque mutant retire une regle que le banc doit voir
MUTANTS = [
    (R, "lecture du bloc Rgx sans prefixe", 'tasmota.cmd("_RgxSSId", true)', 'tasmota.cmd("RgxSSId", true)'),
    (R, "lecture du bloc Rgx non muette", 'tasmota.cmd("_RgxSSId", true)', 'tasmota.cmd("_RgxSSId", boolMute)'),
    (R, "RgxPassword sans prefixe", 'tasmota.cmd("_RgxPassword " +', 'tasmota.cmd("RgxPassword " +'),
    (R, "RgxAddress et RgxSubnet par Backlog",
     '            tasmota.cmd("_RgxAddress " + str(json["AP"]["IPAddress"]), true)\n'
     '            tasmota.cmd("_RgxSubnet " + str(json["AP"]["Subnet"]), true)\n',
     '            tasmota.cmd(string.format("Backlog RgxAddress %s; RgxSubnet %s", json["AP"]["IPAddress"], '
     'json["AP"]["Subnet"]), boolMute)\n'),
    (C, "Password1/2 (reponse en clair)", '"_Password" + str(n + 2)', '"_Password" + str(n)'),
    (C, "Password sans prefixe", '"_Password" + str(n + 2)', '"Password" + str(n + 2)'),
    (C, "SSId non muet", 'tasmota.cmd("_SSId" + str(n) + " " + reseau["nomReseauWifi"], true)',
     'tasmota.cmd("_SSId" + str(n) + " " + reseau["nomReseauWifi"], boolMute)'),
    (C, "Password non muet", 'tasmota.cmd("_Password" + str(n + 2) + " " + reseau["mdpWifi"], true)',
     'tasmota.cmd("_Password" + str(n + 2) + " " + reseau["mdpWifi"], boolMute)'),
    (C, "reseaux Wi-Fi jamais poses au demarrage", "\tconfigGlobal.regleReseauxWifi(data)\n", ""),
    (R, "Backlog en majuscules (balayage sensible a la casse)", 'tasmota.cmd("_RgxPassword " + str(json["AP"]["mdp"]), true)',
     'tasmota.cmd("_RgxPassword " + str(json["AP"]["mdp"]), true)\n            if false    tasmota.cmd("BACKLOG RGXSSID x", true)    end'),
]


def lance(berry, racine, sources):
    with tempfile.TemporaryDirectory() as sortie:
        r = subprocess.run([str(berry), str(Path(__file__).with_suffix(".be")), Path(sortie).as_posix(), str(sources)],
                           cwd=str(racine), capture_output=True, text=True, encoding="utf-8", errors="replace")
    return (r.stdout or "") + (r.stderr or "")


def main():
    ap = argparse.ArgumentParser(description="Banc des commandes Berry a secret")
    ap.add_argument("--sans-mutants", action="store_true")
    ap.add_argument("--sources", help="dossier des modules a eprouver (defaut : data/fs)")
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
                for f in sources.glob("*.be"):          # le banc relit tous les .be du dossier (recherche d'appels)
                    shutil.copy(f, Path(tmp) / f.name)
                (Path(tmp) / module).write_text(source.replace(avant, apres), encoding="utf-8")
                rouge = OK not in lance(berry, racine, Path(tmp).as_posix())   # ECHEC ou plantage
            print(("OK   " if rouge else "KO   ") + f"mutant '{nom}' : banc rouge")
            vert = vert and rouge
    print("\n" + ("VERT" if vert else "ROUGE"))
    return 0 if vert else 1


if __name__ == "__main__":
    sys.exit(main())
