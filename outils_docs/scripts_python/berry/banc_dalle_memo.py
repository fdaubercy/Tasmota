r"""Banc de la dalle du memo d'equilibrage (plan debits-pac-deux-cartes A9c ; conception
docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md, « La dalle (D3) ») : banc_dalle_memo.be sur
ecranHaspmota.be du 7B, puis temoins sur des copies mutees (chaque mutant doit rendre le banc rouge).

    python outils_docs/scripts_python/berry/banc_dalle_memo.py

Code de sortie 0 si tout est vert. Ne teste ni la vraie dalle, ni HASPmota, ni le moteur du memo (banc_memo.py).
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
BANC = "outils_docs/scripts_python/berry/banc_dalle_memo.be"
INTERFACE = RACINE / "data/bureau/tasmota32s3-ecran-debits-pac/ecranHaspmota.be"

# (nom, texte d'origine present une seule fois dans ecranHaspmota.be, texte mute)
MUTANTS = [
    # import de ecranMenu dans chaque fonction qui l'appelle (menu sandwich, plan menu-sandwich-ecrans A7)
    ("ecranMenu non importe dans affiche", "    import global\n    import ecranMenu\n    import ecranHaspmota\n    import ecranDebitsFonctions\n    if (global.p1b13",
     "    import global\n    import ecranHaspmota\n    import ecranDebitsFonctions\n    if (global.p1b13"),
    ("ecranMenu non importe dans demarre", "    import path\n    import ecranMenu\n", "    import path\n"),
    ("tuile sans couleur", '        e("p4b" + str(b), "border_color", t[0])\n', ""),
    ("conseil jamais grise", 'var g = c["grise"] || c["texte"] == ""', 'var g = c["texte"] == ""'),
    ("Fait sur un conseil grise", '        fait = !c["grise"]\n', "        fait = true\n"),
    ("ecriture dans le toucher", "    tasmota.defer(f)\n", "    f()\n"),
    ("lignes non decalees sous l'etape", "        y += grand ? 124 : 48\n", "        y += 48\n"),
    ("bornes de la page 7 ignorees", "        v = v < b[0] ? b[0] : (v > b[1] ? b[1] : v)\n", ""),
    ("saut anime (action gardee)", '            ecranHaspmota.SAUTS[id] = o.action\n            o.action = ""\n',
     "            ecranHaspmota.SAUTS[id] = o.action\n"),
    ("phase non bornee", "        ecranHaspmota.memoPhase = ph < 1 ? 1 : (ph > 5 ? 5 : ph)\n", "        ecranHaspmota.memoPhase = ph\n"),
    ("phase feuilletee figee quand l'etape change", 'if (ecranHaspmota.memoVue != m["phase"])', "if (false)"),
    ("tuiles sans consigne courte", 'e("p4b" + str(b + 4), "text", ecranHaspmota.consigne(m, i))',
     'e("p4b" + str(b + 4), "text", "Vanne : " + ecranHaspmota.tours(d["position"]))'),
    ("geste redit pendant l'attente", ' && !c["grise"])', ")"),
    ("avis en gros dans le bandeau", 'var av = c["sens"] == nil && c["texte"] != ""', "var av = false"),
]


def lance_berry(sortie, interface):
    r = subprocess.run([str(BERRY), BANC, str(sortie), str(interface)], cwd=RACINE, capture_output=True, text=True,
                       encoding="utf-8", errors="replace", timeout=120)
    return r.stdout + r.stderr


def affiche(texte):
    """print sans UnicodeEncodeError sur une console cp1252 (λ, accents des noms de cas)"""
    enc = sys.stdout.encoding or "utf-8"
    print(texte.encode(enc, "replace").decode(enc))


def main():
    texte = INTERFACE.read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        (tmp / "banc").mkdir()
        sortie = lance_berry(tmp / "banc", INTERFACE)
        affiche("\n".join(l for l in sortie.splitlines() if not l.startswith("  OK")))
        print(f"  ({sum(l.startswith('  OK') for l in sortie.splitlines())} verifications OK)")
        ok = sortie.rstrip().endswith("BANC_DALLE_MEMO: OK")
        print("--- Temoins (chaque mutant doit etre rouge)")
        for i, (nom, avant, apres) in enumerate(MUTANTS):
            if texte.count(avant) != 1:
                print(f"  ECHEC temoin « {nom} » : texte absent ou ambigu dans ecranHaspmota.be")
                ok = False
                continue
            mute = tmp / f"mutant{i}.be"
            mute.write_text(texte.replace(avant, apres), encoding="utf-8")
            (tmp / f"sortie{i}").mkdir()
            rouge = "BANC_DALLE_MEMO: OK" not in lance_berry(tmp / f"sortie{i}", mute)
            print(f"  {'OK   ' if rouge else 'ECHEC'} {nom}")
            ok = ok and rouge
    print("BANC_DALLE_MEMO (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
