# Banc du retour de l'acquisition sur le point d'acces du 7B (debitsWifi.be, carte Serveur Debits de PAC, plan
# debits-pac-deux-cartes A4). Lancer DEPUIS LA RACINE DU DEPOT :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_debits_wifi.be <dossier_vide> [fichier_module]
# fichier_module : (temoin) une copie modifiee de debitsWifi.be. Derniere ligne : BANC_DEBITS_WIFI: OK|ECHEC
import global
import sys
import os

var SORTIE = global._argv[1]
var SOURCE = size(global._argv) > 2 ? global._argv[2] : "data/bureau/tasmota32s3-serveur-debits-pac/debitsWifi.be"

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
ecris(SORTIE + "/modules/debitsWifi.be", lis(SOURCE))
ecris(SORTIE + "/modules/debitsFonctions.be", "import global\nvar d = module('debitsFonctions')\nd.log = def (m, n) global.JOURNAL.push([n, m]) end\nreturn d\n")
sys.path().push(SORTIE + "/modules")

global.LOG_LEVEL_ERREUR = 1
global.LOG_LEVEL_INFO = 2
global.LOG_LEVEL_DEBUG = 3
global.boolMute = true
global.serveur = {"rangeExtender": {"ipMaitre": "192.168.0.51"}}

var fauxTasmota = module("tasmota")
fauxTasmota.cmd = def (c, m)
    if (c == "Ap")    return global.AP == nil ? {} : {"Ap": {str(global.AP): "RESEAU"}}    end
    global.ENVOYES.push(c)
    return {}
end
fauxTasmota.wifi = def ()
    if (global.WIFI_CASSE)    raise "internal_error", "wifi"    end
    return global.WIFI_UP ? {"up": true, "ip": "192.168.0.68"} : {}
end
fauxTasmota.set_timer = def (ms, f, id) global.TIMERS[id] = [ms, f] end
fauxTasmota.remove_timer = def (id) global.TIMERS.remove(id) end
fauxTasmota.yield = def () global.YIELDS += 1 end      # reArme le delai Berry de 4 s (BrTimeoutYield)
global.tasmota = fauxTasmota

# Faux webclient : URL, delais et fermetures gardes ; code, corps ou exception reglés par le cas
# 7B protege (P1-30) : global.MDP_7B non nil -> 401 sans set_auth("admin", ce mot de passe)
class FauxWeb
    var auth
    def set_timeouts(r, c)    global.DELAIS = [r, c]    end
    def begin(u)    global.URLS.push(u)    end
    def set_auth(u, p)    self.auth = [u, p]    global.AUTHS.push([u, p])    end
    def GET()
        global.YIELD_AVANT_GET = global.YIELDS > 0
        if (global.HTTP_LEVE)    raise "network_error", "hors ligne"    end
        if (global.MDP_7B != nil && self.auth != ["admin", global.MDP_7B])    return 401    end
        return global.HTTP_CODE
    end
    def get_string()    return global.HTTP_CORPS    end
    def close()    global.FERMES += 1    end
end
global.webclient = FauxWeb

def remet(ap, wifi)
    import debitsWifi
    global.AP = ap
    global.WIFI_UP = wifi
    global.WIFI_CASSE = false
    global.ENVOYES = []
    global.JOURNAL = []
    global.TIMERS = {}
    global.URLS = []
    global.DELAIS = nil
    global.FERMES = 0
    global.YIELDS = 0
    global.YIELD_AVANT_GET = nil
    global.HTTP_LEVE = false
    global.HTTP_CODE = 200
    global.HTTP_CORPS = '{"RgxState":"ON"}'
    global.MDP_7B = nil
    global.AUTHS = []
    debitsWifi.tours = 0
    debitsWifi.sansWifi = 0
end

# n tours de verifie(), resultat du dernier
def tours(n)
    import debitsWifi
    var r
    for i: 1 .. n    r = debitsWifi.verifie()    end
    return r
end

def niveaux()
    var l = []
    for j: global.JOURNAL    l.push(j[0])    end
    return l
end

# ---- Verifications --------------------------------------------------------------------------------------------
def verifie(nom, cond)
    if cond
        print("  OK   " + nom)
    else
        print("  ECHEC " + nom)
        global.ECHECS += 1
    end
end
global.ECHECS = 0

import debitsWifi

print("--- armement")
remet(2, true)
debitsWifi.demarre()
verifie("demarre : un tour par minute, minuterie debitsWifi", global.TIMERS.contains("debitsWifi") && global.TIMERS["debitsWifi"][0] == 60000)
global.TIMERS = {}
global.WIFI_CASSE = true
debitsWifi.tour()
verifie("tour : exception rattrapee et minuterie rearmee", global.TIMERS.contains("debitsWifi") && niveaux() == [1])

print("--- sur l'AP du 7B (AP1), Wi-Fi present")
remet(1, true)
verifie("20 tours : rien envoye, le 7B jamais interroge", tours(20) == nil && global.ENVOYES == [] && global.URLS == [])

print("--- sur MAISON (AP2), Wi-Fi present, 7B pret")
remet(2, true)
verifie("9 tours : rien, le 7B pas encore interroge", tours(9) == nil && global.URLS == [])
verifie("10e tour : rappel", tours(1) == "rappel")
verifie("10e tour : RgxState demande a ipMaitre", global.URLS == ["http://192.168.0.51/cm?cmnd=RgxState"])
verifie("10e tour : delais de 2 s et 1,5 s", global.DELAIS == [2000, 1500])
verifie("10e tour : delai Berry de 4 s rearme (tasmota.yield) avant le GET", global.YIELD_AVANT_GET == true)
verifie("10e tour : Ap 1 envoye, une ligne info", global.ENVOYES == ["Ap 1"] && niveaux() == [2])
verifie("10e tour : webclient ferme", global.FERMES == 1)

print("--- sur MAISON, 7B pas pret")
remet(2, true)
global.HTTP_CORPS = '{"RgxState":"OFF"}'
verifie("RgxState OFF : pas de rappel, une erreur", tours(10) == nil && global.ENVOYES == [] && niveaux() == [1])
verifie("RgxState OFF : prochaine question 10 tours plus tard", tours(9) == nil && size(global.URLS) == 1 && tours(1) == nil && size(global.URLS) == 2)
remet(2, true)
global.HTTP_CODE = 401
verifie("code 401 : pas de rappel, une erreur", tours(10) == nil && global.ENVOYES == [] && niveaux() == [1])
remet(2, true)
global.HTTP_LEVE = true
var r = nil
try
    r = tours(10)
except .. as e, m
    r = "exception " + str(e)
end
verifie("7B injoignable : exception rattrapee, pas de rappel, une erreur", r == nil && global.ENVOYES == [] && niveaux() == [1])
verifie("7B injoignable : webclient ferme", global.FERMES == 1)
remet(2, true)
global.serveur = {"rangeExtender": {}}
verifie("ipMaitre absent : ni HTTP ni rappel", tours(10) == nil && global.URLS == [] && global.ENVOYES == [])
global.serveur = {"rangeExtender": {"ipMaitre": "192.168.0.51"}}
remet(nil, true)
verifie("Ap illisible : ni HTTP ni rappel", tours(10) == nil && global.URLS == [] && global.ENVOYES == [])

print("--- 7B protege par mot de passe web (P1-30) : identifiants admin + serveur.web.mdp de l'acquisition")
remet(2, true)
global.MDP_7B = "SECRET_WEB"
global.serveur["web"] = {"mdp": "SECRET_WEB"}
verifie("7B protege : rappel avec les identifiants", tours(10) == "rappel" && global.ENVOYES == ["Ap 1"])
verifie("7B protege : set_auth(admin, serveur.web.mdp) une fois", global.AUTHS == [["admin", "SECRET_WEB"]])
for cas: [[{}, "mdp absent"], [{"mdp": ""}, "mdp vide"], [{"mdp": "@secret" + ":PASS_WEB"}, "marqueur non substitue"],
          [{"mdp": 1234}, "mdp qui n'est pas une chaine"], ["ON", "bloc web qui n'est pas un map"]]
    remet(2, true)
    global.MDP_7B = "SECRET_WEB"
    global.serveur["web"] = cas[0]
    verifie(cas[1] + " : pas de set_auth, 401, pas de rappel, une erreur", tours(10) == nil && global.AUTHS == [] && global.ENVOYES == [] && niveaux() == [1])
end
global.serveur.remove("web")

print("--- Wi-Fi absent")
remet(1, false)
verifie("AP1, 9 tours sans Wi-Fi : rien", tours(9) == nil && global.ENVOYES == [])
verifie("AP1, 10e tour sans Wi-Fi : repli sur MAISON (Ap 2), une erreur", tours(1) == "repli" && global.ENVOYES == ["Ap 2"] && niveaux() == [1])
remet(2, false)
verifie("AP2, 10 tours sans Wi-Fi : bascule sur l'AP du 7B (Ap 1)", tours(10) == "repli" && global.ENVOYES == ["Ap 1"])
verifie("sans Wi-Fi : le 7B jamais interroge", global.URLS == [])
remet(1, false)
tours(9)
global.WIFI_UP = true
tours(1)
global.WIFI_UP = false
verifie("coupure de 9 tours, retour, 9 tours : rien (coupure comptee d'affilee)", tours(9) == nil && global.ENVOYES == [])

print("BANC_DEBITS_WIFI: " + (global.ECHECS == 0 ? "OK" : "ECHEC (" + str(global.ECHECS) + ")"))
