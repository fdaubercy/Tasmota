# Banc de la mesure rapide pendant l'equilibrage (data/bureau/tasmota32s3-serveur-debits-pac/debitsEquilibrage.be, plan
# debits-pac-deux-cartes A6b) : marche, arret a la main, arret seul, fenetre et duree reglees, bit 14 et duree annoncee au 7B,
# fraicheur ModBus, rien du mode au persist, redemarrage.
# Lancer DEPUIS LA RACINE DU DEPOT :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_debits_equilibrage.be <dossier_vide> [equilibrage.be] [debitsFonctions.be]
# Les deux fichiers facultatifs : copies modifiees (temoins de banc_debits_equilibrage.py). Derniere ligne : BANC_DEBITS_EQUILIBRAGE: OK|ECHEC
import global
import sys
import string
import json
import os

var SORTIE = global._argv[1]
var CARTE = "data/bureau/tasmota32s3-serveur-debits-pac/"
var SOURCE_EQ = size(global._argv) > 2 ? global._argv[2] : CARTE + "debitsEquilibrage.be"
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
ecris(SORTIE + "/modules/debitsEquilibrage.be", lis(SOURCE_EQ))
ecris(SORTIE + "/modules/debitsSimulation.be", lis(CARTE + "debitsSimulation.be"))
ecris(SORTIE + "/modules/debitsVue.be", lis(CARTE + "debitsVue.be"))
ecris(SORTIE + "/modules/modbusFonctions.be", "import global\nvar m = module('modbusFonctions')\nm.SENTINELLE_UINT32 = 0x7FFFFFFF\n"
      "m.noteMesure = def (a) end\nm.declareMesure = def (a, l) global.DECLARE[a] = l end\n"
      "m.pousseEtat = def (s, t, v) global.PUSH.push(v) return nil end\nreturn m\n")
sys.path().push(SORTIE + "/modules")

global.JOURNAL = []
global.PUSH = []
global.DECLARE = {}
global.TIMERS = {}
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
global.CAPTEURS = '{"Débit":{"Rate":[91.66667,0]}}'
global.COMPTEURS = [1000, 2000, 3000, 4000]
global.REPONSE = nil
var fauxTasmota = module("tasmota")
fauxTasmota.millis = def () return global.MS end
fauxTasmota.read_sensors = def () return global.CAPTEURS end
fauxTasmota.resp_cmnd = def (r) global.REPONSE = r end
fauxTasmota.set_timer = def (ms, f, id) global.TIMERS[id] = [ms, f] end
fauxTasmota.remove_timer = def (id) global.TIMERS.remove(id) end
global.tasmota = fauxTasmota
var fauxGpio = module("gpio")
fauxGpio.counter_read = def (i) return global.COMPTEURS[i] end
global.gpio = fauxGpio
global.modules = {"debits": {"activation": "ON", "modbus": "ON", "fenetre": 10, "environnement": {
    "debitmetres": {"debitmetre1": {"k": 11}, "debitmetre2": {"k": 11}},
    "compteurs": {"compteur1": {"k": 11}, "compteur2": {"k": 11}, "compteur3": {"k": 11}, "compteur4": {"k": 11}}, "analogiques": {}}}}

import debitsFonctions
import debitsEquilibrage

# ---- Verifications --------------------------------------------------------------------------------------------
var ok = true
def verifie(nom, cond)
    print((cond ? "  OK    " : "  ECHEC ") + nom)
    if (!cond)    ok = false    end
end
def niveau(n)
    var c = 0
    for l: global.JOURNAL    if (l[1] == n)    c += 1    end    end
    return c
end
def journalContient(t)
    for l: global.JOURNAL    if (string.find(l[0], t) >= 0)    return true    end    end
    return false
end
def etats()    return global.PUSH[-1][6]    end
def annoncee()    return (etats() >> 16) & 0x3F    end
def bit14()    return (etats() & (1 << 14)) != 0    end
def reponse()    return json.load(global.REPONSE)["ReglageDebits"]    end
var MINUTERIE = "debitsEquilibrage"
var r = debitsFonctions.reglageDebits

print("--- hors mode")
debitsFonctions.mesure()
verifie("hors mode : fenetre du persist (10 s), annoncee au 7B, bit 14 a 0", debitsFonctions.fenetre() == 10 && annoncee() == 10 && !bit14())
verifie("hors mode : fraicheur ModBus = 2 fenetres de 10 s", global.DECLARE.find(4704) == 20000 && global.DECLARE.find(4710) == 20000)
r("ReglageDebits", 0, "", nil)
var e = reponse()["equilibrage"]          # == entre deux maps compare les objets : champ par champ
verifie("reponse de ReglageDebits : equilibrage arrete, 0 min, fenetre 2 s et duree 30 min par defaut",
        e["actif"] == false && e["restantes"] == 0 && e["fenetre"] == 2 && e["duree"] == 30)

print("--- equilibrage on")
global.JOURNAL = []
var pousses = size(global.PUSH)
r("ReglageDebits", 0, "equilibrage on", nil)
verifie("on : mesure toutes les 2 s (fenetre de debitsFonctions, suivie par every_second)", debitsEquilibrage.actif() && debitsFonctions.fenetre() == 2)
verifie("on : un push tout de suite, bit 14 et duree annoncee 2 s (le 7B suit sans attendre la fenetre)",
        size(global.PUSH) == pousses + 1 && bit14() && annoncee() == 2 && (etats() & 4096) != 0)
verifie("on : fraicheur ModBus redeclaree a 2 fenetres de 2 s", global.DECLARE[4704] == 4000 && global.DECLARE[4710] == 4000)
verifie("on : minuterie d'arret a 30 min", global.TIMERS.contains(MINUTERIE) && global.TIMERS[MINUTERIE][0] == 30 * 60000)
verifie("on : une ligne info, aucune erreur, rien au persist", niveau(global.LOG_LEVEL_INFO) == 1 && niveau(global.LOG_LEVEL_ERREUR) == 0 && global.SAUVES == 0
        && !global.modules["debits"].contains("equilibrage"))
verifie("reponse : actif, 30 min restantes", reponse()["equilibrage"]["actif"] == true && reponse()["equilibrage"]["restantes"] == 30)
verifie("JSON SENSOR inchange (flux du Pi) : pas de cle Equilibrage", string.find(debitsFonctions.json(), "quilibrage") < 0)
verifie("page d'accueil : releve « sur 2 s »", string.find(debitsFonctions.lignesWeb().concat(""), "sur 2 s") >= 0)
global.MS += 10 * 60000 + 1000
verifie("10 min plus tard : 20 min restantes (arrondi au-dessus)", debitsEquilibrage.etat()["restantes"] == 20)

print("--- arret seul au bout de la duree")
global.JOURNAL = []
pousses = size(global.PUSH)
global.MS += 20 * 60000
global.TIMERS[MINUTERIE][1]()
verifie("minuterie : mode arrete, retour a la fenetre de 10 s", !debitsEquilibrage.actif() && debitsFonctions.fenetre() == 10)
verifie("minuterie : push sans bit 14, duree annoncee 10 s", size(global.PUSH) == pousses + 1 && !bit14() && annoncee() == 10)
verifie("minuterie : fraicheur ModBus revenue a 20 s", global.DECLARE[4704] == 20000)
verifie("minuterie : une ligne info qui dit la duree", niveau(global.LOG_LEVEL_INFO) == 1 && journalContient("au bout de 30 min"))

print("--- arret a la main, relance")
r("ReglageDebits", 0, "equilibrage ON", nil)
global.MS += 5 * 60000
r("ReglageDebits", 0, "equilibrage on", nil)
verifie("on deja lance : la duree repart (30 min restantes)", debitsEquilibrage.etat()["restantes"] == 30)
global.JOURNAL = []
r("ReglageDebits", 0, "equilibrage off", nil)
verifie("off : mode arrete, minuterie retiree, fenetre de 10 s", !debitsEquilibrage.actif() && !global.TIMERS.contains(MINUTERIE) && debitsFonctions.fenetre() == 10)
verifie("off : push sans bit 14, ligne info « a la main »", !bit14() && annoncee() == 10 && journalContient("a la main"))
global.JOURNAL = []
pousses = size(global.PUSH)
r("ReglageDebits", 0, "equilibrage off", nil)
verifie("off deja arrete : ni log ni push", size(global.JOURNAL) == 0 && size(global.PUSH) == pousses)

print("--- reglages fenetre et duree")
r("ReglageDebits", 0, "equilibrage fenetre 5", nil)
r("ReglageDebits", 0, "equilibrage duree 1", nil)
verifie("fenetre 5 et duree 1 sauvees au persist", global.modules["debits"]["fenetreEquilibrage"] == 5 && global.modules["debits"]["dureeEquilibrage"] == 1
        && global.SAUVES == 2)
verifie("hors mode, la fenetre normale reste 10 s", debitsFonctions.fenetre() == 10)
r("ReglageDebits", 0, "equilibrage on", nil)
verifie("on : fenetre 5 s, arret a 1 min", debitsFonctions.fenetre() == 5 && annoncee() == 5 && global.TIMERS[MINUTERIE][0] == 60000)
pousses = size(global.PUSH)
r("ReglageDebits", 0, "equilibrage fenetre 3", nil)
verifie("fenetre changee pendant le mode : appliquee et poussee tout de suite", debitsFonctions.fenetre() == 3 && size(global.PUSH) == pousses + 1 && annoncee() == 3)
r("ReglageDebits", 0, "equilibrage off", nil)

print("--- refus")

var sauves = global.SAUVES
global.JOURNAL = []
for a: ["equilibrage fenetre 1", "equilibrage fenetre 61", "equilibrage fenetre 2.5", "equilibrage duree 0", "equilibrage duree 241",
        "equilibrage abc", "equilibrage"]
    r("ReglageDebits", 0, a, nil)
end
verifie("fenetre 1, 61 ou 2,5 ; duree 0 ou 241 ; mot inconnu ou absent : 7 erreurs, rien de change", niveau(global.LOG_LEVEL_ERREUR) == 7
        && global.SAUVES == sauves && global.modules["debits"]["fenetreEquilibrage"] == 3 && !debitsEquilibrage.actif())
global.modules["debits"]["fenetreEquilibrage"] = "x"
global.modules["debits"]["dureeEquilibrage"] = 999
verifie("persist edite a la main (texte, hors bornes) : defauts 2 s et 30 min", debitsEquilibrage.fenetre() == 2 && debitsEquilibrage.duree() == 30)

print("--- redemarrage")
r("ReglageDebits", 0, "equilibrage on", nil)
var neuf = compile(lis(SOURCE_EQ))()     # ses fonctions importeraient l'ancien module : seul l'etat initial compte
verifie("module recharge (redemarrage) : mode arrete", debitsEquilibrage.actif() && neuf.fin == nil)
r("ReglageDebits", 0, "equilibrage off", nil)

print("--- aide")
var ligne = nil
for l: debitsFonctions.aideReglageDebits(nil)    if (l[0] == "equilibrage")    ligne = l    end    end
verifie("aide : entree equilibrage listee", ligne != nil && string.find(ligne[1], "duree") >= 0)
var detail = debitsFonctions.aideReglageDebits("equilibrage")
verifie("aide equilibrage : detail avec exemple", detail != nil && string.find(detail[-1], "ReglageDebits equilibrage") >= 0)

print(ok ? "BANC_DEBITS_EQUILIBRAGE: OK" : "BANC_DEBITS_EQUILIBRAGE: ECHEC")
