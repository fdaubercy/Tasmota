# Interface HASPmota de l'ecran des debits (Waveshare 7B, 1024 x 600) : dessine le modele d'ecran de ecranDebitsFonctions
# (API en tete de ecranDebitsFonctions.be) sur les objets de pages.jsonl, lu en /json/pages.jsonl (rangement de l'image plate
# du FS par gestionFileFolder). Choisie a la compilation : seule sur le FS (option custom_interface_ecran du cenv), sinon
# ecranLvgl.be. Compile en .bec par demarrage.compile, importe par controleEcranDebits.be. Non solidifie.
# Objets : page 0 (sur toutes les pages) p0b1 titre, p0b2 pastille, p0b3 releve, p0b4 total, p0b201 a p0b236 menu sandwich (construit par l'atelier, gere par ecranMenu.be) ;
# page 1 voie n : p1b<10n+1> nom, +2 barre, +3 debit, +4 unite, +5 part ; page 2 (liste, cases, courbe) : ecranCourbes.be ;
# page 8 : eauPac.be ; page 3 : p3b<k>3 valeur, p3b<k>2 bouton -, p3b<k>4 bouton + (k = 2 fenetre, 7 courbe,
# 3 veille, 4 luminosite), p3b52 bouton de simulation, p3b62 bouton de mesure rapide ; p0b6 fond du bandeau de simulation, p0b7 son icone, p0b8 son texte. Sans image (consigne de l'en-tete de ecranDebitsFonctions). Logs : charte du CLAUDE.md (ecranDebitsFonctions.log, seuil `general`).
var ecranHaspmota = module("ecranHaspmota")
ecranHaspmota.PAGES = "/json/pages.jsonl"
ecranHaspmota.AMORCE = "/json/pagesAmorce.jsonl"   # page 1 vide : HASPmota demarre dessus, puis PAGES ligne a ligne (demarre)
# Boutons - / + de la page Reglages -> ecranDebitsFonctions.ajuste(cle, pas), par une regle HASPmota (evenement "up")
ecranHaspmota.BOUTONS = {"p3b22": ["fenetre", -1], "p3b24": ["fenetre", 1], "p3b32": ["veille", -1], "p3b34": ["veille", 1],
                         "p3b42": ["luminosite", -10], "p3b44": ["luminosite", 10], "p3b72": ["courbe", -1], "p3b74": ["courbe", 1]}
# Boutons qui lancent une commande Tasmota (toucher « commande » de l'atelier), par une regle HASPmota (evenement "up")
ecranHaspmota.COMMANDES = {"p3b52": "ReglageEcranDebits simulation", "p3b62": "ReglageEcranDebits equilibrage"}
ecranHaspmota.cache = {}       # "p1b13.text" -> valeur deja ecrite (objets neufs : cache vide)
# Memo d'equilibrage (A9c) : page 4 (Equilibrage, maquette D3) et page 7 (Radiateurs, hors barre), dessinees depuis
# memoRegles.modele quand l'une est affichee ; toucher par regle HASPmota, action du memo par tasmota.defer (aucune ecriture
# de fichier ni appel HTTP dans le toucher). Ids page 4 (hors 1 a 121, ceux d'ecranSysteme) : 130 <, 131 phase, 132 >, 133
# compte ; ligne k (1 a 7) : 140+k fond (touche), 150+k case, 160+k texte, 170+k eclair ; 180 aide, 181 Fait ; 182 cadre et
# 183 texte du conseil, 184 minuteur, 185 sa barre, 186 Radiateurs ; tuile i (0 a 5) : 190+10i cadre, +1 nom, +2 λ, +3 mot,
# +4 vanne. Page 7 : 12 depart (11 <, 13 >), 22 radiateur (21, 23), 31 type (liste), 41 a 44 et 51 a 54 : libelle, -, valeur,
# + ; 62 puissance du radiateur, 64 du depart, 65 note ; 91 Retour.
# Boutons de saut de page (action "p<n>" posee par l'atelier, videe) : page changee SANS animation, comme le menu. Le glissement
# de 500 ms de HASPmota redessine toute la dalle en PSRAM et la fait decrocher (essai sur la carte du 2026-11-29, horloge 22 MHz)
ecranHaspmota.SAUTS = {}       # "p4b186" -> "p7"
ecranHaspmota.MEMO_TYPES = ["a22", "a21", "a11", "a10", "a33", "f2", "f3", "f4", "alu", "connu", "aucun"]   # ordre de p7b31
ecranHaspmota.TUILES = {"max": ["#FFA53F", "#3A2A16"], "hi": ["#B9783A", "#2E2418"], "idx": ["#3FA7FF", "#14283C"],
                        "lo": ["#2F78C4", "#142236"], "ok": ["#3FD08A", "#163A2C"], "exclu": ["#5B6B7C", "#1F2B38"]}
ecranHaspmota.RAD_NEUF = {"type": "a22", "h": 600, "l": 1000, "e": 10, "p": 1000, "dt": 50}   # memoEquilibrage.radiateur
ecranHaspmota.memoPhase = nil    ecranHaspmota.memoVue = nil  # phase feuilletee en page 4 (nil : celle du memo), phase du memo a l'appui ; depart et radiateur de la page 7
ecranHaspmota.memoDep = 1    ecranHaspmota.memoRad = 1
ecranHaspmota.refus = nil      # dernier refus d'une action de la dalle (affiche jusqu'a la suivante)

# Ecrit l'attribut `attr` de l'objet HASPmota `id` seulement s'il a change ; objet absent : rien
def ecranHaspmota_ecris(id, attr, val)
    import global
    import ecranHaspmota
    var cle = id + "." + attr
    if (ecranHaspmota.cache.find(cle) == val)    return    end
    var o = global.(id)
    if (o == nil)    return    end
    o.(attr) = val
    ecranHaspmota.cache[cle] = val
end
ecranHaspmota.ecris = ecranHaspmota_ecris

# Regle d'un bouton - / + (declencheur "hasp#p3b22#event") : un appui relache ajuste le reglage
def ecranHaspmota_bouton(valeur, declencheur)
    import string
    import ecranHaspmota
    import ecranDebitsFonctions
    if (valeur != "up")    return    end
    var b = ecranHaspmota.BOUTONS.find(string.tolower(string.split(declencheur, "#")[1]))
    if (b != nil)    ecranDebitsFonctions.ajuste(b[0], b[1])    end
end
ecranHaspmota.bouton = ecranHaspmota_bouton

# Regle d'un bouton a commande (declencheur "hasp#p3b52#event") : un appui relache lance sa commande
def ecranHaspmota_commande(valeur, declencheur)
    import string
    import ecranHaspmota
    if (valeur != "up")    return    end
    var c = ecranHaspmota.COMMANDES.find(string.tolower(string.split(declencheur, "#")[1]))
    if (c != nil)    tasmota.cmd(c, boolMute)    end
end
ecranHaspmota.commande = ecranHaspmota_commande

# Regle d'un bouton de saut (declencheur "hasp#p4b186#event") : page de son action, sans animation
def ecranHaspmota_navigue(valeur, declencheur)
    import string
    import ecranHaspmota
    if (valeur != "up")    return    end
    var id = string.tolower(string.split(declencheur, "#")[1])
    var a = ecranHaspmota.SAUTS.find(id)
    if (a != nil)
        import haspmota
        haspmota.page_show(a, 0, 0)
    end
end
ecranHaspmota.navigue = ecranHaspmota_navigue

# Geste sur l'ecran d'une page (lv.EVENT_GESTURE, pose par demarre sur l'ecran de chaque page, jamais sur la page 0 : layer_top
# survit a un BrRestart avec un callback mort) : vers la gauche page suivante du menu, vers la droite precedente, en boucle, sans
# animation. wait_release : le bouton ou le geste a commence ne recoit pas son "up". Menu ouvert, page hors menu (7) : rien.
def ecranHaspmota_glisse(obj, ev)
    import lv
    import ecranMenu
    import haspmota
    var ind = lv.indev_active()
    var d = ind.get_gesture_dir()
    var e = ecranMenu.etat()
    if ((d != lv.DIR_LEFT && d != lv.DIR_RIGHT) || e["etat"] != 0)    return    end
    var vues = []
    for a: e["tuiles"]    vues.push(a)    end      # "p3" : page de chaque tuile du menu
    var pages = []
    for n: 1 .. 9    if (vues.find("p" + str(n)) != nil)    pages.push(n)    end    end
    var i = pages.find(haspmota.lvh_page_cur_idx)
    if (i == nil)    return    end
    ind.wait_release()
    var cible = "p" + str(pages[(i + (d == lv.DIR_LEFT ? 1 : size(pages) - 1)) % size(pages)])
    tasmota.defer(def ()    haspmota.page_show(cible, 0, 0)    end)
end
ecranHaspmota.glisse = ecranHaspmota_glisse

# HASPmota sur l'amorce puis pages.jsonl ligne a ligne, yield + delay(0) toutes les 20 (d'un bloc, 6,8 s : limite Berry 4 s ou chien de garde
# USE_ESP32_WDT 5 s, que yield ne nourrit plus si l'autoexec a desarme la limite) ; puis courbe et boutons de Reglages ; erreur journalisee sinon
def ecranHaspmota_demarre()
    import path
    import ecranMenu
    import ecranHaspmota
    import ecranDebitsFonctions
    if (!path.exists(ecranHaspmota.PAGES))
        ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: " + ecranHaspmota.PAGES + " absent (pages.jsonl du dossier de la carte) : ecran vide !", LOG_LEVEL_ERREUR)
        return false
    end
    try
        import display
        if (!display.started())
            ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: ecran non demarre (display.ini, preinit.be) !", LOG_LEVEL_ERREUR)
            return false
        end
        import haspmota
        tasmota.yield()    tasmota.delay(0)    haspmota.start(ecranHaspmota.AMORCE)
        # Voiles de veille orphelins (ecranFonctions.poseVoile) : un BrRestart ecran en veille garde l'objet LVGL, pas sa reference
        # Berry ; plein ecran sur layer_sys, ils avalaient tout appui (panne du 2026-12-11). Le curseur d'indev n'est pas cliquable.
        import lv    import ecranFonctions
        try                              # un echec n'empeche ni les pages ni les regles
            var sys = lv.layer_sys()    var v = ecranFonctions.voile    var vp = v != nil ? v._p : nil    var morts = 0
            for k: range(sys.get_child_count() - 1, 0, -1)
                var o = sys.get_child(k)
                if (o._p != vp && o.has_flag(lv.OBJ_FLAG_CLICKABLE))    o.del()    morts += 1    end
            end
            if (morts > 0)    ecranDebitsFonctions.log("ECRAN_HASPMOTA: " + str(morts) + " voile(s) de veille orphelin(s) retire(s) !", LOG_LEVEL_INFO)    end
        except .. as er, msg    ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: voiles de veille orphelins non retires : " + str(er) + " " + str(msg) + " !", LOG_LEVEL_ERREUR)    end
        var f = open(ecranHaspmota.PAGES)    var nb = 0    var l = f.readline()
        while size(l) > 0                 # "" = fin ; pas de f.size() : sur PC son fseek recule (ftell faux en mode texte), boucle sans fin
            if (size(l) > 1 && l[0] != '#')    if (nb % 20 == 0)    tasmota.yield()    tasmota.delay(0)    end    haspmota.parse(l)    nb += 1    end    # comme _load
            l = f.readline()
        end    f.close()
        ecranHaspmota.cache = {}    # objets neufs : tout reecrire
        try                              # page 2 : courbe, liste et cases (ecranCourbes.be) ; un echec n'empeche pas le reste
            import ecranCourbes
            ecranCourbes.demarre()
        except .. as er, msg
            ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: page Courbes non preparee : " + str(er) + " " + str(msg) + " !", LOG_LEVEL_ERREUR)
        end
        for id: ecranHaspmota.BOUTONS.keys()
            tasmota.add_rule("hasp#" + id + "#event", ecranHaspmota.bouton, "ecranHaspmota")
        end
        for id: ecranHaspmota.COMMANDES.keys()    tasmota.add_rule("hasp#" + id + "#event", ecranHaspmota.commande, "ecranHaspmota")    end
        import global
        ecranMenu.demarre({})            # tuiles du menu relevees sur les objets neufs (ecranMenu.be)
        try    for p: haspmota.lvh_pages    if (p.id() != 0)    p._lv_scr.add_event_cb(ecranHaspmota.glisse, lv.EVENT_GESTURE, 0)    end    end
        except .. as er, msg    ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: glissement entre pages non pose : " + str(er) + " " + str(msg) + " !", LOG_LEVEL_ERREUR)    end
        # Action videe : sinon HASPmota change aussi de page, avec animation (lv_haspmota.be::event_cb)
        ecranHaspmota.SAUTS = {}
        for id: ["p4b186", "p7b91"]
            var o = global.(id)
            if (o == nil || o.action == nil || o.action == "")    continue    end
            ecranHaspmota.SAUTS[id] = o.action
            o.action = ""
            tasmota.add_rule("hasp#" + id + "#event", ecranHaspmota.navigue, "ecranHaspmota")
        end
        for n: [130, 132, 141, 142, 143, 144, 145, 146, 147, 181]    tasmota.add_rule("hasp#p4b" + str(n) + "#event", ecranHaspmota.memoTouche, "ecranHaspmota")    end
        for n: [11, 13, 21, 23, 42, 44, 52, 54]    tasmota.add_rule("hasp#p7b" + str(n) + "#event", ecranHaspmota.memoTouche, "ecranHaspmota")    end
        tasmota.add_rule("hasp#p7b31", ecranHaspmota.memoType, "ecranHaspmota")   # liste : map {event, val, text}
        return true
    except .. as e, m
        ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: HASPmota non demarre : " + str(e) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
    end
    return false
end
ecranHaspmota.demarre = ecranHaspmota_demarre

# Ecrit le modele (chaque seconde) : seuls les attributs changes partent vers LVGL. Pages non creees : rien.
def ecranHaspmota_affiche(m)
    import global
    import ecranMenu
    import ecranHaspmota
    import ecranDebitsFonctions
    if (global.p1b13 == nil)    return    end
    ecranMenu.affiche()                # en premier : une exception plus bas n'empeche pas la fermeture a 6 s (le menu garde les siennes)
    var e = ecranHaspmota.ecris
    var c = ecranDebitsFonctions.COULEURS
    e("p0b2", "bg_color", c[m["liaison"]])
    e("p0b3", "text", m["releve"])
    e("p0b4", "text", m["total"])
    for i: 0 .. ecranDebitsFonctions.NB_VOIES - 1
        var v = m["voies"][i]
        var col = c[v["etat"]]
        var nom = (v["etat"] == "normal" || v["etat"] == "arret") ? c["normal"] : col
        var b = 10 * (i + 1)
        e("p1b" + str(b + 1), "text", v["nom"])
        e("p1b" + str(b + 1), "text_color", nom)
        e("p1b" + str(b + 2), "val", v["barre"])
        e("p1b" + str(b + 2), "bg_color10", v["etat"] == "imprecis" ? c["imprecis"] : c["bleu"])
        # contour a la couleur de l'etat (variante C du 2026-12-06) : bleu normal, gris a l'arret, sinon celle de l'etat
        e("p1b" + str(b + 2), "border_color", v["etat"] == "normal" ? c["bleu"] : (v["etat"] == "arret" ? c["inconnu"] : col))
        e("p1b" + str(b + 3), "text", v["debit"])
        e("p1b" + str(b + 3), "text_color", col)
        e("p1b" + str(b + 4), "text", v["unite"])
        e("p1b" + str(b + 5), "text", v["part"])
    end
    var r = m["reglages"]
    e("p3b23", "text", r["fenetre"])
    e("p3b73", "text", r["courbe"])
    e("p3b33", "text", r["veille"])
    e("p3b43", "text", r["luminosite"])
    var s = m["simulation"]
    var sim = s["opa"] > 0
    e("p0b6", "bg_opa", s["opa"])
    e("p0b7", "text", s["icone"])
    e("p0b8", "text", s["texte"])
    e("p3b52", "text", s["bouton"])
    e("p3b52", "bg_color", sim ? c["imprecis"] : "#1F2B38")
    e("p3b52", "text_color", sim ? "#10161E" : c["normal"])
    var rap = m["equilibrage"].find("actif", false)     # mesure rapide (A6b) : bouton bleu tant qu'elle dure (bit 14 confirme)
    e("p3b62", "text", m["equilibrage"]["bouton"])
    e("p3b62", "bg_color", rap ? c["bleu"] : "#1F2B38")
    e("p3b62", "text_color", rap ? "#10161E" : c["normal"])
    ecranHaspmota.memo()
    # En fin : une exception de ces trois-la n'arrete pas le reste (l'historique de la PAC est tenu par ecranDebitsFonctions.ecran)
    import pressionCircuit                # 7e ligne de la page 1 (A9e)
    pressionCircuit.ecrit(e, tasmota.millis())
    import eauPac                         # page 8 : T° eau PAC et pression (A9f)
    eauPac.ecrit(e, tasmota.millis())
    import ecranCourbes
    ecranCourbes.ecrit(m, e)              # page 2 : liste montree, cases, courbe (A9f)
end
ecranHaspmota.affiche = ecranHaspmota_affiche

# Position en huitiemes de tour depuis fermee : « 3 tours », « 2 tours 1/2 », « 1/4 de tour », « fermée »
def ecranHaspmota_tours(pos)
    import memoRegles
    var t = pos / 8
    var r = pos % 8
    if (t == 0)    return r == 0 ? "fermée" : memoRegles.fraction(r) + " de tour"    end
    return str(t) + (t > 1 ? " tours" : " tour") + (r == 0 ? "" : " " + memoRegles.fraction(r))
end
ecranHaspmota.tours = ecranHaspmota_tours

# « 1 650 W » (nil : « - W »)
def ecranHaspmota_watts(p)
    if (p == nil)    return "- W"    end
    var s = str(int(p + 0.5))
    var r = ""
    while (size(s) > 3)    r = " " + s[-3 ..] + r    s = s[0 .. -4]    end
    return s + r + " W"
end
ecranHaspmota.watts = ecranHaspmota_watts

# Texte coupe sur une espace avant `n` octets (jamais au milieu d'un caractere accentue), suivi de « … »
def ecranHaspmota_court(t, n)
    if (size(t) <= n)    return t    end
    var i = n
    while (i > 0 && t[i] != " ")    i -= 1    end
    return t[0 .. i - 1] + "…"
end
ecranHaspmota.court = ecranHaspmota_court

# Lignes - / + de la page 7 selon le type : [libelle, champ, pas] x 2
def ecranHaspmota_lignes(r)
    import memoRegles
    var t = memoRegles.TYPES.find(r["type"])
    var mode = t == nil ? "longueur" : t[0]
    if (mode == "connu")    return [["Puissance (W)", "p", 50], ["ΔT de la donnée (K)", "dt", 5]]    end
    return [["Hauteur (mm)", "h", 50], mode == "elements" ? ["Éléments", "e", 1] : ["Longueur (mm)", "l", 100]]
end
ecranHaspmota.lignes = ecranHaspmota_lignes

# Action du memo HORS du toucher (tasmota.defer) : l'ecriture differee et le relais vers l'acquisition partent de la ;
# un refus est affiche jusqu'a l'action suivante
def ecranHaspmota_agit(action, a)
    var f = def ()
        import memoEquilibrage
        import ecranHaspmota
        import ecranDebitsFonctions
        var r = memoEquilibrage.agit(action, a, tasmota.rtc()["local"])
        ecranHaspmota.refus = r
        if (r != nil)    ecranDebitsFonctions.log("MEMO_DALLE: " + action + " refusé : " + r + " !", LOG_LEVEL_DEBUG)    end
        ecranHaspmota.memo()
    end
    tasmota.defer(f)
end
ecranHaspmota.agit = ecranHaspmota_agit

# Derniere ligne de la tuile i : consigne courte de D3 dans la boucle 3.3 a 3.6 (seuils de memoRegles.modele), sinon position (3.7)
def ecranHaspmota_consigne(m, i)
    import memoRegles
    import ecranHaspmota
    var d = m["departs"][i]    var c = m["conseil"]    var l = d["lambda"]
    if (["3.3", "3.4", "3.5", "3.6"].find(m["etape"]) == nil || l == nil)    return "Vanne : " + ecranHaspmota.tours(d["position"])    end
    if (c["depart"] == i + 1 && c["sens"] != nil && !c["grise"])    return (c["sens"] < 0 ? "Fermer " : "Ouvrir ") + memoRegles.fraction(c["pas"]) + " tour"    end
    if (d["couleur"] == "idx")    return "Grande ouverte (index)"    end
    if (l <= 1.10 && l >= 0.90)    return "Ne plus toucher"    end
    return l > 1.10 ? "Ensuite : " + memoRegles.fraction(memoRegles.pas(l - 1)) + " de tour" : "Attendre, elle remonte"
end
ecranHaspmota.consigne = ecranHaspmota_consigne

# Page 4 : selecteur de phase, lignes de la phase affichee (l'etape agrandie avec son aide et Fait), conseil, minuteur, tuiles
def ecranHaspmota_memoPage4(m)
    import string
    import memoCases
    import ecranHaspmota
    import ecranDebitsFonctions
    var e = ecranHaspmota.ecris
    if (ecranHaspmota.memoVue != m["phase"])    ecranHaspmota.memoPhase = nil    end    # l'etape a change de phase : la suivre
    var ph = ecranHaspmota.memoPhase != nil ? ecranHaspmota.memoPhase : m["phase"]
    var cases = []    var faites = 0
    for c: memoCases.CASES
        if (c["phase"] == ph)    cases.push(c)    if (m["cochees"].find(c["n"]) != nil)    faites += 1    end    end
    end
    e("p4b131", "text", string.format("Phase %d sur 5 : %s", ph, memoCases.PHASES[ph - 1]))
    e("p4b133", "text", string.format("%d/%d faites · gardé sur la carte", faites, size(cases)))
    var c = m["conseil"]
    var y = 118
    var yb = nil                                    # haut de la ligne agrandie (etape en cours dans la phase affichee)
    var aide = ""
    for k: 1 .. 7
        var b = str(k)
        var x = k <= size(cases) ? cases[k - 1] : nil
        for g: ["p4b14", "p4b15", "p4b16", "p4b17"]    e(g + b, "hidden", x == nil)    end
        if (x == nil)    continue    end
        var grand = x["n"] == m["etape"]
        var oui = m["cochees"].find(x["n"]) != nil
        e("p4b14" + b, "y", y)
        e("p4b14" + b, "h", grand ? 118 : 42)
        e("p4b14" + b, "border_width", grand ? 2 : 0)
        e("p4b15" + b, "y", y + 6)
        e("p4b15" + b, "bg_opa", oui ? 255 : 0)
        e("p4b15" + b, "border_color", oui ? "#3FD08A" : "#9FB3C8")
        e("p4b16" + b, "y", y + 9)
        var t = [x["court"], "#E8EDF2"]    # 1.3 : pression du circuit (A9e), omise si elle echoue
        if (x["n"] == "1.3")
            try
                import pressionCircuit
                t = pressionCircuit.dalle(x["court"], tasmota.millis())
                ecranDebitsFonctions.retabliPression("dalle")
            except .. as er, ms
                ecranDebitsFonctions.echecPression("dalle", er, ms)
            end
        end
        e("p4b16" + b, "text", x["n"] + " " + t[0])
        e("p4b16" + b, "text_color", t[1])
        e("p4b17" + b, "y", y + 13)
        e("p4b17" + b, "text", x["cmd"] != nil ? "carte" : "")
        if (grand)    yb = y    aide = ecranHaspmota.court(x["long"], 60)    end
        y += grand ? 124 : 48
    end
    var fait = false
    if (yb != nil && m["etape"] == "3.3" && c["depart"] != nil && c["sens"] != nil)
        var pos = m["departs"][c["depart"] - 1]["position"]
        var vise = pos + c["sens"] * c["pas"]
        aide = "Vanne : " + ecranHaspmota.tours(pos) + " à " + ecranHaspmota.tours(vise < 0 ? 0 : vise)
        fait = !c["grise"]
    end
    e("p4b180", "hidden", yb == nil)    e("p4b180", "text", aide)
    e("p4b181", "hidden", !fait)
    if (yb != nil)    e("p4b180", "y", yb + 52)    e("p4b181", "y", yb + 58)    end
    var g = c["grise"] || c["texte"] == ""    var av = c["sens"] == nil && c["texte"] != ""    # avis sans geste : long, en petit
    e("p4b182", "border_color", g ? "#5B6B7C" : "#FFA53F")
    e("p4b183", "text", av ? "" : (c["texte"] != "" ? c["texte"] : "Pas de conseil pour l'instant"))    e("p4b187", "text", av ? c["texte"] : "")
    e("p4b183", "text_color", g ? "#5B6B7C" : "#FFA53F")    e("p4b187", "text_color", g ? "#5B6B7C" : "#FFA53F")
    var a = m["attente"]
    var ligne = ecranHaspmota.refus != nil ? ecranHaspmota.refus : ecranHaspmota.court(m["message"], 84)
    e("p4b184", "text", a > 0 ? "Attendre " + (a >= 60 ? str(a / 60) + " min " : "") + str(a % 60) + " s avant de relire" : ligne)
    e("p4b184", "text_color", a > 0 ? "#3FA7FF" : "#FFA53F")
    var total = m["chaud"] ? 300 : 120
    e("p4b185", "hidden", a <= 0)
    e("p4b185", "val", a >= total ? 0 : 100 - a * 100 / total)
    for i: 0 .. 5
        var d = m["departs"][i]
        var b = 190 + 10 * i
        var t = ecranHaspmota.TUILES.find(d["couleur"], ecranHaspmota.TUILES["exclu"])
        var l = d["lambda"]
        var coul = l == nil ? "#9FB3C8" : t[0]
        e("p4b" + str(b), "border_color", t[0])
        e("p4b" + str(b), "bg_color", t[1])
        e("p4b" + str(b + 1), "text", d["nom"])
        e("p4b" + str(b + 2), "text", l == nil ? "-,--" : string.replace(string.format("%.2f", l), ".", ","))
        e("p4b" + str(b + 2), "text_color", coul)
        e("p4b" + str(b + 3), "text", d["mot"])
        e("p4b" + str(b + 3), "text_color", coul)
        e("p4b" + str(b + 4), "text", ecranHaspmota.consigne(m, i))
    end
end
ecranHaspmota.memoPage4 = ecranHaspmota_memoPage4

# Page 7 : depart, radiateur (k = nombre + 1 : nouveau), type, deux lignes - / + selon le type, puissances
def ecranHaspmota_memoPage7(m)
    import memoRegles
    import memoEquilibrage
    import ecranHaspmota
    var e = ecranHaspmota.ecris
    var d = ecranHaspmota.memoDep
    var dep = memoEquilibrage.etat()["departs"][d - 1]
    var n = size(dep["rads"])
    var k = ecranHaspmota.memoRad
    var r = k <= n ? dep["rads"][k - 1] : ecranHaspmota.RAD_NEUF
    e("p7b12", "text", str(d) + " · " + m["departs"][d - 1]["nom"])
    e("p7b22", "text", k <= n ? "Radiateur " + str(k) + " sur " + str(n) : "Nouveau radiateur (" + str(k) + ")")
    e("p7b31", "val", ecranHaspmota.MEMO_TYPES.find(r["type"]))
    var l = ecranHaspmota.lignes(r)
    for j: 0 .. 1
        e("p7b" + str(41 + 10 * j), "text", l[j][0])
        e("p7b" + str(43 + 10 * j), "text", str(r.find(l[j][1])))
    end
    e("p7b62", "text", k <= n ? ecranHaspmota.watts(memoRegles.puissance(r)) : "- W")
    e("p7b64", "text", ecranHaspmota.watts(memoRegles.puissanceDepart(dep)))
    e("p7b65", "text", ecranHaspmota.refus != nil ? ecranHaspmota.refus : (k <= n ? "" : "Choisir le type pour l'ajouter"))
end
ecranHaspmota.memoPage7 = ecranHaspmota_memoPage7

# Dessine la page 4 ou 7 si elle est affichee (appele par affiche chaque seconde, et apres un toucher) ; sinon rien
def ecranHaspmota_memo()
    import haspmota
    import ecranHaspmota
    var pg = haspmota.lvh_page_cur_idx
    if (pg != 4 && pg != 7)    return    end
    import memoRegles
    var m = memoRegles.modele(tasmota.rtc()["local"])
    if (pg == 4)    ecranHaspmota.memoPage4(m)    else    ecranHaspmota.memoPage7(m)    end
end
ecranHaspmota.memo = ecranHaspmota_memo

# Toucher de la page 4 : phase < >, case (cocher), Fait
def ecranHaspmota_toucheP4(n)
    import memoCases
    import memoRegles
    import ecranHaspmota
    var mp = memoRegles.modele(tasmota.rtc()["local"])["phase"]    var ph = ecranHaspmota.memoPhase != nil ? ecranHaspmota.memoPhase : mp
    if (n == 130 || n == 132)
        ph += n == 130 ? -1 : 1    ecranHaspmota.memoVue = mp
        ecranHaspmota.memoPhase = ph < 1 ? 1 : (ph > 5 ? 5 : ph)
    elif (n == 181)
        ecranHaspmota.agit("fait", {})
    elif (n > 140 && n < 148)
        var cases = []
        for c: memoCases.CASES    if (c["phase"] == ph)    cases.push(c["n"])    end    end
        if (n - 140 <= size(cases))    ecranHaspmota.agit("cocher", {"n": cases[n - 141]})    end
    end
end
ecranHaspmota.toucheP4 = ecranHaspmota_toucheP4

# Toucher de la page 7 : depart < >, radiateur < >, - / + bornes par memoEquilibrage.BORNES (rien au-dela)
def ecranHaspmota_toucheP7(n)
    import memoEquilibrage
    import ecranHaspmota
    var d = ecranHaspmota.memoDep
    var rads = memoEquilibrage.etat()["departs"][d - 1]["rads"]
    var nr = size(rads)
    var k = ecranHaspmota.memoRad
    if (n == 11 || n == 13)
        d += n == 11 ? -1 : 1
        ecranHaspmota.memoDep = d < 1 ? 6 : (d > 6 ? 1 : d)
        ecranHaspmota.memoRad = 1
    elif (n == 21 || n == 23)
        k += n == 21 ? -1 : 1
        var maxi = nr < 4 ? nr + 1 : 4
        ecranHaspmota.memoRad = k < 1 ? 1 : (k > maxi ? maxi : k)
    elif (n == 42 || n == 44 || n == 52 || n == 54)
        var r = k <= nr ? rads[k - 1] : ecranHaspmota.RAD_NEUF
        var l = ecranHaspmota.lignes(r)[n < 50 ? 0 : 1]
        var b = memoEquilibrage.BORNES[l[1]]
        var v = r[l[1]] + (n % 10 == 2 ? -l[2] : l[2])
        v = v < b[0] ? b[0] : (v > b[1] ? b[1] : v)
        if (v != r[l[1]])    ecranHaspmota.agit("radiateur", {"d": d, "k": k, "champ": l[1], "v": v})    end
    end
end
ecranHaspmota.toucheP7 = ecranHaspmota_toucheP7

# Regle d'un objet touchable des pages 4 et 7 (declencheur "hasp#p4b181#event") : un appui relache
def ecranHaspmota_memoTouche(valeur, declencheur)
    import string
    import ecranHaspmota
    if (valeur != "up")    return    end
    var id = string.tolower(string.split(declencheur, "#")[1])
    if (id[1] == "4")    ecranHaspmota.toucheP4(int(id[3 ..]))    else    ecranHaspmota.toucheP7(int(id[3 ..]))    end
    ecranHaspmota.memo()
end
ecranHaspmota.memoTouche = ecranHaspmota_memoTouche

# Regle de la liste des types (declencheur "hasp#p7b31", valeur {"event", "val", "text"}) : type choisi (« aucun » retire)
def ecranHaspmota_memoType(valeur, declencheur)
    import ecranHaspmota
    var i = isinstance(valeur, map) && valeur.find("event") == "changed" ? valeur.find("val") : nil
    if (type(i) != "int" || i < 0 || i >= size(ecranHaspmota.MEMO_TYPES))    return    end
    var t = ecranHaspmota.MEMO_TYPES[i]
    var k = ecranHaspmota.memoRad
    ecranHaspmota.cache.remove("p7b31.val")          # liste remise sur l'etat au prochain dessin, meme si l'action est refusee
    ecranHaspmota.agit("radiateur", {"d": ecranHaspmota.memoDep, "k": k, "champ": "type", "v": t})
    if (t == "aucun" && k > 1)    ecranHaspmota.memoRad = k - 1    end
end
ecranHaspmota.memoType = ecranHaspmota_memoType

return ecranHaspmota
