"""Barre de navigation construite d'apres les pages (atelier des ecrans, plan atelier-ecrans A17).

Cle `navigation` a la racine de la description : {"x", "y", "h", "ecart", "attributs": {style des boutons}, "actif"?:
{couleurs du bouton de la page courante}}. Une page n >= 1 y figure, sauf `"menu": false`. Bouton de la page n : objet `btn`
de la page 0, id 200 + n (201 a 254, reserves), texte = titre de la page (sinon « Page n »), toucher {"page": n}, largeur =
arrondi(longueur du titre x taille de police x 0,55) + h, places de gauche a droite separes de `ecart`.
`deroule` est le POINT D'ENTREE UNIQUE du deroule (barre de navigation ET page Systeme, atelier_ecrans_systeme.deroule),
appele par le validateur, les deux generateurs et l'apercu de la page web ; la page de l'atelier refait le calcul de la barre
(atelier_ecrans_page_navigation.py::boutonsNav), compare par la sonde Chrome, et recoit du serveur les objets de la page Systeme.

Mode menu (`"mode": "menu"`, plan menu-sandwich-ecrans, conception docs/superpowers/specs/2026-12-02-menu-sandwich-design.md) :
{"mode", "bouton": {x, y, l, h}, "panneau": {x, y, "attributs"?}, "tuile": {l, h, ecart, colonnes}, "police_icone",
"attributs": {style des tuiles ; text_font et text_color = nom}, "actif"}. Une page du menu (1 a 9) porte "icone" (code MDI
F0000 a F0FFF) et "court"? (nom de la tuile). Objets de la page 0, tous caches sauf le sandwich : tuile btn 200 + n (toucher
{"page": n}), symbole 210 + n et nom 220 + n (labels non cliquables), voile 230 (btn plein ecran transparent), panneau 231,
trait de decompte 232, sandwich 233 et ses traits 234 a 236 (traits en adjustable false : traversables). Ecrits AVANT les objets de l'utilisateur (dessines dessous : une
carte pose ses propres objets dans le panneau) ; leurs touchers sont des regles posees par data/fs/ecranMenu.be.
"""
import copy
import math
import re

import atelier_ecrans_catalogue as cat
import atelier_ecrans_systeme as aes

ID_BASE = 200
ID_MAX = 254
CHAMPS = ("x", "y", "h", "ecart")
SYMBOLE, NOM, VOILE, PANNEAU, TRAIT, SANDWICH, TRAITS = 210, 220, 230, 231, 232, 233, (234, 235, 236)
MARGE = 12               # du bord du panneau aux tuiles ; place du trait de decompte : 2 x MARGE sous les tuiles


def pages_menu(desc):
    """Pages n >= 1 du menu (sans `"menu": false`), dans l'ordre de la description."""
    return [p for p in desc.get("pages", []) if isinstance(p.get("n"), int) and not isinstance(p.get("n"), bool)
            and p["n"] >= 1 and p.get("menu") is not False]


def estMenu(desc):
    n = desc.get("navigation")
    return isinstance(n, dict) and n.get("mode") == "menu"


def glyphe(code):
    """Caractere du glyphe MDI `code` (« F058C ») dans la police du menu : U+E000 + (code & 0xFFF), comme mdi-eprouvette."""
    return chr(0xE000 + (int(code, 16) & 0xFFF))


def panneau(nav, n):
    """(largeur, hauteur) du panneau pour n tuiles."""
    t = nav["tuile"]
    return t["colonnes"] * (t["l"] + t["ecart"]) + 16, math.ceil(n / t["colonnes"]) * (t["h"] + t["ecart"]) + 2 * MARGE


def menu(desc, catalogue=None):
    """Objets de la page 0 du mode menu (liste vide hors mode menu), dans l'ordre d'ecriture."""
    if not estMenu(desc):
        return []
    nav = desc["navigation"]
    e = (catalogue or cat.charge(aes.RACINE))["ecrans"][desc["ecran"]]
    L, H = (e["hauteur"], e["largeur"]) if desc.get("orientation", 0) in (90, 270) else (e["largeur"], e["hauteur"])
    b, p, t, a = nav["bouton"], nav["panneau"], nav["tuile"], nav.get("attributs") or {}
    pages = pages_menu(desc)
    W, Hp = panneau(nav, len(pages))
    cache = {"hidden": True}
    obj = lambda i, type_, x, y, l, h, attrs: {"id": i, "page": 0, "type": type_, "x": x, "y": y, "l": l, "h": h,  # noqa: E731
                                                 "attributs": attrs}
    res = [obj(VOILE, "btn", 0, 0, L, H, {"bg_opa": 0, "border_width": 0, "radius": 0, "shadow_width": 0, "text": "", **cache}),
           obj(PANNEAU, "obj", p["x"], p["y"], W, Hp, {**(p.get("attributs") or {}), **cache})]
    style = {k: v for k, v in a.items() if k not in ("text_font", "text_color")}
    hs, hn = hauteurs(nav)
    for i, pg in enumerate(pages):
        n = pg["n"]
        x = p["x"] + MARGE + (i % t["colonnes"]) * (t["l"] + t["ecart"])
        y = p["y"] + MARGE + (i // t["colonnes"]) * (t["h"] + t["ecart"])
        tuile = obj(ID_BASE + n, "btn", x, y, t["l"], t["h"], {**style, "text": "", **cache})
        tuile["toucher"] = {"page": n}
        if nav.get("actif"):
            tuile["actif"] = dict(nav["actif"])
        label = {"align": 1, "text_color": a.get("text_color", "#E8EDF2"), "click": False, **cache}
        res += [tuile,
                obj(SYMBOLE + n, "label", x, y + 16, t["l"], hs, {**label, "text": glyphe(pg["icone"]), "text_font": nav["police_icone"]}),
                obj(NOM + n, "label", x, y + 16 + hs + 8, t["l"], hn,
                    {**label, "text": pg.get("court") or pg.get("titre") or f"Page {n}",
                     **({"text_font": a["text_font"]} if "text_font" in a else {})})]
    # adjustable false : objet traversable (lv_haspmota.be::set_adjustable -> set_clickable) ; click false seul le laisse
    # cliquable mais desactive, il avalerait le toucher destine au sandwich ou au voile dessous
    trait = {"radius": 2, "border_width": 0, "click": False, "adjustable": False}
    res += [obj(TRAIT, "obj", p["x"] + MARGE, p["y"] + Hp - MARGE + 2, W - 2 * MARGE, 4,
                {**trait, "bg_color": (nav.get("actif") or {}).get("bg_color", "#3FA7FF"), **cache}),
            obj(SANDWICH, "btn", b["x"], b["y"], b["l"], b["h"],
                {"radius": 14, "border_width": 0, "text": "", "bg_color": a.get("bg_color", "#1F2B38")})]
    haut = b["y"] + (b["h"] - 24) // 2
    res += [obj(i, "obj", b["x"] + (b["l"] - 32) // 2, haut + 10 * k, 32, 4, {**trait, "bg_color": a.get("text_color", "#E8EDF2")})
            for k, i in enumerate(TRAITS)]
    return res


def hauteurs(nav):
    """(symbole, nom) : hauteurs posees par menu() dans une tuile, symbole en y + 16 puis nom 8 px dessous ; une tuile tient
    16 + symbole + 8 + nom px au moins (contrôle d'atelier_ecrans_description._menu)."""
    return taille(nav["police_icone"]) + 8, taille((nav.get("attributs") or {}).get("text_font")) + 10


def taille(v):
    """Taille d'une police text_font : entier = taille ; « <nom>-<taille> » ; 14 sinon (comme taillePolice de la page)."""
    if isinstance(v, int) and not isinstance(v, bool):
        return v
    m = re.search(r"-(\d+)$", str(v or ""))
    return int(m.group(1)) if m else 14


def largeur(titre, police, h):
    return int(len(titre) * taille(police) * 0.55 + 0.5) + h        # arrondi au plus proche, comme Math.floor(v + 0.5)


def boutons(desc):
    """Objets btn de la page 0 tires de `navigation` (liste vide sans barre)."""
    nav = desc.get("navigation")
    if not isinstance(nav, dict) or estMenu(desc):
        return []
    attrs = nav.get("attributs") or {}
    x, res = nav.get("x", 0), []
    for p in pages_menu(desc):
        n = p["n"]
        titre = p.get("titre") or f"Page {n}"
        l = largeur(titre, attrs.get("text_font"), nav.get("h", 0))
        o = {"id": ID_BASE + n, "page": 0, "type": "btn", "x": x, "y": nav.get("y", 0), "l": l, "h": nav.get("h", 0),
             "attributs": {**attrs, "text": titre}, "toucher": {"page": n}}
        if nav.get("actif"):
            o["actif"] = dict(nav["actif"])
        res.append(o)
        x += l + nav.get("ecart", 0)
    return res


def deroule(desc, catalogue=None):
    """Copie de la description, objets de la page Systeme puis boutons de la barre ajoutes aux objets (apres ceux de
    l'utilisateur ; en mode menu, objets du menu AVANT ceux de l'utilisateur), cles `modele` et `navigation` retirees ; rien
    a derouler : elle-meme. `catalogue` : taille de l'ecran (None : catalogue du depot)."""
    d = aes.deroule(desc, catalogue)             # avant la barre : sa zone s'arrete au haut de la barre
    if "navigation" not in d:
        return d
    d = copy.deepcopy(d) if d is desc else d
    d.pop("navigation")
    d["objets"] = menu(desc, catalogue) + d.get("objets", []) if estMenu(desc) else d.get("objets", []) + boutons(desc)
    return d
