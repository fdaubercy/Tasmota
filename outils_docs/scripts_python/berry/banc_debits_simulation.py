r"""Banc de la simulation des debits (carte Serveur Debits de PAC, plan debits-pac-deux-cartes A2b) : banc_debits_simulation.be,
puis temoins sur des copies de debitsSimulation.be et de debitsFonctions.be (chaque mutant doit rendre le banc rouge).

    python outils_docs/scripts_python/berry/banc_debits_simulation.py

Code de sortie 0 si tout est vert. Ne teste ni la vraie carte, ni le push UDP reel, ni l'ecran du 7B (banc_ecran_debits.py).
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
BANC = "outils_docs/scripts_python/berry/banc_debits_simulation.be"
CARTE = RACINE / "data/bureau/tasmota32s3-serveur-debits-pac"
SIMULATION = CARTE / "debitsSimulation.be"
FONCTIONS = CARTE / "debitsFonctions.be"

MUTANTS_SIMULATION = [
    ("releve non repris sur les vrais compteurs", "    debitsSimulation.rebase(voies)\n", ""),
    ("rampe sans decalage des voies", "(debitsSimulation.pas + 2 * i)", "(debitsSimulation.pas)"),
    ("rampe sans retour a 0", "% (debitsSimulation.RAMPE_MAX + 1)", "% 100"),
    ("rampe figee", "    debitsSimulation.pas += 1\n", ""),
    ("muet sans recul de la serie a 0", "debitsFonctions.zero[i] = t - debitsSimulation.RECUL_MUET", "debitsFonctions.zero[i] = debitsFonctions.zero[i]"),
    ("duree de la fenetre ignoree", "int(q * ks[i] * ms / 1000 + 0.5)", "int(q * ks[i] * 10 + 0.5)"),
    ("Rate fictif sans HZ_PAR_RATE", "q * ks[i] / debitsFonctions.HZ_PAR_RATE", "q * ks[i]"),
    ("absent mesure a 0", 'if (p == "absent")    return nil    end', ""),
    ("plafond 25 L/min absent", "if (v == nil || v > debitsSimulation.DEBIT_MAX)", "if (v == nil)"),
    ("voie 7 acceptee", "n >= 1 && n <= debitsFonctions.NB_VOIES", "n >= 1"),
    ("serie a 0 gardee au changement", "        debitsFonctions.zero[i] = nil\n", ""),
    ("muet garde au changement", "        debitsFonctions.muets[i] = false\n", ""),
    ("debits d'avant gardes au changement", "    debitsFonctions.debits = [nil, nil, nil, nil, nil, nil]\n", ""),
    ("push du changement absent", "    if (modules[\"debits\"].find(\"modbus\", \"OFF\") == \"ON\")    debitsFonctions.publieModbus(debitsFonctions.debits)    end\n", ""),
]
MUTANTS_FONCTIONS = [
    ("simulation sans effet sur la mesure", "var rates = debitsSimulation.entrees(t, c, debitsFonctions.rates(tasmota.read_sensors()), ks)",
     "var rates = debitsFonctions.rates(tasmota.read_sensors())"),
    ("bit 13 absent du mot d'etats", "(debitsSimulation.actif() ? debitsSimulation.BIT : 0)", "0"),
    ("JSON garde les debits fictifs", "var d = sim ? [nil, nil, nil, nil, nil, nil] : debitsFonctions.debits", "var d = debitsFonctions.debits"),
    ("Simulation absente du JSON", """(sim ? ',"Simulation":true}' : "}")""", '"}"'),
    ("bandeau absent de la page", "/ 1000, debitsSimulation.actif())", "/ 1000, false)"),
    ("sous-commande simulation non routee", 'elif (f == "SIMULATION")', 'elif (f == "SIMULATION_")'),
    ("muet simule sans « (simulation) »", '(debitsSimulation.profils[i] != nil ? " (simulation)" : "")', '""'),
]


def lance_berry(dossier, simulation=None, fonctions=None):
    args = [str(BERRY), BANC, str(dossier), str(simulation or SIMULATION), str(fonctions or FONCTIONS)]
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
        sortie = lance_berry(d, **{cle: copie})
        rouge = "BANC_DEBITS_SIMULATION: OK" not in sortie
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
        ok = "BANC_DEBITS_SIMULATION: OK" in sortie
        print("--- Temoins (chaque mutant doit etre rouge)")
        ok = temoins(tmp, SIMULATION, MUTANTS_SIMULATION, "simulation") and ok
        ok = temoins(tmp, FONCTIONS, MUTANTS_FONCTIONS, "fonctions") and ok
    print("BANC_DEBITS_SIMULATION (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
