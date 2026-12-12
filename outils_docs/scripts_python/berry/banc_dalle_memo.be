# Banc de la dalle du memo d'equilibrage (plan tasks/plans/debits-pac-deux-cartes.md, A9c ; conception
# docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md, « La dalle (D3) ») : pages 4 (Equilibrage) et 7 (Radiateurs)
# dessinees par ecranHaspmota.memo depuis un modele FIGE (memoRegles et memoEquilibrage remplaces par des faux), toucher par
# tasmota.defer, numerotation des pages de pages.jsonl. Le moteur du memo a son banc : banc_memo.py. Lancer DEPUIS LA RACINE :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_dalle_memo.be <dossier_vide> [ecranHaspmota.be]
# (defaut : celui du 7B ; temoins de banc_dalle_memo.py : une copie mutee). Derniere ligne : BANC_DALLE_MEMO: OK|ECHEC
import global
import sys
import string
import json
import os

var SORTIE = global._argv[1]
var CARTE = "data/bureau/tasmota32s3-ecran-debits-pac/"
var INTERFACE = size(global._argv) > 2 ? global._argv[2] : CARTE + "ecranHaspmota.be"
global.ok = true
def verifie(nom, cond)    print((cond ? "  OK    " : "  ECHEC ") + nom)    if (!cond)    global.ok = false    end    end
def lis(f)    var h = open(f, "r")    var t = h.read()    h.close()    return t    end
def ecris(f, t)    var h = open(f, "w")    h.write(t)    h.close()    end
os.mkdir(SORTIE + "/modules")
ecris(SORTIE + "/modules/ecranHaspmota.be", lis(INTERFACE))
ecris(SORTIE + "/modules/ecranMenu.be", lis("data/fs/ecranMenu.be"))     # menu sandwich, demarre par l'interface
ecris(SORTIE + "/modules/memoCases.be", lis(CARTE + "memoCases.be"))
ecris(SORTIE + "/modules/ecranDebitsFonctions.be", "import global\nvar e = module('ecranDebitsFonctions')\ne.COULEURS = {}\n" +
      "e.log = def (m, n) global.JOURNAL.push([m, n]) end\n" +
      "e.echecPression = def (o, er, m) global.JOURNAL.push(['PRESSION_CIRCUIT_ERREUR: partie omise (' + o + ')', 1]) end\n" +
      "e.retabliPression = def (o) end\nreturn e\n")
ecris(SORTIE + "/modules/haspmota.be", "import global\nvar h = module('haspmota')\nh.start = def (f) global.creeObjets() end\n" +
      "h.lvh_page_cur_idx = 4\nh.page_show = def (a, an, d) global.PAGE_SHOW = [a, an, d] end\nh.parse = def (l) end\nh.lvh_pages = {}\nreturn h\n")
# lv : layer_sys vide (voiles orphelins) ; glissement entre pages : banc_ecran_debits.py
ecris(SORTIE + "/modules/lv.be", "var l = module('lv')\nl.OBJ_FLAG_CLICKABLE = 2\nl.EVENT_GESTURE = 16\n" +
      "class Sys def get_child_count() return 0 end end\nl.layer_sys = def () return Sys() end\nreturn l\n")
ecris(SORTIE + "/modules/path.be", "var p = module('path')\np.exists = def (f) return true end\nreturn p\n")
ecris(SORTIE + "/modules/display.be", "var d = module('display')\nd.started = def () return true end\nreturn d\n")
ecris(SORTIE + "/modules/pressionCircuit.be", lis(CARTE + "pressionCircuit.be"))      # ligne 1.3 (son banc : banc_pression_circuit.py)
# page 2 et page 8 (A9f) : bouchons, leurs bancs sont banc_ecran_debits.py et banc_eau_pac.py
ecris(SORTIE + "/modules/ecranCourbes.be", "var c = module('ecranCourbes')\nc.demarre = def () end\nc.ecrit = def (m, e) end\nreturn c\n")
ecris(SORTIE + "/modules/eauPac.be", "var p = module('eauPac')\np.ecrit = def (e, ms) end\np.recoit = def (m, ms) return false end\nreturn p\n")
ecris(SORTIE + "/modules/ecranFonctions.be", "var e = module('ecranFonctions')\ne.persist = def () return {} end\ne.voile = nil\nreturn e\n")
# modele et etat figes ; puissance d'un radiateur = son champ p (le calcul a son banc), agit note l'action
ecris(SORTIE + "/modules/memoRegles.be", "import global\nvar m = module('memoRegles')\nm.modele = def (now) return global.MODELE end\n" +
      "m.TYPES = {'a22': ['longueur'], 'a21': ['longueur'], 'a11': ['longueur'], 'a10': ['longueur'], 'a33': ['longueur'], 'f2': ['elements'],\n" +
      "  'f3': ['elements'], 'f4': ['elements'], 'alu': ['elements'], 'connu': ['connu']}\n" +
      "m.puissance = def (r) return r.find('p') end\nm.puissanceDepart = def (d) var s = 0 for r: d['rads'] s += r['p'] end return s end\n" +
      "m.fraction = def (n) return n == 2 ? '1/4' : (n == 4 ? '1/2' : (n == 6 ? '3/4' : str(n) + '/8')) end\n" +
      "m.pas = def (e) var a = e < 0 ? -e : e return a < 0.20 ? 1 : (a < 0.40 ? 2 : 4) end\nreturn m\n")
ecris(SORTIE + "/modules/memoEquilibrage.be", "import global\nvar m = module('memoEquilibrage')\n" +
      "m.BORNES = {'h': [150, 2200], 'l': [200, 3500], 'e': [1, 60], 'p': [50, 10000], 'dt': [10, 80]}\n" +
      "m.etat = def () return global.ETAT end\nm.agit = def (action, a, now) global.AGIT.push([action, a]) return nil end\nreturn m\n")
sys.path().push(SORTIE + "/modules")

var t = module("tasmota")
t.rtc = def () return {"local": 1800000000} end
t.millis = def () return 0 end
t.add_rule = def (p, f, id) global.REGLES.push([p, f, id]) end
t.defer = def (f) global.DEFERS.push(f) end
t.set_timer = def (ms, f, id) end
t.yield = def () end
t.delay = def (ms) end
global.tasmota = t
global.LOG_LEVEL_ERREUR = 1
global.LOG_LEVEL_INFO = 2
global.LOG_LEVEL_DEBUG = 3
global.JOURNAL = []
var fauxLog = module("logFonctions")                  # ecranMenu journalise par logFonctions (seuil general)
fauxLog.log = def (m, n, c) global.JOURNAL.push([m, n]) end
global.logFonctions = fauxLog
global.REGLES = []
global.DEFERS = []
global.AGIT = []
global.boolMute = true

# Objets HASPmota de pages.jsonl : attributs dans une map (lecture et ecriture par member / setmember) ; pas de courbe
class Objet
    var a
    def init(j)    self.a = {}    for k: j.keys()    self.a[k] = j[k]    end    end
    def member(k)    return self.a.find(k)    end
    def setmember(k, v)    self.a[k] = v    end
end
var LIGNES = []
for l: string.split(lis(CARTE + "pages.jsonl"), "\n")    if (size(l) > 1)    LIGNES.push(json.load(l))    end    end
def creeObjets()
    for j: LIGNES
        if (j.find("id") == nil || j["id"] == 0 || j.find("obj") == "chart")    continue    end
        global.("p" + str(j["page"]) + "b" + str(j["id"])) = Objet(j)
    end
end
global.creeObjets = creeObjets
def o(id)    return global.(id)    end
def touche(id)    import ecranHaspmota    ecranHaspmota.memoTouche("up", "hasp#" + id + "#event")    end
def defere()    var f = global.DEFERS    global.DEFERS = []    for x: f    x()    end    end

def fin()    print(global.ok ? "BANC_DALLE_MEMO: OK" : "BANC_DALLE_MEMO: ECHEC")    end

# Modele de la maquette D3 : phase 3, etape 3.3, conseil sur la salle de bain (pos 24, fermer 1/2 tour)
def departs()
    var noms = ["Cuisine + WC", "Salon + Salle à manger", "Salle de bain", "Chambre parentale", "Chambre Camille", "Chambre Axel & Gaël"]
    var l = [1.164, 0.840, 1.720, 0.943, 0.869, 0.841]
    var c = ["hi", "idx", "max", "ok", "lo", "lo"]
    var mots = ["Trop d'eau", "Pas assez", "Trop d'eau", "Bon", "Pas assez", "Pas assez"]
    var r = []
    for i: 0 .. 5    r.push({"nom": noms[i], "q": 3.0, "lambda": l[i], "ecart": l[i] - 1, "mot": mots[i], "couleur": c[i], "position": i == 3 ? 22 : 24, "exclu": false})    end
    return r
end
def modele()
    return {"phase": 3, "etape": "3.3", "cochees": ["1.1", "1.2", "1.3", "1.4", "1.5", "1.6", "2.1", "2.2", "2.3", "2.4", "2.5", "2.6", "3.1", "3.2"],
            "departs": departs(), "conseil": {"texte": "Salle de bain : fermer de 1/2 tour", "depart": 3, "grise": false, "sens": -1, "pas": 4},
            "attente": 0, "message": "", "chaud": false, "simulation": false, "params": {"grandeOuverte": 24}}
end

try
print("--- pages : numerotation")
var act = {}
var p4 = []
var objets = {}
for j: LIGNES
    if (j.find("id") == nil)    continue    end
    objets["p" + str(j["page"]) + "b" + str(j["id"])] = j
    if (j["page"] == 0 && j.find("action") != nil)    act[j["id"]] = j["action"]    end
    if (j["page"] == 4 && j["id"] > 0)    p4.push(j["id"])    end
end
verifie("barre : Équilibrage p4, Système p5, QR code p6, Radiateurs (7) hors barre", act.find(204) == "p4" && act.find(205) == "p5" && act.find(206) == "p6" && act.find(207) == nil)
verifie("Système en page 5 (boutons 120 et 121), QR code en page 6, liste déroulante en page 7",
        objets.contains("p5b120") && objets.contains("p5b121") && objets["p6b51"]["obj"] == "qrcode" && objets["p7b31"]["obj"] == "dropdown")
var hors = true
for id: p4    hors = hors && id >= 130    end
verifie("page 4 : ids hors de 1 à 121 (écrits ou réglés par ecranSysteme sur sa page)", size(p4) > 60 && hors)

print("--- demarrage : regles, sauts sans animation")
import ecranHaspmota
import haspmota
ecranHaspmota.PAGES = CARTE + "pages.jsonl"       # lu par le vrai open() : le pages.jsonl du depot
verifie("HASPmota demarre", ecranHaspmota.demarre())
var regles = {}
for r: global.REGLES    regles[r[0]] = r[1]    end
verifie("regles du memo : Fait, lignes, phase, page 7, liste deroulante (map, sans #event)", regles.find("hasp#p4b181#event") == ecranHaspmota.memoTouche
        && regles.find("hasp#p4b147#event") == ecranHaspmota.memoTouche && regles.find("hasp#p4b132#event") == ecranHaspmota.memoTouche
        && regles.find("hasp#p7b54#event") == ecranHaspmota.memoTouche && regles.find("hasp#p7b31") == ecranHaspmota.memoType)
verifie("Radiateurs et Retour : action videe, page retenue", o("p4b186").action == "" && o("p7b91").action == "" && ecranHaspmota.SAUTS.find("p4b186") == "p7")
ecranHaspmota.navigue("up", "hasp#p4b186#event")
verifie("« Radiateurs » : page 7 sans animation", global.PAGE_SHOW == ["p7", 0, 0])

print("--- page 4 depuis un modele fige")
global.MODELE = modele()
haspmota.lvh_page_cur_idx = 4
ecranHaspmota.memo()
verifie("selecteur : « Phase 3 sur 5 : Réglage », « 2/7 faites »", o("p4b131").text == "Phase 3 sur 5 : Réglage" && o("p4b133").text == "2/7 faites · gardé sur la carte")
verifie("lignes : textes, 3.1 cochee, 3.3 non, eclair sur 3.5", o("p4b161").text == "3.1 Régler d'abord chaque branche" && o("p4b151").bg_opa == 255
        && o("p4b153").bg_opa == 0 && o("p4b175").text == "carte" && o("p4b177").text == "")
verifie("etape 3.3 agrandie, lignes suivantes decalees d'autant", o("p4b143").h == 118 && o("p4b142").y == 166 && o("p4b142").h == 42 && o("p4b144").y == 338 && o("p4b147").y == 482)
verifie("Fait visible, aide : vanne de 3 tours a 2 tours 1/2", o("p4b181").hidden == false && o("p4b180").text == "Vanne : 3 tours à 2 tours 1/2" && o("p4b181").y > o("p4b143").y)
verifie("conseil en orange", o("p4b183").text == "Salle de bain : fermer de 1/2 tour" && o("p4b183").text_color == "#FFA53F" && o("p4b182").border_color == "#FFA53F"
        && o("p4b187").text == "")
var AVIS = "Aucune fermeture : débit total trop près du débit minimal de la PAC."
global.MODELE["conseil"] = {"texte": AVIS, "depart": nil, "grise": false, "sens": nil, "pas": nil}
ecranHaspmota.memo()
verifie("avis sans geste : en petit sur 2 lignes (p4b187), bandeau en gros vide", o("p4b187").text == AVIS && o("p4b183").text == ""
        && o("p4b187").text_color == "#FFA53F")
global.MODELE = modele()
ecranHaspmota.memo()
verifie("tuiles : salle de bain orange (λ max), salon bleu (index), parentale verte, λ a la virgule",
        o("p4b210").border_color == "#FFA53F" && o("p4b200").border_color == "#3FA7FF" && o("p4b220").border_color == "#3FD08A"
        && o("p4b212").text == "1,72" && o("p4b202").text_color == "#3FA7FF" && o("p4b213").text == "Trop d'eau")
verifie("tuiles pendant la boucle (3.3 à 3.6) : consigne courte de la maquette D3", o("p4b214").text == "Fermer 1/2 tour"
        && o("p4b204").text == "Grande ouverte (index)" && o("p4b224").text == "Ne plus toucher" && o("p4b194").text == "Ensuite : 1/8 de tour"
        && o("p4b234").text == "Attendre, elle remonte")
global.MODELE["conseil"]["grise"] = true
global.MODELE["attente"] = 252
ecranHaspmota.memo()
verifie("pendant l'attente : conseil grise, minuteur, Fait cache", o("p4b183").text_color == "#5B6B7C" && o("p4b184").text == "Attendre 4 min 12 s avant de relire"
        && o("p4b185").hidden == false && o("p4b181").hidden == true)
verifie("pendant l'attente : la tuile visée ne redit pas le geste déjà fait", o("p4b214").text == "Ensuite : 1/2 de tour")
global.MODELE["etape"] = "3.7"
ecranHaspmota.memo()
verifie("hors de la boucle (3.7) : position de chaque vanne sur les tuiles", o("p4b224").text == "Vanne : 2 tours 3/4" && o("p4b214").text == "Vanne : 3 tours")

print("--- ligne 1.3 : pression du circuit (A9e, pressionCircuit a son banc : banc_pression_circuit.py)")
import pressionCircuit
global.MODELE = modele()
global.MODELE["phase"] = 1
global.MODELE["etape"] = "1.4"
ecranHaspmota.memoPhase = nil
ecranHaspmota.memo()
verifie("1.3 sans mesure : texte court de la case, blanc", o("p4b163").text == "1.3 Purger, pression, filtre" && o("p4b163").text_color == "#E8EDF2")
pressionCircuit.recoit('{"node2":{"capteur1":{"value":0.66,"error":0}}}', 0)
ecranHaspmota.memo()
verifie("1.3 a 0,66 bar : « Purger, filtre · 0,66 bar (1 à 1,8) » en orange, 1.1 en blanc", o("p4b163").text == "1.3 Purger, filtre · 0,66 bar (1 à 1,8)"
        && o("p4b163").text_color == "#FFA53F" && o("p4b161").text_color == "#E8EDF2")
global.MODELE = modele()
ecranHaspmota.memo()
verifie("retour en phase 3 : la 3e ligne (3.3) reprend le blanc", o("p4b163").text_color == "#E8EDF2" && string.find(o("p4b163").text, "3.3 ") == 0)
pressionCircuit.valeur = nil    # etat neuf : sans mesure, c'est recu == nil qui le dit (capteur muet du 2026-12-05)
pressionCircuit.recu = nil

print("--- toucher de la page 4 : tasmota.defer, jamais agit dans le toucher")
global.MODELE = modele()
ecranHaspmota.memo()
ecranHaspmota.memoTouche("down", "hasp#p4b181#event")
verifie("appui (down) : rien", size(global.DEFERS) == 0 && size(global.AGIT) == 0)
touche("p4b181")
verifie("Fait de la dalle : rien dans le toucher, une action differee", size(global.AGIT) == 0 && size(global.DEFERS) == 1)
defere()
verifie("Fait de la dalle : agit(\"fait\") apres le defer", size(global.AGIT) == 1 && global.AGIT[0][0] == "fait")
touche("p4b143")
defere()
verifie("ligne 3 touchee : cocher 3.3", size(global.AGIT) == 2 && global.AGIT[1][0] == "cocher" && global.AGIT[1][1]["n"] == "3.3")
touche("p4b132")
verifie("phase suivante : « Phase 4 sur 5 : Vérification », 5 lignes, aucune agrandie", o("p4b131").text == "Phase 4 sur 5 : Vérification" && o("p4b146").hidden == true
        && o("p4b145").hidden == false && o("p4b145").y == 310 && o("p4b181").hidden == true && size(global.AGIT) == 2)
for k: 0 .. 4    touche("p4b130")    end
verifie("phase precedente bornee a 1", o("p4b131").text == "Phase 1 sur 5 : Préparation")
global.MODELE["phase"] = 4    global.MODELE["etape"] = "4.1"
ecranHaspmota.memo()
verifie("l'étape passe en phase 4 pendant qu'on regarde la phase 1 : la dalle suit la phase de l'étape",
        o("p4b131").text == "Phase 4 sur 5 : Vérification" && o("p4b141").h == 118 && ecranHaspmota.memoPhase == nil)

print("--- page 7 : radiateurs")
global.AGIT = []
global.ETAT = {"departs": []}
for i: 0 .. 5    global.ETAT["departs"].push({"rads": [{"type": "a22", "h": 600, "l": 800, "e": 10, "p": 1100, "dt": 50}], "pos": 24})    end
haspmota.lvh_page_cur_idx = 7
ecranHaspmota.memo()
verifie("depart 1, radiateur 1 sur 1, acier 22 : hauteur et longueur", o("p7b12").text == "1 · Cuisine + WC" && o("p7b22").text == "Radiateur 1 sur 1" && o("p7b31").val == 0
        && o("p7b41").text == "Hauteur (mm)" && o("p7b43").text == "600" && o("p7b51").text == "Longueur (mm)" && o("p7b53").text == "800" && o("p7b62").text == "1 100 W")
touche("p7b44")
verifie("+ de la hauteur : rien dans le toucher", size(global.AGIT) == 0 && size(global.DEFERS) == 1)
defere()
verifie("+ de la hauteur : agit radiateur h 650", size(global.AGIT) == 1 && global.AGIT[0][0] == "radiateur" && global.AGIT[0][1]["champ"] == "h" && global.AGIT[0][1]["v"] == 650 && global.AGIT[0][1]["d"] == 1 && global.AGIT[0][1]["k"] == 1)
global.ETAT["departs"][0]["rads"][0]["h"] = 2200
touche("p7b44")
global.ETAT["departs"][0]["rads"][0]["h"] = 150
touche("p7b42")
verifie("- / + bornes : rien au-dela de 150 et 2200 mm", size(global.DEFERS) == 0)
ecranHaspmota.memoType({"event": "changed", "val": 6, "text": "Fonte 3 colonnes"}, "hasp#p7b31")
defere()
verifie("liste deroulante : fonte 3 colonnes", size(global.AGIT) == 2 && global.AGIT[1][1]["champ"] == "type" && global.AGIT[1][1]["v"] == "f3")
global.ETAT["departs"][0]["rads"][0]["type"] = "f3"
ecranHaspmota.memo()
verifie("fonte : elements au lieu de la longueur", o("p7b51").text == "Éléments" && o("p7b53").text == "10")
touche("p7b23")
verifie("radiateur suivant : nouveau radiateur 2", o("p7b22").text == "Nouveau radiateur (2)")
touche("p7b13")
verifie("depart suivant : depart 2, radiateur 1", o("p7b12").text == "2 · Salon + Salle à manger" && o("p7b22").text == "Radiateur 1 sur 1")

except .. as err, msg
    print("  ECHEC exception : " + str(err) + " " + str(msg))
    global.ok = false
end
fin()
