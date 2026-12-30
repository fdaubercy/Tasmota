r"""Banc du module debitsVue (vue A des debits, pages d'accueil de l'acquisition et de l'ecran 7B) :
banc_debits_vue.be, puis identite des deux copies du module, puis temoins sur des copies modifiees.

    python outils_docs/scripts_python/berry/banc_debits_vue.py

Code de sortie 0 si tout est vert. Ne teste ni la vraie page de Tasmota ni la RAM : le rendu se regarde dans Chrome
(vue_a.html, ecrit par le banc Berry) puis sur les cartes.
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
BANC = "outils_docs/scripts_python/berry/banc_debits_vue.be"
COPIES = [RACINE / "data/bureau/tasmota32s3-serveur-debits-pac/debitsVue.be",
          RACINE / "data/bureau/tasmota32s3-ecran-debits-pac/debitsVue.be"]

# Chaque mutant doit rendre le banc rouge : (nom, texte du module, remplacement)
MUTANTS = [
    ("nom non echappe", '"<", "&lt;"', '"<", "<"'),
    ("accolade non echappee", '"{", "&#123;"', '"{", "{"'),
    ("barre en valeur absolue", "int(q * 100 / max + 0.5)", "int(q * 100 / 5 + 0.5)"),
    ("imprecis non colore", 'return v["imprecis"] ? "imprecis" : "normal"', 'return "normal"'),
    ("muet affiche normal", 'if (v["muet"])    return "muet"    end', ""),
    ("point decimal garde", 'string.tr(string.format("%.2f", q), ".", ",")', 'string.format("%.2f", q)'),
    ("part tronquee", "int(q * 100 / tot + 0.5)", "int(q * 100 / tot)"),
    ("age jamais en minutes", "age < 120 ?", "true ?"),
    ("partiel oublie", "(connues > 0 && connues < size(voies))", "false"),
    ("bandeau de simulation jamais affiche", "var lignes = simulation ? [debitsVue.BANDEAU] : []", "var lignes = []"),
    ("bouton toujours vers rampe", 'simulation ? "off" : "rampe"', '"rampe"'),
    ("bouton absent hors simulation", "if (simulation != nil)", "if (simulation)"),
    # reglages - / + et pied du releve (A6i)
    ("reglages jamais affiches", "for r: (reglages == nil ? [] : reglages)", "for r: []"),
    ("bouton a la borne garde une cible", 'if (cible == nil)    return "<button disabled', 'if (false)    return "<button disabled'),
    ("titre de reglage non echappe", "debitsVue.echappe(r[0])", "r[0]"),
    ("pied sans la duree du releve", '+ " sur " + str(fenetre) + " s"', ""),
]


def lance_berry(dossier, module=None):
    args = [str(BERRY), BANC, str(dossier)] + ([str(module)] if module else [])
    r = subprocess.run(args, cwd=RACINE, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
    return r.stdout + r.stderr


def identiques(a, b):
    return a.exists() and b.exists() and a.read_bytes() == b.read_bytes()


def main():
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        (tmp / "banc").mkdir()
        sortie = lance_berry(tmp / "banc")
        print("\n".join(l for l in sortie.splitlines() if not l.startswith("  OK")))
        print(f"  ({sum(l.startswith('  OK') for l in sortie.splitlines())} verifications OK)")
        ok = "BANC_DEBITS_VUE: OK" in sortie
        print("--- Copies du module (acquisition, ecran 7B)")
        meme = identiques(*COPIES)
        print(f"  {'OK   ' if meme else 'ECHEC'} deux copies identiques octet pour octet")
        texte = COPIES[0].read_text(encoding="utf-8")
        temoin = tmp / "temoin.be"
        temoin.write_text(texte.replace("arrêt", "arret", 1), encoding="utf-8")
        vu = not identiques(COPIES[0], temoin)
        print(f"  {'OK   ' if vu else 'ECHEC'} temoin : une copie modifiee d'un caractere est vue differente")
        (tmp / "ecran").mkdir()
        ecran = "BANC_DEBITS_VUE: OK" in lance_berry(tmp / "ecran", COPIES[1])
        print(f"  {'OK   ' if ecran else 'ECHEC'} copie de l'ecran 7B chargee par son propre chemin : memes lignes, banc vert")
        ok = ok and meme and vu and ecran
        print("--- Temoins (chaque mutant doit etre rouge)")
        for i, (nom, avant, apres) in enumerate(MUTANTS):
            if texte.count(avant) != 1:
                print(f"  ECHEC temoin « {nom} » : texte absent ou ambigu dans le module")
                ok = False
                continue
            d = tmp / f"mutant{i}"
            d.mkdir()
            copie = d / "mutant.be"
            copie.write_text(texte.replace(avant, apres), encoding="utf-8")
            rouge = "BANC_DEBITS_VUE: OK" not in lance_berry(d, copie)
            print(f"  {'OK   ' if rouge else 'ECHEC'} {nom}")
            ok = ok and rouge
    print("BANC_DEBITS_VUE (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
