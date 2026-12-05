"""Banc de genere_police_menu.py (police des tuiles du menu sandwich, plan menu-sandwich-ecrans A4). Code de sortie 0 = vert.
Python SYSTEME (C:\\Python312 : fontTools, absent du Python de PlatformIO). Temoins sur une copie temporaire des sources du
catalogue (test_atelier_ecrans_catalogue.copie_sources), jamais sur le depot ; build simule (aucun pio regarde)."""
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()

import io
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

from fontTools.ttLib import TTFont

import atelier_ecrans_catalogue as cat
import atelier_ecrans_description as aed
import genere_police_menu as gpm
import test_atelier_ecrans_catalogue as tac

RACINE = Path(__file__).resolve().parents[3]
ECHECS = []


def verifie(obtenu, attendu, libelle):
    ok = obtenu == attendu
    print(("OK   " if ok else "KO   ") + libelle + ("" if ok else f"  (obtenu {obtenu!r}, attendu {attendu!r})"))
    if not ok:
        ECHECS.append(libelle)


def copie():
    d = Path(tempfile.mkdtemp(prefix="banc_police_menu_"))
    tac.copie_sources(d)
    for rel in [gpm.SOURCE] + [p.relative_to(RACINE).as_posix() for p in RACINE.glob(f"{aed.DOSSIER}/*/ecran.json")]:
        (d / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(RACINE / rel, d / rel)
    for c in gpm.CIBLES:                         # le temoin part sans police (le depot l'a apres --ecrire)
        (d / c).unlink(missing_ok=True)
    return d


def codes(octets):
    return set(TTFont(io.BytesIO(octets)).getBestCmap())


def ecrit_partout(d, octets):
    for c in gpm.CIBLES:
        (d / c).write_bytes(octets)


def test(d):
    verifie(gpm.main(["--verifier"], d), 1, "temoin : police absente -> --verifier rend 1")
    ranges = {0xE000 + (int(c, 16) & 0xFFF) for c in gpm.GLYPHES}
    verifie((len(gpm.GLYPHES), gpm.range_("F058C"), gpm.range_("F0709")), (10, 0xE58C, 0xE709), "10 glyphes ; F058C -> U+E58C (decision 2)")
    o = gpm.fabrique(d)
    f = TTFont(io.BytesIO(o))
    verifie((codes(o), sorted((t.platformID, t.platEncID, t.format) for t in f["cmap"].tables), len(f.getGlyphOrder())),
            (ranges, [(0, 3, 4), (3, 1, 4)], 11), "police : exactement les 10 codes ranges, cmap format 4 comme mdi-eprouvette, 10 glyphes + .notdef")
    verifie(gpm.fabrique(d) == o, True, "police : memes octets a chaque fabrication (horodatage garde)")

    avant = {c: (d / c).exists() for c in gpm.CIBLES + (cat.CATALOGUE,)}
    try:
        gpm.ecrit(d, lambda: ["scons"])
        refus = None
    except RuntimeError as e:
        refus = str(e)
    verifie((refus is not None and "build" in refus, {c: (d / c).exists() for c in avant}), (True, avant),
            "--ecrire pendant un build : refus, rien d'ecrit")
    verifie((gpm.main(["--ecrire"], d, lambda: None), {c: (d / c).exists() for c in avant}), (1, avant),
            "--ecrire si la detection des builds echoue (None) : refus, rien d'ecrit")

    ecrits = gpm.ecrit(d, lambda: [])
    polices = {p["nom"]: p for p in cat.charge(d)["polices"]}
    verifie((sorted(ecrits), all((d / c).read_bytes() == o for c in gpm.CIBLES)), (sorted(gpm.CIBLES + (cat.CATALOGUE,)), True),
            "--ecrire : les deux polices (memes octets) et le catalogue")
    verifie({k: polices.get("mdi-menu", {}).get(k) for k in ("source", "fichier", "taille_libre", "ecriture")},
            {"source": "sd", "fichier": "mdi-menu.ttf", "taille_libre": True, "ecriture": "A:sd/polices/mdi-menu.ttf-<taille>"},
            "catalogue regenere : entree mdi-menu")
    verifie(cat._ecrit(cat.genere(d)) == (d / cat.CATALOGUE).read_text(encoding="utf-8"), True, "catalogue au format de --generer")
    verifie(gpm.main(["--verifier"], d), 0, "--verifier apres --ecrire : 0")
    verifie(len(list((Path(os.environ["OUTILS_TASMOTA_DOSSIER"]) / "fichiers_berry" / "sauvegardes").glob("*-police-menu"))), 1,
            "sauvegarde de la Transaction dans le dossier de donnees du banc (jamais celui des outils)")

    f = TTFont(io.BytesIO(o))                     # temoin : copie privee d'un glyphe (U+E000 -> goutte)
    for t in f["cmap"].tables:
        t.cmap[0xE000] = t.cmap[0xE58C]
    b = io.BytesIO(); f.save(b)
    ecrit_partout(d, b.getvalue())
    verifie(gpm.main(["--verifier"], d), 1, "temoin : un code en trop dans la police -> 1")
    ecrit_partout(d, o)
    (d / gpm.CIBLES[1]).write_bytes(o + b"\0")
    verifie(gpm.main(["--verifier"], d), 1, "temoin : les deux polices different -> 1")
    ecrit_partout(d, o)
    for c in gpm.CIBLES:
        (d / c).write_bytes(b"")
    verifie(gpm.main(["--verifier"], d), 1, "temoin : polices vides (illisibles) -> 1, sans exception")
    ecrit_partout(d, o)

    desc = d / aed.DOSSIER / "temoin" / "ecran.json"
    desc.parent.mkdir(parents=True, exist_ok=True)
    for icone, attendu, libelle in (("F0001", 1, "temoin : icone d'un ecran.json en mode menu hors GLYPHES -> 1"),
                                    ("F058C", 0, "icone de GLYPHES -> 0")):
        desc.write_text(json.dumps({"navigation": {"mode": "menu"}, "pages": [{"n": 1, "icone": icone}]}), encoding="utf-8")
        verifie(gpm.main(["--verifier"], d), attendu, libelle)
    desc.write_text(json.dumps({"pages": [{"n": 1, "icone": "F0001"}]}), encoding="utf-8")
    verifie(gpm.main(["--verifier"], d), 0, "description sans mode menu : icone non controlee")
    # symbole saisi a la main (cave : p0b39 « Redemarrer » en U+E709), quel que soit le mode de navigation
    for texte, police, attendu, libelle in (
            ("", "A:sd/polices/mdi-menu.ttf-44", 1, "temoin : objet en police mdi-menu dont le symbole n'est pas dans GLYPHES -> 1"),
            ("", "A:sd/polices/mdi-menu.ttf-44", 0, "objet en police mdi-menu, symbole de GLYPHES (F0709 -> U+E709) -> 0"),
            ("", "A:sd/polices/mdi-eprouvette.ttf-44", 0, "symbole hors GLYPHES dans une autre police : non controle")):
        desc.write_text(json.dumps({"objets": [{"id": 39, "page": 0, "type": "label",
                                                "attributs": {"text": texte, "text_font": police}}]}), encoding="utf-8")
        verifie(gpm.main(["--verifier"], d), attendu, libelle)
    for objets, libelle in (([{"id": 39, "page": 0, "attributs": {"text": None, "text_font": "A:sd/polices/mdi-menu.ttf-44"}}],
                             "objet en police mdi-menu sans texte (null) -> 0, pas de faux ecart « None »"),
                            (5, "objets qui n'est pas une liste -> 0, sans exception")):
        desc.write_text(json.dumps({"objets": objets}), encoding="utf-8")
        try:
            verifie(gpm.main(["--verifier"], d), 0, libelle)
        except Exception as e:      # noqa: BLE001 - une exception compte rouge
            verifie(type(e).__name__, None, libelle)
    desc.write_text("[1, 2]", encoding="utf-8")
    verifie(gpm.main(["--verifier"], d), 1, "temoin : ecran.json dont la racine n'est pas un objet -> 1, sans exception")


def main():
    d = copie()
    os.environ["OUTILS_TASMOTA_DOSSIER"] = str(d / "_donnees")   # sauvegardes de la Transaction : dans la copie
    try:
        test(d)
    finally:
        shutil.rmtree(d, ignore_errors=True)     # la copie porte des _persist.json
    print(f"{len(ECHECS)} echec(s) : " + ("VERT" if not ECHECS else "ROUGE : " + ", ".join(ECHECS)))
    return 1 if ECHECS else 0


if __name__ == "__main__":
    sys.exit(main())
