# Banc des commandes Berry qui portent ou renvoient un mot de passe (plan rotation-secrets-cartes, A1, P0-18) :
# RgxSSId, RgxPassword, RgxAddress, RgxSubnet renvoient le bloc Rgx (mot de passe de l'AP en clair), Password1/2 le
# mot de passe Wi-Fi ; tasmota.cmd publie toute reponse sur stat/<topic>/RESULT. Regle verifiee : prefixe "_" (pas de
# publication MQTT, capture Berry gardee), appel muet (true), jamais par Backlog, Password3/4 (reponse masquee).
# Lancer DEPUIS LA RACINE :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_commandes_secretes.be <dossier_vide> [dossier_sources]
# Derniere ligne : BANC_COMMANDES_SECRETES: OK|ECHEC. Lanceur avec mutants : banc_commandes_secretes.py.
# Mots de passe factices (SECRET_*), jamais une vraie valeur.
import global
import string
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
for nom: ["rangeExtenderFonctions", "configGlobal"]
    ecris(SORTIE + "/modules/" + nom + ".be", lis(SOURCES + "/" + nom + ".be"))
end
ecris(SORTIE + "/modules/persist.be", "var p = module('persist')\np.find = def (k, d) return d end\nreturn p\n")
sys.path().push(SORTIE + "/modules")

global.COMMANDES = []              # [commande, muet] de chaque tasmota.cmd
global.LOGS = []
global.boolMute = false            # valeur par defaut de diverses.cmdMute : le banc exige le muet en dur
global.ETAT = {}                   # etat de la fausse carte
global.LOG_LEVEL_ERREUR = 1
global.LOG_LEVEL_INFO = 2
global.LOG_LEVEL_DEBUG = 3
global.LOG_LEVEL_DEBUG_PLUS = 4
var fauxLog = module("logFonctions")
fauxLog.log = def (m, n, c) global.LOGS.push(m) end
fauxLog.actif = def (n, c) return false end
global.logFonctions = fauxLog
global.serveur = {}
global.diverses = {}
global.modules = {}
global.drivers = nil

# Fausse carte : repond comme Tasmota, avec ou sans le prefixe "_" (qui ne change que la publication MQTT)
def repond(c)
    var e = global.ETAT
    var nom = string.split(c, " ")[0]
    if (nom[0] == "_")    nom = nom[1..]    end
    var nomMaj = string.toupper(nom)
    if (nomMaj == "RGXSSID" || nomMaj == "RGXPASSWORD" || nomMaj == "RGXADDRESS" || nomMaj == "RGXSUBNET")
        return {"Rgx": {"Valid": "true", "SSId": e["ap_ssid"], "Password": e["ap_mdp"], "IPAddress": e["ap_ip"], "Subnetmask": e["ap_masque"]}}
    elif (nomMaj == "SSID1")    return {"SSId1": e["ssid1"]}
    elif (nomMaj == "SSID2")    return {"SSId2": e["ssid2"]}
    end
    return {nom: e.find(nomMaj, "OFF")}
end
var tasmota = module("tasmota")
tasmota.cmd = def (c, m) global.COMMANDES.push([c, m]) return repond(c) end
tasmota.add_rule = def (t, f) end
tasmota.add_driver = def (d) end
tasmota.yield = def () end
global.tasmota = tasmota

import rangeExtenderFonctions
import configGlobal

var echecs = 0
def verifie(nom, attendu, obtenu)
    if (str(attendu) == str(obtenu))
        print("  OK    " + nom)
    else
        print("  ECHEC " + nom + " : attendu " + str(attendu) + ", obtenu " + str(obtenu))
        echecs += 1
    end
end
def appelle(f)
    global.COMMANDES = []
    global.LOGS = []
    try
        f()
    except .. as e, m
        return "leve " + str(e) + " " + str(m)
    end
    return "ok"
end
# Commande qui porte ou renvoie un secret : prefixe "_" et muette, sinon fautive
var SENSIBLES = ["RGXSSID", "RGXPASSWORD", "RGXADDRESS", "RGXSUBNET", "PASSWORD1", "PASSWORD2", "PASSWORD3", "PASSWORD4"]
def fautives()
    var f = []
    for cm: global.COMMANDES
        var c = cm[0]
        var nom = string.toupper(string.split(c, " ")[0])
        var porteSecret = string.find(c, "SECRET_") >= 0
        var sensible = porteSecret
        for s: SENSIBLES    if (nom == s || nom == "_" + s)    sensible = true    end    end
        if (string.find(string.toupper(c), "BACKLOG") == 0 && (porteSecret || string.find(string.toupper(c), "PASSWORD") >= 0))
            f.push("Backlog: " + c)
        elif (sensible && (c[0] != "_" || cm[1] != true))
            f.push(c + " (muet " + str(cm[1]) + ")")
        elif (nom == "_PASSWORD1" || nom == "_PASSWORD2")
            f.push("reponse non masquee: " + c)
        end
    end
    return f
end
def noms()
    var n = []
    for cm: global.COMMANDES    n.push(string.split(cm[0], " ")[0])    end
    return n
end
def dans_logs(t)    return string.find(global.LOGS.concat("|"), t) >= 0    end

def ap(ssid, mdp, ip, masque)
    return {"activation": "ON", "AP": {"routeNAPT": "", "SSID": ssid, "mdp": mdp, "IPAddress": ip, "Subnet": masque}}
end
def carte(ssid, mdp, ip, masque)
    global.ETAT = {"ap_ssid": ssid, "ap_mdp": mdp, "ap_ip": ip, "ap_masque": masque, "RGXSTATE": "ON",
                   "ssid1": "MAISON", "ssid2": "MAISON_5GHz"}
end

print("Point d'acces (rangeExtenderFonctions.configExtenderByJson)")
carte("AP", "SECRET_AP", "192.168.4.1", "255.255.255.0")
global.serveur = {"rangeExtender": ap("AP", "SECRET_AP", "192.168.4.1", "255.255.255.0")}
verifie("sans ecart : sans exception", "ok", appelle(rangeExtenderFonctions.configExtenderByJson))
verifie("sans ecart : rien de fautif", [], fautives())
verifie("sans ecart : lectures seules (bloc Rgx, etat)", "['_RgxSSId', 'RgxState']", noms())

global.serveur = {"rangeExtender": ap("AP2", "SECRET_AP2", "192.168.5.1", "255.255.0.0")}
verifie("ecart SSID, mdp, IP : sans exception", "ok", appelle(rangeExtenderFonctions.configExtenderByJson))
verifie("ecart SSID, mdp, IP : rien de fautif", [], fautives())
verifie("ecart : _RgxSSId AP2 puis _RgxPassword SECRET_AP2", true,
        string.find(str(global.COMMANDES), "['_RgxSSId AP2', true], ['_RgxPassword SECRET_AP2', true]") >= 0)
verifie("ecart : _RgxAddress puis _RgxSubnet", true,
        string.find(str(global.COMMANDES), "['_RgxAddress 192.168.5.1', true], ['_RgxSubnet 255.255.0.0', true]") >= 0)
verifie("ecart : mot de passe absent des logs", false, dans_logs("SECRET_AP2"))

print("Reseaux Wi-Fi (configGlobal.regleReseauxWifi)")
var WIFI = {"reseau1": {"nomReseauWifi": "MAISON", "mdpWifi": "SECRET_W1"}, "reseau2": {"nomReseauWifi": "MAISON_5GHz", "mdpWifi": "SECRET_W2"}}
carte("AP", "SECRET_AP", "192.168.4.1", "255.255.255.0")
verifie("SSID identiques : sans exception", "ok", appelle(def () configGlobal.regleReseauxWifi(WIFI) end))
verifie("SSID identiques : aucune ecriture", "['SSId1', 'SSId2']", noms())
global.ETAT["ssid1"] = "ANCIEN1"
global.ETAT["ssid2"] = "ANCIEN2"
verifie("SSID differents : sans exception", "ok", appelle(def () configGlobal.regleReseauxWifi(WIFI) end))
verifie("SSID differents : rien de fautif", [], fautives())
verifie("reseau 1 : _SSId1 puis _Password3 (index 1, reponse masquee)", true,
        string.find(str(global.COMMANDES), "['_SSId1 MAISON', true], ['_Password3 SECRET_W1', true]") >= 0)
verifie("reseau 2 : _SSId2 puis _Password4, puis AP 1", true,
        string.find(str(global.COMMANDES), "['_SSId2 MAISON_5GHz', true], ['_Password4 SECRET_W2', true], ['AP 1',") >= 0)
verifie("mots de passe absents des logs", false, dans_logs("SECRET_W"))
var VIDE = {"reseau1": {"nomReseauWifi": "X", "mdpWifi": ""}, "reseau2": {"nomReseauWifi": "", "mdpWifi": "SECRET_W2"}}
verifie("SSID ou mdp vide : rien ecrit", "ok ['SSId1', 'SSId2']", appelle(def () configGlobal.regleReseauxWifi(VIDE) end) + " " + str(noms()))
var SOURCE_CONFIG = lis(SOURCES + "/configGlobal.be")
verifie("appele par configGlobalByJson sur serveur.wifi", true,
        string.find(SOURCE_CONFIG, "configGlobal.regleReseauxWifi(data)") > string.find(SOURCE_CONFIG, "def configGlobal_configGlobalByJson"))

print("Aucun autre envoi de Rgx* a bloc ni de Password1/2 (sources, puis dossiers des cartes de data/)")
# Lignes de code seulement (commentaires sautes), casse ignoree, formes Backlog comprises : un motif compte s'il n'est
# precede ni de "_" ni de "WEB" (WebPassword2 repond par des asterisques)
var MOTIFS = ["RGXSSID", "RGXPASSWORD", "RGXADDRESS", "RGXSUBNET", "PASSWORD1", "PASSWORD2"]
def balaie(chemin, nom, bruts)
    for ligne: string.split(lis(chemin), "\n")
        var l = string.toupper(ligne)
        var debut = 0
        while (debut < size(l) && (l[debut] == " " || l[debut] == "\t"))    debut += 1    end
        if (debut < size(l) && l[debut] != "#")
            for motif: MOTIFS
                var n = size(string.split(l, motif)) - 1 - (size(string.split(l, "_" + motif)) - 1) - (size(string.split(l, "WEB" + motif)) - 1)
                if (n > 0)    bruts.push(nom + ":" + motif)    end
            end
        end
    end
end
def parcourt(dossier, nom, bruts)
    for f: os.listdir(dossier)
        var chemin = dossier + "/" + f
        if (os.path.isdir(chemin))
            if (f != "fs")    parcourt(chemin, nom + f + "/", bruts)    end     # data/fs : deja lu par SOURCES
        elif (string.find(f, ".be") == size(f) - 3)
            balaie(chemin, nom + f, bruts)
        end
    end
end
var bruts = []
for f: os.listdir(SOURCES)
    if (string.find(f, ".be") == size(f) - 3)    balaie(SOURCES + "/" + f, f, bruts)    end
end
verifie("aucun appel sans prefixe dans les sources", [], bruts)
bruts = []
parcourt("data", "data/", bruts)
verifie("aucun appel sans prefixe dans les dossiers des cartes", [], bruts)

print(echecs == 0 ? "BANC_COMMANDES_SECRETES: OK" : "BANC_COMMANDES_SECRETES: ECHEC (" + str(echecs) + ")")
