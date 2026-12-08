"""Police des symboles des tuiles du menu sandwich des ecrans 7B (plan menu-sandwich-ecrans A4, decisions 2 et 3).

Sous-ensemble de la police Material Design Icons du depot (`SOURCE`, Pictogrammers, Apache 2.0) reduit aux glyphes de
`GLYPHES` ; le glyphe de code MDI `c` (F0000 a F0FFF) est range en U+E000 + (c & 0xFFF), comme mdi-eprouvette.ttf (cmap
format 4, plateformes (0,3) et (3,1)). Memes octets dans les deux dossiers de cartes (`CIBLES`) : la police part sur le FS
et `ecranFonctions.rangePolices` la range sous /sd/polices/ au demarrage ; HASPmota l'appelle "A:sd/polices/mdi-menu.ttf-<n>".
Les `icone` des ecran.json en mode menu (atelier des ecrans) et le `text` des objets en police mdi-menu (symbole saisi a la
main, ex. p0b39 de la cave) doivent etre dans `GLYPHES` : ajouter une icone = l'ajouter ici, puis --ecrire.

Usage (Python SYSTEME, fontTools : C:\\Python312\\python.exe ; le Python de PlatformIO ne l'a pas) :
  python genere_police_menu.py --ecrire     les deux polices et le catalogue de l'atelier (refus pendant un build)
  python genere_police_menu.py --verifier   code 1 si une police manque, si elles different, si leurs codes ne sont pas
                                            exactement ceux de GLYPHES, ou si une icone ou un symbole en police mdi-menu
                                            d'un ecran.json n'y est pas
"""
import io
import json
import sys
from pathlib import Path

import fichiers_berry_sauvegarde as fbs

RACINE = Path(__file__).resolve().parents[3]
SOURCE = "lib/libesp32_lvgl/LVGL_assets/fonts/Symbols/materialdesignicons-webfont.ttf"
CIBLES = ("data/bureau/tasmota32s3-ecran-debits-pac/mdi-menu.ttf", "data/cave/tasmota32s3-ecran/mdi-menu.ttf")
DESCRIPTIONS = "outils_docs/atelier_ecrans/cartes/*/ecran.json"      # atelier_ecrans_description.DOSSIER
GLYPHES = {"F058C": "water", "F012A": "chart-line", "F0493": "cog", "F05D1": "scale-balance", "F061A": "chip",
           "F0432": "qrcode", "F02DC": "home", "F0127": "chart-areaspline", "F058F": "water-pump", "F0709": "restart",
           "F050F": "thermometer", "F012C": "check"}


def range_(code):
    """Point de code du glyphe MDI `code` ("F058C") dans la police du menu."""
    return 0xE000 + (int(code, 16) & 0xFFF)


def fabrique(racine=RACINE):
    """Octets de la police : glyphes de GLYPHES pris dans SOURCE, ranges par range_ ; horodatage de la source garde."""
    from fontTools import subset
    from fontTools.ttLib import TTFont
    from fontTools.ttLib.tables._c_m_a_p import cmap_format_4
    f = TTFont(Path(racine) / SOURCE, recalcTimestamp=False)
    noms, codes = f.getBestCmap() or {}, [int(c, 16) for c in GLYPHES]
    manque = [f"{c:X}" for c in codes if c not in noms]
    if manque:
        raise ValueError(f"glyphes absents de {SOURCE} : {', '.join(manque)}")
    o = subset.Options()
    o.layout_features, o.name_IDs, o.name_languages, o.notdef_outline = [], ["*"], ["*"], True
    s = subset.Subsetter(o)
    s.populate(unicodes=codes)
    s.subset(f)
    table = {0xE000 + (c & 0xFFF): noms[c] for c in codes}
    tables = []
    for plateforme, encodage in ((0, 3), (3, 1)):
        t = cmap_format_4(4)
        t.platformID, t.platEncID, t.language, t.cmap = plateforme, encodage, 0, dict(table)
        tables.append(t)
    f["cmap"].tables = tables
    b = io.BytesIO()
    f.save(b)
    return b.getvalue()


def ecrit(racine, builds_en_cours):
    """Ecrit les deux polices puis regenere le catalogue, en une Transaction ; RuntimeError pendant un build."""
    import atelier_ecrans_catalogue as cat
    import atelier_ecrans_ecriture as aee
    aee.refuse_build(builds_en_cours)
    octets = fabrique(racine)
    with fbs.Transaction(racine, "police-menu") as tr:
        for c in CIBLES:                         # d'abord les polices : cat.genere lit data/*/*/*.ttf
            tr.ecrit(c, octets)
        tr.ecrit(cat.CATALOGUE, cat._ecrit(cat.genere(racine)).encode("utf-8"))
    return list(CIBLES) + [cat.CATALOGUE]


def verifie(racine=RACINE):
    """Ecarts (liste vide = a jour) : voir l'usage en tete du module."""
    from fontTools.ttLib import TTFont
    racine, ecarts = Path(racine), []
    presentes = [c for c in CIBLES if (racine / c).is_file()]
    ecarts += [f"police absente : {c} (python genere_police_menu.py --ecrire)" for c in CIBLES if c not in presentes]
    if len(presentes) == len(CIBLES) and len({(racine / c).read_bytes() for c in CIBLES}) > 1:
        ecarts.append("les deux polices du menu different : " + ", ".join(CIBLES))
    if presentes:
        try:
            vus = set(TTFont(racine / presentes[0]).getBestCmap() or {})
        except Exception as e:                   # TTLibError, struct.error... : police corrompue ou vide
            return ecarts + [f"{presentes[0]} illisible : {type(e).__name__} {e}"]
        attendus = {range_(c) for c in GLYPHES}
        if vus != attendus:
            ecarts.append(f"{presentes[0]} : codes manquants {sorted(f'U+{c:04X}' for c in attendus - vus)}, "
                          f"en trop {sorted(f'U+{c:04X}' for c in vus - attendus)}")
    symboles = {range_(c) for c in GLYPHES}
    for p in sorted(racine.glob(DESCRIPTIONS)):
        try:
            d = json.loads(p.read_text(encoding="utf-8"))
        except (OSError, ValueError) as e:
            ecarts.append(f"{p.relative_to(racine).as_posix()} illisible : {e}")
            continue
        nav = d.get("navigation") if isinstance(d, dict) else None
        if not isinstance(d, dict):
            ecarts.append(f"{p.relative_to(racine).as_posix()} : objet JSON attendu")
        objets = d.get("objets") if isinstance(d, dict) else None
        for o in objets if isinstance(objets, list) else []:     # symbole saisi a la main, tout mode
            a = o.get("attributs") if isinstance(o, dict) else None
            if isinstance(a, dict) and "mdi-menu" in str(a.get("text_font", "")):
                texte = a.get("text") if isinstance(a.get("text"), str) else ""
                manque = sorted({f"U+{ord(ch):04X}" for ch in texte if ord(ch) not in symboles})
                if manque:
                    ecarts.append(f"{p.parent.name} objet {o.get('page')}/{o.get('id')} : {', '.join(manque)} absent(s) de "
                                  "la police du menu (GLYPHES de genere_police_menu.py)")
        if not (isinstance(nav, dict) and nav.get("mode") == "menu"):
            continue
        for page in d.get("pages") or []:
            i = page.get("icone") if isinstance(page, dict) else None
            if i is not None and str(i).upper() not in GLYPHES:
                ecarts.append(f"{p.parent.name} page {page.get('n')} : icone {i} absente de GLYPHES (genere_police_menu.py)")
    return ecarts


def _builds():
    import build_serie
    return build_serie.builds_en_cours_defaut()


def main(argv=None, racine=RACINE, builds_en_cours=_builds):
    argv = sys.argv[1:] if argv is None else argv
    try:
        if argv == ["--ecrire"]:
            print("ecrits : " + ", ".join(ecrit(racine, builds_en_cours)))
            return 0
        if argv == ["--verifier"]:
            ecarts = verifie(racine)
            print("\n".join(ecarts) if ecarts else "police du menu a jour")
            return 1 if ecarts else 0
    except ImportError as e:
        print(f"refus : {e} ; lancer avec le Python systeme (C:\\Python312\\python.exe), qui a fontTools")
        return 1
    except (RuntimeError, ValueError, OSError, fbs.AnnulationIncomplete) as e:
        print(f"refus : {type(e).__name__} : {e}")       # AnnulationIncomplete : dit quoi remettre a la main
        return 1
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
