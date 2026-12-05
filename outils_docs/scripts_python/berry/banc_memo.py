r"""Banc du memo d'equilibrage du 7B (plan debits-pac-deux-cartes A9a ; conception
docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md) : banc_memo.be sur une copie des trois modules, puis temoins
sur des copies mutees de memoCases.be, memoEquilibrage.be et memoRegles.be (chaque mutant doit rendre le banc rouge).

    python outils_docs/scripts_python/berry/banc_memo.py

Code de sortie 0 si tout est vert. Ne teste ni la vraie carte, ni le vrai LittleFS, ni la dalle.
"""
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import subprocess
import sys
import tempfile
from pathlib import Path

RACINE = Path(__file__).resolve().parents[3]
BERRY = RACINE / "lib/libesp32/berry/berry.exe"
BANC = "outils_docs/scripts_python/berry/banc_memo.be"
CARTE = RACINE / "data/bureau/tasmota32s3-ecran-debits-pac"
MODULES = ["memoCases", "memoEquilibrage", "memoRegles", "memoPage", "debitsVue", "pressionCircuit"]

# (nom, module, texte d'origine present une seule fois, texte mute)
MUTANTS = [
    ("seuil du pas a 0,25", "memoRegles", "return a < 0.20 ? 1", "return a < 0.25 ? 1"),
    ("R0 ignoree", "memoRegles", "if (memoRegles.r0(q, now))", "if (false)"),
    ("R1 ignoree", "memoRegles", "if (!memoRegles.stable(now))", "if (false)"),
    ("R8 chaud a 60 s", "memoRegles", 'var r8 = e["chaud"] ? 300 : 60', 'var r8 = e["chaud"] ? 60 : 60'),
    ("R9 a 1 depart", "memoRegles", "if (ouvertes < 2)", "if (ouvertes < 1)"),
    ("conseil remplace en silence", "memoRegles", 'if (!annule && e["conseil"] == nil && phase3', "if (!annule && phase3"),
    ("conseil annule remplace dans le meme releve", "memoRegles", 'if (!annule && e["conseil"] == nil', 'if (e["conseil"] == nil'),
    ("acquisition muette ignoree", "memoRegles", "var perime = age > 2 * ecranDebitsAcquisition.fenetre()", "var perime = false"),
    ("geste de 0/8 propose", "memoRegles", "    if (pos == 0)    return memoRegles.avis(", "    if (false)    return memoRegles.avis("),
    ("Fait sans conseil applique", "memoEquilibrage", "    if (c == nil)    return \"pas de conseil pour l'instant\"    end\n", ""),
    ("ecriture immediate", "memoEquilibrage",
     '    tasmota.set_timer(memoEquilibrage.DELAI_ECRITURE, memoEquilibrage.ecrit, "memoEcriture")', "    memoEquilibrage.ecrit()"),
    ("fichier illisible ecrase", "memoEquilibrage", "var ok = path.rename(src, garde)", "var ok = path.remove(src)"),
    ("depart muet compte", "memoRegles", 'if ((s["muets"][i] || s["imprecis"][i]) || ', 'if ((s["imprecis"][i]) || '),
    ("hors plage vise", "memoRegles", "if (l[i] != nil && q[i] >= 2 && q[i] <= 25)", "if (l[i] != nil)"),
    ("Fait accepte en simulation", "memoEquilibrage",
     '    if (simu)    return "simulation : débits fictifs, ne touchez pas aux vannes"    end\n', ""),
    ("photo sur l'ancienne duree", "memoRegles", " && ecranDebitsAcquisition.annoncee() == 30", ""),
    ("position hors bornes acceptee", "memoEquilibrage",
     'memoEquilibrage.entier(a.find("v"), 0, e["params"]["grandeOuverte"])', 'memoEquilibrage.entier(a.find("v"), 0, 999)'),
    ("exposant 0,8 oublie", "memoRegles", 'math.pow(r["h"] / 600.0, 0.8)', '(r["h"] / 600.0)'),
    ("4.3 sans comparaison a la photo", "memoRegles", 'if (etape == "4.3" && ph != nil', 'if (false && ph != nil'),
    ("relais de 2.1 ignore", "memoEquilibrage",
     'if (!ecranDebitsAcquisition.demandeFenetre(30, 0))    return "acquisition injoignable : relevé de 30 s non demandé"    end',
     "ecranDebitsAcquisition.demandeFenetre(30, 0)"),
    ("tour compte sans Fait", "memoRegles", "    if (!fait)    return    end\n", ""),
    ("conseil fige ecrit a chaque bascule", "memoRegles", "memoEquilibrage.change(!ch)", "memoEquilibrage.change()"),
    ("conseil vide sans sens ni pas (key_error de la dalle)", "memoRegles", '"grise": false, "sens": nil, "pas": nil}', '"grise": false}'),
    # page /equilibrage (A9b) ; « action inconnue acceptee » du plan : refusee deux fois (liste blanche ici, puis agit), seul le
    # champ inattendu est propre a memoPage
    ("relais oublie", "memoPage", '        if (referer == nil)    return [200, memoPage.relais(args.contains("r")), "text/html"]    end\n', ""),
    ("champ inattendu accepte", "memoPage",
     '        if (champs.find(k) == nil)    return [400, json.dump({"erreur": "champ inattendu : " + str(k)}), memoPage.JSON]    end\n', ""),
    ("nom non echappe", "memoPage", 'd["nom"] = debitsVue.echappe(d["nom"])', 'd["nom"] = d["nom"]'),
]


def lance_berry(sortie, modules):
    r = subprocess.run([str(BERRY), BANC, str(sortie), str(modules)], cwd=RACINE, capture_output=True, text=True,
                       encoding="utf-8", errors="replace", timeout=120)
    return r.stdout + r.stderr


def affiche(texte):
    """print sans UnicodeEncodeError sur une console cp1252 (λ, Δ des noms de cas)"""
    enc = sys.stdout.encoding or "utf-8"
    print(texte.encode(enc, "replace").decode(enc))


def copie(dossier, textes):
    dossier.mkdir()
    for m, t in textes.items():
        (dossier / f"{m}.be").write_text(t, encoding="utf-8")


def main():
    textes = {m: (CARTE / f"{m}.be").read_text(encoding="utf-8") for m in MODULES}
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        copie(tmp / "modules", textes)
        (tmp / "banc").mkdir()
        sortie = lance_berry(tmp / "banc", tmp / "modules")
        affiche("\n".join(l for l in sortie.splitlines() if not l.startswith("  OK")))
        print(f"  ({sum(l.startswith('  OK') for l in sortie.splitlines())} verifications OK)")
        ok = sortie.rstrip().endswith("BANC_MEMO: OK")
        print("--- Temoins (chaque mutant doit etre rouge)")
        for i, (nom, module, avant, apres) in enumerate(MUTANTS):
            if textes[module].count(avant) != 1:
                print(f"  ECHEC temoin « {nom} » : texte absent ou ambigu dans {module}.be")
                ok = False
                continue
            mute = dict(textes, **{module: textes[module].replace(avant, apres)})
            copie(tmp / f"mutant{i}", mute)
            (tmp / f"sortie{i}").mkdir()
            rouge = "BANC_MEMO: OK" not in lance_berry(tmp / f"sortie{i}", tmp / f"mutant{i}")
            print(f"  {'OK   ' if rouge else 'ECHEC'} {nom}")
            ok = ok and rouge
    print("BANC_MEMO (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
