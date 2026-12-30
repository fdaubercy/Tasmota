r"""Banc de la mesure rapide pendant l'equilibrage (carte Serveur Debits de PAC, plan debits-pac-deux-cartes A6b) :
banc_debits_equilibrage.be, puis temoins sur des copies de debitsEquilibrage.be et de debitsFonctions.be (chaque mutant doit
rendre le banc rouge).

    python outils_docs/scripts_python/berry/banc_debits_equilibrage.py

Code de sortie 0 si tout est vert. Ne teste ni la vraie carte, ni le push UDP reel, ni le 7B (banc_ecran_debits.py).
"""
import os
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import subprocess
import sys
import tempfile
from pathlib import Path

RACINE = Path(__file__).resolve().parents[3]
BERRY = RACINE / ("lib/libesp32/berry/berry.exe" if os.name == "nt" else "lib/libesp32/berry/berry")
BANC = "outils_docs/scripts_python/berry/banc_debits_equilibrage.be"
CARTE = RACINE / "data/bureau/tasmota32s3-serveur-debits-pac"
EQUILIBRAGE = CARTE / "debitsEquilibrage.be"
FONCTIONS = CARTE / "debitsFonctions.be"
VERT = "BANC_DEBITS_EQUILIBRAGE: OK"

MUTANTS_EQUILIBRAGE = [
    ("minuterie qui relance au lieu d'arreter", "def () debitsEquilibrage.change(false,", "def () debitsEquilibrage.change(true,"),
    ("minuterie gardee a l'arret", "    tasmota.remove_timer(debitsEquilibrage.MINUTERIE)\n", ""),
    ("fenetre du persist ignoree", 'debitsEquilibrage.reglage("fenetreEquilibrage", 2, 60, debitsEquilibrage.FENETRE_DEFAUT)',
     "debitsEquilibrage.FENETRE_DEFAUT"),
    ("duree hors bornes acceptee", 'debitsEquilibrage.reglage("dureeEquilibrage", 1, 240,', 'debitsEquilibrage.reglage("dureeEquilibrage", 0, 9999,'),
    ("push du changement absent",
     '    if (modules["debits"].find("modbus", "OFF") == "ON")    debitsFonctions.publieModbus(debitsFonctions.debits)    end\nend\n'
     'debitsEquilibrage.change', "end\ndebitsEquilibrage.change"),
    ("off deja arrete journalise", "        if (debitsEquilibrage.fin == nil)    return    end\n", ""),
    ("minutes arrondies au-dessous", "(f - tasmota.millis() + 59999) / 60000", "(f - tasmota.millis()) / 60000"),
    ("fenetre 1 s acceptee", 'n >= 2 && n <= 60) || (p[0] == "duree"', 'n >= 1 && n <= 60) || (p[0] == "duree"'),
    ("fenetre decimale acceptee", '(p[0] == "fenetre" && n != nil && n == int(n)', '(p[0] == "fenetre" && n != nil'),
]
MUTANTS_FONCTIONS = [
    ("fenetre rapide ignoree", "    var eq = debitsFonctions.equilibrage()    if (eq != nil && eq.actif())    return eq.fenetre()    end\n", ""),
    ("bit 14 absent du mot d'etats", "(eq != nil && eq.actif() ? eq.BIT : 0)", "0"),
    ("sous-commande equilibrage non routee", 'elif (f == "EQUILIBRAGE")', 'elif (f == "EQUILIBRAGE_")'),
    ("etat absent de la reponse", ', "equilibrage": eq != nil ? eq.etat() : nil}}))', "}}))"),
]


def lance_berry(dossier, equilibrage=None, fonctions=None):
    args = [str(BERRY), BANC, str(dossier), str(equilibrage or EQUILIBRAGE), str(fonctions or FONCTIONS)]
    r = subprocess.run(args, cwd=RACINE, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
    return r.stdout + r.stderr


def temoins(tmp, cible, mutants, cle):
    ok = True
    texte = cible.read_text(encoding="utf-8")
    for i, (nom, avant, apres) in enumerate(mutants):
        if texte.count(avant) != 1:
            print(f"  ECHEC temoin « {nom} » : texte absent ou ambigu dans {cible.name}")
            ok = False
            continue
        d = tmp / f"{cle}{i}"
        d.mkdir()
        copie = d / cible.name
        copie.write_text(texte.replace(avant, apres), encoding="utf-8")
        rouge = VERT not in lance_berry(d, **{cle: copie})
        print(f"  {'OK   ' if rouge else 'ECHEC'} {cible.name} : {nom}")
        ok = ok and rouge
    return ok


def main():
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        (tmp / "banc").mkdir()
        sortie = lance_berry(tmp / "banc")
        print("\n".join(l for l in sortie.splitlines() if not l.startswith("  OK")))
        print(f"  ({sum(l.startswith('  OK') for l in sortie.splitlines())} verifications OK)")
        ok = VERT in sortie
        print("--- Temoins (chaque mutant doit etre rouge)")
        ok = temoins(tmp, EQUILIBRAGE, MUTANTS_EQUILIBRAGE, "equilibrage") and ok
        ok = temoins(tmp, FONCTIONS, MUTANTS_FONCTIONS, "fonctions") and ok
    print("BANC_DEBITS_EQUILIBRAGE (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
