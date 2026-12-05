# Menu sandwich des ecrans tactiles 7B, debits et cave (plan tasks/plans/menu-sandwich-ecrans.md, conception
# docs/superpowers/specs/2026-12-02-menu-sandwich-design.md) : un toucher sur le sandwich (p0b233) ouvre une grille de tuiles,
# une par page du menu ; le choix d'une page, le voile (p0b230), le sandwich ou DELAI ms sans toucher la referment.
# Objets de la page 0 ecrits par l'atelier des ecrans (atelier_ecrans_navigation.py::menu) : tuile de la page n en 200+n
# (action "p<n>" relevee puis videe), symbole 210+n, nom 220+n, voile 230, panneau 231, trait de decompte 232, sandwich 233 et
# ses traits 234 a 236. Etats : 0 ferme, 1 ouvert, 2 et plus propres a une carte (cave : confirmation du redemarrage), avec la
# liste des objets montres dans chaque etat en plus (`enPlus` de demarre).
# Appels : l'interface d'ecran (ecranHaspmota, ecranCaveHaspmota) appelle demarre(enPlus) une fois les objets crees, puis
# affiche() chaque seconde, en premier (une exception y est journalisee, jamais remontee) ; montre(etat) pour un etat propre a la
# carte. Apres le toucher d'une tuile ou du voile, le voile reste GARDE ms : un double toucher tombe sur lui.
# Couleurs : navigation.attributs et navigation.actif des ecran.json (comparees par banc_ecran_menu.py).
# Charge depuis le FS (.bec compile au demarrage avant l'interface), forme SOLIDIFIABLE : fonctions nommees, `import` dans
# chaque fonction, etat dans la map de la globale cachee ".ecranMenu" rendue par
# ecranMenu.etat(), jamais d'attribut ecrit dans le module (piege 12 de outils_docs/reference_berry/SOLIDIFICATION_BERRY.md).
# Logs : charte du CLAUDE.md, sans cible (seuil general) ; ni info dans affiche ni dans un toucher.
var ecranMenu = module("ecranMenu")

ecranMenu.DELAI = 6000             # ms sans toucher avant la fermeture (confirmation de la cave comprise : vaut « Annuler »)
ecranMenu.GARDE = 400              # ms de voile apres le toucher d'une tuile ou du voile (absorbe le second toucher)
ecranMenu.TUILE = 200
ecranMenu.SYMBOLE = 210
ecranMenu.NOM = 220
ecranMenu.VOILE = 230
ecranMenu.PANNEAU = 231
ecranMenu.TRAIT = 232
ecranMenu.SANDWICH = 233
ecranMenu.TRAITS = [234, 235, 236]
ecranMenu.FOND = "#1F2B38"         # navigation.attributs.bg_color : tuile, sandwich menu ferme
ecranMenu.TEXTE = "#E8EDF2"        # navigation.attributs.text_color : symbole, nom, traits du sandwich menu ferme
ecranMenu.FOND_ACTIF = "#3FA7FF"   # navigation.actif.bg_color : tuile de la page affichee, sandwich menu ouvert
ecranMenu.TEXTE_ACTIF = "#06121F"  # navigation.actif.text_color

# Etat (globale cachee) : etat (0 ferme, 1 ouvert, 2 et plus : etats de la carte) ; tuiles ("p0b203" -> "p3") ; enPlus (etat ->
# ids de la page 0 montres dans cet etat) ; largeur (pleine largeur du trait, relevee sur p0b232) ; cache ("p0b201.hidden" ->
# valeur ecrite) ; actif (faux sans sandwich : description sans menu, rien n'est fait) ; erreur (texte de la derniere exception
# d'affiche, nil une fois retabli)
def ecranMenu_etat()
    import global
    if (global.(".ecranMenu") == nil)
        global.(".ecranMenu") = {"etat": 0, "tuiles": {}, "enPlus": {}, "largeur": nil, "cache": {}, "actif": false, "erreur": nil}
    end
    return global.(".ecranMenu")
end
ecranMenu.etat = ecranMenu_etat

def ecranMenu_nom(n)    return "p0b" + str(n)    end
ecranMenu.nom = ecranMenu_nom

# Ecrit l'attribut `attr` de l'objet `n` de la page 0 seulement s'il a change ; objet absent : rien
def ecranMenu_ecris(n, attr, val)
    import global
    import ecranMenu
    var cache = ecranMenu.etat()["cache"]
    var id = ecranMenu.nom(n)
    var cle = id + "." + attr
    if (cache.contains(cle) && cache[cle] == val)    return    end
    var o = global.(id)
    if (o == nil)    return    end
    o.(attr) = val
    cache[cle] = val
end
ecranMenu.ecris = ecranMenu_ecris

# Releve les tuiles (p0b201 a p0b209 portant une action), pose les regles HASPmota des tuiles, du sandwich et du voile, ferme le
# menu ; `enPlus` : map etat -> liste d'ids de la page 0 (nil : aucun). A appeler apres chaque creation des objets (cache vide).
def ecranMenu_demarre(enPlus)
    import global
    import ecranMenu
    var e = ecranMenu.etat()
    e["etat"] = 0
    e["cache"] = {}
    e["erreur"] = nil
    e["tuiles"] = {}
    e["enPlus"] = enPlus != nil ? enPlus : {}
    e["actif"] = global.(ecranMenu.nom(ecranMenu.SANDWICH)) != nil
    if (!e["actif"])                            # description sans menu (barre) : rien
        logFonctions.log("ECRAN_MENU: Pas de sandwich (p0b233) dans cette description, menu inactif !", LOG_LEVEL_DEBUG)
        return
    end
    var bon = classname(e["enPlus"]) == "map"     # cle texte ("1") : jamais egale a l'etat entier, objets jamais montres
    if (bon)    for k: e["enPlus"].keys()    if (type(k) != "int" || classname(e["enPlus"][k]) != "list")    bon = false    end    end    end
    if (!bon)                                   # etats en plus ignores, le menu reste utilisable
        logFonctions.log("ECRAN_MENU_ERREUR: enPlus attendu : map etat entier -> liste d'ids, recu " + str(enPlus) + ", ignore !", LOG_LEVEL_ERREUR)
        e["enPlus"] = {}
    end
    try
        for n: 1 .. 9
            var id = ecranMenu.nom(ecranMenu.TUILE + n)
            var o = global.(id)
            if (o == nil || o.action == nil || o.action == "")    continue    end
            e["tuiles"][id] = o.action
            o.action = ""                       # sinon HASPmota change aussi de page, avec animation (lv_haspmota.be::event_cb)
            tasmota.add_rule("hasp#" + id + "#event", ecranMenu.touche, "ecranMenu")
        end
        for n: [ecranMenu.SANDWICH, ecranMenu.VOILE]
            tasmota.add_rule("hasp#" + ecranMenu.nom(n) + "#event", ecranMenu.touche, "ecranMenu")
        end
        var t = global.(ecranMenu.nom(ecranMenu.TRAIT))
        var w = t != nil ? t.w : nil
        e["largeur"] = (w != nil && w > 0) ? w : nil  # largeur 0 lue (objet pas encore mesure) : pas de decompte
        ecranMenu.montre(0)
        logFonctions.log("ECRAN_MENU: Menu pret, " + str(size(e["tuiles"])) + " tuile(s), trait de " + str(e["largeur"]) + " px !", LOG_LEVEL_DEBUG)
    except .. as err, msg                       # regles ou actions en partie posees : menu inactif, plus de changement de page
        e["actif"] = false
        logFonctions.log("ECRAN_MENU_ERREUR: Menu non demarre : " + str(err) + " " + str(msg) + " !", LOG_LEVEL_ERREUR)
    end
end
ecranMenu.demarre = ecranMenu_demarre

# Montre l'etat `etat` : 1 = voile, panneau, trait, tuiles et enPlus[1] ; 2 et plus = voile, panneau, trait et enPlus[etat],
# sans les tuiles ; 0 = le sandwich seul. Menu ouvert : trait a pleine largeur, sandwich aux couleurs actif.
def ecranMenu_montre(etat)
    import ecranMenu
    var e = ecranMenu.etat()
    if (!e["actif"])    return    end
    e["etat"] = etat
    var ouvert = etat != 0
    var ec = ecranMenu.ecris
    for n: [ecranMenu.VOILE, ecranMenu.PANNEAU, ecranMenu.TRAIT]    ec(n, "hidden", !ouvert)    end
    for id: e["tuiles"].keys()
        var n = int(id[3 ..])                     # "p0b203" -> 203 ; symbole 213, nom 223
        for k: [n, n + ecranMenu.SYMBOLE - ecranMenu.TUILE, n + ecranMenu.NOM - ecranMenu.TUILE]    ec(k, "hidden", etat != 1)    end
    end
    if (etat == 1)    ecranMenu.colore()    end       # page changee par une tuile depuis le dernier affiche
    var vus = e["enPlus"].find(etat, [])
    for k: e["enPlus"].keys()
        for n: e["enPlus"][k]    ec(n, "hidden", vus.find(n) == nil)    end
    end
    if (ouvert && e["largeur"] == nil)          # 0 a demarre : LVGL n'a pas encore fait la mise en page, relue ici
        import global
        var t = global.(ecranMenu.nom(ecranMenu.TRAIT))
        var w = t != nil ? t.w : nil
        if (w != nil && w > 0)    e["largeur"] = w    end
    end
    if (ouvert && e["largeur"] != nil)    ec(ecranMenu.TRAIT, "w", e["largeur"])    end
    ec(ecranMenu.SANDWICH, "bg_color", ouvert ? ecranMenu.FOND_ACTIF : ecranMenu.FOND)
    for n: ecranMenu.TRAITS    ec(n, "bg_color", ouvert ? ecranMenu.TEXTE_ACTIF : ecranMenu.TEXTE)    end
end
ecranMenu.montre = ecranMenu_montre

# Chaque seconde (affiche de l'interface, appele en premier) : menu ouvert depuis DELAI ms sans toucher -> ferme ; sinon trait a la
# largeur du temps restant. Puis couleurs des tuiles. N'ecrit que ce qui change. Une exception est journalisee, jamais remontee :
# l'interface ecrit la suite de l'ecran.
def ecranMenu_affiche()
    import ecranMenu
    import ecranFonctions
    var e = ecranMenu.etat()
    if (!e["actif"])    return    end
    try
        if (e["etat"] != 0)
            var ina = ecranFonctions.inactivite()
            if (ina >= ecranMenu.DELAI)
                ecranMenu.montre(0)
            elif (e["largeur"] != nil)
                ecranMenu.ecris(ecranMenu.TRAIT, "w", e["largeur"] * (ecranMenu.DELAI - ina) / ecranMenu.DELAI)
            end
        end
        ecranMenu.colore()
    except .. as err, msg
        var texte = str(err) + " " + str(msg)
        if (e["erreur"] != texte)                # une ligne par panne, pas une par seconde (comme echec des controleEcran*)
            e["erreur"] = texte
            logFonctions.log("ECRAN_MENU_ERREUR: Menu non affiche : " + texte + " !", LOG_LEVEL_ERREUR)
        end
        return
    end
    if (e["erreur"] != nil)
        e["erreur"] = nil
        logFonctions.log("ECRAN_MENU: Affichage du menu retabli !", LOG_LEVEL_DEBUG)
    end
end
ecranMenu.affiche = ecranMenu_affiche

# Couleurs de la tuile de la page affichee (fond, symbole, nom) ; les autres aux couleurs normales
def ecranMenu_colore()
    import haspmota
    import ecranMenu
    var e = ecranMenu.etat()
    var page = haspmota.lvh_page_cur_idx
    for id: e["tuiles"].keys()
        var n = int(id[3 ..])
        var actif = page == int(e["tuiles"][id][1 ..])
        ecranMenu.ecris(n, "bg_color", actif ? ecranMenu.FOND_ACTIF : ecranMenu.FOND)
        for k: [n + ecranMenu.SYMBOLE - ecranMenu.TUILE, n + ecranMenu.NOM - ecranMenu.TUILE]
            ecranMenu.ecris(k, "text_color", actif ? ecranMenu.TEXTE_ACTIF : ecranMenu.TEXTE)
        end
    end
end
ecranMenu.colore = ecranMenu_colore

# Ferme le menu apres le toucher d'une tuile ou du voile, en gardant le voile GARDE ms : un double toucher tombe sur lui, pas sur le
# bouton de la page placee sous la tuile ; un toucher du voile pendant la garde la relance
def ecranMenu_ferme()
    import ecranMenu
    if (!ecranMenu.etat()["actif"])    return    end     # voile montre que libere ne cacherait jamais
    ecranMenu.montre(0)
    ecranMenu.ecris(ecranMenu.VOILE, "hidden", false)
    tasmota.remove_timer("ecranMenuVoile")
    tasmota.set_timer(ecranMenu.GARDE, ecranMenu.libere, "ecranMenuVoile")
end
ecranMenu.ferme = ecranMenu_ferme

# Fin de la garde : cache le voile si le menu est encore ferme (le sandwich a pu le rouvrir entre-temps)
def ecranMenu_libere()
    import ecranMenu
    var e = ecranMenu.etat()
    if (e["actif"] && e["etat"] == 0)    ecranMenu.ecris(ecranMenu.VOILE, "hidden", true)    end
end
ecranMenu.libere = ecranMenu_libere

# Regle d'une tuile, du sandwich ou du voile (declencheur "hasp#p0b233#event", evenement "up" seulement) : le sandwich ouvre ou
# ferme, le voile ferme, une tuile ferme puis affiche sa page sans animation ; menu inactif (demarre en echec) : rien
def ecranMenu_touche(valeur, declencheur)
    import string
    import ecranMenu
    var e = ecranMenu.etat()
    if (valeur != "up" || !e["actif"])    return    end
    var id = string.tolower(string.split(declencheur, "#")[1])
    if (id == ecranMenu.nom(ecranMenu.SANDWICH))
        ecranMenu.montre(e["etat"] == 0 ? 1 : 0)
    elif (id == ecranMenu.nom(ecranMenu.VOILE))
        ecranMenu.ferme()
    else
        var p = e["tuiles"].find(id)
        if (p == nil)    return    end
        ecranMenu.ferme()
        import haspmota
        haspmota.page_show(p, 0, 0)
    end
end
ecranMenu.touche = ecranMenu_touche

return ecranMenu
