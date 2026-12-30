r"""Banc de la pression du circuit sur le 7B (data/bureau/tasmota32s3-ecran-debits-pac/pressionCircuit.be ; plan
tasks/plans/debits-pac-deux-cartes.md A9e) : banc_pression_circuit.be, largeur de la ligne 1.3 de la dalle mesuree avec la
police de l'ecran (label de 300 px), puis temoins (copies modifiees du module, chacune doit rendre le banc rouge).

    python outils_docs/scripts_python/berry/banc_pression_circuit.py

Code de sortie 0 si tout est vert. Ne teste ni le vrai broker, ni le vrai message du Pi (format recopie du flux Node-RED),
ni l'affichage reel (objets HASPmota et page web relus a l'essai sur la carte).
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
BANC = "outils_docs/scripts_python/berry/banc_pression_circuit.be"
CARTE = RACINE / "data/bureau/tasmota32s3-ecran-debits-pac"
MODULE = CARTE / "pressionCircuit.be"
VERT = "BANC_PRESSION_CIRCUIT: OK"
LARGEUR_LABEL = 300                       # p4b161 a p4b167 de pages.jsonl (lignes de cases de la dalle)

MUTANTS = [
    ("cle pression lue au lieu de value", 'c.find("value")', 'c.find("pression")'),
    ("panne du Pi (error 1 a 3) ignoree", "elif (pressionCircuit.erreur >= 1 && pressionCircuit.erreur <= 3)", "elif (false)"),
    ("alarme de plage du Pi (error 4) prise pour une panne", "elif (pressionCircuit.erreur >= 1 && pressionCircuit.erreur <= 3)",
     "elif (pressionCircuit.erreur != 0)"),
    ("haute non signalee", "elif (v > m)", "elif (false)"),
    ("capteur muet du Pi (value null, error 2) refuse", "if (!(panne && v == nil))", "if (true)"),
    ("perte des messages non signalee", "if (r != nil ? ms - r <= per : ms - pressionCircuit.depuis <= per)", "if (true)"),
    ("perte des messages signalee chaque seconde", "    if (pressionCircuit.perdue)    return    end\n", ""),
    ("perte suivante jamais signalee (drapeau non remis)", "    pressionCircuit.perdue = false\n", ""),
    ("heure gardee a la perte (age negatif au debordement)", "    pressionCircuit.recu = nil\n", ""),
    ("aucune erreur sans message depuis le demarrage", "ms - pressionCircuit.depuis <= per", "true"),
    ("delai du demarrage oublie", "ms - pressionCircuit.depuis <= per", "false"),
    ("debut du suivi jamais note", "    if (pressionCircuit.depuis == nil)    pressionCircuit.depuis = ms    end\n", ""),
    ("jamais perimee", "age > pressionCircuit.reglage(\"peremption\") * 60000", "false"),
    ("barre non bornee", "v > m ? m : v", "v"),
    ("seuil bas inclus", "v < pressionCircuit.reglage(\"min\")", "v <= pressionCircuit.reglage(\"min\")"),
    ("valeur gardee sur un message illisible", "    if (type(v) != \"int\" && type(v) != \"real\")\n", "    if (false)\n"),
    ("heure de reception non notee", "    pressionCircuit.recu = ms\n", ""),
    ("dalle : mot pression garde", 'string.replace(court, "pression, ", "")', "court"),
    ("topic du persist ignore", 'mqtt.subscribe(pressionCircuit.reglage("topic")', 'mqtt.subscribe(pressionCircuit.TOPIC'),
    ("echec logue en debug", '"PRESSION_CIRCUIT_ERREUR: Message sans pression', '"PRESSION_CIRCUIT: Message sans pression'),
    ("contour de la pression jamais ecrit", '    ecris("p1b72", "border_color", x["couleur"])', ''),
]


def lance_berry(dossier, module="-"):
    try:
        r = subprocess.run([str(BERRY), BANC, str(dossier), str(module)], cwd=RACINE, capture_output=True, text=True,
                           encoding="utf-8", errors="replace", timeout=120, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        return "BLOQUE : berry.exe arrete apres 120 s"
    return r.stdout + r.stderr


def largeur_dalle():
    """Ligne 1.3 la plus longue (9,99 bar) mesuree avec la police de l'ecran : (pixels, texte), ou (None, motif)."""
    try:
        from PIL import ImageFont
    except ImportError:
        return None, "PIL absent : largeur non mesuree"
    t = (CARTE / "memoCases.be").read_text(encoding="utf-8")
    m = re.search(r'\["1\.3", "([^"]+)"', t)
    if not m:
        return None, "case 1.3 introuvable dans memoCases.be"
    texte = "1.3 " + m.group(1).replace("pression, ", "") + " · 9,99 bar (1 à 1,8)"
    police = ImageFont.truetype(str(CARTE / "RobotoCondensed-Regular.ttf"), 20)
    return police.getlength(texte), texte


def couleurs():
    """Couleurs du module absentes des palettes : COULEURS (ecran) dans ecranDebitsFonctions.COULEURS, WEB dans
    debitsVue.COULEURS ; [] = d'accord."""
    def palette(fichier, motif):
        m = re.search(motif + r" = \{(.*?)\}", (CARTE / fichier).read_text(encoding="utf-8"), re.S)
        return set(re.findall(r'"(#[0-9A-Fa-f]{3,6})"', m.group(1))) if m else set()
    fautes = []
    for nom, fichier, motif in (("COULEURS", "ecranDebitsFonctions.be", r"ecranDebitsFonctions\.COULEURS"),
                                ("WEB", "debitsVue.be", r"debitsVue\.COULEURS")):
        a = palette("pressionCircuit.be", r"pressionCircuit\." + nom)
        b = palette(fichier, motif)
        fautes += [f"pressionCircuit.{nom} {c} absent de {fichier}" for c in sorted(a - b)] or ([] if a else [f"pressionCircuit.{nom} introuvable"])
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
        print("BANC_PRESSION_CIRCUIT (enveloppe): ROUGE")
        return 1
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        (tmp / "banc").mkdir()
        sortie = lance_berry(tmp / "banc")
        print("\n".join(l for l in sortie.splitlines() if not l.startswith("  OK")))
        print(f"  ({sum(l.startswith('  OK') for l in sortie.splitlines())} verifications OK)")
        ok = VERT in sortie
        px, texte = largeur_dalle()
        tient = px is not None and px <= LARGEUR_LABEL
        print(f"--- Ligne 1.3 de la dalle : {texte} : {round(px) if px is not None else '?'} px sur {LARGEUR_LABEL} "
              f"{'OK' if tient else 'ECHEC'}")
        ok = ok and tient
        fautes = couleurs()
        print(f"--- Couleurs du module dans les palettes de l'ecran et de la page : {fautes or 'd accord'}")
        ok = ok and not fautes
        print("--- Temoins (chaque mutant doit etre rouge)")
        ok = temoins(tmp, MODULE.read_text(encoding="utf-8").replace("\r\n", "\n")) and ok
    print("BANC_PRESSION_CIRCUIT (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
