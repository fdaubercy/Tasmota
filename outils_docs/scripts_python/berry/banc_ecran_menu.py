r"""Banc du menu sandwich des ecrans 7B (data/fs/ecranMenu.be ; plan tasks/plans/menu-sandwich-ecrans.md A5) : banc_ecran_menu.be,
couleurs du module comparees a `navigation.attributs` et `navigation.actif` des ecran.json de l'atelier, puis temoins (copies
modifiees du module, chacune doit rendre le banc rouge).

    python outils_docs/scripts_python/berry/banc_ecran_menu.py

Code de sortie 0 si tout est vert. Ne teste pas une vraie carte : ni HASPmota ni LVGL reels (objets simules), ni l'inactivite
mesuree par lv.disp().get_inactive_time() (pilotee par le banc).
"""
import os
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

RACINE = Path(__file__).resolve().parents[3]
BERRY = RACINE / ("lib/libesp32/berry/berry.exe" if os.name == "nt" else "lib/libesp32/berry/berry")
BANC = "outils_docs/scripts_python/berry/banc_ecran_menu.be"
MODULE = RACINE / "data/fs/ecranMenu.be"
DESCRIPTIONS = "outils_docs/atelier_ecrans/cartes/*/ecran.json"      # atelier_ecrans_description.DOSSIER
VERT = "BANC_ECRAN_MENU: OK"
# constante du module -> (cle de navigation, attribut)
COULEURS = {"FOND": ("attributs", "bg_color"), "TEXTE": ("attributs", "text_color"),
            "FOND_ACTIF": ("actif", "bg_color"), "TEXTE_ACTIF": ("actif", "text_color")}

MUTANTS = [
    ("delai ignore", "if (ina >= ecranMenu.DELAI)", "if (false)"),
    # tuile de la page courante (bug du 2026-11-29 sur la barre : la 6e ne passait pas en bleu)
    ("tuile active figee", 'var actif = page == int(e["tuiles"][id][1 ..])', 'var actif = id == "p0b201"'),
    ("surlignage limite aux 3 premieres tuiles", 'var actif = page == int(e["tuiles"][id][1 ..])',
     'var actif = int(e["tuiles"][id][1 ..]) <= 3 && page == int(e["tuiles"][id][1 ..])'),
    ("tuile qui ne ferme pas", "        ecranMenu.ferme()\n        import haspmota\n", "        import haspmota\n"),
    ("etat 2 qui montre les tuiles", 'ec(k, "hidden", etat != 1)', 'ec(k, "hidden", etat == 0)'),
    ("voile jamais montre", "for n: [ecranMenu.VOILE, ecranMenu.PANNEAU, ecranMenu.TRAIT]", "for n: [ecranMenu.PANNEAU, ecranMenu.TRAIT]"),
    ("ecriture a chaque seconde", "if (cache.contains(cle) && cache[cle] == val)    return    end", ""),
    ("trait fige", "e[\"largeur\"] * (ecranMenu.DELAI - ina) / ecranMenu.DELAI", "e[\"largeur\"]"),
    ("regle posee sur « down »", 'if (valeur != "up" ||', 'if (valeur != "down" ||'),
    ("action des tuiles gardee", '            o.action = ""', "            #"),
    ("cache garde au demarrage (objets neufs non ecrits)", '    e["cache"] = {}', "    #"),
    ("sandwich jamais actif", "ouvert ? ecranMenu.FOND_ACTIF : ecranMenu.FOND)", "ecranMenu.FOND)"),
    ("largeur du trait jamais relue apres le demarrage (0 avant la mise en page LVGL)",
     '        if (w != nil && w > 0)    e["largeur"] = w    end\n    end\n    if (ouvert && e["largeur"] != nil)', '    end\n    if (ouvert && e["largeur"] != nil)'),
    ("affiche qui decompte menu ferme", 'if (e["etat"] != 0)', "if (true)"),
    ("garde largeur absente retiree", 'elif (e["largeur"] != nil)', "else"),
    ("sandwich en etat 2 qui rouvre les tuiles", 'ecranMenu.montre(e["etat"] == 0 ? 1 : 0)', 'ecranMenu.montre(e["etat"] == 1 ? 0 : 1)'),
    ("etats en plus ignores",'ec(n, "hidden", vus.find(n) == nil)', 'ec(n, "hidden", true)'),
    ("menu non ferme au demarrage", '        ecranMenu.montre(0)\n        logFonctions.log("ECRAN_MENU: Menu pret', '        logFonctions.log("ECRAN_MENU: Menu pret'),
    ("trait qui grandit avec le temps", 'e["largeur"] * (ecranMenu.DELAI - ina) / ecranMenu.DELAI', 'e["largeur"] * ina / ecranMenu.DELAI'),
    ("trait pas remis a pleine largeur a l'ouverture", '    if (ouvert && e["largeur"] != nil)    ec(ecranMenu.TRAIT, "w", e["largeur"])    end\n', ""),
    ("objet absent non garde", "    if (o == nil)    return    end\n    o.(attr) = val", "    o.(attr) = val"),
    ("enPlus mal forme logue en debug", '"ECRAN_MENU_ERREUR: enPlus attendu', '"ECRAN_MENU: enPlus attendu'),
    ("exception de demarrage logguee en debug", '"ECRAN_MENU_ERREUR: Menu non demarre : " + str(err) + " " + str(msg) + " !", LOG_LEVEL_ERREUR)',
     '"ECRAN_MENU_ERREUR: Menu non demarre : " + str(err) + " " + str(msg) + " !", LOG_LEVEL_DEBUG)'),
    ("exception de demarrage : menu laisse actif", '        e["actif"] = false\n        logFonctions.log("ECRAN_MENU_ERREUR: Menu non demarre',
     '        logFonctions.log("ECRAN_MENU_ERREUR: Menu non demarre'),
    # constats mineurs de la relecture d'A9 (plan menu-sandwich-ecrans), corriges le 2026-12-05
    ("tuiles 1 a 6 seulement", "for n: 1 .. 9", "for n: 1 .. 6"),
    ("enPlus mal forme : menu rendu inactif", '        e["enPlus"] = {}\n    end\n',
     '        e["enPlus"] = {}\n        e["actif"] = false\n        return\n    end\n'),
    ("enPlus mal forme garde", '        e["enPlus"] = {}\n', ""),
    ("enPlus a cle texte accepte", 'type(k) != "int" || ', ""),
    ("montre(1) qui ne recolore pas", "    if (etat == 1)    ecranMenu.colore()    end", ""),
    ("affiche qui ne colore plus", "        ecranMenu.colore()\n    except", "    except"),
    ("exception d'affiche remontee", '        var texte = str(err) + " " + str(msg)\n', "        raise err, msg\n"),
    ("erreur d'affiche journalisee a chaque seconde", 'if (e["erreur"] != texte)', "if (true)"),
    ("map non verifiee (liste de listes acceptee)", 'var bon = classname(e["enPlus"]) == "map"', "var bon = true"),
    ("ferme sans garde du menu actif", '    if (!ecranMenu.etat()["actif"])    return    end     # voile montre', '    # voile montre'),
    ("voile pas garde apres une tuile", '    ecranMenu.ecris(ecranMenu.VOILE, "hidden", false)\n', ""),
    ("timers de garde empiles", '    tasmota.remove_timer("ecranMenuVoile")\n', ""),
    ("fin de garde qui cache le voile menu rouvert", 'if (e["actif"] && e["etat"] == 0)', "if (true)"),
    ("voile qui ne ferme plus", "        ecranMenu.ferme()\n    else", "    else"),
    ("toucher traite menu inactif", ' || !e["actif"])    return    end', ")    return    end"),
]


def lance_berry(dossier, module="-"):
    args = [str(BERRY), BANC, str(dossier), str(module)]
    try:
        r = subprocess.run(args, cwd=RACINE, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120,
                           stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        return "BLOQUE : berry.exe arrete apres 120 s"    # jamais le mot du vert : un mutant qui boucle compte rouge
    return r.stdout + r.stderr


def fautes_couleurs(texte, descriptions):
    """Ecarts entre les constantes de couleur du module et la navigation des descriptions ; [] = d'accord."""
    consts = dict(re.findall(r'^ecranMenu\.(FOND|TEXTE|FOND_ACTIF|TEXTE_ACTIF) = "(#[0-9A-Fa-f]{6})"', texte, re.M))
    fautes = [f"constante {c} absente" for c in COULEURS if c not in consts]
    for nom, d in descriptions:
        nav = d.get("navigation") if isinstance(d, dict) else None
        if not isinstance(nav, dict):
            continue                                  # carte sans navigation (cave avant A8) : rien a comparer
        for c, (bloc, attr) in COULEURS.items():
            v = (nav.get(bloc) or {}).get(attr)
            if c in consts and str(v).upper() != consts[c].upper():
                fautes.append(f"{nom} : navigation.{bloc}.{attr} = {v}, ecranMenu.{c} = {consts[c]}")
    return fautes


def controle_couleurs():
    texte = MODULE.read_text(encoding="utf-8")
    descriptions = [(p.parent.name, json.loads(p.read_text(encoding="utf-8"))) for p in sorted(RACINE.glob(DESCRIPTIONS))]
    avec = [n for n, d in descriptions if isinstance(d.get("navigation"), dict)]
    fautes = fautes_couleurs(texte, descriptions)
    print(f"--- Couleurs du module = navigation des ecran.json ({', '.join(avec) or 'aucune'}) : {fautes or 'd accord'}")
    ok = not fautes and len(avec) >= 1
    rouge = bool(fautes_couleurs(texte.replace('ecranMenu.FOND_ACTIF = "#3FA7FF"', 'ecranMenu.FOND_ACTIF = "#3FA7FE"'), descriptions))
    print(f"  {'OK   ' if rouge else 'ECHEC'} couleurs : constante modifiee -> ecart vu")
    return ok and rouge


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
        print("BANC_ECRAN_MENU (enveloppe): ROUGE")
        return 1
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        (tmp / "banc").mkdir()
        sortie = lance_berry(tmp / "banc")
        print("\n".join(l for l in sortie.splitlines() if not l.startswith("  OK")))
        print(f"  ({sum(l.startswith('  OK') for l in sortie.splitlines())} verifications OK)")
        ok = VERT in sortie
        ok = controle_couleurs() and ok
        print("--- Temoins (chaque mutant doit etre rouge)")
        ok = temoins(tmp, MODULE.read_text(encoding="utf-8").replace("\r\n", "\n")) and ok
    print("BANC_ECRAN_MENU (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
