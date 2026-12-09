# Banc de la simulation des debits (data/bureau/tasmota32s3-serveur-debits-pac/debitsSimulation.be, plan debits-pac-deux-cartes
# A2b) : profils, coutures des compteurs a l'entree et a la sortie, bit 13 du mot d'etats, JSON, page, rien au persist.
# Lancer DEPUIS LA RACINE DU DEPOT :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_debits_simulation.be <dossier_vide> [simulation.be] [debitsFonctions.be]
# Les deux fichiers facultatifs : copies modifiees (temoins de banc_debits_simulation.py). Derniere ligne : BANC_DEBITS_SIMULATION: OK|ECHEC
import global
import sys
import string
import json
import os

var SORTIE = global._argv[1]
var CARTE = "data/bureau/tasmota32s3-serveur-debits-pac/"
var SOURCE_SIM = size(global._argv) > 2 ? global._argv[2] : CARTE + "debitsSimulation.be"
var SOURCE_FONCTIONS = size(global._argv) > 3 ? global._argv[3] : CARTE + "debitsFonctions.be"

def lis(chemin)
    var f = open(chemin, "r")
    var t = f.read()
    f.close()
    return t
end
def ecris(chemin, texte)
    var f = open(chemin, "w")
    f.write(texte)
    f.close()
end

# ---- Faux firmware --------------------------------------------------------------------------------------------
os.mkdir(SORTIE + "/modules")
ecris(SORTIE + "/modules/persist.be", "import global\nvar p = module('persist')\np.save = def (x) global.SAUVES += 1 end\nreturn p\n")
ecris(SORTIE + "/modules/diversFonctions.be", "var d = module('diversFonctions')\nd.traiteAide = def (c, p, f, v) return false end\nreturn d\n")
ecris(SORTIE + "/modules/debitsFonctions.be", lis(SOURCE_FONCTIONS))
ecris(SORTIE + "/modules/debitsAide.be", lis("data/bureau/tasmota32s3-serveur-debits-pac/debitsAide.be"))   # aide de ReglageDebits
ecris(SORTIE + "/modules/debitsSimulation.be", lis(SOURCE_SIM))
ecris(SORTIE + "/modules/debitsEquilibrage.be", lis(CARTE + "debitsEquilibrage.be"))   # mesure rapide (banc_debits_equilibrage.py)
ecris(SORTIE + "/modules/debitsVue.be", lis(CARTE + "debitsVue.be"))
ecris(SORTIE + "/modules/modbusFonctions.be", "import global\nvar m = module('modbusFonctions')\nm.SENTINELLE_UINT32 = 0x7FFFFFFF\n"
      "m.noteMesure = def (a) end\nm.declareMesure = def (a, l) end\n"
      "m.pousseEtat = def (s, t, v) global.PUSH.push(v) return nil end\nreturn m\n")
sys.path().push(SORTIE + "/modules")

global.JOURNAL = []
global.PUSH = []
global.SAUVES = 0
global.LOG_LEVEL_ERREUR = 1
global.LOG_LEVEL_INFO = 2
global.LOG_LEVEL_DEBUG = 3
global.LOG_LEVEL_DEBUG_PLUS = 4
var fauxLog = module("logFonctions")
fauxLog.log = def (m, n, c) global.JOURNAL.push([m, n, c]) end
fauxLog.actif = def (n, c) return false end
global.logFonctions = fauxLog
global.MS = 1000000
global.CAPTEURS = '{"Débit":{"Rate":[91.66667,0]}}'      # vraie voie 1 : 1 L/min (K 11), voie 2 a l'arret
global.COMPTEURS = [1000, 2000, 3000, 4000]
global.REPONSE = nil
var fauxTasmota = module("tasmota")
fauxTasmota.millis = def () return global.MS end
fauxTasmota.read_sensors = def () return global.CAPTEURS end
fauxTasmota.resp_cmnd = def (r) global.REPONSE = r end
global.tasmota = fauxTasmota
var fauxGpio = module("gpio")
fauxGpio.counter_read = def (i) return global.COMPTEURS[i] end
global.gpio = fauxGpio
var k11 = {"k": 11}
global.modules = {"debits": {"activation": "ON", "modbus": "ON", "fenetre": 10, "environnement": {
    "debitmetres": {"debitmetre1": {"k": 11}, "debitmetre2": {"k": 11}},
    "compteurs": {"compteur1": {"k": 11}, "compteur2": {"k": 11}, "compteur3": {"k": 11}, "compteur4": {"k": 11}}, "analogiques": {}}}}

import debitsFonctions
import debitsSimulation

# ---- Verifications --------------------------------------------------------------------------------------------
var ok = true
def verifie(nom, cond)
    print((cond ? "  OK    " : "  ECHEC ") + nom)
    if (!cond)    ok = false    end
end
def proche(a, b)    return a != nil && b != nil && (a - b < 0.01 && b - a < 0.01)    end
def niveau(n)
    var c = 0
    for l: global.JOURNAL    if (l[1] == n)    c += 1    end    end
    return c
end
def tous(d, attendu)
    for i: 0 .. 5    if (!proche(d[i], attendu[i]))    return false    end    end
    return true
end
# Fenetre suivante : les vrais compteurs avancent de `pas` impulsions (voies 3-6), le temps de 10 s
def fenetre(pas)
    for i: 0 .. 3    global.COMPTEURS[i] += pas[i]    end
    global.MS += 10000
    debitsFonctions.mesure()
end
def bloc()    return json.load("{" + debitsFonctions.json()[1 ..] + "}")["DEBITS"]    end
def dernierEtat()    return global.PUSH[-1][6]    end
var BIT13 = 1 << 13

var r = debitsFonctions.reglageDebits

print("--- hors simulation : vraies mesures")
debitsFonctions.mesure()
fenetre([110, 0, 220, 0])
verifie("vraies mesures : 1, 0, 1, 0, 2, 0 L/min", tous(debitsFonctions.debits, [1, 0, 1, 0, 2, 0]))
verifie("hors simulation : ni bit 13 ni « Simulation » dans le JSON", (dernierEtat() & BIT13) == 0 && !bloc().contains("Simulation") && proche(bloc()["D1"], 1))
verifie("hors simulation : page sans bandeau, bouton « Simuler les débits » vers dbSimu=rampe",
        string.find(debitsFonctions.lignesWeb()[0], "SIMULATION") < 0 && string.find(debitsFonctions.lignesWeb()[-1], "dbSimu=rampe") >= 0)

print("--- simulation tous rampe")
global.JOURNAL = []
var pousses = size(global.PUSH)
r("ReglageDebits", 0, "simulation tous rampe", nil)
verifie("rampe : les 6 voies simulees, rien au persist", debitsSimulation.profils == ["rampe", "rampe", "rampe", "rampe", "rampe", "rampe"]
        && global.SAUVES == 0 && !global.modules["debits"].contains("simulation"))
verifie("changement de mode : debits d'avant effaces, un push tout de suite avec le bit 13 (bandeau du 7B sans attendre la fenetre)",
        debitsFonctions.debits == [nil, nil, nil, nil, nil, nil] && size(global.PUSH) == pousses + 1 && (dernierEtat() & BIT13) != 0)
verifie("commande : une ligne info, aucune erreur", niveau(global.LOG_LEVEL_INFO) == 1 && niveau(global.LOG_LEVEL_ERREUR) == 0)
verifie("reponse de ReglageDebits : profils de simulation", json.load(global.REPONSE)["ReglageDebits"]["simulation"] == debitsSimulation.profils)
global.JOURNAL = []
fenetre([0, 0, 0, 0])
verifie("rampe, 1re fenetre : 0, 2, 4, 6, 8, 10 L/min (voies decalees de 2)", tous(debitsFonctions.debits, [0, 2, 4, 6, 8, 10]))
verifie("mesure en simulation : ni info ni erreur (callback frequent)", niveau(global.LOG_LEVEL_INFO) == 0 && niveau(global.LOG_LEVEL_ERREUR) == 0)
fenetre([500, 0, 0, 0])      # un vrai debit sur la voie 3 n'a aucun effet tant qu'elle est simulee
verifie("rampe, 2e fenetre : +1 L/min par fenetre (1, 3, 5, 7, 9, 11), vrai compteur ignore", tous(debitsFonctions.debits, [1, 3, 5, 7, 9, 11]))
for i: 1 .. 11    fenetre([0, 0, 0, 0])    end
verifie("rampe, 13e fenetre : voie 1 a 12 L/min (haut de la dent de scie), voie 2 repartie de 1", proche(debitsFonctions.debits[0], 12) && proche(debitsFonctions.debits[1], 1))
fenetre([0, 0, 0, 0])
verifie("rampe, 14e fenetre : voie 1 revenue a 0, voie 6 a 10", proche(debitsFonctions.debits[0], 0) && proche(debitsFonctions.debits[5], 10))
verifie("simulation : bit 13 et bit 12 dans le mot d'etats pousse", (dernierEtat() & BIT13) != 0 && (dernierEtat() & 4096) != 0)
var b = bloc()
verifie("JSON en simulation : D1 a D6 et Total a null (historique et Pi non pollues), Simulation true",
        b["Simulation"] == true && b.contains("D1") && b["D1"] == nil && b["D6"] == nil && b["Total"] == nil && b["Muets"] == [])
var w = debitsFonctions.lignesWeb()
verifie("page en simulation : bandeau en tete, bouton « Arrêter la simulation » vers dbSimu=off",
        string.find(w[0], "SIMULATION") >= 0 && string.find(w[-1], "dbSimu=off") >= 0 && string.find(w[-1], "Arrêter la simulation") >= 0)

print("--- profils voie par voie")
r("ReglageDebits", 0, "simulation 3 4,5", nil)
r("ReglageDebits", 0, "simulation 4 muet", nil)
r("ReglageDebits", 0, "simulation 5 absent", nil)
r("ReglageDebits", 0, "simulation 6 ARRET", nil)
verifie("profils : 4,5 L/min, muet, absent, arret (majuscules acceptees)", debitsSimulation.profils[2] == 4.5 && debitsSimulation.profils[3] == "muet"
        && debitsSimulation.profils[4] == "absent" && debitsSimulation.profils[5] == "arret" && debitsSimulation.profils[0] == "rampe")
global.JOURNAL = []
fenetre([0, 0, 0, 0])
var d = debitsFonctions.debits
verifie("voie 3 a 4,5 L/min, voie 5 sans mesure, voie 6 a 0", proche(d[2], 4.5) && d[4] == nil && proche(d[5], 0))
verifie("voie 4 muette d'emblee (sans attendre 10 min), voie 6 a l'arret non muette", proche(d[3], 0) && debitsFonctions.muets[3] && !debitsFonctions.muets[5])
var lm = nil
for l: global.JOURNAL    if (string.find(l[0], "CAPTEUR_MUET_ERREUR: voie 4") >= 0)    lm = l[0]    end    end
verifie("muet simule : l'erreur « capteur muet » le dit « (simulation) » (pas de fausse panne au journal)", lm != nil && string.find(lm, "(simulation)") >= 0)
verifie("mot d'etats : bit 3 (voie 4 muette), voie 5 en sentinelle", (dernierEtat() & (1 << 3)) != 0 && global.PUSH[-1][4] == 0x7FFFFFFF)
r("ReglageDebits", 0, "simulation 4 arret", nil)
verifie("changement de profil : muet efface tout de suite, push du changement sans le bit 3", !debitsFonctions.muets[3] && (dernierEtat() & (1 << 3)) == 0)
fenetre([0, 0, 0, 0])
fenetre([0, 0, 0, 0])
verifie("voie 4 muet -> arret : plus muette (la serie a 0 fictive repart de zero, 10 min avant d'etre muette)", !debitsFonctions.muets[3] && proche(debitsFonctions.debits[3], 0))

print("--- refus")
var avant = debitsSimulation.profils.copy()
global.JOURNAL = []
r("ReglageDebits", 0, "simulation 7 rampe", nil)
r("ReglageDebits", 0, "simulation 0 rampe", nil)
r("ReglageDebits", 0, "simulation tous 30", nil)
r("ReglageDebits", 0, "simulation tous abc", nil)
r("ReglageDebits", 0, "simulation 2", nil)
verifie("voie 7 ou 0, 30 L/min, profil inconnu ou absent : 5 erreurs, profils inchanges", niveau(global.LOG_LEVEL_ERREUR) == 5 && debitsSimulation.profils == avant)

print("--- simulation tous off : retour aux vraies mesures")
global.JOURNAL = []
r("ReglageDebits", 0, "simulation tous off", nil)
verifie("off : plus aucune voie simulee, muets fictifs effaces, push sans bit 13", !debitsSimulation.actif() && debitsSimulation.profils == [nil, nil, nil, nil, nil, nil]
        && !debitsFonctions.muets[3] && (dernierEtat() & BIT13) == 0)
fenetre([110, 0, 330, 0])
verifie("1re fenetre apres off : vraies mesures, aucun reste des compteurs fictifs (1, 0, 1, 0, 3, 0)", tous(debitsFonctions.debits, [1, 0, 1, 0, 3, 0]))
verifie("apres off : JSON avec les vrais debits, sans Simulation", proche(bloc()["D3"], 1) && !bloc().contains("Simulation"))
verifie("jamais rien sauve au persist pendant tout le banc", global.SAUVES == 0 && !global.modules["debits"].contains("simulation"))

print("--- couture a l'entree : simulation lancee au milieu d'une fenetre")
global.MS += 4000
r("ReglageDebits", 0, "simulation 3 6", nil)
global.MS += 6000            # mesure suivante a la cadence habituelle : fenetre partielle de 6 s depuis la commande
debitsFonctions.mesure()
verifie("voie 3 a 6 L/min des la 1re fenetre, partielle (6 s), les autres voies restent vraies", proche(debitsFonctions.debits[2], 6) && proche(debitsFonctions.debits[3], 0))
r("ReglageDebits", 0, "simulation 3 off", nil)

print("--- redemarrage : mode absent")
r("ReglageDebits", 0, "simulation tous rampe", nil)
var neuf = compile(lis(SOURCE_SIM))()     # ses fonctions importeraient l'ancien module : seul l'etat initial compte
verifie("module recharge (redemarrage) : aucune voie simulee, rampe a 0", neuf.profils == [nil, nil, nil, nil, nil, nil] && neuf.pas == 0)

print("--- aide")
var aide = debitsFonctions.aideReglageDebits(nil)
var ligne = nil
for l: aide    if (l[0] == "simulation")    ligne = l    end    end
verifie("aide : entree simulation listee", ligne != nil && string.find(ligne[1], "rampe") >= 0)
var detail = debitsFonctions.aideReglageDebits("simulation")
verifie("aide simulation : detail avec exemple", detail != nil && string.find(detail[-1], "ReglageDebits simulation") >= 0)

print(ok ? "BANC_DEBITS_SIMULATION: OK" : "BANC_DEBITS_SIMULATION: ECHEC")
