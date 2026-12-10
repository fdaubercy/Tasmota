# Outils communs des bancs du memo d'equilibrage du 7B (banc_memo.be, plan debits-pac-deux-cartes A9) : faux firmware
# (tasmota, path sur de vrais fichiers), faux ecranDebitsFonctions et ecranDebitsAcquisition, jeu de la maquette et aides
# des cas. Copie par le banc dans <sortie>/modules et importe comme module bancMemo (berry.exe compile en strict : pas
# de load() d'un fichier de globales).
import global
import os
import string
import math
import sys

var b = module("bancMemo")

# Jeu de la maquette (DEP de maquettes_memo.html) : puissances, debits (sigma 21,3 L/min, 9 700 W), huitiemes de tour
b.P_DEP = [1800, 3200, 900, 1400, 1100, 1300]
b.Q_DEP = [4.6, 5.9, 3.4, 2.9, 2.1, 2.4]
b.POS_DEP = [24, 24, 24, 22, 24, 24]
b.LAMBDA_DEP = [1.164, 0.840, 1.720, 0.943, 0.869, 0.841]   # calcules a la main : (Q/21,3) / (P/9700)
b.NOW = 1800000000
b.SANS = {"frais": true, "muets": [false, false, false, false, false, false], "imprecis": [false, false, false, false, false, false], "simulation": false, "equilibrage": false}
b.F = nil                                                     # fichier d'etat du banc (dossier de sortie)

b.lis = def (chemin)    var f = open(chemin, "r")    var t = f.read()    f.close()    return t    end
b.ecris = def (chemin, texte)    var f = open(chemin, "w")    f.write(texte)    f.close()    end
b.existe = def (chemin)    try    open(chemin, "r").close()    return true    except ..    return false    end    end
b.verifie = def (nom, cond)
    print((cond ? "  OK    " : "  ECHEC ") + nom)
    if (!cond)    global.ok = false    end
end
b.pres = def (a, c, tol)    return a != nil && c != nil && math.abs(a - c) <= tol    end
b.erreurs = def ()    var n = 0    for l: global.JOURNAL    if (l[1] == 1)    n += 1    end    end    return n    end
b.ecritures = def ()    var n = 0    for k: global.TIMERS.keys()    if (string.find(str(k), "memoEcriture") == 0)    n += 1    end    end    return n    end
b.somme = def (q)    var s = 0.0    for x: q    if (x != nil)    s += x    end    end    return s    end

# Faux firmware et faux modules du 7B dans <sortie>/modules, copie des 3 modules du memo depuis `modules`
b.prepare = def (sortie, modules)
    import bancMemo
    var ecris = bancMemo.ecris
    # comme ecranDebitsFonctions::valeur : releve date de global.TREL (constateA), perime apres 2 durees de releve
    ecris(sortie + "/modules/ecranDebitsFonctions.be", "import global\nvar e = module('ecranDebitsFonctions')\ne.NB_VOIES = 6\n" +
          "e.perime = def (now) return global.TREL == nil || now - global.TREL > 2 * (global.ANNONCEE != nil ? global.ANNONCEE : 10) end\n" +
          "e.debits = def (now) return e.perime(now) ? [nil, nil, nil, nil, nil, nil] : global.Q end\n" +
          "e.etats = def (now) return e.perime(now) ? {'frais': false, 'muets': [false, false, false, false, false, false], 'imprecis': [false, false, false, false, false, false], 'simulation': false, 'equilibrage': false} : global.ETATS end\n" +
          "e.age = def (now) return global.TREL == nil ? nil : now - global.TREL end\n" +
          "e.nomVoie = def (n) return global.NOMS[n - 1] end\ne.imprecis = def (q) return q != nil && q > 0 && q < 1 end\n" +
          "e.log = def (m, n) global.JOURNAL.push([m, n]) end\n" +
          "e.echecPression = def (o, er, m) global.JOURNAL.push(['PRESSION_CIRCUIT_ERREUR: partie omise (' + o + ')', 1]) end\n" +
          "e.retabliPression = def (o) end\nreturn e\n")
    ecris(sortie + "/modules/ecranDebitsAcquisition.be", "import global\nvar a = module('ecranDebitsAcquisition')\n" +
          "a.annoncee = def () return global.ANNONCEE end\na.fenetre = def () return global.ANNONCEE != nil ? global.ANNONCEE : 10 end\n" +
          "a.affichee = def () return global.ANNONCEE != nil ? global.ANNONCEE : 10 end\n" +
          "a.demandeFenetre = def (s, d) global.DEMANDES.push(s) return global.RELAIS_OK end\n" +
          "a.equilibre = def (v) global.EQUILIBRES.push(v) return global.RELAIS_OK end\n" +
          "a.boutonEquilibrage = def (x) return x ? 'Arrêter la mesure rapide' : 'Lancer la mesure rapide' end\nreturn a\n")
    # path de Tasmota sur de vrais fichiers du dossier de sortie (rename : copie puis suppression, refuse si la source manque)
    ecris(sortie + "/modules/path.be", "import os\nvar p = module('path')\n" +
          "p.exists = def (f) try open(f, 'r').close() return true except .. return false end end\n" +
          "p.remove = def (f) try os.remove(f) return true except .. return false end end\n" +
          "p.rename = def (s, d) try var f = open(s, 'r') var t = f.read() f.close() f = open(d, 'w') f.write(t) f.close() os.remove(s) return true except .. return false end end\nreturn p\n")
    # pression du circuit (A9e, son banc : banc_pression_circuit.py) : reglages par defaut, journal dans global.JOURNAL
    ecris(sortie + "/modules/ecranFonctions.be", "var e = module('ecranFonctions')\ne.persist = def () return {} end\nreturn e\n")
    var fauxLog = module("logFonctions")
    fauxLog.log = def (m, n, c) global.JOURNAL.push([m, n]) end
    global.logFonctions = fauxLog
    for m: ["memoCases", "memoEquilibrage", "memoRegles", "memoPage", "debitsVue", "pressionCircuit"]
        var t = nil
        try    t = bancMemo.lis(modules + "/" + m + ".be")    except ..    print("  ECHEC module absent : " + modules + "/" + m + ".be")    global.ok = false    end
        if (t != nil)    ecris(sortie + "/modules/" + m + ".be", t)    end
    end
    bancMemo.F = sortie + "/memoEquilibrage.json"
    global.JOURNAL = []
    global.LOG_LEVEL_ERREUR = 1
    global.LOG_LEVEL_INFO = 2
    global.LOG_LEVEL_DEBUG = 3
    global.LOG_LEVEL_DEBUG_PLUS = 4
    global.boolMute = true
    global.NOMS = ["Cuisine + WC", "Salon + Salle à manger", "Salle de bain", "Chambre parentale", "Chambre Camille", "Chambre Axel & Gaël"]
    var t = module("tasmota")
    t.rtc = def () return {"local": global.T} end
    t.millis = def () return global.T * 1000 end
    t.set_timer = def (ms, f, id) var k = id  while global.TIMERS.contains(k)  k = str(k) + "+"  end  global.TIMERS[k] = [ms, f] end
    t.remove_timer = def (id) var k = id  while global.TIMERS.contains(k)  global.TIMERS.remove(k)  k = str(k) + "+"  end end
    global.tasmota = t
    bancMemo.neuf()
end

# Etat neuf : fichier efface, rien en memoire, horloge, mesures et relais remis
b.neuf = def ()
    import bancMemo
    for f: [bancMemo.F, bancMemo.F + ".tmp", bancMemo.F + ".illisible"]    try    os.remove(f)    except .. end    end
    try
        import memoEquilibrage
        import memoRegles
        memoEquilibrage.FICHIER = bancMemo.F
        memoEquilibrage.e = nil
        memoEquilibrage.vide(nil)
        memoEquilibrage.conseilPrecedent = nil
        memoEquilibrage.annonce = nil
        memoRegles.releve = nil
        memoRegles.cache = nil
        memoRegles.dernier = nil
    except .. end                                                 # modules absents : le banc le dit deja
    global.TIMERS = {}
    global.DEMANDES = []
    global.EQUILIBRES = []                                        # cibles passees a ecranDebitsAcquisition.equilibre (mesure rapide, A6b)
    global.RELAIS_OK = true
    global.JOURNAL = []
    global.ETATS = bancMemo.SANS
    global.ANNONCEE = 10
    global.T = bancMemo.NOW
    global.TREL = bancMemo.NOW
end

# Etat de la maquette : un radiateur « connu » par depart (puissance exacte), positions DEP ; phase 3 si demande
b.maquette = def (phase3)
    import bancMemo
    import memoEquilibrage
    bancMemo.neuf()
    var e = memoEquilibrage.etat()
    for i: 0 .. 5
        e["departs"][i]["rads"] = [{"type": "connu", "p": bancMemo.P_DEP[i], "dt": 50}]
        e["departs"][i]["pos"] = bancMemo.POS_DEP[i]
    end
    if (phase3)    e["cases"] = ["1.1", "1.2", "1.3", "1.4", "1.5", "1.6", "2.1", "2.2", "2.3", "2.4", "2.5", "2.6"]    end
    global.Q = bancMemo.Q_DEP
    return e
end
b.egaux = def (e)    for d: e["departs"]    d["rads"] = [{"type": "connu", "p": 1000, "dt": 50}]    end    end   # λ = q / moyenne
# Tampon stable de 120 s (R1 satisfaite) termine par le releve courant
b.stable = def (q, now)
    import bancMemo
    import memoEquilibrage
    var s = bancMemo.somme(q)
    memoEquilibrage.tampon = [[now - 120, q, s], [now - 60, q, s], [now, q, s]]
    memoEquilibrage.depuis = now - 120
end
b.releve = def (t, q)    import memoRegles    global.T = t    global.Q = q    global.TREL = t    memoRegles.suit(t)    end
b.coche = def (e, n)    return e["cases"].find(n) != nil    end
# Declenche le premier timer en attente (ecriture differee)
b.tire = def ()    for k: global.TIMERS.keys()    var x = global.TIMERS[k]    global.TIMERS.remove(k)    x[1]()    return    end    end

return b
