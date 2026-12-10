# Banc des T° eau aller et retour de la PAC sur le 7B (data/bureau/tasmota32s3-ecran-debits-pac/eauPac.be ; plan
# tasks/plans/debits-pac-deux-cartes.md A9f) : lecture de node1 du message cave/pression (passe par pressionCircuit.recoit),
# etats, peremption, barre bornee, ecart, points de la courbe toutes les 5 min (60 au plus), page 8 de la dalle, ligne web.
# Faux firmware : tasmota.millis, mqtt.subscribe, ecranFonctions.persist, logFonctions. Lancer DEPUIS LA RACINE DU DEPOT :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_eau_pac.be <dossier_vide> [module]
# module : (temoins) une copie modifiee de eauPac.be ("-" = l'original). Derniere ligne : BANC_EAU_PAC: OK|ECHEC
import global
import sys
import string
import os

var CARTE = "data/bureau/tasmota32s3-ecran-debits-pac/"
var SORTIE = global._argv[1]
var SOURCE = size(global._argv) > 2 && global._argv[2] != "-" ? global._argv[2] : CARTE + "eauPac.be"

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
ecrisFichier(SORTIE + "/modules/eauPac.be", lis(SOURCE))
ecrisFichier(SORTIE + "/modules/pressionCircuit.be", lis(CARTE + "pressionCircuit.be"))
ecrisFichier(SORTIE + "/modules/mqtt.be", "var mqtt = module('mqtt')\nmqtt.subscribe = def (t, f) end\nreturn mqtt\n")
ecrisFichier(SORTIE + "/modules/ecranFonctions.be", "var ecranFonctions = module('ecranFonctions')\n"
    "ecranFonctions.persist = def () return {} end\nreturn ecranFonctions\n")
sys.path().push(SORTIE + "/modules")

LOG_LEVEL_ERREUR = 1
LOG_LEVEL_INFO = 2
LOG_LEVEL_DEBUG = 3
LOG_LEVEL_DEBUG_PLUS = 4
global.JOURNAL = []
var fauxLog = module("logFonctions")
fauxLog.log = def (m, n, c) global.JOURNAL.push([m, n, c]) end
global.logFonctions = fauxLog
var fauxTasmota = module("tasmota")
fauxTasmota.millis = def () return 0 end
tasmota = fauxTasmota

import eauPac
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
# Trame reelle du Pi lue sur le broker le 2026-12-08 a 05:18:39 (noeud a9e00001 du flux), valeurs remplacables
def message(aller, eAller, retour, eRetour, pression)
    return '{"node2":{"capteur1":{"value":' + pression + ',"error":0}},"node1":{"capteur0":{"value":' + aller + ',"error":' +
        str(eAller) + '},"capteur1":{"value":' + retour + ',"error":' + str(eRetour) + '}}}'
end
def remet()
    eauPac.valeurs = [nil, nil]
    eauPac.erreurs = [0, 0]
    eauPac.recu = nil
    eauPac.histo = [[], [], []]
    eauPac.points = 0
    eauPac.dernier = nil
    pressionCircuit.valeur = nil
    pressionCircuit.recu = nil
    global.JOURNAL = []
end
var ecrits = {}
def ecris(id, attr, val)    ecrits[id + "." + attr] = val    end

print("--- reception (par pressionCircuit.recoit, un seul abonnement)")
remet()
verifie("trame reelle : pression et deux sondes lues, aucune erreur", pressionCircuit.recoit(message("35.3", 0, "39.5", 0, "0.71"), 1000)
        && eauPac.valeurs == [35.3, 39.5] && eauPac.erreurs == [0, 0] && eauPac.recu == 1000 && pressionCircuit.valeur == 0.71 && erreurs() == 0)
var x = eauPac.etat(0, 1000)
verifie("aller normal : « 35,3 », barre 59 (35,3 sur 60), bleu", x["etat"] == "normal" && x["texte"] == "35,3" && x["barre"] == 59 && x["couleur"] == "#3FA7FF")
verifie("ecart aller - retour : « -4,2 »", eauPac.ecart(1000) == "-4,2")
remet()
verifie("ancien flux (node2 seul) : rien lu, aucune erreur", pressionCircuit.recoit('{"node2":{"capteur1":{"value":0.8,"error":0}}}', 5)
        && eauPac.recu == nil && eauPac.etat(0, 5)["etat"] == "inconnu" && erreurs() == 0)
verifie("sans mesure : « -,- », barre vide, gris", eauPac.etat(1, 5)["texte"] == "-,-" && eauPac.etat(1, 5)["barre"] == 0 && eauPac.etat(1, 5)["couleur"] == "#5B6B7C")
remet()
pressionCircuit.recoit(message("null", 2, "40.1", 0, "0.9"), 10)
verifie("sonde muette du Pi (null, error 2) : erreur rouge, l'autre normale, rien journalise", eauPac.etat(0, 10)["etat"] == "erreur"
        && eauPac.etat(0, 10)["couleur"] == "#FF5A5A" && eauPac.etat(1, 10)["etat"] == "normal" && erreurs() == 0 && eauPac.ecart(10) == nil)
pressionCircuit.recoit(message("41.0", 4, "40.1", 0, "0.9"), 20)
verifie("alarme de plage du Pi (error 4) : valeur gardee, normale", eauPac.etat(0, 20)["etat"] == "normal" && eauPac.valeurs[0] == 41.0)
pressionCircuit.recoit(message('"x"', 0, "40.5", 0, "0.9"), 30)
verifie("valeur non numerique : erreur journalisee, ancienne valeur gardee, l'autre sonde lue", erreurs() == 1 && eauPac.valeurs[0] == 41.0
        && eauPac.valeurs[1] == 40.5 && contient(global.JOURNAL[2][0], "EAU_PAC_ERREUR:") && global.JOURNAL[2][2] == "ecranDebits")
pressionCircuit.recoit(message("38", 1, "40.5", 0, "0.9"), 40)
verifie("panne du noeud (error 1) avec valeur : erreur", eauPac.etat(0, 40)["etat"] == "erreur")
remet()
pressionCircuit.recoit(message("75", 0, "-3", 0, "0.9"), 0)
verifie("barre bornee : 75 °C -> 100, -3 °C -> 0", eauPac.etat(0, 0)["barre"] == 100 && eauPac.etat(1, 0)["barre"] == 0)
verifie("peremption : normale a 15 min pile, inconnue au-dela", eauPac.etat(0, 900000)["etat"] == "normal" && eauPac.etat(0, 900001)["etat"] == "inconnu")
# Heure oubliee a la peremption par le suivi de chaque seconde : sinon ms - recu deborde apres 24,8 jours (millis sur 32 bits) et
# la vieille valeur redevient « normale »
eauPac.echantillonne(900000)
verifie("suivi a 15 min pile : heure de reception gardee", eauPac.recu == 0)
eauPac.echantillonne(900001)
verifie("suivi au-dela : heure oubliee, sondes inconnues, valeurs et erreurs effacees", eauPac.recu == nil
        && eauPac.etat(0, 900001)["etat"] == "inconnu" && eauPac.valeurs == [nil, nil] && eauPac.erreurs == [0, 0])
# Message partiel apres la perte : la sonde illisible ne ressort pas avec sa valeur d'avant la perte
pressionCircuit.recoit(message('"x"', 0, "33", 0, "0.9"), 1000000)
verifie("message partiel apres la perte : aller sans valeur (erreur), pas l'ancienne valeur vue normale", eauPac.recu == 1000000
        && eauPac.etat(0, 1000000)["etat"] == "erreur" && eauPac.etat(1, 1000000)["texte"] == "33,0")
pressionCircuit.recoit(message("36", 0, "33", 0, "0.9"), 1000001)
verifie("message suivant : heure reprise, normale", eauPac.recu == 1000001 && eauPac.etat(0, 1000001)["etat"] == "normal")
# Meme cas sans suivi entre la perte et le message partiel (fenetre d'une seconde) : la reception oublie d'abord le perime
remet()
pressionCircuit.recoit(message("35.3", 0, "39.5", 0, "0.71"), 0)
pressionCircuit.recoit(message('"x"', 0, "33", 0, "0.9"), 900001)
verifie("message partiel perime sans suivi : aller sans valeur (erreur), pas 35,3 vu normal", eauPac.recu == 900001
        && eauPac.etat(0, 900001)["etat"] == "erreur" && eauPac.etat(1, 900001)["texte"] == "33,0")

print("--- points de la courbe (5 min, 60 au plus)")
remet()
pressionCircuit.recoit(message("35.3", 0, "39.5", 0, "0.71"), 0)
verifie("premier point tout de suite : dixiemes de °C et centiemes de bar", eauPac.echantillonne(0) && eauPac.histo == [[353], [395], [71]] && eauPac.points == 1)
verifie("4 min 59 s plus tard : pas de point", !eauPac.echantillonne(299999) && eauPac.points == 1)
pressionCircuit.recoit(message("-1.26", 0, "null", 2, "0.71"), 300000)
verifie("5 min : un point ; sonde muette = nil ; negatif arrondi (-1,26 -> -13)", eauPac.echantillonne(300000) && eauPac.histo[0][1] == -13
        && eauPac.histo[1][1] == nil && eauPac.histo[2][1] == 71)
for k: 2 .. 61    eauPac.echantillonne(300000 * k)    end
verifie("61 periodes de plus : 60 points gardes, les plus vieux retires, compteur a 62", size(eauPac.histo[0]) == 60 && size(eauPac.histo[2]) == 60
        && eauPac.points == 62 && eauPac.histo[0][0] == -13 && eauPac.histo[0][59] == nil)
remet()
pressionCircuit.recoit('{"node2":{"capteur1":{"value":0.5,"error":1}},"node1":{"capteur0":{"value":30,"error":0},"capteur1":{"value":28,"error":0}}}', 0)
verifie("pression en panne (error 1, valeur presente) : trou dans la courbe, T° gardees", eauPac.echantillonne(0) && eauPac.histo == [[300], [280], [nil]])

print("--- page 8 et page web")
remet()
pressionCircuit.recoit(message("35.3", 0, "39.5", 0, "0.71"), 0)
eauPac.ecrit(ecris, 125000)
verifie("ligne aller : barre 59, valeur blanche, note de l'echelle", ecrits["p8b12.val"] == 59 && ecrits["p8b13.text"] == "35,3"
        && ecrits["p8b13.text_color"] == "#E8EDF2" && ecrits["p8b15.text"] == "barre de 0 à 60 °C" && ecrits["p8b12.border_color"] == "#3FA7FF")
verifie("ligne retour : « 39,5 »", ecrits["p8b23.text"] == "39,5" && ecrits["p8b22.val"] == 66)
verifie("ligne pression : « 0,71 » orange, basse", ecrits["p8b33.text"] == "0,71" && ecrits["p8b33.text_color"] == "#FFA53F"
        && ecrits["p8b35.text"] == "basse, 1 à 1,8 bar conseillé" && ecrits["p8b32.border_color"] == "#FFA53F")
verifie("ecart et age : « -4,2 °C », il y a 2 min", ecrits["p8b41.text"] == "Écart aller - retour : -4,2 °C"
        && ecrits["p8b42.text"] == "Mesures du Pi de la cave il y a 2 min (une toutes les 5 min)")
verifie("ecrit ne pose pas de point (ecranDebitsFonctions.ecran le fait, meme sans ecran)", eauPac.points == 0)
eauPac.ecrit(ecris, 1000000)
verifie("16 min sans message : sondes « -,- » grises « aucune mesure », pression grise", ecrits["p8b13.text"] == "-,-" && ecrits["p8b15.text"] == "aucune mesure"
        && ecrits["p8b13.text_color"] == "#5B6B7C" && ecrits["p8b35.text"] == "aucune mesure" && ecrits["p8b41.text"] == "Écart aller - retour : -,- °C")
var w = eauPac.ligneWeb(1000)
verifie("ligne web : valeurs, ecart, pastille bleue", contient(w, "35,3 / 39,5") && contient(w, "écart -4,2 °C") && contient(w, "#3FA7FF") && contient(w, "T° eau PAC"))
w = eauPac.ligneWeb(1000000)
verifie("ligne web sans mesure : « -,- / -,- », aucune mesure, grise", contient(w, "-,- / -,-") && contient(w, "aucune mesure") && contient(w, "#5B6B7C"))
remet()
w = eauPac.ligneWeb(0)
verifie("ligne web avant tout message, et ecrit sans message : sans exception", contient(w, "aucune mesure"))
eauPac.ecrit(ecris, 0)
verifie("page 8 avant tout message : « Aucune mesure des sondes »", ecrits["p8b42.text"] == "Aucune mesure des sondes du Pi de la cave")

print("BANC_EAU_PAC: " + (echecs == 0 ? "OK" : "ECHEC (" + str(echecs) + ")"))
