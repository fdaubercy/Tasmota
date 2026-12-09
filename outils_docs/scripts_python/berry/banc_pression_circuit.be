# Banc de la pression du circuit sur le 7B (data/bureau/tasmota32s3-ecran-debits-pac/pressionCircuit.be ; plan
# tasks/plans/debits-pac-deux-cartes.md A9e) : lecture du message cave/pression du Pi de la cave, etats (normal, basse,
# erreur, inconnu), peremption, barre bornee, reglages facultatifs du persist, abonnement MQTT, ligne web, ligne 1.3 de la
# dalle, objets de la page 1. Faux firmware : tasmota.millis, mqtt.subscribe, ecranFonctions.persist, logFonctions.
# Lancer DEPUIS LA RACINE DU DEPOT :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_pression_circuit.be <dossier_vide> [module]
# module : (temoins) une copie modifiee de pressionCircuit.be ("-" = l'original). Derniere ligne : BANC_PRESSION_CIRCUIT: OK|ECHEC
import global
import sys
import string
import os

var SORTIE = global._argv[1]
var SOURCE = size(global._argv) > 2 && global._argv[2] != "-" ? global._argv[2] : "data/bureau/tasmota32s3-ecran-debits-pac/pressionCircuit.be"

def lis(chemin)
    var f = open(chemin, "r")
    var t = f.read()
    f.close()
    return t
end
def ecrisFichier(chemin, texte)
    var f = open(chemin, "w")
    f.write(texte)
    f.close()
end

# ---- Faux firmware --------------------------------------------------------------------------------------------
os.mkdir(SORTIE + "/modules")
ecrisFichier(SORTIE + "/modules/pressionCircuit.be", lis(SOURCE))
ecrisFichier(SORTIE + "/modules/eauPac.be", lis("data/bureau/tasmota32s3-ecran-debits-pac/eauPac.be"))   # T° eau PAC (A9f, banc_eau_pac.py)
ecrisFichier(SORTIE + "/modules/mqtt.be", "var mqtt = module('mqtt')\n"
    "mqtt.subscribe = def (t, f) import global global.ABONNES.push([t, f]) end\nreturn mqtt\n")
ecrisFichier(SORTIE + "/modules/ecranFonctions.be", "var ecranFonctions = module('ecranFonctions')\n"
    "ecranFonctions.persist = def () import global return global.PERSIST end\nreturn ecranFonctions\n")
sys.path().push(SORTIE + "/modules")

LOG_LEVEL_ERREUR = 1
LOG_LEVEL_INFO = 2
LOG_LEVEL_DEBUG = 3
LOG_LEVEL_DEBUG_PLUS = 4
global.JOURNAL = []                      # logFonctions.log : [message, niveau, cible]
var fauxLog = module("logFonctions")
fauxLog.log = def (m, n, c) global.JOURNAL.push([m, n, c]) end
global.logFonctions = fauxLog
global.MS = 0                            # tasmota.millis()
var fauxTasmota = module("tasmota")
fauxTasmota.millis = def () return global.MS end
tasmota = fauxTasmota
global.ABONNES = []                      # mqtt.subscribe : [topic, fonction]
global.PERSIST = {}                      # bloc modules.ecranDebits du persist

import pressionCircuit

var echecs = 0
def verifie(nom, ok)
    if (ok)
        print("  OK    " + nom)
    else
        print("  ECHEC " + nom)
        echecs += 1
    end
end
def erreurs()
    var n = 0
    for l: global.JOURNAL    if (l[1] == LOG_LEVEL_ERREUR)    n += 1    end    end
    return n
end
def contient(t, s)    return string.find(t, s) >= 0    end
# Message au format du flux Node-RED du Pi de la cave (fonction b53b13ff.ab945 : globaux capteurs_node1 et capteurs_node2)
def message(valeur, erreur)
    return '{"node1":{"delaiAnalyse":5,"capteur1":{"num":1,"value":21.5,"error":0}},"node2":{"delaiAnalyse":5,'
        '"capteur1":{"num":1,"name":"Pression d\'eau de PAC","typeCapteur":"V_PRESSURE","enabled":true,"error":' + str(erreur) +
        ',"pression":0,"value":' + str(valeur) + ',"timestamp_majCompteur":1764950000000,"measurement":"pression_eau_PAC",'
        '"limites":[0,0.1,0.6,1.8]},"capteur2":{"num":2,"value":3}}}'
end
def remet()
    pressionCircuit.valeur = nil
    pressionCircuit.erreur = 0
    pressionCircuit.recu = nil
    pressionCircuit.perdue = false
    pressionCircuit.depuis = nil
    global.JOURNAL = []
    global.PERSIST = {}
end

print("--- Avant le premier message")
var e = pressionCircuit.etat(0)
verifie("etat inconnu, -,--, barre 0, gris, sans mot", e["etat"] == "inconnu" && e["texte"] == "-,--" && e["barre"] == 0 &&
    e["couleur"] == "#5B6B7C" && e["mot"] == "")

print("--- Message reel : 0,66 bar, error 0")
pressionCircuit.recoit(message(0.66, 0), 1000)
e = pressionCircuit.etat(2000)
verifie("basse : 0,66, barre 37 (0,66 / 1,8), orange, mot basse", e["etat"] == "basse" && e["texte"] == "0,66" && e["barre"] == 37 &&
    e["couleur"] == "#FFA53F" && e["mot"] == "basse")
verifie("cle pression du message (toujours 0) ignoree : valeur lue dans value", pressionCircuit.valeur == 0.66)

print("--- Normale, bornes, entier")
pressionCircuit.recoit(message(1.25, 0), 1000)
e = pressionCircuit.etat(2000)
verifie("normale : 1,25, barre 69, bleu, sans mot", e["etat"] == "normal" && e["texte"] == "1,25" && e["barre"] == 69 &&
    e["couleur"] == "#3FA7FF" && e["mot"] == "")
pressionCircuit.recoit(message(1, 0), 1000)
e = pressionCircuit.etat(2000)
verifie("1 bar pile (entier) : normale, 1,00", e["etat"] == "normal" && e["texte"] == "1,00")
pressionCircuit.recoit(message(2.4, 4), 1000)
e = pressionCircuit.etat(2000)
verifie("2,4 bar (error 4 du Pi, au-dessus de 1,8) : haute, barre pleine, orange, mot haute", e["etat"] == "haute" && e["barre"] == 100 &&
    e["couleur"] == "#FFA53F" && e["mot"] == "haute")
pressionCircuit.recoit(message(1.8, 0), 1000)
verifie("1,8 bar pile : normale (le Pi alarme au-dessus, strictement)", pressionCircuit.etat(2000)["etat"] == "normal")
pressionCircuit.recoit(message(0, 0), 1000)
verifie("0 bar : barre 0, basse", pressionCircuit.etat(2000)["barre"] == 0 && pressionCircuit.etat(2000)["etat"] == "basse")

print("--- Panne signalee par le Pi (error 1 a 3) ; error 4 = alarme de plage, deduite de la valeur")
pressionCircuit.recoit(message(0.5, 2), 1000)
e = pressionCircuit.etat(2000)
verifie("error 2 (capteur deconnecte) : etat erreur, rouge, mot erreur capteur, valeur gardee", e["etat"] == "erreur" && e["couleur"] == "#FF5A5A" &&
    e["mot"] == "erreur capteur" && e["texte"] == "0,50")
var pannes = true
for c: [1, 3]    pressionCircuit.recoit(message(1.2, c), 1000)    pannes = pannes && pressionCircuit.etat(2000)["etat"] == "erreur"    end
verifie("error 1 (ecart de 2 bar) et 3 (pression nulle) : erreur", pannes)
var avant = erreurs()
pressionCircuit.recoit('{"node2":{"capteur1":{"value":null,"error":2}}}', 1500)
e = pressionCircuit.etat(2000)
verifie("capteur muet que le Pi ne republie plus (value null, error 2) : erreur, -,--, barre 0, heure notee, rien journalise",
    e["etat"] == "erreur" && e["texte"] == "-,--" && e["barre"] == 0 && pressionCircuit.valeur == nil && pressionCircuit.recu == 1500 && erreurs() == avant)
verifie("capteur muet : ligne web -,-- et erreur capteur", contient(pressionCircuit.ligneWeb(2000), ">-,--<") && contient(pressionCircuit.ligneWeb(2000), "erreur capteur"))
pressionCircuit.recoit('{"node2":{"capteur1":{"value":null,"error":0}}}', 1600)
verifie("value null sans panne annoncee : message refuse, une erreur journalisee", pressionCircuit.recu == 1500 && erreurs() == avant + 1)
pressionCircuit.recoit(message(0.59, 4), 1000)
verifie("0,59 bar avec error 4 (sous 0,6 pour le Pi) : basse, pas erreur capteur", pressionCircuit.etat(2000)["etat"] == "basse")
pressionCircuit.recoit(message(0.8, 0), 1000)
verifie("error revenu a 0 : plus d'erreur", pressionCircuit.etat(2000)["etat"] == "basse")

print("--- Messages inutilisables : valeur precedente gardee, erreur journalisee")
remet()
pressionCircuit.recoit(message(1.2, 0), 1000)
pressionCircuit.recoit('{"node1":{"capteur1":{"value":3}}}', 5000)
verifie("sans node2 : valeur et heure gardees, une erreur", pressionCircuit.valeur == 1.2 && pressionCircuit.recu == 1000 && erreurs() == 1)
pressionCircuit.recoit('{"node2":{"capteur1":{"value":"haute"}}}', 5000)
verifie("value en texte : refusee, une erreur de plus", pressionCircuit.valeur == 1.2 && erreurs() == 2)
pressionCircuit.recoit("pas du json", 5000)
verifie("JSON illisible : refuse, une erreur de plus", pressionCircuit.valeur == 1.2 && erreurs() == 3)
# message distinct : sur l'ESP32 (entiers de 32 bits), un entier de 13 chiffres rend tout le JSON illisible (2026-12-05)
verifie("JSON illisible : erreur qui le dit", string.find(global.JOURNAL[-1][0], "PRESSION_CIRCUIT_ERREUR: Message illisible") == 0)
pressionCircuit.recoit('{"node2":{"capteur1":{"value":0.9}}}', 6000)
verifie("error absent : vaut 0", pressionCircuit.erreur == 0 && pressionCircuit.valeur == 0.9 && pressionCircuit.recu == 6000)
var cibles = true
var suffixe = true
for l: global.JOURNAL
    if (l[2] != "ecranDebits")    cibles = false    end
    if (l[1] == LOG_LEVEL_ERREUR && string.find(l[0], "PRESSION_CIRCUIT_ERREUR: ") != 0)    suffixe = false    end
end
verifie("journal sur la cible ecranDebits, prefixe PRESSION_CIRCUIT", cibles && size(global.JOURNAL) > 0 &&
    contient(global.JOURNAL[0][0], "PRESSION_CIRCUIT"))
verifie("chaque erreur commence par PRESSION_CIRCUIT_ERREUR:", suffixe && erreurs() == 3)

print("--- Peremption (15 min par defaut)")
remet()
pressionCircuit.recoit(message(1.2, 0), 0)
verifie("a 15 min pile : encore valable", pressionCircuit.etat(900000)["etat"] == "normal")
e = pressionCircuit.etat(900001)
verifie("au-dela de 15 min : inconnu, -,--, barre 0, gris", e["etat"] == "inconnu" && e["texte"] == "-,--" && e["barre"] == 0 &&
    e["couleur"] == "#5B6B7C")
verifie("age en minutes", pressionCircuit.etat(180000)["age"] == 3)

print("--- Reglages facultatifs du persist (modules.ecranDebits.pression)")
remet()
global.PERSIST = {"pression": {"min": 1.2, "max": 2, "peremption": 5, "topic": "essai/pression"}}
pressionCircuit.recoit(message(1.1, 0), 0)
e = pressionCircuit.etat(1000)
verifie("min 1,2 : 1,1 est basse ; barre sur 2 bar : 55", e["etat"] == "basse" && e["barre"] == 55)
verifie("peremption 5 min", pressionCircuit.etat(300001)["etat"] == "inconnu" && pressionCircuit.etat(300000)["etat"] == "basse")
global.PERSIST = {"pression": {"min": "un", "max": -2, "peremption": 0, "topic": ""}}
pressionCircuit.recoit(message(1.1, 0), 0)
e = pressionCircuit.etat(1000)
verifie("valeurs invalides ignorees : defauts (1,1 normale, barre 61)", e["etat"] == "normal" && e["barre"] == 61)
global.PERSIST = {"pression": "pas une map"}
verifie("cle pression qui n'est pas une map : defauts", pressionCircuit.reglage("max") == 1.8 && pressionCircuit.reglage("topic") == "cave/pression")

print("--- Abonnement MQTT")
remet()
global.ABONNES = []
pressionCircuit.abonne()
# cave/pression et non cave/capteurs : 2,8 Ko, au-dela du tampon MQTT de 2 Ko, la carte coupait sa connexion (2026-12-05)
verifie("abonne a cave/pression par defaut", size(global.ABONNES) == 1 && global.ABONNES[0][0] == "cave/pression")
global.MS = 42000
global.ABONNES[0][1]("cave/pression", 0, message(1.3, 0), nil)
verifie("le message recu met la valeur a jour, heure = tasmota.millis()", pressionCircuit.valeur == 1.3 && pressionCircuit.recu == 42000)
global.ABONNES[0][1]("cave/pression", 0, '{"node2":{"capteur1":{"value":0.72,"error":0,"pression":0}}}', nil)
verifie("format de cave/pression (node2.capteur1 seul) : lu", pressionCircuit.valeur == 0.72 && pressionCircuit.erreur == 0)
global.ABONNES = []
global.PERSIST = {"pression": {"topic": "essai/pression"}}
pressionCircuit.abonne()
verifie("topic du persist", global.ABONNES[0][0] == "essai/pression")

print("--- Ligne de la page web (sous le total)")
remet()
var l = pressionCircuit.ligneWeb(0)
verifie("sans mesure : -,--, gris, aucune mesure", contient(l, "Pression du circuit") && contient(l, "-,--") && contient(l, "#5B6B7C") &&
    contient(l, "aucune mesure") && contient(l, "width:0%"))
pressionCircuit.recoit(message(0.66, 0), 0)
l = pressionCircuit.ligneWeb(1000)
verifie("basse : 0,66, orange, barre 37 %, repere a 1 bar (56 %), note de la plage", contient(l, "0,66") && contient(l, "#FFA53F") &&
    contient(l, "width:37%") && contient(l, "left:56%") && contient(l, "basse, 1 à 1,8 bar") && string.find(l, "<tr>") == 0)
pressionCircuit.recoit(message(1.25, 0), 0)
verifie("normale : blanc comme les debits, age de la mesure", contient(pressionCircuit.ligneWeb(180000), "#E8EDF2") &&
    contient(pressionCircuit.ligneWeb(180000), "il y a 3 min") && contient(pressionCircuit.ligneWeb(30000), "à l'instant"))
pressionCircuit.recoit(message(0.5, 2), 0)
verifie("erreur : rouge, erreur capteur", contient(pressionCircuit.ligneWeb(1000), "#FF5A5A") && contient(pressionCircuit.ligneWeb(1000), "erreur capteur"))
pressionCircuit.recoit(message(2.1, 4), 0)
verifie("haute : orange, barre pleine, note de la plage", contient(pressionCircuit.ligneWeb(1000), "#FFA53F") && contient(pressionCircuit.ligneWeb(1000), "width:100%")
    && contient(pressionCircuit.ligneWeb(1000), "haute, 1 à 1,8 bar"))
def compte(t, s)    var n = 0    var i = string.find(t, s)    while (i >= 0)    n += 1    i = string.find(t, s, i + 1)    end    return n    end
var bienFormee = true
for ms: [0, 1000, 900001]
    l = pressionCircuit.ligneWeb(ms)
    bienFormee = bienFormee && compte(l, "<div") == compte(l, "</div>") && compte(l, "<span") == compte(l, "</span>") && compte(l, "{") == 0
        && compte(l, "%%") == 0 && compte(l, "</tr>") == 1
end
verifie("ligne web bien formee : div et span fermes, ni { (remplace par la page) ni %% restant", bienFormee)

print("--- Ligne 1.3 de la dalle")
remet()
var d = pressionCircuit.dalle("Purger, pression, filtre", 0)
verifie("sans mesure : texte d'origine, couleur normale", d[0] == "Purger, pression, filtre" && d[1] == "#E8EDF2")
pressionCircuit.recoit(message(0.66, 0), 0)
d = pressionCircuit.dalle("Purger, pression, filtre", 1000)
verifie("basse : Purger, filtre · 0,66 bar (1 à 1,8), orange", d[0] == "Purger, filtre · 0,66 bar (1 à 1,8)" && d[1] == "#FFA53F")
pressionCircuit.recoit(message(1.25, 0), 0)
d = pressionCircuit.dalle("Purger, pression, filtre", 1000)
verifie("normale : valeur et plage, couleur normale", d[0] == "Purger, filtre · 1,25 bar (1 à 1,8)" && d[1] == "#E8EDF2")
pressionCircuit.recoit(message(0.5, 2), 0)
verifie("erreur : rouge", pressionCircuit.dalle("Purger, pression, filtre", 1000)[1] == "#FF5A5A")
pressionCircuit.recoit(message(2.1, 4), 0)
d = pressionCircuit.dalle("Purger, pression, filtre", 1000)
verifie("haute : Purger, filtre · 2,10 bar (1 à 1,8), orange", d[0] == "Purger, filtre · 2,10 bar (1 à 1,8)" && d[1] == "#FFA53F")

print("--- Objets de la page 1 (7e ligne)")
remet()
global.ECRITS = {}
def ecris(id, attr, val)    global.ECRITS[id + "." + attr] = val    end
pressionCircuit.recoit(message(0.66, 0), 0)
pressionCircuit.ecrit(ecris, 1000)
var w = global.ECRITS
verifie("valeur p1b73, barre p1b72, etat p1b75, couleurs orange", w.find("p1b73.text") == "0,66" && w.find("p1b72.val") == 37 &&
    w.find("p1b75.text") == "basse" && w.find("p1b73.text_color") == "#FFA53F" && w.find("p1b72.bg_color10") == "#FFA53F" &&
    w.find("p1b75.text_color") == "#FFA53F" && w.find("p1b72.border_color") == "#FFA53F")
pressionCircuit.recoit(message(0.5, 2), 0)
pressionCircuit.ecrit(ecris, 1000)
verifie("erreur : mot court « erreur » (74 px de large)", global.ECRITS.find("p1b75.text") == "erreur")
pressionCircuit.recoit(message(2.1, 4), 0)
pressionCircuit.ecrit(ecris, 1000)
verifie("haute : mot « haute » en orange, barre pleine", global.ECRITS.find("p1b75.text") == "haute" && global.ECRITS.find("p1b75.text_color") == "#FFA53F"
    && global.ECRITS.find("p1b72.val") == 100)
pressionCircuit.recoit(message(1.25, 0), 0)
pressionCircuit.ecrit(ecris, 1000)
verifie("normale : bleu, mot vide", global.ECRITS.find("p1b73.text_color") == "#3FA7FF" && global.ECRITS.find("p1b75.text") == "")

print("--- Messages perdus : suivis chaque seconde par suit (meme sans page 1), une erreur au passage a « inconnu »")
remet()
pressionCircuit.suit(0)
pressionCircuit.suit(900000)
verifie("15 min apres le premier suivi, aucun message : pas encore d'erreur", erreurs() == 0)
pressionCircuit.suit(900001)
pressionCircuit.suit(960000)
verifie("aucun message depuis le demarrage, plus de 15 min : une seule erreur, « depuis le demarrage »", erreurs() == 1
    && string.find(global.JOURNAL[-1][0], "PRESSION_CIRCUIT_ERREUR: ") == 0 && string.find(global.JOURNAL[-1][0], "depuis le demarrage") > 0)
pressionCircuit.recoit(message(1.2, 0), 1000000)
pressionCircuit.suit(1000000)
pressionCircuit.suit(1900000)
verifie("15 min tout juste apres un message : pas d'erreur", erreurs() == 1)
pressionCircuit.suit(1900001)
pressionCircuit.suit(1960000)
verifie("plus de message depuis 15 min : une seule erreur PRESSION_CIRCUIT_ERREUR, pas une par seconde", erreurs() == 2
    && string.find(global.JOURNAL[-1][0], "PRESSION_CIRCUIT_ERREUR: Aucune mesure du Pi de la cave depuis 15 min") == 0)
verifie("a la perte, heure de reception oubliee : inconnu meme quand ms - recu deborderait (24,8 jours)", pressionCircuit.recu == nil
    && pressionCircuit.etat(-2147000000)["etat"] == "inconnu" && pressionCircuit.etat(1960000)["texte"] == "-,--")
pressionCircuit.recoit(message(1.2, 0), 2000000)
pressionCircuit.suit(2000000)
pressionCircuit.suit(2900001)
verifie("message revenu puis perdu de nouveau : une erreur de plus", erreurs() == 3)
global.ECRITS = {}
pressionCircuit.ecrit(ecris, 5000000)
verifie("l'affichage ne journalise rien (la perte est suivie par suit)", erreurs() == 3 && global.ECRITS.find("p1b73.text") == "-,--")

print(echecs == 0 ? "BANC_PRESSION_CIRCUIT: OK" : "BANC_PRESSION_CIRCUIT: ECHEC (" + str(echecs) + ")")
