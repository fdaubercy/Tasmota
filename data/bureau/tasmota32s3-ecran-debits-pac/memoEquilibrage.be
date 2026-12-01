# Memo d'equilibrage du 7B (plan tasks/plans/debits-pac-deux-cartes.md, A9 ; conception
# docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md) : l'etat du memo, son fichier et les actions de la page
# et de la dalle. Etat hors persist, dans /json/memoEquilibrage.json (exception datee du §3 bis de SOLIDIFICATION_BERRY.md :
# un envoi du FS par la page Build remplace le persist, pas ce fichier). Lu une fois ; ecrit 5 s apres la derniere action
# (timer unique "memoEcriture", jamais dans un toucher ni dans la page) ; illisible : valeurs par defaut, fichier garde
# sous .illisible. Positions des vannes en huitiemes de tour depuis fermee. Compile en .bec par
# demarrage.compile([...], "modules.ecranDebits"). Logs : cible ecranDebits (ecranDebitsFonctions.log).

var memoEquilibrage = module("memoEquilibrage")

memoEquilibrage.FICHIER = "/json/memoEquilibrage.json"
memoEquilibrage.DELAI_ECRITURE = 5000     # ms apres la derniere action
memoEquilibrage.BORNES = {"h": [150, 2200], "l": [200, 3500], "e": [1, 60], "p": [50, 10000], "dt": [10, 80]}
memoEquilibrage.e = nil                   # etat charge
memoEquilibrage.version = 0               # monte a chaque changement : le modele de memoRegles se recalcule
memoEquilibrage.tampon = []               # releves en RAM : [t (s), 6 debits ou nil, somme], vide a chaque reglage de vanne
memoEquilibrage.depuis = nil              # debut du tampon (s) : 2 min de releves depuis le dernier reglage (R1)
memoEquilibrage.conseilPrecedent = nil    # dernier conseil applique (Fait), affiche grise pendant l'attente
memoEquilibrage.annonce = nil             # conseil fige annule par un releve : pourquoi, affiche jusqu'au Fait suivant

# Etat par defaut : radiateur 1 de chaque depart repris de DEFAUT_RAD de equilibrage.html (acier 22, 600 mm de haut)
def memoEquilibrage_defaut()
    var dep = []
    for l: [800, 800, 1000, 1100, 1200, 1400]
        dep.push({"rads": [{"type": "a22", "h": 600, "l": l, "e": 10, "p": 1500, "dt": 50}], "pos": 24})
    end
    return {"v": 1, "departs": dep, "cases": [], "chaud": false, "dernier": 0, "conseil": nil, "iterations": 0, "sansGain": 0,
        "ecartPrec": nil, "photos": {"depart": nil, "derniere": nil}, "seance": {"ouverte": false, "fenetreAvant": 10, "photoAttendue": nil},
        "params": {"grandeOuverte": 24, "minFlow": nil}}
end
memoEquilibrage.defaut = memoEquilibrage_defaut

# true si `e` a la forme du schema v1 (6 departs de 1 a 4 radiateurs, listes et maps a leur place)
def memoEquilibrage_valide(e)
    if (!isinstance(e, map) || e.find("v") != 1 || !isinstance(e.find("departs"), list) || size(e["departs"]) != 6)    return false    end
    for d: e["departs"]
        if (!isinstance(d, map) || !isinstance(d.find("rads"), list) || size(d["rads"]) < 1 || size(d["rads"]) > 4 || type(d.find("pos")) != "int")    return false    end
    end
    for k: ["photos", "seance", "params"]
        if (!isinstance(e.find(k), map))    return false    end
    end
    return isinstance(e.find("cases"), list) && type(e.find("dernier")) == "int" && type(e["params"].find("grandeOuverte")) == "int"
end
memoEquilibrage.valide = memoEquilibrage_valide

# Lit le fichier (ou sa copie .tmp d'une ecriture interrompue) ; absent : defauts ; illisible : defauts, fichier renomme
def memoEquilibrage_charge()
    import memoEquilibrage
    import ecranDebitsFonctions
    import json
    import path
    var f = memoEquilibrage.FICHIER
    var src = path.exists(f) ? f : (path.exists(f + ".tmp") ? f + ".tmp" : nil)
    if (src == nil)    return memoEquilibrage.defaut()    end
    var e = nil
    try
        var h = open(src, "r")
        e = json.load(h.read())
        h.close()
    except .. end
    if (memoEquilibrage.valide(e))    return e    end
    var garde = f + ".illisible"
    var ok = path.rename(src, garde)
    ecranDebitsFonctions.log("MEMO_EQUILIBRAGE_ERREUR: " + src + " illisible, " + (ok ? "garde sous " + garde : "NON renomme") + ", valeurs par defaut !", LOG_LEVEL_ERREUR)
    return memoEquilibrage.defaut()
end
memoEquilibrage.charge = memoEquilibrage_charge

# Etat du memo, charge au premier appel
def memoEquilibrage_etat()
    import memoEquilibrage
    if (memoEquilibrage.e == nil)    memoEquilibrage.e = memoEquilibrage.charge()    end
    return memoEquilibrage.e
end
memoEquilibrage.etat = memoEquilibrage_etat

# Vide le tampon des releves : 2 min de releves a compter de `now` (nil : du prochain releve)
def memoEquilibrage_vide(now)
    import memoEquilibrage
    memoEquilibrage.tampon = []
    memoEquilibrage.depuis = now
end
memoEquilibrage.vide = memoEquilibrage_vide

# Changement de l'etat : modele a recalculer, ecriture repoussee a 5 s apres le dernier changement ; `enRam` : sans ecriture
# (conseil fige ou annule par un releve : 29 ecritures par heure mesurees sinon, debits qui oscillent en phase 3)
def memoEquilibrage_change(enRam)
    import memoEquilibrage
    memoEquilibrage.version += 1
    if (enRam)    return    end
    tasmota.remove_timer("memoEcriture")
    tasmota.set_timer(memoEquilibrage.DELAI_ECRITURE, memoEquilibrage.ecrit, "memoEcriture")
end
memoEquilibrage.change = memoEquilibrage_change

# Ecrit l'etat dans un .tmp puis le renomme : une coupure pendant l'ecriture laisse l'ancien fichier ou le .tmp entier
def memoEquilibrage_ecrit()
    import memoEquilibrage
    import ecranDebitsFonctions
    import json
    import path
    var f = memoEquilibrage.FICHIER
    try
        var texte = json.dump(memoEquilibrage.etat())
        var h = open(f + ".tmp", "w")
        h.write(texte)
        h.close()
        h = open(f + ".tmp", "r")              # FS plein : .tmp court jete, l'ancien fichier reste (energieFonctions)
        var n = h.size()
        h.close()
        if (n != size(texte))    path.remove(f + ".tmp")    raise "io_error", "ecriture incomplete (FS plein ?)"    end
        if (!path.rename(f + ".tmp", f))
            path.remove(f)
            if (!path.rename(f + ".tmp", f))    raise "io_error", "renommage de " + f + ".tmp refuse"    end
        end
    except .. as e, m
        ecranDebitsFonctions.log("MEMO_EQUILIBRAGE_ERREUR: etat non ecrit : " + str(e) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
    end
end
memoEquilibrage.ecrit = memoEquilibrage_ecrit

# Entier de `x` (int de la dalle, ou chaine du POST ecrite sans signe superflu ni zero de tete) dans [mini, maxi], sinon nil
def memoEquilibrage_entier(x, mini, maxi)
    var i = type(x) == "int" ? x : (type(x) == "string" && str(int(x)) == x ? int(x) : nil)
    return (i != nil && i >= mini && i <= maxi) ? i : nil
end
memoEquilibrage.entier = memoEquilibrage_entier

# Coche ou decoche la case `n` ; une case eclair cochee lance sa commande (refusee en simulation)
def memoEquilibrage_cocher(e, n, simu, now)
    import memoCases
    import memoEquilibrage
    import ecranDebitsAcquisition
    var i = memoCases.indice(n)
    if (i == nil)    return "case inconnue"    end
    var j = e["cases"].find(n)
    if (j != nil)    e["cases"].remove(j)    return nil    end
    var cmd = memoCases.CASES[i]["cmd"]
    if (cmd != nil && simu)    return "simulation : débits fictifs, commande refusée"    end
    var s = e["seance"]
    if (cmd == "o")
        var avant = s["ouverte"] ? s["fenetreAvant"] : ecranDebitsAcquisition.fenetre()
        if (!ecranDebitsAcquisition.demandeFenetre(30, 0))    return "acquisition injoignable : relevé de 30 s non demandé"    end
        s["fenetreAvant"] = avant
        s["ouverte"] = true
    elif (cmd == "p")
        s["photoAttendue"] = now
    elif (cmd == "f")
        if (!ecranDebitsAcquisition.demandeFenetre(s["fenetreAvant"], 0))    return "acquisition injoignable : durée d'avant non redemandée"    end
        s["ouverte"] = false
        s["photoAttendue"] = nil
    elif (n == "1.4")
        for d: e["departs"]    d["pos"] = e["params"]["grandeOuverte"]    end
    elif (n == "2.2" || n == "4.1" || n == "2.4" || n == "4.2")
        e["chaud"] = n == "2.4" || n == "4.2"
    end
    e["cases"].push(n)
    return nil
end
memoEquilibrage.cocher = memoEquilibrage_cocher

# Fait : applique le conseil fige a sa vanne, date le reglage, vide le tampon, coche 3.3
def memoEquilibrage_fait(e, simu, now)
    import memoEquilibrage
    var c = e["conseil"]
    if (simu)    return "simulation : débits fictifs, ne touchez pas aux vannes"    end
    if (c == nil)    return "pas de conseil pour l'instant"    end
    var d = e["departs"][c["depart"] - 1]
    var p = d["pos"] + c["sens"] * c["pas"]
    d["pos"] = p < 0 ? 0 : (p > e["params"]["grandeOuverte"] ? e["params"]["grandeOuverte"] : p)
    e["dernier"] = now
    memoEquilibrage.vide(now)
    memoEquilibrage.conseilPrecedent = c
    memoEquilibrage.annonce = nil
    e["conseil"] = nil
    if (e["cases"].find("3.3") == nil)    e["cases"].push("3.3")    end
    return nil
end
memoEquilibrage.fait = memoEquilibrage_fait

# Champ `champ` du radiateur `k` (1 a 4) du depart `d` ; k = nombre de radiateurs + 1 en ajoute un, type « aucun » le retire
def memoEquilibrage_radiateur(e, a)
    import memoEquilibrage
    import memoRegles
    var d = memoEquilibrage.entier(a.find("d"), 1, 6)
    if (d == nil)    return "départ inconnu"    end
    var rads = e["departs"][d - 1]["rads"]
    var k = memoEquilibrage.entier(a.find("k"), 1, size(rads) < 4 ? size(rads) + 1 : 4)
    var champ = a.find("champ")
    var v = a.find("v")
    if (k == nil)    return "radiateur inconnu"    end
    if (champ == "type")
        if (v == "aucun" && k > 1 && k <= size(rads))    rads.remove(k - 1)    return nil    end
        if (!memoRegles.TYPES.contains(v))    return "type inconnu"    end
    else
        var b = memoEquilibrage.BORNES.find(champ)
        v = b == nil ? nil : memoEquilibrage.entier(v, b[0], b[1])
        if (v == nil)    return "valeur refusée"    end
    end
    if (k > size(rads))    rads.push({"type": "a22", "h": 600, "l": 1000, "e": 10, "p": 1000, "dt": 50})    end
    rads[k - 1][champ] = v
    return nil
end
memoEquilibrage.radiateur = memoEquilibrage_radiateur

# Parametre grandeOuverte (8 a 48 huitiemes, par demi-tour) ou minFlow (L/min, 0 = inconnu)
def memoEquilibrage_parametre(e, a)
    import memoEquilibrage
    var p = e["params"]
    var nom = a.find("nom")
    if (nom == "grandeOuverte")
        var v = memoEquilibrage.entier(a.find("v"), 8, 48)
        if (v == nil || v % 4 != 0)    return "grande ouverte : 8 à 48 huitièmes, par demi-tour"    end
        for d: e["departs"]
            d["pos"] = d["pos"] == p["grandeOuverte"] ? v : (d["pos"] > v ? v : d["pos"])   # grande ouverte le reste
        end
        p["grandeOuverte"] = v
    elif (nom == "minFlow")
        var v = memoEquilibrage.entier(a.find("v"), 0, 60)
        if (v == nil)    return "débit minimal : 0 à 60 L/min"    end
        p["minFlow"] = v == 0 ? nil : v
    else
        return "paramètre inconnu"
    end
    return nil
end
memoEquilibrage.parametre = memoEquilibrage_parametre

# Action de la page (map de chaines du POST) ou de la dalle (entiers) : nil si faite, sinon le message du refus (etat inchange)
def memoEquilibrage_agit(action, a, now)
    import memoEquilibrage
    import ecranDebitsFonctions
    var e = memoEquilibrage.etat()
    var simu = ecranDebitsFonctions.etats(now)["simulation"]
    var r = "action inconnue"
    if (action == "cocher")
        r = memoEquilibrage.cocher(e, a.find("n"), simu, now)
    elif (action == "fait")
        r = memoEquilibrage.fait(e, simu, now)
    elif (action == "radiateur")
        r = memoEquilibrage.radiateur(e, a)
    elif (action == "position")
        var d = memoEquilibrage.entier(a.find("d"), 1, 6)
        var v = memoEquilibrage.entier(a.find("v"), 0, e["params"]["grandeOuverte"])
        r = simu ? "simulation : débits fictifs, ne touchez pas aux vannes" : ((d == nil || v == nil) ? "position refusée" : nil)
        if (r == nil)    e["departs"][d - 1]["pos"] = v    end
    elif (action == "chaud")
        var v = memoEquilibrage.entier(a.find("v"), 0, 1)
        r = v == nil ? "phase refusée" : nil
        if (r == nil)    e["chaud"] = v == 1    end
    elif (action == "parametre")
        r = memoEquilibrage.parametre(e, a)
    elif (action == "nouvelle")
        e["cases"] = []
        e["conseil"] = nil
        e["photos"] = {"depart": nil, "derniere": nil}
        e["iterations"] = 0
        e["sansGain"] = 0
        e["ecartPrec"] = nil
        e["seance"]["photoAttendue"] = nil
        memoEquilibrage.conseilPrecedent = nil
        memoEquilibrage.annonce = nil
        r = nil
    end
    if (r != nil)    return r    end
    memoEquilibrage.change()
    ecranDebitsFonctions.log("MEMO_EQUILIBRAGE: " + str(action) + " fait !", LOG_LEVEL_INFO)
    return nil
end
memoEquilibrage.agit = memoEquilibrage_agit

# Retourne le module lors de l'importation
return memoEquilibrage
