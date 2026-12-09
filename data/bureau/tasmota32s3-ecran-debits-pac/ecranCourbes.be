# Page « Courbes » (page 2) de l'ecran des debits, interface HASPmota (plan tasks/plans/debits-pac-deux-cartes.md, A9f, maquette C1
# de outils_docs/ecran_debits_7B/) : liste deroulante p2b5 « Débits » (6 voies, duree reglee : courbeDebits.be) ou « Pressions et T° Eau PAC » (T° aller,
# T° retour, pression ; 5 h, eauPac.be) ; ligne r (1 a 6) : p2b<r>1 case (bouton carre : coche = fond de la couleur de la serie),
# +2 nom, +3 valeur, +4 unite ; une case decochee masque sa serie. Courbe p2b70 : 9 series LVGL ajoutees sous le chart HASPmota
# (6 debits et 2 T° sur l'axe principal, la pression sur le secondaire), seules celles de la liste montree et cochees sont
# visibles ; axe principal en centiemes de L/min (debits) ou dixiemes de °C (0 a 60), secondaire en centiemes de bar (0 a 2).
# Etiquettes : p2b71 haut de l'axe principal, p2b72 a p2b75 temps, p2b76 a p2b80 axe des bar et p2b81 a p2b84 axe des °C (liste
# PAC seulement). Liste et cases remises a « Débits », tout coche, a chaque demarrage de l'interface (choix du 2026-12-08).
# Appels : ecranHaspmota.demarre -> demarre() ; ecranHaspmota.affiche -> ecrit(m, ecris) chaque seconde. Logs : cible ecranDebits.
var ecranCourbes = module("ecranCourbes")

ecranCourbes.SERIES_PAC = ["#FF5A5A", "#3FA7FF", "#F5D04A"]        # aller, retour, pression (maquette C1)
ecranCourbes.AXE_PAC = ["-5 h", "-3 h 20", "-1 h 40", "maint."]      # liste « Débits » : m["axe"] (courbeDebits.axe, duree reglee)
ecranCourbes.MAX_C = 600                    # haut de l'axe principal en liste PAC : 60 °C en dixiemes (eauPac.MAX)
ecranCourbes.MAX_B = 200                    # haut de l'axe secondaire : 2 bar en centiemes
ecranCourbes.COCHE = ""               # U+E12C : glyphe MDI « check » (F012C) de mdi-menu.ttf, police des cases
ecranCourbes.FOND = "#10161E"               # fond de page : case decochee
ecranCourbes.ETEINT = "#5B6B7C"             # nom et valeur d'une serie masquee

# Etat : liste montree (0 debits, 1 PAC) ; cases (une liste de booleens par liste) ; series (9 series LVGL, nil sans courbe) ;
# points deja pousses (debits, PAC) ; haut de l'axe des debits deja pose
ecranCourbes.liste = 0
ecranCourbes.cases = [[true, true, true, true, true, true], [true, true, true]]
ecranCourbes.series = nil
ecranCourbes.points = 0
ecranCourbes.pointsPac = 0
ecranCourbes.courbeMax = nil

# Courbe preparee (series, axes) et regles de la liste et des cases ; sans objet p2b70 : pas de courbe
def ecranCourbes_demarre()
    import global
    import ecranCourbes
    import ecranDebitsFonctions
    ecranCourbes.liste = 0
    ecranCourbes.cases = [[true, true, true, true, true, true], [true, true, true]]
    ecranCourbes.series = nil
    ecranCourbes.points = 0
    ecranCourbes.pointsPac = 0
    ecranCourbes.courbeMax = nil
    var c = global.p2b70
    if (c == nil)    return    end
    import lv
    var o = c._lv_obj
    o.set_style_size(0, 0, lv.PART_INDICATOR)
    o.set_style_line_width(3, lv.PART_ITEMS)
    var s = []
    for coul: ecranDebitsFonctions.SERIES    s.push(o.add_series(c.parse_color(coul), lv.CHART_AXIS_PRIMARY_Y))    end
    for i: 0 .. 2
        s.push(o.add_series(c.parse_color(ecranCourbes.SERIES_PAC[i]), i == 2 ? lv.CHART_AXIS_SECONDARY_Y : lv.CHART_AXIS_PRIMARY_Y))
    end
    o.set_axis_range(lv.CHART_AXIS_SECONDARY_Y, 0, ecranCourbes.MAX_B)
    ecranCourbes.series = s
    ecranCourbes.applique()
    tasmota.add_rule("hasp#p2b5", ecranCourbes.choisit, "ecranHaspmota")      # liste : map {event, val, text}
    for r: 1 .. 6    tasmota.add_rule("hasp#p2b" + str(r) + "1#event", ecranCourbes.coche, "ecranHaspmota")    end
end
ecranCourbes.demarre = ecranCourbes_demarre

# Series visibles (liste montree et case cochee) et axe principal de la liste
def ecranCourbes_applique()
    import global
    import lv
    import ecranCourbes
    var s = ecranCourbes.series
    if (s == nil)    return    end
    var o = global.p2b70._lv_obj
    var l = ecranCourbes.liste
    for i: 0 .. size(s) - 1
        var k = i < 6 ? i : i - 6                 # rang dans sa liste
        o.hide_series(s[i], (i < 6 ? 0 : 1) != l || !ecranCourbes.cases[l][k])
    end
    var haut = l == 1 ? ecranCourbes.MAX_C : ecranCourbes.courbeMax
    if (haut != nil)    o.set_axis_range(lv.CHART_AXIS_PRIMARY_Y, 0, haut)    end
end
ecranCourbes.applique = ecranCourbes_applique

# Regle de la liste p2b5 (valeur {"event", "val", "text"}) : liste choisie
def ecranCourbes_choisit(valeur, declencheur)
    import ecranCourbes
    var i = isinstance(valeur, map) && valeur.find("event") == "changed" ? valeur.find("val") : nil
    if (type(i) != "int" || i < 0 || i > 1)    return    end
    ecranCourbes.liste = i
    ecranCourbes.applique()
end
ecranCourbes.choisit = ecranCourbes_choisit

# Regle d'une case (declencheur "hasp#p2b31#event") : un appui relache coche ou decoche la serie de sa ligne
def ecranCourbes_coche(valeur, declencheur)
    import string
    import ecranCourbes
    if (valeur != "up")    return    end
    var id = string.tolower(string.split(declencheur, "#")[1])         # "p2b31"
    var k = int(id[3]) - 1
    var c = ecranCourbes.cases[ecranCourbes.liste]
    if (k < 0 || k >= size(c))    return    end
    c[k] = !c[k]
    ecranCourbes.applique()
end
ecranCourbes.coche = ecranCourbes_coche

# Ligne r (0 a 5) : case, nom, valeur, unite, de couleur `coul` (serie) ; masquee si `nom` est nil
def ecranCourbes_ligne(e, r, nom, couleurNom, valeur, couleur, unite, coul)
    import ecranCourbes
    var b = "p2b" + str(r + 1)
    for k: 1 .. 4    e(b + str(k), "hidden", nom == nil)    end
    if (nom == nil)    return    end
    var coche = ecranCourbes.cases[ecranCourbes.liste][r]
    e(b + "1", "border_color", coul)
    e(b + "1", "bg_color", coche ? coul : ecranCourbes.FOND)
    e(b + "1", "text", coche ? ecranCourbes.COCHE : "")
    e(b + "2", "text", nom)
    e(b + "2", "text_color", coche ? couleurNom : ecranCourbes.ETEINT)
    e(b + "3", "text", valeur)
    e(b + "3", "text_color", coche ? couleur : ecranCourbes.ETEINT)
    e(b + "4", "text", unite)
end
ecranCourbes.ligne = ecranCourbes_ligne

# Page 2 (chaque seconde) : lignes de la liste montree, etiquettes des axes, puis la courbe
def ecranCourbes_ecrit(m, e)
    import string
    import ecranCourbes
    import ecranDebitsFonctions
    import eauPac
    import pressionCircuit
    var l = ecranCourbes.liste
    var c = ecranDebitsFonctions.COULEURS
    if (l == 0)
        for i: 0 .. 5
            var v = m["voies"][i]
            ecranCourbes.ligne(e, i, v["nom"], (v["etat"] == "normal" || v["etat"] == "arret") ? c["normal"] : c[v["etat"]],
                               v["debit"], c[v["etat"]], v["unite"], ecranDebitsFonctions.SERIES[i])
        end
    else
        var ms = tasmota.millis()
        for i: 0 .. 1
            var x = eauPac.etat(i, ms)
            ecranCourbes.ligne(e, i, eauPac.NOMS[i], c["normal"], x["texte"], x["etat"] == "normal" ? c["normal"] : x["couleur"], "°C",
                               ecranCourbes.SERIES_PAC[i])
        end
        var p = pressionCircuit.etat(ms)
        ecranCourbes.ligne(e, 2, "Pression du circuit", c["normal"], p["texte"], p["etat"] == "normal" ? c["normal"] : p["couleur"], "bar",
                           ecranCourbes.SERIES_PAC[2])
        for i: 3 .. 5    ecranCourbes.ligne(e, i)    end
    end
    e("p2b71", "text", l == 1 ? "60 °C" : string.format("%d L/min", m["courbeMax"] / 100))
    for k: 0 .. 3    e("p2b" + str(72 + k), "text", l == 1 ? ecranCourbes.AXE_PAC[k] : m["axe"]["x" + str(k + 1)])    end
    for k: 76 .. 84    e("p2b" + str(k), "hidden", l == 0)    end
    ecranCourbes.trace(m)
end
ecranCourbes.ecrit = ecranCourbes_ecrit

# Pousse les points pas encore traces de `h` (listes par serie, du plus vieux au plus recent) sur les series s[premiere..]
def ecranCourbes_pousse(o, premiere, h, n)
    import lv
    import ecranCourbes
    var t = size(h[0])
    if (n > t)    n = t    end
    for i: 0 .. size(h) - 1
        for k: t - n .. t - 1
            var v = h[i][k]
            o.set_next_value(ecranCourbes.series[premiere + i], v == nil ? lv.CHART_POINT_NONE : v)
        end
    end
end
ecranCourbes.pousse = ecranCourbes_pousse

# Courbe : nouveaux points des debits (modele) et de la PAC (eauPac), haut de l'axe des debits suivi en liste « Débits »
def ecranCourbes_trace(m)
    import global
    import lv
    import ecranCourbes
    import eauPac
    if (ecranCourbes.series == nil)    return    end
    var o = global.p2b70._lv_obj
    if (m["courbeMax"] != ecranCourbes.courbeMax)
        ecranCourbes.courbeMax = m["courbeMax"]
        if (ecranCourbes.liste == 0)    o.set_axis_range(lv.CHART_AXIS_PRIMARY_Y, 0, m["courbeMax"])    end
    end
    var h = m["historique"]
    var n = m["points"] - ecranCourbes.points
    if (h != nil && n > 0)
        ecranCourbes.pousse(o, 0, h, n)
        ecranCourbes.points = m["points"]
    end
    n = eauPac.points - ecranCourbes.pointsPac
    if (n > 0)
        ecranCourbes.pousse(o, 6, eauPac.histo, n)
        ecranCourbes.pointsPac = eauPac.points
    end
end
ecranCourbes.trace = ecranCourbes_trace

return ecranCourbes
