# Memo d'equilibrage du 7B (plan tasks/plans/debits-pac-deux-cartes.md, A9 ; conception
# docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md, § Les regles, seuils de la recherche §10) : estimateur de
# puissance, λ = (Q/ΣQ) / (P/ΣP), regles R0 a R10, attente apres un reglage, suivi des releves (suit, appele chaque
# seconde : rien sans nouveau releve) et modele lu par la page et la dalle (recalcule a un nouveau releve ou a une action).
# Compile en .bec par demarrage.compile([...], "modules.ecranDebits"). Logs : cible ecranDebits, jamais d'info ici (suit
# tourne dans every_second).

var memoRegles = module("memoRegles")

# Table de l'estimateur de equilibrage.html : [mode, W par metre a 600 mm ou par element (ΔT 50 K), libelle]
memoRegles.TYPES = {
    "a22": ["longueur", 1650, "Acier à panneaux, type 22"], "a21": ["longueur", 1300, "Acier à panneaux, type 21"],
    "a11": ["longueur", 950, "Acier à panneaux, type 11"], "a10": ["longueur", 560, "Acier à panneaux, type 10 (sans ailettes)"],
    "a33": ["longueur", 2350, "Acier à panneaux, type 33"], "f2": ["elements", 50, "Fonte, 2 colonnes"],
    "f3": ["elements", 70, "Fonte, 3 colonnes"], "f4": ["elements", 90, "Fonte, 4 colonnes"], "alu": ["elements", 120, "Aluminium"],
    "connu": ["connu", nil, "Puissance connue (plaque, notice)"]
}
memoRegles.releve = nil        # heure (s) du dernier releve vu par suit
memoRegles.dernier = nil       # dernier conseil calcule par suit
memoRegles.cache = nil         # modele, recalcule quand [version de l'etat, releve] change
memoRegles.vu = nil

def memoRegles_dans(v, b)    return (type(v) == "int" || type(v) == "real") && v >= b[0] && v <= b[1]    end
memoRegles.dans = memoRegles_dans

def memoRegles_somme(q)
    var s = 0.0
    for x: q    if (x != nil)    s += x    end    end
    return s
end
memoRegles.somme = memoRegles_somme

# Puissance du radiateur `r` en W a ΔT 50 K, nil si type inconnu ou valeur hors bornes
def memoRegles_puissance(r)
    import memoRegles
    import memoEquilibrage
    import math
    var t = isinstance(r, map) ? memoRegles.TYPES.find(r.find("type")) : nil
    if (t == nil)    return nil    end
    var b = memoEquilibrage.BORNES
    if (t[0] == "connu")
        if (!memoRegles.dans(r.find("p"), b["p"]) || !memoRegles.dans(r.find("dt"), b["dt"]))    return nil    end
        return r["p"] * math.pow(50.0 / r["dt"], 1.3)
    end
    var lg = t[0] == "longueur"
    var n = lg ? r.find("l") : r.find("e")
    if (!memoRegles.dans(r.find("h"), b["h"]) || !memoRegles.dans(n, b[lg ? "l" : "e"]))    return nil    end
    return t[1] * math.pow(r["h"] / 600.0, 0.8) * (lg ? n / 1000.0 : n)
end
memoRegles.puissance = memoRegles_puissance

# Somme des radiateurs du depart, nil si l'un est inconnu
def memoRegles_puissanceDepart(dep)
    import memoRegles
    var s = 0.0
    for r: dep.find("rads", [])
        var p = memoRegles.puissance(r)
        if (p == nil)    return nil    end
        s += p
    end
    return s > 0 ? s : nil
end
memoRegles.puissanceDepart = memoRegles_puissanceDepart

# Huitiemes de tour d'un pas : |e| sous 0,20 : 1 ; sous 0,40 : 2 ; au-dela : 4
def memoRegles_pas(e)
    import math
    var a = math.abs(e)
    return a < 0.20 ? 1 : (a < 0.40 ? 2 : 4)
end
memoRegles.pas = memoRegles_pas

# λ des 6 departs ; nil pour un depart sans debit (nil ou 0) ou sans puissance ; ΣQ et ΣP sur les departs retenus
def memoRegles_lambdas(q, p)
    var sq = 0.0
    var sp = 0.0
    var garde = []
    for i: 0 .. 5
        garde.push(q[i] != nil && q[i] > 0 && p[i] != nil && p[i] > 0)
        if (garde[i])    sq += q[i]    sp += p[i]    end
    end
    var l = []
    for i: 0 .. 5    l.push(garde[i] ? (q[i] / sq) / (p[i] / sp) : nil)    end
    return l
end
memoRegles.lambdas = memoRegles_lambdas

# Debits retenus a l'instant `now` : une voie muette ou imprecise (mot d'etats, ou moins de 1 L/min) devient nil
def memoRegles_mesures(now)
    import ecranDebitsFonctions
    var d = ecranDebitsFonctions.debits(now)
    var s = ecranDebitsFonctions.etats(now)
    var q = []
    for i: 0 .. 5
        var x = d[i]
        if ((s["muets"][i] || s["imprecis"][i]) || ecranDebitsFonctions.imprecis(x))    x = nil    end
        q.push(x)
    end
    return q
end
memoRegles.mesures = memoRegles_mesures

# λ, puissances, index (λ min) et plus favorise (λ max) parmi les departs dans la plage du capteur (R2 : 2 a 25 L/min)
def memoRegles_analyse(e, q)
    import memoRegles
    import math
    var p = []
    for d: e["departs"]    p.push(memoRegles.puissanceDepart(d))    end
    var l = memoRegles.lambdas(q, p)
    var a = {"p": p, "l": l, "imin": nil, "imax": nil, "ecart": 0.0, "n": 0, "autres": []}
    for i: 0 .. 5
        if (l[i] != nil && q[i] >= 2 && q[i] <= 25)
            a["n"] += 1
            if (a["imin"] == nil || l[i] < l[a["imin"]])    a["imin"] = i    end
            if (a["imax"] == nil || l[i] > l[a["imax"]])    a["imax"] = i    end
            if (math.abs(l[i] - 1) > a["ecart"])    a["ecart"] = math.abs(l[i] - 1)    end
        else
            a["autres"].push(i + 1)
        end
    end
    return a
end
memoRegles.analyse = memoRegles_analyse

# R0 : ΣQ nul, ou en baisse de plus de 50 % sur un releve de moins de 60 s ; sauf R10 : des branches tombees a 0 pendant
# que les autres montent de 0 a 25 %
def memoRegles_r0(q, now)
    import memoRegles
    import memoEquilibrage
    var s = memoRegles.somme(q)
    if (s <= 0)    return true    end
    for p: memoEquilibrage.tampon
        if (p[0] < now && p[0] >= now - 60 && s < 0.5 * p[2])
            var z = 0.0
            for i: 0 .. 5
                if (q[i] == 0 && p[1][i] != nil && p[1][i] > 0)    z += p[1][i]    end
            end
            var autres = p[2] - z
            if (z == 0 || autres <= 0 || s < autres || s >= 1.25 * autres)    return true    end
        end
    end
    return false
end
memoRegles.r0 = memoRegles_r0

# R1 satisfaite : 2 min de releves depuis le debut du tampon, aucun debit qui varie de plus de 5 % (max/min)
def memoRegles_stable(now)
    import memoEquilibrage
    var dep = memoEquilibrage.depuis
    if (dep == nil || now - dep < 120)    return false    end
    for i: 0 .. 5
        var mn = nil
        var mx = nil
        for p: memoEquilibrage.tampon
            var x = p[1][i]
            if (x != nil && x > 0)
                if (mn == nil || x < mn)    mn = x    end
                if (mx == nil || x > mx)    mx = x    end
            end
        end
        if (mn != nil && mx > 1.05 * mn)    return false    end
    end
    return true
end
memoRegles.stable = memoRegles_stable

# Fraction de tour de `n` huitiemes
def memoRegles_fraction(n)
    return n == 2 ? "1/4" : (n == 4 ? "1/2" : (n == 6 ? "3/4" : str(n) + "/8"))
end
memoRegles.fraction = memoRegles_fraction

# Texte d'un conseil avec geste : « Salle de bain : fermer de 1/2 tour »
def memoRegles_texte(c)
    import memoRegles
    import ecranDebitsFonctions
    return ecranDebitsFonctions.nomVoie(c["depart"]) + " : " + (c["sens"] < 0 ? "fermer" : "ouvrir") + " de " + memoRegles.fraction(c["pas"]) + " tour"
end
memoRegles.texte = memoRegles_texte

def memoRegles_avis(regle, texte)    return {"regle": regle, "depart": nil, "sens": nil, "pas": nil, "texte": texte}    end
memoRegles.avis = memoRegles_avis

def memoRegles_geste(regle, d, sens, pas)
    import memoRegles
    var c = {"regle": regle, "depart": d, "sens": sens, "pas": pas}
    c["texte"] = memoRegles.texte(c)
    return c
end
memoRegles.geste = memoRegles_geste

# Conseil a l'instant `now` pour les debits retenus `q` : {"regle", "depart" (nil sans geste), "sens", "pas", "texte"}
def memoRegles_conseil(e, q, now)
    import memoRegles
    import ecranDebitsFonctions
    var nb = 0
    for x: q    if (x != nil)    nb += 1    end    end
    if (nb == 0)    # mot d'etats frais : la liaison est bonne, aucun depart ne circule (6 muets ou sous 1 L/min, circulateur arrete)
        return memoRegles.avis("mesure", ecranDebitsFonctions.etats(now)["frais"] ? "Aucune circulation : départs muets ou sous 1 L/min, aucun conseil."
                                                                                : "Pas de mesure : l'acquisition ne répond pas, aucun conseil.")
    end
    if (memoRegles.r0(q, now))    return memoRegles.avis("R0", "Mesure invalide : ECS, dégivrage ou pompe arrêtée ? Aucun conseil.")    end
    if (!memoRegles.stable(now))    return memoRegles.avis("R1", "Attendre : débits pas encore stables sur 2 min.")    end
    var a = memoRegles.analyse(e, q)
    if (a["n"] < 2)    return memoRegles.avis("mesure", "Moins de 2 départs mesurés dans la plage du capteur : aucun conseil.")    end
    var l = a["l"]
    var imin = a["imin"]
    var imax = a["imax"]
    var go = e["params"]["grandeOuverte"]
    if (a["ecart"] <= (e["sansGain"] >= 2 ? 0.15 : 0.10))
        if (size(a["autres"]) == 0)    return memoRegles.avis("R6", "Équilibré : noter les positions des vannes.")    end
        var noms = []
        for d: a["autres"]    noms.push(ecranDebitsFonctions.nomVoie(d))    end
        return memoRegles.avis("R6", "Équilibré sur " + str(a["n"]) + " départs ; à juger au toucher ou au temps de montée : " + noms.concat(", ") + ".")
    end
    var pos = e["departs"][imin]["pos"]
    if (l[imin] < 0.90 && pos < go)
        var p = memoRegles.pas(l[imin] - 1)
        return memoRegles.geste("R4", imin + 1, 1, p < go - pos ? p : go - pos)
    end
    var regle = "R5"
    var pas = 1
    if (l[imax] > 1.10)
        regle = "R3"
        pas = memoRegles.pas(l[imax] - 1)
    else
        var freinees = true
        for i: 0 .. 5
            if (i != imin && e["departs"][i]["pos"] > go - 4)    freinees = false    end
        end
        if (l[imin] < 0.85 && freinees)
            return memoRegles.avis("R7", "Réseau trop résistant sur " + ecranDebitsFonctions.nomVoie(imin + 1) + " : contrôler filtre, air, boues, tés et diamètre ; option : baisser [A-02].")
        end
    end
    var ouvertes = 0
    for i: 0 .. 5
        if (i != imax && e["departs"][i]["pos"] > 0)    ouvertes += 1    end
    end
    if (ouvertes < 2)    return memoRegles.avis("R9", "Aucune fermeture : il ne resterait pas 2 départs ouverts.")    end
    var mf = e["params"]["minFlow"]
    if (mf != nil && memoRegles.somme(q) < mf * 1.1)    return memoRegles.avis("R9", "Aucune fermeture : débit total trop près du débit minimal de la PAC.")    end
    pos = e["departs"][imax]["pos"]
    if (pos == 0)    return memoRegles.avis("R9", "Aucune fermeture : " + ecranDebitsFonctions.nomVoie(imax + 1) + " est noté fermé ; corriger sa position.")    end
    return memoRegles.geste(regle, imax + 1, -1, pas < pos ? pas : pos)
end
memoRegles.conseil = memoRegles_conseil

# Secondes d'attente avant le conseil suivant : R8 (60 s a froid, 300 s a chaud depuis `dernier`, bornee si `dernier` est
# dans le futur) et 2 min de releves depuis le reglage (R1)
def memoRegles_attente(e, now)
    import memoEquilibrage
    var r8 = e["chaud"] ? 300 : 60
    var d = e["dernier"]
    var a = d <= 0 ? 0 : (now < d ? r8 : r8 - (now - d))
    var dep = memoEquilibrage.depuis
    var b = dep == nil ? 0 : (now < dep ? 120 : 120 - (now - dep))
    a = b > a ? b : a
    return a > 0 ? a : 0
end
memoRegles.attente = memoRegles_attente

# Premiere case non cochee (nil : toutes cochees), et sa phase (5 si toutes cochees)
def memoRegles_etape(e)
    import memoCases
    for c: memoCases.CASES
        if (e["cases"].find(c["n"]) == nil)    return c["n"]    end
    end
    return nil
end
memoRegles.etape = memoRegles_etape

def memoRegles_phase(e)
    import memoRegles
    import memoCases
    var n = memoRegles.etape(e)
    return n == nil ? 5 : memoCases.CASES[memoCases.indice(n)]["phase"]
end
memoRegles.phase = memoRegles_phase

def memoRegles_decoche(e, n)    var j = e["cases"].find(n)    if (j != nil)    e["cases"].remove(j)    end    end
memoRegles.decoche = memoRegles_decoche

# Photo de 3.5 prise : R6 coche 3.6 ; sinon decoche 3.3 a 3.5 et, si une vanne a bouge (`fait` : Fait depuis la photo
# d'avant), compte un tour (sans gain : |e| max baisse de moins de 0,02)
def memoRegles_boucle(e, c, q, fait)
    import memoRegles
    if (c["regle"] == "R6")
        if (e["cases"].find("3.6") == nil)    e["cases"].push("3.6")    end
        return
    end
    for n: ["3.3", "3.4", "3.5"]    memoRegles.decoche(e, n)    end
    if (!fait)    return    end
    var ec = memoRegles.analyse(e, q)["ecart"]
    e["iterations"] += 1
    if (e["ecartPrec"] != nil && e["ecartPrec"] - ec < 0.02)    e["sansGain"] += 1    end
    e["ecartPrec"] = ec
end
memoRegles.boucle = memoRegles_boucle

# Conseil fige rendu caduc par le releve : R0, R1, plus de mesure, ou son depart sorti de la plage du capteur
def memoRegles_caduc(e, c, q)
    var x = q[e["conseil"]["depart"] - 1]
    if (c["regle"] == "R0" || c["regle"] == "R1" || c["regle"] == "mesure")    return c["texte"]    end
    return (x == nil || x < 2 || x > 25) ? "départ exclu ou hors plage" : nil
end
memoRegles.caduc = memoRegles_caduc

# Appele chaque seconde (every_second) : rien sans nouveau releve ; sinon tampon de 2 min, photo attendue, coche de 3.4,
# conseil fige ou rendu caduc
def memoRegles_suit(now)
    import memoRegles
    import memoEquilibrage
    import ecranDebitsFonctions
    import ecranDebitsAcquisition
    var age = ecranDebitsFonctions.age(now)
    if (age == nil)    return    end
    var trel = now - age
    # acquisition muette : constateA ne bouge plus, valeur rend nil apres 2 durees de releve ; traite une fois (releve -1)
    var perime = age > 2 * ecranDebitsAcquisition.fenetre()
    if ((perime ? -1 : trel) == memoRegles.releve)    return    end
    memoRegles.releve = perime ? -1 : trel
    var e = memoEquilibrage.etat()
    var q = memoRegles.mesures(now)
    var ch = false
    if (e["dernier"] > now)    e["dernier"] = now    ch = true    end   # reglage date avant l'heure NTP
    if (perime)
        memoEquilibrage.vide(nil)              # au retour : 2 min de releves avant un conseil (R1)
    else
        var t = memoEquilibrage.tampon
        if (memoEquilibrage.depuis == nil)    memoEquilibrage.depuis = now    end
        t.push([now, q, memoRegles.somme(q)])
        while (size(t) > 1 && t[1][0] <= now - 120)    t.remove(0)    end
    end
    var c = memoRegles.conseil(e, q, now)
    memoRegles.dernier = c
    var phase3 = memoRegles.phase(e) == 3
    var s = e["seance"]
    if (s["photoAttendue"] != nil && trel >= s["photoAttendue"] && ecranDebitsAcquisition.annoncee() == 30)
        var prec = e["photos"]["derniere"] != nil ? e["photos"]["derniere"] : e["photos"]["depart"]
        var fait = prec == nil ? e["dernier"] > 0 : e["dernier"] > prec["t"]
        var ph = {"t": trel, "q": q, "l": memoRegles.analyse(e, q)["l"]}
        e["photos"][e["photos"]["depart"] == nil ? "depart" : "derniere"] = ph
        s["photoAttendue"] = nil
        if (phase3 && e["cases"].find("3.5") != nil)    memoRegles.boucle(e, c, q, fait)    end
        ch = true
    end
    var libre = memoRegles.attente(e, now) == 0
    if (e["cases"].find("3.3") != nil && e["cases"].find("3.4") == nil && libre && c["regle"] != "R0" && c["regle"] != "R1" && c["regle"] != "mesure")
        e["cases"].push("3.4")
        ch = true
    end
    var ram = false                    # conseil fige ou annule : en RAM, ecrit avec le prochain vrai changement
    var annule = false                 # jamais remplace dans le releve qui l'annule ; l'annonce reste jusqu'a Fait
    if (e["conseil"] != nil)
        var pourquoi = memoRegles.caduc(e, c, q)
        if (pourquoi != nil)
            e["conseil"] = nil
            memoEquilibrage.annonce = "Conseil annulé : " + pourquoi
            annule = true
            ram = true
        end
    end
    if (!annule && e["conseil"] == nil && phase3 && e["cases"].find("3.3") == nil && libre && c["depart"] != nil)
        e["conseil"] = {"depart": c["depart"], "sens": c["sens"], "pas": c["pas"], "regle": c["regle"]}
        ram = true
        ecranDebitsFonctions.log("MEMO_EQUILIBRAGE: conseil " + c["regle"] + " : " + c["texte"] + " !", LOG_LEVEL_DEBUG)
    end
    if (ch || ram)    memoEquilibrage.change(!ch)    end
end
memoRegles.suit = memoRegles_suit

# Bloc du conseil : fige ; sinon, pendant l'attente, le dernier applique (grise) ; sinon l'avis du dernier releve
def memoRegles_blocConseil(e, att, phase3)
    import memoRegles
    import memoEquilibrage
    var c = e["conseil"]                # sens et pas : la dalle en tire la position visee (« 3 tours à 2 tours 1/2 »)
    if (c != nil)    return {"texte": memoRegles.texte(c), "depart": c["depart"], "grise": false, "sens": c["sens"], "pas": c["pas"]}    end
    var p = memoEquilibrage.conseilPrecedent
    if (att > 0 && p != nil)    return {"texte": memoRegles.texte(p), "depart": p["depart"], "grise": true, "sens": p["sens"], "pas": p["pas"]}    end
    var d = memoRegles.dernier
    if (d == nil || (!phase3 && d["depart"] != nil))    return {"texte": "", "depart": nil, "grise": false, "sens": nil, "pas": nil}    end
    return {"texte": d["texte"], "depart": d["depart"], "grise": d["depart"] != nil, "sens": d["sens"], "pas": d["pas"]}
end
memoRegles.blocConseil = memoRegles_blocConseil

# Modele de la page et de la dalle a l'instant `now`
def memoRegles_modele(now)
    import memoRegles
    import memoEquilibrage
    import ecranDebitsFonctions
    var e = memoEquilibrage.etat()
    var cle = [memoEquilibrage.version, memoRegles.releve]
    if (memoRegles.cache == nil || memoRegles.vu != cle)
        var q = memoRegles.mesures(now)
        var a = memoRegles.analyse(e, q)
        import ecranDebitsAcquisition
        var notes = memoEquilibrage.annonce == nil ? [] : [memoEquilibrage.annonce]
        if (e["seance"]["photoAttendue"] != nil && ecranDebitsAcquisition.annoncee() != 30)
            notes.push("Séance : photo en attente, relevé de 30 s pas encore annoncé par l'acquisition")
        end
        var deps = []
        var etape = memoRegles.etape(e)
        var ph = e["photos"]["derniere"]
        for i: 0 .. 5
            var l = a["l"][i]
            var nom = ecranDebitsFonctions.nomVoie(i + 1)
            var mot = l == nil ? "?" : (l > 1.10 ? "Trop d'eau" : (l < 0.90 ? "Pas assez" : "Bon"))
            var pos = e["departs"][i]["pos"]
            if (q[i] == 0 && pos > 0)
                mot = "Sans débit ?"
                notes.push(nom + " : départ sans débit : vanne, tête thermostatique ou air ?")
            end
            if (etape == "4.3" && ph != nil && l != nil && ph["l"][i] != nil && (l > ph["l"][i] * 1.15 || l < ph["l"][i] * 0.85))
                notes.push(nom + " : λ bouge de plus de 15 % depuis la dernière photo")
            end
            deps.push({"nom": nom, "q": q[i], "lambda": l, "ecart": l == nil ? nil : l - 1, "mot": mot,
                "couleur": l == nil ? "exclu" : (i == a["imax"] ? "max" : (i == a["imin"] ? "idx" : (l > 1.10 ? "hi" : (l < 0.90 ? "lo" : "ok")))),
                "position": pos, "horsPlage": q[i] != nil && q[i] > 0 && (q[i] < 2 || q[i] > 25), "exclu": l == nil, "puissance": a["p"][i]})
        end
        memoRegles.cache = {"phase": memoRegles.phase(e), "etape": etape, "cochees": e["cases"], "departs": deps,
            "simulation": ecranDebitsFonctions.etats(now)["simulation"], "message": notes.concat(" ; "), "photos": e["photos"],
            "params": e["params"], "chaud": e["chaud"], "puissancesDefaut": e["cases"].find("1.6") == nil, "iterations": e["iterations"]}
        memoRegles.vu = cle
    end
    var m = memoRegles.cache
    m["attente"] = memoRegles.attente(e, now)
    m["conseil"] = memoRegles.blocConseil(e, m["attente"], m["phase"] == 3)
    return m
end
memoRegles.modele = memoRegles_modele

# Retourne le module lors de l'importation
return memoRegles
