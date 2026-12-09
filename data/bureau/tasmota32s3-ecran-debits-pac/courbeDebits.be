# Courbe des debits de l'ecran 7B (plan tasks/plans/debits-pac-deux-cartes.md, A9f, demande du 2026-12-08, maquette B de
# outils_docs/ecran_debits_7B/maquettes_reglages_courbe.html) : duree affichee reglable, modules.ecranDebits.courbe en minutes
# (DUREES), par ReglageEcranDebits courbe <min>, la ligne « Courbe des débits » de la page 3 et celle de la page d'accueil.
# POINTS points ; un point = moyenne des debits lus chaque seconde depuis le point precedent (donc des releves, ponderes par
# leur duree), le premier tout de suite. Changer la duree vide la courbe. Remplace, sur cette carte, l'historique de
# ecranFonctions (pas fixe de 30 s, solidifie) : ce module n'a besoin que du FS. Cadence sur tasmota.millis() (l'heure saute
# a la synchro NTP). Appele par ecranDebitsFonctions.modele chaque seconde. Logs : aucun (cible ecranDebits si besoin).
var courbeDebits = module("courbeDebits")

courbeDebits.DUREES = [30, 60, 120, 360, 720]   # minutes : 30 min, 1 h, 2 h, 6 h, 12 h
courbeDebits.DEFAUT = 30
courbeDebits.POINTS = 60                        # = point_count du chart p2b70
courbeDebits.histo = nil      # listes de POINTS entiers (centiemes de L/min) par voie, du plus vieux au plus recent, nil = inconnu
courbeDebits.points = 0       # points ajoutes depuis le demarrage, + POINTS a chaque vidage : l'interface repousse toute la courbe
courbeDebits.debut = nil      # tasmota.millis() du dernier point (nil : le prochain echantillon fait un point tout de suite)
courbeDebits.sommes = nil     # par voie : [somme, nombre] des valeurs connues depuis le dernier point
courbeDebits.dureeVue = nil   # duree du dernier echantillon : une autre duree vide la courbe

# Duree affichee en minutes : le reglage du persist s'il est dans DUREES, DEFAUT sinon
def courbeDebits_duree()
    import ecranDebitsFonctions
    import courbeDebits
    var d = ecranDebitsFonctions.reglage("courbe")
    return courbeDebits.DUREES.find(d) != nil ? d : courbeDebits.DEFAUT
end
courbeDebits.duree = courbeDebits_duree

# Duree voisine de `d` dans DUREES (sens = signe de `pas`), nil a la borne ou si `d` n'est pas dans la liste (boutons - / +)
def courbeDebits_voisine(d, pas)
    import courbeDebits
    var i = courbeDebits.DUREES.find(d)
    if (i == nil)    return nil    end
    i += pas < 0 ? -1 : 1
    return (i < 0 || i >= size(courbeDebits.DUREES)) ? nil : courbeDebits.DUREES[i]
end
courbeDebits.voisine = courbeDebits_voisine

# Texte d'une duree : "30 min", "1 h", "2 h 30"
def courbeDebits_texte(d)
    import string
    if (d < 60)    return str(d) + " min"    end
    return d % 60 == 0 ? str(d / 60) + " h" : string.format("%d h %02d", d / 60, d % 60)
end
courbeDebits.texte = courbeDebits_texte

# Etiquettes de l'axe du temps (p2b72 a p2b75) : {"x1": "-2 h", "x2": "-1 h 20", "x3": "-40 min", "x4": "maint."}
def courbeDebits_axe()
    import courbeDebits
    var d = courbeDebits.duree()
    return {"x1": "-" + courbeDebits.texte(d), "x2": "-" + courbeDebits.texte(d * 2 / 3), "x3": "-" + courbeDebits.texte(d / 3),
            "x4": "maint."}
end
courbeDebits.axe = courbeDebits_axe

# Courbe vide de `n` voies ; en remplacement d'une courbe, points avance de POINTS : l'interface pousse POINTS valeurs inconnues
def courbeDebits_vide(n)
    import courbeDebits
    var h = []
    var s = []
    for i: 1 .. n
        var l = []
        l.resize(courbeDebits.POINTS)
        h.push(l)
        s.push([0, 0])
    end
    if (courbeDebits.histo != nil)    courbeDebits.points += courbeDebits.POINTS    end   # 1re courbe : rien n'est encore trace
    courbeDebits.histo = h
    courbeDebits.sommes = s
    courbeDebits.debut = nil
end
courbeDebits.vide = courbeDebits_vide

# Echantillon de la seconde (`valeurs` : un entier ou nil par voie, `ms` : tasmota.millis()) ; true si un point a ete ajoute.
# Point = moyenne arrondie des valeurs connues lues apres le point precedent, nil si aucune ; pas = duree * 60000 / POINTS ms
def courbeDebits_echantillonne(valeurs, ms)
    import courbeDebits
    var d = courbeDebits.duree()
    if (d != courbeDebits.dureeVue || courbeDebits.histo == nil || size(courbeDebits.histo) != size(valeurs))
        courbeDebits.vide(size(valeurs))
        courbeDebits.dureeVue = d
    end
    if (ms == courbeDebits.debut)    return false    end   # lecture de la milliseconde du point : deja dans ce point
    var s = courbeDebits.sommes
    for i: 0 .. size(valeurs) - 1
        if (valeurs[i] != nil)    s[i][0] += valeurs[i]    s[i][1] += 1    end
    end
    var a = courbeDebits.debut
    if (a != nil && ms >= a && ms - a < d * 60000 / courbeDebits.POINTS)    return false    end
    courbeDebits.debut = ms
    for i: 0 .. size(valeurs) - 1
        var l = courbeDebits.histo[i]
        l.remove(0)
        l.push(s[i][1] > 0 ? (s[i][0] + s[i][1] / 2) / s[i][1] : nil)
        s[i] = [0, 0]
    end
    courbeDebits.points += 1
    return true
end
courbeDebits.echantillonne = courbeDebits_echantillonne

# Plus grande valeur connue de la courbe (0 si vide)
def courbeDebits_plusGrand()
    import courbeDebits
    var m = 0
    for l: (courbeDebits.histo == nil ? [] : courbeDebits.histo)
        for v: l
            if (v != nil && v > m)    m = v    end
        end
    end
    return m
end
courbeDebits.plusGrand = courbeDebits_plusGrand

# Detail de l'aide « ReglageEcranDebits courbe » (appele par ecranDebitsAide.aide)
def courbeDebits_aide()
    return ["Parametre : duree affichee par la courbe des debits (page Courbes), en minutes : 30, 60, 120, 360 ou 720.",
            "Effet : 60 points, chacun la moyenne des releves depuis le precedent ; changer la duree vide la courbe.",
            "Sauvegarde : modules ecranDebits courbe (persist.save). Aussi par la page Reglages de l'ecran et la page d'accueil.",
            "Exemple : ReglageEcranDebits courbe 120"]
end
courbeDebits.aide = courbeDebits_aide

return courbeDebits
