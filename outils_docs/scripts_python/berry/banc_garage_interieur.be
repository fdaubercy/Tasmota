# Banc de test Berry de la vue interieure du garage cote P4 (plan tasks/plans/garage-interieur-plateformes.md A1) :
# data/fs/vrPages.be (cle interieur de facade(), envoi de /sd/js/voletsInterieur.js a l'accueil, "led" et "plateformes" de
# GET /volets?f=capteurs, actions led et plateforme de POST /volets). VRAI vrPages.be, VRAIS vrFonctions.be et vrReglage.be,
# VRAI persist du P4 lu en memoire (le banc y ajoute en memoire interieur, led et le relais 27 ; rien n'est ecrit),
# webserver, fichiers et relais bouchonnes ; crochet global.interieurGarage simule (liste fixe, appels notes).
# -----------------------------------------------------------------------------------------------
# Lancer via son enveloppe Python (code de sortie, mutants) :
#     python outils_docs/scripts_python/berry/banc_garage_interieur.py
# Ou directement, DEPUIS LA RACINE DU DEPOT (dossier_sources : dossier d'un vrPages.be mute ; data/fs fournit le reste) :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_garage_interieur.be [dossier_sources]
# Ne teste ni le dessin (test_volets_interieur.mjs), ni la page reelle (sonde test_volets_interieur_chrome.py).
# Aucune valeur du persist n'est affichee. Derniere ligne : BANC_GARAGE_INTERIEUR: OK|ECHEC, lue par l'enveloppe.
import global
import sys
import string
import json
var SOURCES = size(global._argv) > 1 ? global._argv[1] : "data/fs"
sys.path().push("data/fs")                                                  # vrFonctions, vrReglage (vrais)
sys.path().push(SOURCES)                                                    # le dernier chemin pousse l'emporte : vrPages eprouve
sys.path().push("outils_docs/scripts_python/berry/bouchons_berry")
sys.path().push("outils_docs/scripts_python/berry/bouchons_berry/volets")      # webserver (routes, envoye), en dernier

var LOG_LEVEL_ERREUR = 1
var LOG_LEVEL_INFO = 2
var LOG_LEVEL_DEBUG = 3
var LOG_LEVEL_DEBUG_PLUS = 4
var boolMute = true
var journal = []
class LogStub def log(m, n, c) journal.push([str(m), n]) end def actif(n, c) return true end end
var logFonctions = LogStub()
class Driver end
class TasmotaStub
    var power, poses
    def init() self.power = [] for i: 0 .. 31 self.power.push(false) end self.poses = [] end
    def cmd(c, m) return (c == "WebRefresh" ? {"WebRefresh": 2345} : {}) end
    def get_power() return self.power end
    def set_power(i, v) self.poses.push([i, v]) self.power[i] = v end
    def millis() return 0 end
end
var tasmota = TasmotaStub()

# VRAI persist du P4 ; ajouts en memoire seulement
var CARTE = "data/garage/tasmota32p4-serveur-modbus"
var fp = open(CARTE + "/_persist.json", "r")
var donnees = json.load(fp.read())
fp.close()
var drivers = donnees["drivers"]
var modules = donnees["modules"]
var serveur = donnees["serveur"]
var facadeP = drivers["voletRoulants"]["facade"]
var relaisP = modules["garage"]["environnement"]["relais"]
var INTERIEUR_PERSIST = facadeP.find("interieur")
var INTERIEUR = {"activation": "ON", "longueur": 10, "hauteur": 2.30, "porte": {"hauteur": 2.0, "finRail": 2.2},
                 "poutres": [[2.30, 2.50], [5.00, 5.20]], "plateformes": [{"x0": 2.60, "x1": 4.90, "bas": 0.10}, {"x0": 5.30, "x1": 7.60, "bas": 0.10}]}

import webserver
import gestionFileFolder
gestionFileFolder.readFileByLineAndContentSend = def (chemin) webserver.envoye.push("[" + chemin + "]") end
import vrPages

var echecs = 0
def verifie(c, nom)
    print((c ? "  ok   " : "  ECHEC ") + nom)
    if !c    echecs += 1    end
end
# Reponse JSON d'une route (nil si rien n'est envoye)
def appel(f, args)
    webserver.raz(args)
    f()
    var t = webserver.texte()
    return (size(t) > 0 ? json.load(t) : nil)
end
def capteurs()    return appel(vrPages.route, {"f": "capteurs"})    end
def ordre(args)    return appel(vrPages.ordre, args)    end
def fichiers(t)
    var r = []
    var i = string.find(t, "[/")
    while i > -1
        var j = string.find(t, "]", i)
        r.push(t[i + 1 .. j - 1])
        i = string.find(t, "[/", j)
    end
    return r
end

print("1. facade() porte la cle interieur du persist")
if INTERIEUR_PERSIST != nil
    verifie(vrPages.facade().find("interieur") == INTERIEUR_PERSIST, "interieur tel que le persist du P4 le donne")
end
facadeP["interieur"] = INTERIEUR
verifie(vrPages.facade().find("interieur") == INTERIEUR, "interieur pose en memoire : rendu tel quel")
facadeP.remove("interieur")
var sans = vrPages.facade()
verifie(sans != nil && sans.find("interieur") == nil, "sans cle interieur : nil, le reste de la facade inchange")

print("2. Accueil : /sd/js/voletsInterieur.js apres volets.js, dans son propre script, seulement si interieur.activation = ON")
facadeP["interieur"] = INTERIEUR
webserver.raz()
vrPages.accueil()
var page = webserver.texte()
verifie(fichiers(page) == ["/sd/js/volets.js", "/sd/js/voletsInterieur.js"], "interieur ON : volets.js puis voletsInterieur.js (" + str(fichiers(page)) + ")")
verifie(string.find(page, "[/sd/js/volets.js]</script><script>[/sd/js/voletsInterieur.js]</script>") > -1, "chacun dans son script (une erreur de l'un n'arrete pas l'autre), scripts refermes")
# Garde (panne du 05/12) : le script est pose a la RACINE du dossier de la carte ; au demarrage,
# gestionFileFolder.listeEtRepartitLesFichiers range tout .js de la racine dans /sd/js : c'est la que vrPages doit le lire.
var fjs = open(CARTE + "/voletsInterieur.js", "r")
verifie(fjs != nil && size(fjs.read()) > 0, "voletsInterieur.js a la racine du dossier du P4 (donc range dans /sd/js sur la carte)")
fjs.close()
var ffo = open("data/fs/gestionFileFolder.be", "r")
var sffo = ffo.read()
ffo.close()
verifie(string.find(sffo, 'filePath = "/sd/js/" + nameFile') > -1, "gestionFileFolder range toujours les .js de la racine dans /sd/js")
var debut = string.find(page, "window.VOLETS=") + 14
var v = json.load(page[debut .. string.find(page, ";</script>") - 1])
verifie(v != nil && v.find("interieur") != nil && v["interieur"]["activation"] == "ON" && v["interieur"]["plateformes"][1]["x1"] == 7.60, "window.VOLETS porte interieur (cotes lues par la page)")
INTERIEUR["activation"] = "OFF"
webserver.raz()
vrPages.accueil()
verifie(fichiers(webserver.texte()) == ["/sd/js/volets.js"], "interieur OFF : volets.js seul")
facadeP.remove("interieur")
webserver.raz()
vrPages.accueil()
verifie(fichiers(webserver.texte()) == ["/sd/js/volets.js"], "sans interieur : volets.js seul")
INTERIEUR["activation"] = "ON"

print("3. GET /volets?f=capteurs : led et plateformes")
var c = capteurs()
verifie(c != nil && !c.contains("led") && !c.contains("plateformes"), "ni led declaree ni crochet : ni « led » ni « plateformes »")
verifie(c != nil && c.contains("camera") && c.contains("lampe") && c.contains("1"), "camera, lampe et fins de course du VR1 toujours la")
facadeP["led"] = {"module": "garage", "id": 27}
relaisP["relai27"] = {"activation": "ON", "nom": "Carré LED Plateforme 1", "id": 27}
tasmota.power[26] = true
c = capteurs()
verifie(c != nil && c["led"] == "ON", "facade.led declaree (relais 27 allume) : « led » ON")
tasmota.power[26] = false
verifie(capteurs()["led"] == "OFF", "relais 27 eteint : « led » OFF")
class Crochet
    var appels, reponse
    def init() self.appels = [] self.reponse = [true, "Plateforme 1 : montée"] end
    def etatPlateformes() return [{"p": 100, "sens": 0, "etat": "valide"}, {"p": nil, "sens": 0, "etat": "muet"}] end
    def commandePlateforme(n, o) self.appels.push([n, o]) return self.reponse end
end
var crochet = Crochet()
global.interieurGarage = crochet
c = capteurs()
verifie(c != nil && size(c["plateformes"]) == 2 && c["plateformes"][0]["etat"] == "valide" && c["plateformes"][1]["etat"] == "muet", "crochet present : « plateformes » = sa liste")
global.interieurGarage = nil
verifie(!capteurs().contains("plateformes"), "crochet retire : plus de « plateformes »")
class CrochetCasse def etatPlateformes() raise "pf_erreur", "etat casse" end def commandePlateforme(n, o) return [false, "x"] end end
global.interieurGarage = CrochetCasse()
journal = []
c = capteurs()
var c2 = capteurs()
def nbErreurs(texte) var n = 0 for l: journal    if l[1] == LOG_LEVEL_ERREUR && string.find(l[0], texte) > -1    n += 1    end    end return n end
verifie(webserver.code == 200 && c != nil && c2 != nil && !c.contains("plateformes") && c.contains("1") && c.contains("camera") && c.contains("lampe"),
        "crochet qui leve : la reponse part quand meme (fins de course, camera, lampe), sans « plateformes »")
verifie(nbErreurs("VR_PAGES_ERREUR: Plateformes") == 1, "crochet qui leve : une seule ligne d'erreur pour deux lectures (" + str(nbErreurs("VR_PAGES_ERREUR: Plateformes")) + ")")
global.interieurGarage = crochet
capteurs()
global.interieurGarage = CrochetCasse()
capteurs()
verifie(nbErreurs("VR_PAGES_ERREUR: Plateformes") == 2, "nouvelle panne apres un retour : de nouveau une ligne d'erreur")
global.interieurGarage = nil

print("4. POST action=led")
var r = ordre({"action": "led", "etat": "ON"})
verifie(webserver.code == 200 && r["ok"] && tasmota.poses[-1] == [26, true], "led ON : set_power(26, true), relais 27")
verifie(string.find(r["message"], " allumé") > -1 && string.find(r["message"], "allumée") < 0, "message masculin « … allumé » (" + r["message"] + ")")
r = ordre({"action": "led", "etat": "OFF"})
verifie(webserver.code == 200 && tasmota.poses[-1] == [26, false] && string.find(r["message"], " éteint") > -1 && string.find(r["message"], "éteinte") < 0, "led OFF : relais 27 eteint, « … éteint »")
r = ordre({"action": "camera", "etat": "ON"})
verifie(webserver.code == 200 && string.find(r["message"], "allumée") > -1, "camera : message toujours au feminin (« allumée »)")
facadeP.remove("led")
var nposes = size(tasmota.poses)
r = ordre({"action": "led", "etat": "ON"})
verifie(webserver.code == 400 && !r["ok"] && r["message"] == "Carré LED non déclaré" && size(tasmota.poses) == nposes, "led non declaree : 400 « Carré LED non déclaré », aucun relais touche")

print("5. POST action=plateforme")
r = ordre({"action": "plateforme", "id": "1", "ordre": "monte"})
verifie(webserver.code == 400 && r != nil && !r["ok"] && r["message"] == "Plateformes non déclarées", "sans crochet : 400 « Plateformes non déclarées »")
global.interieurGarage = crochet
r = ordre({"action": "plateforme", "id": "2", "ordre": "arret"})
verifie(webserver.code == 200 && r["ok"] && crochet.appels == [[2, "arret"]] && r["message"] == "Plateforme 1 : montée", "avec crochet : commandePlateforme(2, « arret ») relaye, sa reponse rendue")
crochet.reponse = [false, "Plateforme 1 : carte muette"]
r = ordre({"action": "plateforme", "id": "1", "ordre": "monte"})
verifie(webserver.code == 400 && !r["ok"] && crochet.appels[-1] == [1, "monte"], "refus du crochet : 400")
var erreurs = 0
for l: journal    if l[1] == LOG_LEVEL_ERREUR && string.find(l[0], "carte muette") > -1    erreurs += 1    end    end
verifie(erreurs == 1, "refus journalise en erreur")
var nappels = size(crochet.appels)
r = ordre({"action": "plateforme", "id": "1", "ordre": "monter a 50"})
verifie(webserver.code == 400 && !r["ok"] && r["message"] == "Ordre inconnu pour une plateforme" && size(crochet.appels) == nappels, "ordre inconnu : 400, crochet jamais appele")
r = ordre({"action": "plateforme", "id": "1"})
verifie(webserver.code == 400 && size(crochet.appels) == nappels, "ordre absent : 400, crochet jamais appele")
global.interieurGarage = nil

print("6. Acces refuse")
webserver.privilegie = false
verifie(capteurs() == nil && webserver.code == nil, "GET sans acces privilegie : aucune reponse")
var n = size(crochet.appels)
global.interieurGarage = crochet
verifie(ordre({"action": "plateforme", "id": "1", "ordre": "monte"}) == nil && size(crochet.appels) == n, "POST sans acces privilegie : aucune reponse, aucun ordre")
global.interieurGarage = nil
webserver.privilegie = true

if INTERIEUR_PERSIST != nil    facadeP["interieur"] = INTERIEUR_PERSIST    end
relaisP.remove("relai27")
print(echecs == 0 ? "BANC_GARAGE_INTERIEUR: OK" : "BANC_GARAGE_INTERIEUR: ECHEC (" + str(echecs) + ")")
