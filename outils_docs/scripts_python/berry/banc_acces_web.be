# Banc du controle d'acces des routes web Berry ouvertes a tous jusqu'au 2026-12-06 (plan acces-web-cartes, A1) :
# /modules et /json (controleWeb.be), /discovery (discoveryFonctions.be), /leds et /leds_data (ledsPanelFonctions.be),
# plus le masquage des cles mdp* dans la reponse de /json. Lancer DEPUIS LA RACINE :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_acces_web.be <dossier_vide> [dossier_sources]
# dossier_sources : (mutants) dossier des quatre modules, data/fs par defaut. Derniere ligne : BANC_ACCES_WEB: OK|ECHEC
# Lanceur avec mutants : banc_acces_web.py. Mots de passe du faux persist : factices (SECRET_*), jamais une vraie valeur.
import global
import string
import json
import os
import sys

var SORTIE = global._argv[1]
var SOURCES = size(global._argv) > 2 ? global._argv[2] : "data/fs"
def ecris(chemin, texte)
    var f = open(chemin, "w")
    f.write(texte)
    f.close()
end
def lis(chemin)
    var f = open(chemin, "r")
    var t = f.read()
    f.close()
    return t
end

os.mkdir(SORTIE + "/modules")
for nom: ["controleWeb", "webFonctions", "discoveryFonctions", "ledsPanelFonctions", "configGlobal"]
    ecris(SORTIE + "/modules/" + nom + ".be", lis(SOURCES + "/" + nom + ".be"))
end
# Faux webserver : tout appel autre que check_privileged_access compte dans APPELS (une route refusee n'en fait aucun)
ecris(SORTIE + "/modules/webserver.be", "import global\nvar w = module('webserver')\n"
    "def compte() global.APPELS += 1 end\n"
    "w.HTTP_GET = 1  w.HTTP_POST = 2  w.HTTP_ANY = 3\n"
    "w.check_privileged_access = def () return global.ACCES end\n"
    "w.on = def (uri, f, m) global.ROUTES[uri] = f end\n"
    "w.has_arg = def (a) compte() return global.ARGS.contains(a) end\n"
    "w.arg = def (a) compte() return global.ARGS[a] end\n"
    "w.arg_size = def () compte() return size(global.ARGS) end\n"
    "w.header = def (h) compte() return h == 'Host' ? '192.168.0.43' : nil end\n"
    "w.content_open = def (c, t) compte() end\n"
    "w.content_start = def (t) compte() end\n"
    "w.content_send_style = def () compte() end\n"
    "w.content_button = def (b) compte() end\n"
    "w.content_stop = def () compte() end\n"
    "w.content_close = def () compte() end\n"
    "w.content_send = def (t) compte() global.REPONSE += t end\n"
    "w.content_response = def (t) compte() global.REPONSE += t end\n"
    "return w\n")
ecris(SORTIE + "/modules/persist.be", "import global\nvar p = module('persist')\n"
    "p._p = global.PERSIST  p.modules = global.PERSIST['modules']  p.drivers = {}\n"
    "p.find = def (k, d) return global.PERSIST.find(k, d) end\nreturn p\n")
ecris(SORTIE + "/modules/gestionFileFolder.be", "var g = module('gestionFileFolder')\n"
    "g.readFileByLineAndContentSend = def (c) end\ng.readFile = def (c) return '' end\nreturn g\n")
ecris(SORTIE + "/modules/diversFonctions.be", "var d = module('diversFonctions')\n"
    "d.litVeille = def () return {} end\nd.driverComplet = def (n, v) return {} end\nreturn d\n")
ecris(SORTIE + "/modules/gpio.be", "var g = module('gpio')\ng.WS2812 = 1\ng.pin_used = def (p, i) return false end\nreturn g\n")
sys.path().push(SORTIE + "/modules")

global.PERSIST = {
    "serveur": {"nom": "carte", "wifi": {"reseau1": {"nomReseauWifi": "MAISON", "mdpWifi": "SECRET_WIFI"},
                                         "reseau2": {"nomReseauWifi": "", "mdpWifi": ""}},
                "mqtt": {"mdp": "SECRET_MQTT", "topic": "t"}, "rangeExtender": {"AP": {"SSID": "AP", "mdp": "SECRET_AP"}},
                "serveurFTP": {"utilisateur": "u", "mdp": "SECRET_FTP"}},
    "diverses": {"logs": {"general": {"log": "info"}}},
    "modules": {"garage": {"name": "Garage", "activation": "ON"}}
}
global.ACCES = true
global.ARGS = {}
global.ROUTES = {}
global.APPELS = 0
global.REPONSE = ""
global.COMMANDES = []
global.MUETTES = []                # 2e argument de chaque tasmota.cmd (true = log de la commande coupe)
global.LOGS = []
global.boolMute = true
global.modules = global.PERSIST["modules"]
global.serveur = global.PERSIST["serveur"]
# Globales lues par des fonctions non appelees ici : declarees pour la compilation stricte de berry.exe
global.controleGeneral = nil
global.diverses = global.PERSIST["diverses"]
global.drivers = {}
global.Leds = nil
global.LOG_LEVEL_ERREUR = 1
global.LOG_LEVEL_INFO = 2
global.LOG_LEVEL_DEBUG = 3
global.LOG_LEVEL_DEBUG_PLUS = 4
var fauxLog = module("logFonctions")
fauxLog.log = def (m, n, c) global.LOGS.push(str(n) + " " + m) end
fauxLog.actif = def (n, c) return false end
global.logFonctions = fauxLog
var tasmota = module("tasmota")
tasmota.yield = def () end
tasmota.cmd = def (c, m) global.COMMANDES.push(c) global.MUETTES.push(m) return {"Topic": "t"} end
tasmota.add_rule = def (t, f) end
tasmota.add_driver = def (d) end
global.tasmota = tasmota

import controleWeb as W            # module_init : instance, routes /modules et /json posees par web_add_handler
import discoveryFonctions
import ledsPanelFonctions

var echecs = 0
def verifie(nom, attendu, obtenu)
    if (str(attendu) == str(obtenu))
        print("  OK    " + nom)
    else
        print("  ECHEC " + nom + " : attendu " + str(attendu) + ", obtenu " + str(obtenu))
        echecs += 1
    end
end
# Appelle 'f' avec ces droits et ces arguments : "leve" si une exception sort, sinon "ok"
def appelle(acces, args, f)
    global.ACCES = acces
    global.ARGS = args
    global.APPELS = 0
    global.REPONSE = ""
    global.COMMANDES = []
    try
        f()
    except .. as e, m
        return "leve " + str(e) + " " + str(m)
    end
    return "ok"
end

print("Routes enregistrees par controleWeb")
verifie("/modules et /json enregistrees", "true true", str(global.ROUTES.contains("/modules")) + " " + str(global.ROUTES.contains("/json")))

print("Acces refuse : aucune reponse, aucune commande")
var refus = [
    ["/json?commande=Topic", def () global.ROUTES["/json"]() end, {"commande": "Topic"}],
    ["/json (persist entier)", def () global.ROUTES["/json"]() end, {}],
    ["/modules", def () global.ROUTES["/modules"]() end, {"module": "serveur", "categorie": "generale"}],
    ["/discovery", def () discoveryFonctions.affichePageDiscovery() end, {}],
    ["/leds", def () ledsPanelFonctions.envoiePage() end, {}],
    ["/leds_data", def () ledsPanelFonctions.envoieDonnees() end, {}]
]
for r: refus
    var issue = appelle(false, r[2], r[1])
    verifie(r[0] + " refuse", "ok 0 0 ''", issue + " " + str(global.APPELS) + " " + str(size(global.COMMANDES)) + " '" + global.REPONSE + "'")
end

print("Acces permis : les routes repondent (le refus ci-dessus n'est pas un faux webserver muet)")
for r: refus
    appelle(true, r[2], r[1])
    verifie(r[0] + " repond", true, global.APPELS > 0)
end
appelle(true, {"commande": "Topic"}, def () global.ROUTES["/json"]() end)
verifie("/json?commande=Topic execute la commande", "['Topic']", global.COMMANDES)

print("Acces permis : /json ne renvoie aucun mot de passe")
for args: [{}, {"module": "serveur"}]
    var nom = "/json" + (args.contains("module") ? "?module=serveur" : "")
    verifie(nom + " sans exception", "ok", appelle(true, args, def () global.ROUTES["/json"]() end))
    verifie(nom + " sans valeur SECRET_", -1, string.find(global.REPONSE, "SECRET_"))
    verifie(nom + " JSON valide", true, json.load(global.REPONSE) != nil)
    var srv = json.load(global.REPONSE).find("serveur", {})
    verifie(nom + " mdpWifi masque, mdpWifi vide garde", "*** ", srv["wifi"]["reseau1"]["mdpWifi"] + " " + srv["wifi"]["reseau2"]["mdpWifi"])
    verifie(nom + " mdp MQTT, AP et FTP masques", "*** *** ***", srv["mqtt"]["mdp"] + " " + srv["rangeExtender"]["AP"]["mdp"] + " " + srv["serveurFTP"]["mdp"])
    verifie(nom + " autres valeurs intactes", "MAISON t u", srv["wifi"]["reseau1"]["nomReseauWifi"] + " " + srv["mqtt"]["topic"] + " " + srv["serveurFTP"]["utilisateur"])
end
verifie("persist en RAM intact (masque a l'envoi seulement)", "SECRET_MQTT", global.PERSIST["serveur"]["mqtt"]["mdp"])

print("Mot de passe web pose au demarrage (configGlobal.motDePasseWeb, cle serveur.web)")
import configGlobal
def pose(web)
    global.COMMANDES = []
    global.MUETTES = []
    global.LOGS = []
    var r = nil
    try
        r = configGlobal.motDePasseWeb(web)
    except .. as e, m
        return "leve " + str(e) + " " + str(m)
    end
    return str(r) + " " + str(global.COMMANDES)
end
# Nombre de logs d'erreur (niveau 1) du dernier pose()
def erreurs()    var n = 0    for l: global.LOGS    if l[0] == "1"    n += 1    end    end    return n    end
verifie("cle web absente : rien pose, muet", "false [] 0", pose(nil) + " " + str(size(global.LOGS)))
verifie("web sans mdp : rien pose, muet", "false [] 0", pose({}) + " " + str(size(global.LOGS)))
verifie("web.mdp vide : rien pose, muet", "false [] 0", pose({"mdp": ""}) + " " + str(size(global.LOGS)))
verifie("web pas un map : rien pose, une erreur", "false [] 1", pose("SECRET_WEB") + " " + str(erreurs()))
verifie("web.mdp nombre : rien pose, une erreur", "false [] 1", pose({"mdp": 12345678}) + " " + str(erreurs()))
verifie("marqueur non substitue : rien pose, une erreur", "false [] 1", pose({"mdp": "@secret" + ":PASS_WEB"}) + " " + str(erreurs()))
verifie("marqueur non substitue : ni marqueur ni macro dans le log", -1, string.find(global.LOGS.concat("|"), "PASS_WEB"))
verifie("valeur : WebPassword2 envoye (reponse en asterisques)", "true ['WebPassword2 SECRET_WEB']", pose({"mdp": "SECRET_WEB"}))
verifie("valeur : commande muette (log CMD Data coupe)", "[true]", global.MUETTES)
verifie("valeur : absente de tout log", -1, string.find(global.LOGS.concat("|"), "SECRET_WEB"))
var SOURCE_CONFIG = lis(SOURCES + "/configGlobal.be")
verifie("appele en tete de configGlobalByJson sur serveur.web", true,
        string.find(SOURCE_CONFIG, "\tconfigGlobal.motDePasseWeb(serveur.find(\"web\"))") > string.find(SOURCE_CONFIG, "def configGlobal_configGlobalByJson")
        && string.find(SOURCE_CONFIG, "\tconfigGlobal.motDePasseWeb(serveur.find(\"web\"))") < string.find(SOURCE_CONFIG, "data = serveur[\"wifi\"]"))
verifie("configGlobal.be sans la sequence du marqueur (gardes des outils)", -1, string.find(SOURCE_CONFIG, "@secret" + ":"))

print(echecs == 0 ? "BANC_ACCES_WEB: OK" : "BANC_ACCES_WEB: ECHEC (" + str(echecs) + ")")
