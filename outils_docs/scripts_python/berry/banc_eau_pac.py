r"""Banc des T° eau aller et retour de la PAC sur le 7B (data/bureau/tasmota32s3-ecran-debits-pac/eauPac.be ; plan
tasks/plans/debits-pac-deux-cartes.md A9f) : banc_eau_pac.be, couleurs du module dans les palettes de l'ecran et de la page,
puis temoins (copies modifiees du module, chacune doit rendre le banc rouge).

    python outils_docs/scripts_python/berry/banc_eau_pac.py

Code de sortie 0 si tout est vert. Message de test recopie de la trame reelle du 2026-12-08 05:18:39 (cave/pression) ; ne teste
ni le broker, ni l'affichage reel (objets HASPmota de la page 8 et page web relus a l'essai sur la carte).
"""
import os
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import re
import subprocess
import sys
import tempfile
from pathlib import Path

RACINE = Path(__file__).resolve().parents[3]
BERRY = RACINE / ("lib/libesp32/berry/berry.exe" if os.name == "nt" else "lib/libesp32/berry/berry")
BANC = "outils_docs/scripts_python/berry/banc_eau_pac.be"
CARTE = RACINE / "data/bureau/tasmota32s3-ecran-debits-pac"
MODULE = CARTE / "eauPac.be"
VERT = "BANC_EAU_PAC: OK"

MUTANTS = [
    ("node1 ignore", 'm.find("node1")', 'm.find("node9")'),
    ("sonde muette (null, error 2) refusee", "&& !(v == nil && e >= 1 && e <= 3))", ")"),
    ("panne du noeud ignoree", "elif ((eauPac.erreurs[i] >= 1 && eauPac.erreurs[i] <= 3) || v == nil)", "elif (v == nil)"),
    ("alarme de plage (error 4) prise pour une panne", "elif ((eauPac.erreurs[i] >= 1 && eauPac.erreurs[i] <= 3) || v == nil)",
     "elif (eauPac.erreurs[i] != 0 || v == nil)"),
    ("jamais perimee", "ms - eauPac.recu > eauPac.PEREMPTION", "false"),
    ("perime non oublie a la reception", "    eauPac.oublie(ms)    # avant lecture\n", ""),
    ("perimee a 15 min pile", "ms - eauPac.recu > eauPac.PEREMPTION", "ms - eauPac.recu >= eauPac.PEREMPTION"),
    ("barre non bornee en haut", "v > eauPac.MAX ? eauPac.MAX : ", ""),
    ("valeur gardee sur un message illisible", "            continue\n        end\n        eauPac.valeurs[i]", "        end\n        eauPac.valeurs[i]"),
    ("heure de reception non notee", "    if (lu)    eauPac.recu = ms    end\n", ""),
    ("ecart inverse", "a - r", "r - a"),
    ("heure jamais oubliee a la peremption", "        eauPac.recu = nil\n", ""),
    ("valeurs gardees a la peremption", "        eauPac.valeurs = [nil, nil]\n", ""),
    ("heure oubliee a 15 min pile", "if (eauPac.recu != nil && eauPac.PEREMPTION < ms - eauPac.recu)",
     "if (eauPac.recu != nil && eauPac.PEREMPTION <= ms - eauPac.recu)"),
    ("un point a chaque seconde", "ms - eauPac.dernier < eauPac.PERIODE", "false"),
    ("historique sans limite", "        if (size(eauPac.histo[i]) > eauPac.POINTS)    eauPac.histo[i].remove(0)    end\n", ""),
    ("compteur de points fige", "    eauPac.points += 1\n", ""),
    ("arrondi negatif faux", "(v < 0 ? -0.5 : 0.5)", "0.5"),
    ("pression en panne tracee", 'var p = px["etat"] == "erreur" ? nil : px["valeur"]', 'var p = px["valeur"]'),
    ("echec logue en debug", '"EAU_PAC_ERREUR: "', '"EAU_PAC: "'),
    ("contour des sondes jamais ecrit", '        ecris(b + "2", "border_color", x["couleur"])\n', ""),
]


def lance_berry(dossier, module="-"):
    try:
        r = subprocess.run([str(BERRY), BANC, str(dossier), str(module)], cwd=RACINE, capture_output=True, text=True,
                           encoding="utf-8", errors="replace", timeout=120, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        return "BLOQUE : berry.exe arrete apres 120 s"
    return r.stdout + r.stderr


def couleurs():
    """Couleurs du module absentes des palettes : COULEURS dans ecranDebitsFonctions.COULEURS, WEB dans debitsVue.COULEURS."""
    def palette(fichier, motif):
        m = re.search(motif + r" = \{(.*?)\}", (CARTE / fichier).read_text(encoding="utf-8"), re.S)
        return set(re.findall(r'"(#[0-9A-Fa-f]{3,6})"', m.group(1))) if m else set()
    fautes = []
    for nom, fichier, motif in (("COULEURS", "ecranDebitsFonctions.be", r"ecranDebitsFonctions\.COULEURS"),
                                ("WEB", "debitsVue.be", r"debitsVue\.COULEURS")):
        a = palette("eauPac.be", r"eauPac\." + nom)
        b = palette(fichier, motif) | {"#9FB3C8"}             # gris des unites et notes de pages.jsonl
        fautes += [f"eauPac.{nom} {c} absent de {fichier}" for c in sorted(a - b)] or ([] if a else [f"eauPac.{nom} introuvable"])
    return fautes


def temoins(tmp, texte):
    ok = True
    for i, (nom, avant, apres) in enumerate(MUTANTS):
        if texte.count(avant) != 1:
            print(f"  ECHEC temoin « {nom} » : texte absent ou ambigu")
            ok = False
            continue
        d = tmp / f"mutant{i}"
        d.mkdir()
        copie = d / "mutant.be"
        copie.write_text(texte.replace(avant, apres), encoding="utf-8")
        (d / "banc").mkdir()
        rouge = VERT not in lance_berry(d / "banc", copie)
        print(f"  {'OK   ' if rouge else 'ECHEC'} module : {nom}")
        ok = ok and rouge
    return ok


def main():
    if not MODULE.is_file():
        print(f"module absent : {MODULE.relative_to(RACINE).as_posix()}")
        print("BANC_EAU_PAC (enveloppe): ROUGE")
        return 1
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        (tmp / "banc").mkdir()
        sortie = lance_berry(tmp / "banc")
        print("\n".join(l for l in sortie.splitlines() if not l.startswith("  OK")))
        print(f"  ({sum(l.startswith('  OK') for l in sortie.splitlines())} verifications OK)")
        ok = VERT in sortie
        fautes = couleurs()
        print(f"--- Couleurs du module dans les palettes de l'ecran et de la page : {fautes or 'd accord'}")
        ok = ok and not fautes
        print("--- Temoins (chaque mutant doit etre rouge)")
        ok = temoins(tmp, MODULE.read_text(encoding="utf-8").replace("\r\n", "\n")) and ok
    print("BANC_EAU_PAC (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
