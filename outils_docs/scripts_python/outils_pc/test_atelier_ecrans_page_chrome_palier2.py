"""Sondes Chrome des objets du palier 2 (A14), de la barre de navigation (A17) et de la page Systeme (A19) de l'atelier des ecrans.

Pas un banc a lancer seul : appelees par test_atelier_ecrans_page_chrome.py::main (meme Chrome, meme copie du depot),
qui leur passe son `verifie` et son `instantane`. Module separe pour garder la sonde sous 500 lignes.
"""
import json
import struct
import zlib

from test_build_page_chrome import attend      # noqa: E402

PAGES_JSONL = "var c = (E.fichiers.filter(function(f){return f.nom==='pages.jsonl'})[0]||{}).contenu || ''; "


def png_1x1():
    """Un vrai PNG 1 x 1 (le navigateur le decode : naturalWidth = 1)."""
    def bloc(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0))
            + bloc(b"IDAT", zlib.compress(b"\x00\xff\x00\x00")) + bloc(b"IEND", b""))


def erreurs_console(cdp):
    return [e for e in cdp.erreurs() if "carte-inconnue" not in e and "temoin_sonde" not in e]


def sonde_palier2(cdp, banc, verifie, instantane):
    """Objets du palier 2 (A14) : palette, dessin approche (PNG de la carte, QR code par qr-code-styling), editeur
    d'options, image choisie dans la liste, QR code carre, description valide, rien d'ecrit."""
    js = cdp.js
    (banc.racine / "data/bureau/tasmota32s3-ecran-debits-pac/pompe.png").write_bytes(png_1x1())
    avant = instantane(banc.racine)
    js("chargeImages(); E.page = 1; E.sel = null; dessineTout()")
    attend(cdp, "P2.images.length === 1", 10)
    verifie(js("document.querySelectorAll('#palette > div').length"), 12, "palette : 7 types du palier 1 + 5 du palier 2")
    js("['img','dropdown','switch','roller','qrcode'].forEach(function(t, i){ ajouteObjet(t, 16 + 150 * i, 300); })")
    verifie(js("['img','dropdown','switch','roller','qrcode'].map(function(t){ return document.querySelectorAll('#ecranCarte .t-' + t).length; }).join()"),
            "1,1,1,1,1", "palier 2 : un objet de chaque type dessine")
    verifie((js("!!document.querySelector('#ecranCarte .t-qrcode svg')"), js("!!document.querySelector('#ecranCarte .t-switch .bouton')"),
             js("document.querySelector('#ecranCarte .t-roller').children.length"),
             js("document.querySelector('#ecranCarte .t-dropdown').textContent")), (True, True, 3, "Option 1▾"),
            "dessin : QR code par qr-code-styling, bouton d'interrupteur, 3 lignes de roue, option choisie de la liste")
    js("var o = E.desc.objets.filter(function(x){ return x.type === 'img'; })[0]; E.sel = [o.page, o.id]; dessineTout()")
    opts = js("Array.from(document.querySelectorAll('#proprietes select[aria-label=Image] option')).map(function(x){ return x.value; }).join()")
    verifie(opts, "tasmota_logo,A:sd/images/PNG/pompe.png", "image : logo Tasmota ou PNG du dossier de la carte")
    js("var s = document.querySelector('#proprietes select[aria-label=Image]'); s.value = 'A:sd/images/PNG/pompe.png'; s.onchange()")
    verifie(attend(cdp, "var i = document.querySelector('#ecranCarte .t-img img'); i && i.complete && i.naturalWidth", 10), 1,
            "image : PNG de la carte affiche (GET /image)")
    js("var o = E.desc.objets.filter(function(x){ return x.type === 'dropdown'; })[0]; E.sel = [o.page, o.id]; dessineTout()")
    js("var t = document.querySelector('#proprietes textarea.lignes'); t.value = ' Auto\\n\\nMarche \\r\\nArret'; t.onchange()")
    verifie(js("E.desc.objets.filter(function(x){ return x.type === 'dropdown'; })[0].attributs.options"), "Auto\nMarche\nArret",
            "options : une par ligne, lignes vides et blancs retires")
    js("var o = E.desc.objets.filter(function(x){ return x.type === 'qrcode'; })[0]; modifie(function(){ var c = E.desc.objets.filter(function(x){ return x.type === 'qrcode'; })[0]; c.l = 200; borne(c); })")
    verifie(js("var o = E.desc.objets.filter(function(x){ return x.type === 'qrcode'; })[0]; [o.l, o.h].join()"), "200,200", "QR code : reste carre")
    gen = attend(cdp, PAGES_JSONL + "c.indexOf('\"qr_size\":200') >= 0 && c", 15)
    verifie((bool(gen), js("E.erreurs.join(' | ')")), (True, ""), "apercu : description valide, qr_size = l dans le pages.jsonl genere")
    verifie(instantane(banc.racine) == avant, True, "palier 2 : rien n'est ecrit")
    verifie(erreurs_console(cdp), [], "palier 2 : aucune erreur console")


def sonde_navigation(cdp, banc, verifie, instantane):
    """Barre de navigation (A17) : activee par le panneau de la page 0, boutons dessines aux places calculees par Python
    (atelier_ecrans_navigation.boutons), titre hors plan de base compte comme Python, une page sortie par sa case,
    nouvel objet de la page 0 hors des ids reserves."""
    import atelier_ecrans_navigation as nav
    js = cdp.js
    avant = instantane(banc.racine)
    js("E.page = 0; E.sel = null; dessineTout()")
    js("var c = document.querySelector('#proprietes input[aria-label=\"Barre de navigation construite\"]'); c.checked = true; c.onchange()")
    js("modifie(function(){ pageDesc(1).titre = 'Débits \\uD83D\\uDCA7'; })")      # goutte d'eau : 2 unites UTF-16, 1 caractere
    desc = json.loads(js("JSON.stringify(E.desc)"))
    attendu = [[o["id"], o["x"], o["y"], o["l"], o["h"], o["attributs"]["text"]] for o in nav.boutons(desc)]
    vu = json.loads(js("JSON.stringify(Array.from(document.querySelectorAll('#ecranCarte .o.nav')).map(function(d){ return ["
                       "+d.dataset.id, parseInt(d.style.left), parseInt(d.style.top), parseInt(d.style.width), parseInt(d.style.height), d.textContent]; }))"))
    verifie((len(attendu) > 0, vu), (True, attendu), "barre : boutons dessines aux places calculees par Python (titre avec emoji compris)")
    js("E.page = 2; E.sel = null; dessineTout()")
    js("var c = document.querySelector('#proprietes input[aria-label=\"Dans la barre de navigation\"]'); c.checked = false; c.onchange()")
    verifie((js("pageDesc(2).menu"), js("document.querySelectorAll('#ecranCarte .o.nav').length"), js("!!document.querySelector('#ecranCarte .o.nav[data-id=\"202\"]')")),
            (False, len(attendu) - 1, False), "page sortie de la barre : un bouton de moins")
    # temoin : un objet d'id 200 sur la page 0 ; sans la borne, le suivant serait 201 (id de la barre)
    i = js("E.desc.objets.push({id: 200, page: 0, type: 'label', x: 0, y: 0, l: 9, h: 9, attributs: {}}); "
           "E.page = 0; var i = nouvelId(0); E.desc.objets.pop(); i")
    verifie(isinstance(i, int) and i < 200, True, f"nouvel objet de la page 0 apres l'id 200 : {i}, hors de 201 a 254")
    gen = attend(cdp, PAGES_JSONL + "c.indexOf('\"id\":201') >= 0 && c", 15)
    verifie((bool(gen), js("E.erreurs.join(' | ')")), (True, ""), "apercu : barre dans le pages.jsonl genere, description valide")
    verifie(instantane(banc.racine) == avant, True, "barre : rien n'est ecrit")
    verifie(erreurs_console(cdp), [], "barre : aucune erreur console")


def sonde_menu(cdp, banc, verifie, instantane, env):
    """Menu sandwich (plan menu-sandwich-ecrans A3) : description du depot passee en mode menu dans la page ;
    objets du menu recus du serveur (/apercu, cle `menu`), aux places de Python, dessines SOUS les objets de la page 0, fermes
    par defaut (sandwich seul), ouverts par la case du panneau ; plus de bouton de barre ; ecranLvgl.be remplace par la
    remarque ; icone d'une page saisie dans son panneau ; rien d'ecrit ; aucune erreur console NOUVELLE pendant le scenario."""
    import shutil
    import atelier_ecrans_catalogue as cat
    import atelier_ecrans_description as aed
    import atelier_ecrans_lvgl as al
    import atelier_ecrans_navigation as nav
    import fichiers_berry_etat as fbe
    import test_atelier_ecrans_navigation as tan
    import test_atelier_ecrans_web as taw
    js = cdp.js
    # sonde_ecriture a change l'ecran de la copie (ILI9488 480 x 320) : ecran.json et dossier de la carte repris du depot
    for rel in [f"{aed.DOSSIER}/{env}/ecran.json"] + [f"{fbe.dossier_carte(env)}/{n}" for n in taw.DOSSIER_CARTE]:
        if (taw.DEPOT / rel).is_file():
            shutil.copy2(taw.DEPOT / rel, banc.racine / rel)
    cdp.appel("Page.navigate", url=f"http://127.0.0.1:{banc.port}/?env={env}")
    pret = attend(cdp, "typeof E !== 'undefined' && !!E.desc && E.desc.ecran === 'ST7262_1024x600' && !lecture()", 20)
    verifie(bool(pret), True, "menu : page rechargee sur l'ecran du depot (1024 x 600), editable")
    avant, nerr = instantane(banc.racine), len(cdp.erreurs())
    m = tan.en_menu(aed.charge(banc.racine, env))
    js("modifie(function(){ E.desc = %s; }); E.page = 1; E.sel = null; dessineTout()" % json.dumps(m))
    attendu = {o["id"]: [o["id"], o["x"], o["y"], o["l"], o["h"]] for o in nav.menu(m, cat.charge(banc.racine))}
    vus = "JSON.stringify(Array.from(document.querySelectorAll('#ecranCarte .o.menu')).map(function(d){ return [+d.dataset.id, " \
          "parseInt(d.style.left), parseInt(d.style.top), parseInt(d.style.width), parseInt(d.style.height)]; }))"
    pret = attend(cdp, "document.querySelectorAll('#ecranCarte .o.menu').length === 4", 20)
    verifie((bool(pret), json.loads(js(vus)), js("document.querySelectorAll('#ecranCarte .o.nav').length")),
            (True, [attendu[i] for i in (233, 234, 235, 236)], 0), "menu ferme : sandwich et ses traits seuls, aux places de Python ; aucun bouton de barre")
    js("E.page = 0; E.sel = null; dessineTout()")
    js("var c = document.querySelector('#proprietes input[aria-label=\"Menu ouvert dans l\\'aperçu\"]'); c.checked = true; c.onchange()")
    js("E.page = 1; E.sel = null; dessineTout()")
    verifie(json.loads(js(vus)), list(attendu.values()), "menu ouvert : tous les objets du menu, dans l'ordre et aux places de Python")
    verifie(js("var t = Array.from(document.querySelectorAll('#ecranCarte .o')), a = t.indexOf(document.querySelector('#ecranCarte .o.menu')), "
               "b = t.indexOf(document.querySelector('#ecranCarte .o.commun:not(.menu)')); a >= 0 && b >= 0 && a < b"),
            True, "menu dessine sous les objets de la page 0 (ordre d'empilement de la carte)")
    # 211 = F058C (aussi dans le catalogue du firmware), 212 = F012A (absent du catalogue : police du menu seule)
    glyphe = "document.querySelector('#ecranCarte .o.menu[data-id=\"%d\"]').textContent"
    verifie((js(glyphe % 211), js(glyphe % 212),
             js("getComputedStyle(document.querySelector('#ecranCarte .o.menu[data-id=\"230\"]')).backgroundColor"),
             js("getComputedStyle(document.querySelector('#ecranCarte .o.menu')).pointerEvents")),
            ("\U000f058c", "\U000f012a", "rgba(0, 0, 0, 0)", "none"),
            "menu : symboles affiches au code MDI (meme hors catalogue du firmware), voile transparent, objets non selectionnables")
    attend(cdp, "(E.remarques || []).length > 0", 15)
    verifie((al.REFUS_MENU in str(js("(document.getElementById('remarquesFichiers') || {}).textContent")),
             js("E.fichiers.map(function(f){ return f.nom; }).sort().join()"), js("E.erreurs.join(' | ')")),
            (True, "ecran.json,pages.jsonl", ""), "apercu en mode menu : ecranLvgl.be remplace par la remarque, description valide")
    js("var c = document.querySelector('#proprietes input[aria-label=\"Icône de la page (code MDI)\"]'); c.value = 'f0127'; c.onchange()")
    verifie(js("pageDesc(1).icone"), "F0127", "panneau de la page : icone saisie (code MDI mis en majuscules)")
    js("E.page = 0; E.sel = null; dessineTout()")          # page 0 : sans la classe commun, seule la regle .o.menu rend inerte
    verifie(js("var d = document.querySelector('#ecranCarte .o.menu[data-id=\"233\"]'); [d.classList.contains('commun'), getComputedStyle(d).pointerEvents]"),
            [False, "none"], "menu en page 0 : sandwich non selectionnable dans l'apercu")
    # changement d'ecran propose : le menu suit la description mise a l'echelle (page Systeme retiree, sinon refus de taille)
    js("modifie(function(){ E.desc.pages = E.desc.pages.filter(function(p){ return !p.modele; }); })")
    js("var s=document.getElementById('ecran'); s.value='ILI9488_480x320'; s.dispatchEvent(new Event('change'))")
    js("document.getElementById('proposeChangement').click()")
    pret = attend(cdp, "E.desc.ecran === 'ILI9488_480x320' && !!W.changement", 20)
    echelle = json.loads(js("JSON.stringify(E.desc)")) if pret else {}
    verifie((bool(pret), json.loads(js(vus))), (True, [[o["id"], o["x"], o["y"], o["l"], o["h"]] for o in nav.menu(echelle, cat.charge(banc.racine))]),
            "changement d'ecran propose en mode menu : menu redessine aux places de la description mise a l'echelle")
    js("oublieChangement(true)")
    attend(cdp, "E.desc.ecran === 'ST7262_1024x600' && !W.changement", 10)
    verifie(instantane(banc.racine) == avant, True, "menu : rien n'est ecrit")
    verifie(cdp.erreurs()[nerr:], [], "menu : aucune erreur console nouvelle pendant le scenario")


def sonde_systeme(cdp, banc, verifie, env):
    """Page Systeme construite (A19) : la page 4 de l'apercu montre les objets deroules par le serveur, aux places calculees
    par Python (atelier_ecrans_navigation.deroule), non selectionnables ; aucun sur les autres pages."""
    import atelier_ecrans_catalogue as cat
    import atelier_ecrans_description as aed
    import atelier_ecrans_navigation as nav
    js = cdp.js
    d = aed.charge(banc.racine, env)
    n = next(p["n"] for p in d["pages"] if p.get("modele") == "systeme")
    attendu = sorted([o["id"], o["x"], o["y"], o["l"], o["h"]] for o in nav.deroule(d, cat.charge(banc.racine))["objets"] if o["page"] == n)
    js(f"E.page = {n}; E.sel = null; dessineTout()")
    pret = attend(cdp, f"document.querySelectorAll('#ecranCarte .o.systeme').length === {len(attendu)}", 20)
    vu = sorted(json.loads(js("JSON.stringify(Array.from(document.querySelectorAll('#ecranCarte .o.systeme')).map(function(d){ return ["
                              "+d.dataset.id, parseInt(d.style.left), parseInt(d.style.top), parseInt(d.style.width), parseInt(d.style.height)]; }))")))
    verifie((bool(pret), len(attendu) > 50, vu == attendu), (True, True, True),
            f"page Systeme (page {n}) : {len(vu)} objets deroules par le serveur dessines a leurs places")
    verifie(js("getComputedStyle(document.querySelector('#ecranCarte .o.systeme')).pointerEvents"), "none",
            "page Systeme : objets construits non selectionnables")
    js("E.page = 1; E.sel = null; dessineTout()")
    verifie(js("document.querySelectorAll('#ecranCarte .o.systeme').length"), 0, "page 1 : aucun objet de la page Systeme")
    verifie(erreurs_console(cdp), [], "page Systeme : aucune erreur console")
