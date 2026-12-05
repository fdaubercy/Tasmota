"""Banc de la barre de navigation construite d'apres les pages (atelier_ecrans_navigation.py, plan atelier-ecrans A17).

UTILISATION (Python de PlatformIO ; quelques secondes)
    "$USERPROFILE/.platformio/penv/Scripts/python.exe" outils_docs/scripts_python/outils_pc/test_atelier_ecrans_navigation.py
Verifie : un bouton par page n >= 1 du menu (ordre des pages, `menu: false` exclu, id 200 + n, texte = titre, largeur
d'apres le titre et la police, ecart), validateur (forme, ids reserves, debordement, `menu` booleen), deux generateurs
(action p<n> et couleurs `actif` de la page de depart dans le pages.jsonl ; touchers et ACTIFS dans l'interface LVGL),
description sans `navigation` inchangee. Code de sortie 0 = vert.
"""
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import copy
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import atelier_ecrans_catalogue as cat          # noqa: E402
import atelier_ecrans_description as aed        # noqa: E402
import atelier_ecrans_haspmota as ah            # noqa: E402
import atelier_ecrans_lvgl as al                # noqa: E402
import atelier_ecrans_navigation as nav         # noqa: E402

RACINE = Path(__file__).resolve().parents[3]
ECHECS = []
POLICE = "A:sd/polices/RobotoCondensed-Regular.ttf-20"
BASE = {"version": 1, "ecran": "ST7262_1024x600", "orientation": 0, "modele": [],
        "pages": [{"n": 0, "titre": "Commun"}, {"n": 1, "titre": "Débits"}, {"n": 2, "titre": "Courbes"},
                  {"n": 3, "titre": "Réglages"}, {"n": 4, "titre": "Confirmation", "menu": False}],
        "objets": [{"id": 1, "page": 1, "type": "label", "x": 0, "y": 0, "l": 100, "h": 30, "attributs": {"text": "a"}}],
        "navigation": {"x": 24, "y": 540, "h": 46, "ecart": 12,
                       "attributs": {"radius": 23, "border_width": 0, "text_font": POLICE, "bg_color": "#1F2B38", "text_color": "#E8EDF2"},
                       "actif": {"bg_color": "#3FA7FF", "text_color": "#06121F"}}}
# Mode menu (plan menu-sandwich-ecrans A2) : police d'icones a taille libre du catalogue (mdi-menu y arrive en A4)
ICONE = "A:sd/polices/mdi-eprouvette.ttf-44"
NAV_MENU = {"mode": "menu", "bouton": {"x": 16, "y": 8, "l": 64, "h": 48},
            "panneau": {"x": 16, "y": 64, "attributs": {"radius": 20, "border_width": 2, "border_color": "#2B3948", "bg_color": "#17202B"}},
            "tuile": {"l": 190, "h": 140, "ecart": 16, "colonnes": 3}, "police_icone": ICONE,
            "attributs": {"radius": 16, "border_width": 0, "text_font": "A:sd/polices/RobotoCondensed-Regular.ttf-26",
                          "bg_color": "#1F2B38", "text_color": "#E8EDF2"},
            "actif": {"bg_color": "#3FA7FF", "text_color": "#06121F"}}
ICONES = ["F058C", "F012A", "F0493", "F05D1", "F061A", "F0432"]


def en_menu(desc):
    """Copie de `desc` en mode menu : NAV_MENU, une icone par page du menu, obj et btn sans toucher de la page 0 en adjustable
    false (sinon refuses par le validateur). Servie aussi aux bancs de l'ecriture et des routes web."""
    d = copy.deepcopy(desc)
    d["navigation"] = copy.deepcopy(NAV_MENU)
    for p, i in zip([p for p in d["pages"] if p["n"] >= 1 and p.get("menu") is not False], ICONES * 2):
        p["icone"] = i
    for o in d["objets"]:
        if o.get("page") == 0 and o.get("type") in ("obj", "btn") and "toucher" not in o:
            o.setdefault("attributs", {})["adjustable"] = False
    return d


MENU = copy.deepcopy(BASE)
MENU["pages"] += [{"n": 5, "titre": "Système"}, {"n": 6, "titre": "QR code"}, {"n": 7, "titre": "Équilibrage"}]
MENU["pages"][3]["court"] = "Régl."
MENU["objets"] += [{"id": 5, "page": 0, "type": "label", "x": 96, "y": 14, "l": 200, "h": 40, "attributs": {"text": "Titre"}},
                   {"id": 6, "page": 0, "type": "obj", "x": 312, "y": 30, "l": 12, "h": 12, "attributs": {}}]
MENU = en_menu(MENU)
DANS_MENU = (1, 2, 3, 5, 6, 7)


def verifie(obtenu, attendu, libelle):
    ok = obtenu == attendu
    print(("OK   " if ok else "KO   ") + libelle + ("" if ok else f"  (obtenu {obtenu!r}, attendu {attendu!r})"), flush=True)
    if not ok:
        ECHECS.append(libelle)


def mutant(f):
    d = copy.deepcopy(BASE)
    f(d)
    return d


def test_boutons():
    b = nav.boutons(BASE)
    verifie([(o["id"], o["page"], o["type"], o["attributs"]["text"], o["toucher"]) for o in b],
            [(201, 0, "btn", "Débits", {"page": 1}), (202, 0, "btn", "Courbes", {"page": 2}), (203, 0, "btn", "Réglages", {"page": 3})],
            "un bouton par page du menu, dans l'ordre des pages, page de confirmation exclue")
    verifie([(o["x"], o["y"], o["l"], o["h"]) for o in b], [(24, 540, 112, 46), (148, 540, 123, 46), (283, 540, 134, 46)],
            "largeur = titre x police x 0,55 + h (arrondi au plus proche), ecart de 12 px")
    verifie((b[0]["actif"], b[0]["attributs"]["bg_color"]), ({"bg_color": "#3FA7FF", "text_color": "#06121F"}, "#1F2B38"),
            "style et couleurs actif recopies")
    sans = mutant(lambda d: d.pop("navigation"))
    verifie(nav.deroule(sans), sans, "sans navigation : description inchangee")
    d = nav.deroule(BASE)
    verifie(("navigation" in BASE, len(d["objets"]), BASE["objets"] == mutant(lambda x: None)["objets"]), (True, 4, True),
            "deroule : copie, la description d'origine n'est pas touchee")
    p = mutant(lambda d: d["pages"][2].pop("titre"))
    verifie(nav.boutons(p)[1]["attributs"]["text"], "Page 2", "page sans titre : « Page n »")
    verifie((nav.taille(24), nav.taille("montserrat-28"), nav.taille(POLICE), nav.taille(None)), (24, 28, 20, 14),
            "taille : entier, nom-taille, ttf-taille, 14 par defaut")


MUTANTS = [
    ("navigation sans h", lambda d: d["navigation"].pop("h"), "navigation"),
    ("navigation : ecart negatif", lambda d: d["navigation"].update(ecart=-1), "navigation"),
    ("navigation : attribut inconnu d'un bouton", lambda d: d["navigation"]["attributs"].update(zorglub=1), "zorglub"),
    ("navigation : couleur actif mal formee", lambda d: d["navigation"]["actif"].update(bg_color="bleu"), "actif"),
    ("navigation : barre trop large", lambda d: d["navigation"].update(x=800), "barre de navigation"),
    ("navigation : barre sous l'ecran", lambda d: d["navigation"].update(y=580), "barre de navigation"),
    ("navigation : id reserve pris par un objet", lambda d: d["objets"].append(
        {"id": 202, "page": 0, "type": "label", "x": 0, "y": 0, "l": 9, "h": 9, "attributs": {}}), "réservé"),
    ("page : menu non booleen", lambda d: d["pages"][4].update(menu=0), "menu"),
    ("navigation : page 55 hors des ids reserves", lambda d: d["pages"].append({"n": 55, "titre": "x"}), "55"),
    ("navigation : aucune page dans le menu", lambda d: [p.update(menu=False) for p in d["pages"]], "aucune page"),
]


def test_validateur(c):
    verifie(aed.valide(BASE, c), [], "description avec barre de navigation valide")
    for nom, f, fragment in MUTANTS:
        msgs = aed.valide(mutant(f), c)
        verifie(any(fragment in m for m in msgs), True, f"mutant refuse : {nom} ({msgs[:2]})")


def test_generateurs():
    lignes = [json.loads(x) for x in ah.genere(BASE).splitlines() if x.strip()]
    b = [x for x in lignes if x.get("page") == 0 and x.get("id", 0) > 200]
    verifie([(x["id"], x["action"], x["text"], x["bg_color"]) for x in b],
            [(201, "p1", "Débits", "#3FA7FF"), (202, "p2", "Courbes", "#1F2B38"), (203, "p3", "Réglages", "#1F2B38")],
            "pages.jsonl : boutons de la barre, page de depart en couleurs actif")
    s = al.genere(BASE)
    verifie(all(f"def ecranLvgl_p0b20{i}()" in s for i in (1, 2, 3)) and '["p0b201", 1, {' in s, True,
            "ecranLvgl.be : un toucher par bouton, couleurs actif dans ACTIFS")


def test_menu(c):
    m = {o["id"]: o for o in nav.menu(MENU, c)}
    verifie(sorted(m), sorted([200 + n + k for n in DANS_MENU for k in (0, 10, 20)] + list(range(230, 237))),
            "menu : tuile 200 + n, symbole 210 + n, nom 220 + n par page du menu, puis 230 a 236")
    g = lambda i: (m[i]["x"], m[i]["y"], m[i]["l"], m[i]["h"])      # noqa: E731
    verifie([g(231), g(201), g(203), g(205), g(230), g(233)],
            [(16, 64, 634, 336), (28, 76, 190, 140), (440, 76, 190, 140), (28, 232, 190, 140), (0, 0, 1024, 600), (16, 8, 64, 48)],
            "menu : geometrie de reference (panneau 634 x 336, tuiles au pas de 206 et 156, voile plein ecran, sandwich = bouton)")
    ordre = [o["id"] for o in nav.deroule(MENU, c)["objets"] if o["page"] == 0]
    verifie(ordre, [230, 231] + [200 + n + k for n in DANS_MENU for k in (0, 10, 20)] + [232, 233, 234, 235, 236, 5, 6],
            "menu : voile, panneau, tuiles (symbole et nom), trait, sandwich et traits, PUIS les objets de l'utilisateur")
    verifie(sorted(i for i, o in m.items() if o["attributs"].get("hidden") is True), sorted(set(m) - {233, 234, 235, 236}),
            "menu : tout cache au demarrage sauf le sandwich et ses traits")
    s = m[211]["attributs"]
    verifie((s["text"], s["text_font"], s["click"]), ("", ICONE, False), "menu : symbole = glyphe range, police_icone, non cliquable")
    verifie((m[221]["attributs"]["text"], m[223]["attributs"]["text"], m[222]["attributs"]["click"]), ("Débits", "Régl.", False),
            "menu : nom = court, sinon titre ; non cliquable")
    verifie((m[201]["type"], m[201]["toucher"], m[201]["actif"]), ("btn", {"page": 1}, NAV_MENU["actif"]),
            "menu : tuile = bouton vers sa page, couleurs actif")
    # click false met l'objet en etat desactive mais le laisse cliquable : il avale le toucher (lv_obj_pos.c::lv_obj_hit_test ne
    # teste que clickable) ; adjustable false (lv_haspmota.be::set_adjustable -> set_clickable) le rend traversable
    verifie([i for i in (232, 234, 235, 236) if m[i]["attributs"].get("adjustable") is not False], [],
            "menu : trait de decompte et traits du sandwich traversables (adjustable false)")
    verifie((m[230]["type"], m[230]["attributs"].get("bg_opa"), m[231]["type"], "toucher" in m[230], "toucher" in m[233]),
            ("btn", 0, "obj", False, False), "menu : voile transparent, panneau obj ; touchers poses par ecranMenu (regles)")
    verifie((nav.glyphe("F058C"), nav.glyphe("f0709"), nav.estMenu(MENU), nav.estMenu(BASE)), ("", "", True, False),
            "glyphe : U+E000 + (code & 0xFFF) ; estMenu")
    t = {x["id"]: x for x in (json.loads(l) for l in ah.genere(MENU, c).splitlines() if l.strip())
         if x.get("page") == 0 and x.get("id", 0) > 200}
    verifie((t[201]["action"], t[201]["bg_color"], t[205]["action"], t[205]["bg_color"], t[230]["hidden"]),
            ("p1", "#3FA7FF", "p5", "#1F2B38", True), "pages.jsonl : action p<n>, tuile de la page de depart en couleurs actif, voile cache")
    try:
        al.genere(MENU, c)
        verifie("genere", "refus", "ecranLvgl.be : mode menu refuse")
    except ValueError as e:
        verifie(str(e), al.REFUS_MENU, "ecranLvgl.be : mode menu refuse, message clair")


MUTANTS_MENU = [
    ("menu : page sans icone", lambda d: d["pages"][2].pop("icone"), "icone"),
    ("menu : icone hors de F0000 a F0FFF", lambda d: d["pages"][2].update(icone="F158C"), "icone"),
    ("menu : icone non hexadecimale", lambda d: d["pages"][2].update(icone="zz"), "icone"),
    ("menu : page 10", lambda d: d["pages"].append({"n": 10, "titre": "x", "icone": "F058C"}), "1 à 9"),
    ("menu : mode inconnu", lambda d: d["navigation"].update(mode="liste"), "mode"),
    ("menu : tuile absente", lambda d: d["navigation"].pop("tuile"), "tuile"),
    ("menu : zero colonne", lambda d: d["navigation"]["tuile"].update(colonnes=0), "tuile"),
    ("menu : police_icone inconnue", lambda d: d["navigation"].update(police_icone="A:sd/polices/zorglub.ttf-44"), "police_icone"),
    ("menu : panneau hors de l'ecran", lambda d: d["navigation"]["panneau"].update(x=500), "panneau"),
    ("menu : obj decoratif cliquable", lambda d: d["objets"].append(
        {"id": 8, "page": 0, "type": "obj", "x": 0, "y": 0, "l": 9, "h": 9, "attributs": {}}), "adjustable"),
    ("menu : obj decoratif en click false seul (desactive, avale le toucher)", lambda d: d["objets"].append(
        {"id": 8, "page": 0, "type": "obj", "x": 0, "y": 0, "l": 9, "h": 9, "attributs": {"click": False}}), "adjustable"),
    ("menu : btn sans toucher cliquable", lambda d: d["objets"].append(
        {"id": 8, "page": 0, "type": "btn", "x": 0, "y": 0, "l": 9, "h": 9, "attributs": {"text": ""}}), "adjustable"),
    ("menu : id reserve pris par un objet", lambda d: d["objets"].append(
        {"id": 232, "page": 0, "type": "label", "x": 0, "y": 0, "l": 9, "h": 9, "attributs": {}}), "réservé"),
    # constats mineurs de la relecture d'A9 (plan menu-sandwich-ecrans) : objet saisi a la main dessine par-dessus les tuiles,
    # tuile trop basse pour son symbole et son nom (16 + 52 + 8 + 36 = 112 px avec les polices 44 et 26)
    ("menu : objet visible de la page 0 sur le panneau", lambda d: d["objets"].append(
        {"id": 8, "page": 0, "type": "label", "x": 600, "y": 380, "l": 100, "h": 40, "attributs": {"text": "x"}}), "chevauche"),
    ("menu : tuile trop basse pour le symbole et le nom", lambda d: d["navigation"]["tuile"].update(h=111), "112"),
]


def test_validateur_menu(c):
    verifie(aed.valide(MENU, c), [], "description en mode menu valide")
    d = copy.deepcopy(MENU)
    d["navigation"]["tuile"]["h"] = 112
    d["objets"].append({"id": 8, "page": 0, "type": "label", "x": 600, "y": 380, "l": 100, "h": 40, "attributs": {"text": "x", "hidden": True}})
    d["objets"].append({"id": 9, "page": 0, "type": "label", "x": 651, "y": 64, "l": 100, "h": 40, "attributs": {"text": "x"}})
    verifie(aed.valide(d, c), [], "menu : tuile de 112 px, objet cache sur le panneau (Redemarrer de la cave), objet visible juste a droite")
    for nom, f, fragment in MUTANTS_MENU:
        d = copy.deepcopy(MENU)
        f(d)
        msgs = aed.valide(d, c)
        verifie(any(fragment in m for m in msgs), True, f"mutant refuse : {nom} ({msgs[:2]})")


def test_echelle(c):
    import atelier_ecrans_ecran as aee
    cible = next(k for k, e in c["ecrans"].items() if (e["largeur"], e["hauteur"]) == (480, 320))
    d = mutant(lambda d: d["objets"].append({"id": 9, "page": 1, "type": "qrcode", "x": 0, "y": 0, "l": 120, "h": 120,
                                             "attributs": {"qr_text": "x"}}))
    e, _ = aee.met_a_echelle(d, cible, c)
    q = [o for o in e["objets"] if o["type"] == "qrcode"][0]
    verifie((e["navigation"]["x"], e["navigation"]["y"], e["navigation"]["h"], e["navigation"]["ecart"], q["l"] == q["h"]),
            (11, 288, 25, 6, True), f"changement d'ecran ({cible}) : barre mise a l'echelle, QR code reste carre")
    e, _ = aee.met_a_echelle(MENU, cible, c)
    n = e["navigation"]
    verifie((n["bouton"], n["panneau"]["x"], n["tuile"]["l"], n["tuile"]["colonnes"], "x" in n),
            ({"x": 8, "y": 4, "l": 30, "h": 26}, 8, 89, 3, False),
            f"changement d'ecran ({cible}) en mode menu : bouton, panneau, tuiles mis a l'echelle, colonnes gardees, pas de cle de barre")


def main():
    c = cat.charge(RACINE)
    for t in (test_boutons, lambda: test_validateur(c), test_generateurs, lambda: test_echelle(c), lambda: test_menu(c),
              lambda: test_validateur_menu(c)):
        try:
            t()
        except Exception as e:      # noqa: BLE001 - un test qui leve compte rouge, les suivants tournent
            verifie(f"{type(e).__name__} : {e}", None, getattr(t, "__name__", "test"))
    print(f"\n{len(ECHECS)} echec(s) : " + ("VERT" if not ECHECS else "ROUGE"))
    return 1 if ECHECS else 0


if __name__ == "__main__":
    sys.exit(main())
