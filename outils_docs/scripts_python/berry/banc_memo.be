# Banc du memo d'equilibrage du 7B (plan tasks/plans/debits-pac-deux-cartes.md, A9a ; conception
# docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md) : cases, etat et son fichier, regles R0 a R10, attente,
# boucle 3.3 a 3.6, estimateur, modele. Faux firmware et aides : banc_memo_commun.be (module bancMemo) ; ni la vraie
# carte, ni le vrai LittleFS. Lancer DEPUIS LA RACINE DU DEPOT :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_memo.be <dossier_vide> [dossier des modules]
# dossier des modules : celui de memoCases.be, memoEquilibrage.be, memoRegles.be (defaut : dossier du 7B ; temoins de
# banc_memo.py : une copie mutee). Derniere ligne : BANC_MEMO: OK|ECHEC
import global
import sys
import string
import json
import os
import math

var SORTIE = global._argv[1]
var MODULES = size(global._argv) > 2 ? global._argv[2] : "data/bureau/tasmota32s3-ecran-debits-pac"
global.ok = true
os.mkdir(SORTIE + "/modules")
var _c = open("outils_docs/scripts_python/berry/banc_memo_commun.be", "r")
var _w = open(SORTIE + "/modules/bancMemo.be", "w")
_w.write(_c.read())
_w.close()
_c.close()
sys.path().push(SORTIE + "/modules")
import bancMemo as B
B.prepare(SORTIE, MODULES)
var lis = B.lis, ecris = B.ecris, existe = B.existe, verifie = B.verifie, pres = B.pres, erreurs = B.erreurs, ecritures = B.ecritures
var somme = B.somme, neuf = B.neuf, maquette = B.maquette, egaux = B.egaux, stable = B.stable, releve = B.releve, coche = B.coche, tire = B.tire
var P_DEP = B.P_DEP, Q_DEP = B.Q_DEP, POS_DEP = B.POS_DEP, LAMBDA_DEP = B.LAMBDA_DEP, SANS = B.SANS, NOW = B.NOW, F = B.F

def fin()    print(global.ok ? "BANC_MEMO: OK" : "BANC_MEMO: ECHEC")    end

try
import memoCases
import memoEquilibrage
import memoRegles
neuf()

print("--- cases")
var n6 = [0, 0, 0, 0, 0]
var vus = {}
var eclair = {}
for c: memoCases.CASES
    n6[c["phase"] - 1] += 1
    vus[c["n"]] = true
    if (c["cmd"] != nil)    eclair[c["n"]] = c    end
end
verifie("28 cases, 5 phases, numéros uniques, 4 cases éclair", size(memoCases.CASES) == 28 && size(memoCases.PHASES) == 5 && size(vus) == 28 && size(eclair) == 4)
verifie("cases par phase 6, 6, 7, 5, 4", n6 == [6, 6, 7, 5, 4])
verifie("éclair : 2.1 o, 2.5 p, 3.5 p, 4.4 f", eclair.find("2.1", {}).find("cmd") == "o" && eclair.find("2.5", {}).find("cmd") == "p" && eclair.find("3.5", {}).find("cmd") == "p" && eclair.find("4.4", {}).find("cmd") == "f")
verifie("texte court de 2.1 : Ouvrir la séance, texte long : sa bulle", eclair.find("2.1", {}).find("court") == "Ouvrir la séance" && string.find(str(eclair.find("2.1", {}).find("long")), "Commande de la carte") == 0)
verifie("texte de 3.3 repris de la maquette", memoCases.CASES[memoCases.indice("3.3")]["court"] == "Fermer la favorisée d'un pas")
verifie("indice : 3.3 -> 14, 9.9 -> nil", memoCases.indice("3.3") == 14 && memoCases.indice("9.9") == nil)
verifie("10 lignes « Avant de débuter »", size(memoCases.AVANT) == 10)

print("--- estimateur")
verifie("a22 600 x 1000 = 1650 W", pres(memoRegles.puissance({"type": "a22", "h": 600, "l": 1000}), 1650, 0.01))
verifie("f3 10 éléments = 700 W", pres(memoRegles.puissance({"type": "f3", "h": 600, "e": 10}), 700, 0.01))
verifie("connu 1000 W à ΔT 60 = 788,96 W (1000 x (50/60)^1,3)", pres(memoRegles.puissance({"type": "connu", "p": 1000, "dt": 60}), 788.96, 0.05))
verifie("a22 h 900 : 1650 x 1,5^0,8 = 2282,2 W", pres(memoRegles.puissance({"type": "a22", "h": 900, "l": 1000}), 2282.2, 0.1))
verifie("hors bornes : h 100, l 4000, 0 élément, 20 000 W, type inconnu -> nil",
    memoRegles.puissance({"type": "a22", "h": 100, "l": 1000}) == nil && memoRegles.puissance({"type": "a22", "h": 600, "l": 4000}) == nil &&
    memoRegles.puissance({"type": "f3", "h": 600, "e": 0}) == nil && memoRegles.puissance({"type": "connu", "p": 20000, "dt": 50}) == nil &&
    memoRegles.puissance({"type": "zz", "h": 600, "l": 1000}) == nil)
verifie("départ : somme de ses radiateurs", pres(memoRegles.puissanceDepart({"rads": [{"type": "a22", "h": 600, "l": 1000}, {"type": "f3", "h": 600, "e": 10}]}), 2350, 0.01))

print("--- λ et pas")
var l = memoRegles.lambdas(Q_DEP, P_DEP)
var okl = size(l) == 6
for i: 0 .. 5    okl = okl && pres(l[i], LAMBDA_DEP[i], 0.01)    end
verifie("λ de la maquette", okl)
verifie("pas aux seuils : 0,19 -> 1, 0,20 -> 2, 0,39 -> 2, 0,40 -> 4, -0,25 -> 2",
    memoRegles.pas(0.19) == 1 && memoRegles.pas(0.20) == 2 && memoRegles.pas(0.39) == 2 && memoRegles.pas(0.40) == 4 && memoRegles.pas(-0.25) == 2)

print("--- règles")
var e = maquette(true)
stable(Q_DEP, NOW)
var c = memoRegles.conseil(e, Q_DEP, NOW)
verifie("R3 déclenche : salle de bain (λ 1,72) fermée de 1/2 tour", c["regle"] == "R3" && c["depart"] == 3 && c["sens"] == -1 && c["pas"] == 4)
verifie("texte : Salle de bain : fermer de 1/2 tour", string.find(c["texte"], "Salle de bain : fermer de 1/2") == 0)
e["departs"][1]["pos"] = 20
c = memoRegles.conseil(e, Q_DEP, NOW)
verifie("R4 déclenche : index (salon, λ 0,84) pas grande ouverte, ouverte de 1/8 avant tout", c["regle"] == "R4" && c["depart"] == 2 && c["sens"] == 1 && c["pas"] == 1)
e["departs"][1]["pos"] = 24
c = memoRegles.conseil(e, Q_DEP, NOW)
verifie("R4 ne déclenche pas : index grande ouverte", c["regle"] == "R3")
egaux(e)
var qe = [5, 5, 5, 5, 5, 5]
stable(qe, NOW)
c = memoRegles.conseil(e, qe, NOW)
verifie("R6 déclenche : tous dans ±10 %, Équilibré, aucun geste", c["regle"] == "R6" && c["depart"] == nil && string.find(c["texte"], "Équilibré") == 0)
verifie("R3 ne déclenche pas sans λ au-dessus de 1,10", c["regle"] != "R3")
var q12 = [5.6, 4.4, 5, 5, 5, 5]
stable(q12, NOW)
c = memoRegles.conseil(e, q12, NOW)
verifie("R6 ne déclenche pas à ±12 % avant 2 tours sans gain (R3 de 1/8)", c["regle"] == "R3" && c["depart"] == 1 && c["pas"] == 1)
e["sansGain"] = 2
c = memoRegles.conseil(e, q12, NOW)
verifie("R6 à ±15 % après 2 tours sans gain", c["regle"] == "R6")
e["sansGain"] = 0
var q5 = [5.2, 4.2, 5.4, 5.2, 5, 5]
stable(q5, NOW)
c = memoRegles.conseil(e, q5, NOW)
verifie("R5 sans R7 : 1/8 sur λ_max", c["regle"] == "R5" && c["depart"] == 3 && c["sens"] == -1 && c["pas"] == 1)
for i: [0, 2, 3, 4, 5]    e["departs"][i]["pos"] = 20    end
c = memoRegles.conseil(e, q5, NOW)
verifie("R7 déclenche : index ouvert, λ 0,84, les autres fermées d'1/2 tour", c["regle"] == "R7" && c["depart"] == nil && string.find(c["texte"], "trop résistant") >= 0)
e["departs"][3]["pos"] = 22
c = memoRegles.conseil(e, q5, NOW)
verifie("R7 ne déclenche pas si une autre vanne n'a pas été fermée d'1/2 tour", c["regle"] == "R5")

e = maquette(true)
var zero = [0, 0, 0, 0, 0, 0]
stable(zero, NOW)
c = memoRegles.conseil(e, zero, NOW)
verifie("R0 déclenche : somme nulle", c["regle"] == "R0" && c["depart"] == nil && string.find(c["texte"], "ECS") >= 0)
var bas = [2.3, 2.95, 1.7, 1.45, 1.0, 1.2]     # 10,6 L/min sur 21,3 : baisse de 50,2 %
memoEquilibrage.tampon = [[NOW - 120, Q_DEP, 21.3], [NOW - 30, Q_DEP, 21.3], [NOW, bas, somme(bas)]]
memoEquilibrage.depuis = NOW - 120
c = memoRegles.conseil(e, bas, NOW)
verifie("R0 déclenche : baisse de plus de 50 % en moins de 1 min", c["regle"] == "R0")
memoEquilibrage.tampon = [[NOW - 120, Q_DEP, 21.3], [NOW - 90, Q_DEP, 21.3], [NOW, bas, somme(bas)]]
c = memoRegles.conseil(e, bas, NOW)
verifie("R0 ne déclenche pas : même baisse en plus de 1 min", c["regle"] != "R0")
egaux(e)
var avant10 = [20, 2, 2, 2, 2, 2]
var apres10 = [0, 2.2, 2.2, 2.2, 2.2, 2.2]
memoEquilibrage.tampon = [[NOW - 30, avant10, 30], [NOW, apres10, 11]]
c = memoRegles.conseil(e, apres10, NOW)
verifie("R10 déclenche : une branche à 0, les autres +10 % : pas de R0", c["regle"] != "R0")
var apres30 = [0, 2.6, 2.6, 2.6, 2.6, 2.6]
memoEquilibrage.tampon = [[NOW - 30, avant10, 30], [NOW, apres30, 13]]
c = memoRegles.conseil(e, apres30, NOW)
verifie("R10 ne déclenche pas : les autres +30 %, la baisse reste un R0", c["regle"] == "R0")

e = maquette(true)
var q1 = [4.6, 5.9, 3.4, 2.9, 2.1, 2.4]
var q2 = [4.6, 5.9, 3.4, 2.9, 2.3, 2.4]    # chambre Camille +9,5 %
memoEquilibrage.tampon = [[NOW - 120, q1, 21.3], [NOW - 60, q2, 21.5], [NOW, q1, 21.3]]
memoEquilibrage.depuis = NOW - 120
c = memoRegles.conseil(e, q1, NOW)
verifie("R1 déclenche : un débit varie de plus de 5 % sur 2 min", c["regle"] == "R1" && c["depart"] == nil)
stable(Q_DEP, NOW)
memoEquilibrage.depuis = NOW - 90
c = memoRegles.conseil(e, Q_DEP, NOW)
verifie("R1 : moins de 2 min de relevés, attendre", c["regle"] == "R1")
memoEquilibrage.depuis = NOW - 120
c = memoRegles.conseil(e, Q_DEP, NOW)
verifie("R1 ne déclenche pas : stable sur 2 min", c["regle"] == "R3")

var q26 = [4.6, 5.9, 26, 2.9, 2.1, 2.4]
stable(q26, NOW)
c = memoRegles.conseil(e, q26, NOW)
var m = memoRegles.modele(NOW)
verifie("R2 déclenche : 26 L/min hors plage, λ affiché, jamais visé", c["depart"] != 3 && memoRegles.lambdas(q26, P_DEP)[2] != nil)
var q15 = [4.6, 5.9, 3.4, 2.9, 1.5, 2.4]
global.Q = q15
memoRegles.cache = nil
m = memoRegles.modele(NOW)
verifie("R2 : 1,5 L/min hors plage, 2,1 L/min dans la plage", m["departs"][4]["horsPlage"] == true && m["departs"][4]["lambda"] != nil && m["departs"][0]["horsPlage"] == false)

stable(Q_DEP, NOW)
e["params"]["minFlow"] = 25
c = memoRegles.conseil(e, Q_DEP, NOW)
verifie("R9 déclenche : somme 21,3 sous minFlow 25 x 1,1, aucune fermeture", c["regle"] == "R9" && c["depart"] == nil)
e["params"]["minFlow"] = 15
c = memoRegles.conseil(e, Q_DEP, NOW)
verifie("R9 ne déclenche pas : minFlow 15", c["regle"] == "R3")
e["params"]["minFlow"] = nil
egaux(e)
var q2o = [0, 0, 0, 0, 6.5, 3.5]
for i: 0 .. 3    e["departs"][i]["pos"] = 0    end
stable(q2o, NOW)
c = memoRegles.conseil(e, q2o, NOW)
verifie("R9 déclenche (vigilance 5) : 4 vannes fermées sur 6, λ_max 1,30, aucune fermeture", c["regle"] == "R9" && c["depart"] == nil)
e["departs"][3]["pos"] = 24
var q3o = [0, 0, 0, 2, 6.5, 3.5]
stable(q3o, NOW)
c = memoRegles.conseil(e, q3o, NOW)
verifie("R9 ne déclenche pas : 3 départs ouverts", c["regle"] == "R3" && c["depart"] == 5)

print("--- attente (R8, R1)")
e = maquette(true)
memoEquilibrage.depuis = NOW - 500
e["dernier"] = NOW - 30
verifie("R8 froid 60 s : 30 s restantes", memoRegles.attente(e, NOW) == 30)
e["chaud"] = true
verifie("R8 chaud 300 s : 270 s restantes", memoRegles.attente(e, NOW) == 270)
e["chaud"] = false
e["dernier"] = NOW - 60
verifie("R8 froid finie à 60 s", memoRegles.attente(e, NOW) == 0)
e["dernier"] = NOW + 1000
var a = memoRegles.attente(e, NOW)
verifie("dernier dans le futur (vigilance 2) : attente bornée à R8", a >= 0 && a <= 60)
e["dernier"] = NOW
memoEquilibrage.vide(NOW)
verifie("attente à froid de 120 s (R1) : 60 s restantes à +60 s", memoRegles.attente(e, NOW + 60) == 60)
verifie("attente à froid finie à +120 s", memoRegles.attente(e, NOW + 120) == 0)

print("--- conseil figé, Fait, boucle 3.3 à 3.6")
e = maquette(true)
verifie("Fait sans conseil refusé", memoEquilibrage.agit("fait", {}, NOW) != nil && e["departs"][2]["pos"] == 24 && !coche(e, "3.3"))
var t = NOW
for k: 0 .. 4    releve(t, Q_DEP)    t += 30    end
verifie("conseil figé après 2 min stables : R3 salle de bain", e["conseil"] != nil && e["conseil"]["depart"] == 3 && e["conseil"]["pas"] == 4)
e["departs"][0]["rads"] = [{"type": "connu", "p": 300, "dt": 50}]   # cuisine devient la plus favorisee
memoEquilibrage.change()
releve(t, Q_DEP)
t += 30
verifie("conseil figé : pas remplacé en silence par un relevé stable", e["conseil"] != nil && e["conseil"]["depart"] == 3)
e["departs"][0]["rads"] = [{"type": "connu", "p": 1800, "dt": 50}]
releve(t, q2)
t += 30
m = memoRegles.modele(t)
verifie("conseil caduc (R1) : effacé avec message", e["conseil"] == nil && string.find(str(m["message"]), "annulé") >= 0)
for k: 0 .. 4    releve(t, Q_DEP)    t += 30    end
verifie("conseil refigé une fois stable", e["conseil"] != nil && e["conseil"]["depart"] == 3)
var tf = t
verifie("Fait appliqué", memoEquilibrage.agit("fait", {}, tf) == nil)
verifie("Fait : vanne 24 -> 20, dernier, conseil effacé, 3.3 cochée, tampon vidé",
    e["departs"][2]["pos"] == 20 && e["dernier"] == tf && e["conseil"] == nil && coche(e, "3.3") && size(memoEquilibrage.tampon) == 0)
verifie("Fait : second appui refusé", memoEquilibrage.agit("fait", {}, tf) != nil && e["departs"][2]["pos"] == 20)
m = memoRegles.modele(tf + 10)
verifie("pendant l'attente : conseil d'avant grisé", m["conseil"]["grise"] == true && m["conseil"]["depart"] == 3 && m["attente"] > 0)
releve(tf + 30, Q_DEP)
releve(tf + 60, Q_DEP)
releve(tf + 90, Q_DEP)
verifie("3.4 pas encore cochée à +90 s", !coche(e, "3.4"))
releve(tf + 120, Q_DEP)
verifie("3.4 cochée seule à la fin de l'attente", coche(e, "3.4"))
verifie("3.5 : photo demandée", memoEquilibrage.agit("cocher", {"n": "3.5"}, tf + 125) == nil && e["seance"]["photoAttendue"] != nil)
global.ANNONCEE = 30
releve(tf + 150, Q_DEP)
verifie("boucle : sans R6, 3.3 à 3.5 décochées, un tour compté", !coche(e, "3.3") && !coche(e, "3.4") && !coche(e, "3.5") && e["iterations"] == 1 && pres(e["ecartPrec"], 0.72, 0.01))
egaux(e)
memoEquilibrage.change()
t = tf + 180
for k: 0 .. 5    releve(t, qe)    t += 30    end
memoEquilibrage.agit("cocher", {"n": "3.3"}, t)
memoEquilibrage.agit("cocher", {"n": "3.4"}, t)
memoEquilibrage.agit("cocher", {"n": "3.5"}, t)
releve(t + 30, qe)
verifie("R6 à la photo : 3.6 cochée, tour sans R6 non compté", coche(e, "3.6") && e["iterations"] == 1)

print("--- cases à effet")
e = maquette(false)
for d: e["departs"]    d["pos"] = 10    end
memoEquilibrage.agit("cocher", {"n": "1.4"}, NOW)
var tous = true
for d: e["departs"]    tous = tous && d["pos"] == 24    end
verifie("1.4 ouvre tout", tous)
memoEquilibrage.agit("cocher", {"n": "2.4"}, NOW)
var chaud = e["chaud"]
memoEquilibrage.agit("cocher", {"n": "2.2"}, NOW)
verifie("2.2 froid, 2.4 chaud", chaud == true && e["chaud"] == false)
e["departs"][1]["pos"] = 10
e["departs"][2]["pos"] = 20
memoEquilibrage.agit("parametre", {"nom": "grandeOuverte", "v": "32"}, NOW)
var p32 = [e["departs"][0]["pos"], e["departs"][1]["pos"], e["departs"][2]["pos"]]
memoEquilibrage.agit("parametre", {"nom": "grandeOuverte", "v": "16"}, NOW)
verifie("grandeOuverte de 24 à 32 : grande ouverte suit, les autres gardées, puis ramenées sous 16",
    p32 == [32, 10, 20] && e["departs"][0]["pos"] == 16 && e["departs"][1]["pos"] == 10 && e["departs"][2]["pos"] == 16)
global.DEMANDES = []
global.ANNONCEE = 10
memoEquilibrage.agit("cocher", {"n": "2.1"}, NOW)
verifie("2.1 Ouvrir la séance : 30 s demandées, durée d'avant gardée", global.DEMANDES == [30] && e["seance"]["ouverte"] == true && e["seance"]["fenetreAvant"] == 10)
memoEquilibrage.agit("cocher", {"n": "4.4"}, NOW)
verifie("4.4 Fermer la séance : durée d'avant redemandée", global.DEMANDES == [30, 10] && e["seance"]["ouverte"] == false)

print("--- mesures exclues")
e = maquette(true)
stable(Q_DEP, NOW)
global.ETATS = {"frais": true, "muets": [false, false, true, false, false, false], "imprecis": [false, false, false, false, false, false], "simulation": false, "equilibrage": false}
memoRegles.cache = nil
m = memoRegles.modele(NOW)
var q = memoRegles.mesures(NOW)
c = memoRegles.conseil(e, q, NOW)
verifie("départ muet exclu : λ « ? », jamais visé", q[2] == nil && m["departs"][2]["exclu"] == true && m["departs"][2]["lambda"] == nil && c["depart"] != 3)
global.ETATS = {"frais": true, "muets": [true, true, true, true, true, true], "imprecis": SANS["imprecis"], "simulation": false, "equilibrage": false}
q = memoRegles.mesures(NOW)
c = memoRegles.conseil(e, q, NOW)
verifie("6 départs muets, liaison bonne (vu le 2026-12-05) : « aucune circulation », pas « l'acquisition ne répond pas »",
        q == [nil, nil, nil, nil, nil, nil] && c["regle"] == "mesure" && c["depart"] == nil && string.find(c["texte"], "Aucune circulation") == 0
        && string.find(c["texte"], "ne répond pas") < 0)
global.ETATS = SANS
var q0 = [4.6, 5.9, 0, 2.9, 2.1, 2.4]
global.Q = q0
memoRegles.cache = nil
m = memoRegles.modele(NOW)
verifie("débit nul exclu, signalé si pos > 0", m["departs"][2]["exclu"] == true && string.find(str(m["message"]), "sans débit") >= 0)
e["departs"][2]["pos"] = 0
memoEquilibrage.change()
m = memoRegles.modele(NOW)
verifie("débit nul vanne fermée : rien signalé", string.find(str(m["message"]), "sans débit") < 0)
stable(q0, NOW)
c = memoRegles.conseil(e, q0, NOW)
verifie("débit nul jamais visé", c["depart"] != 3)

print("--- simulation")
e = maquette(true)
global.ETATS = {"frais": true, "muets": SANS["muets"], "imprecis": SANS["imprecis"], "simulation": true, "equilibrage": false}
e["conseil"] = {"depart": 3, "sens": -1, "pas": 4, "regle": "R3"}
verifie("simulation : Fait refusé", memoEquilibrage.agit("fait", {}, NOW) != nil && e["departs"][2]["pos"] == 24)
verifie("simulation : case éclair refusée", memoEquilibrage.agit("cocher", {"n": "3.5"}, NOW) != nil && !coche(e, "3.5"))
verifie("simulation : position refusée", memoEquilibrage.agit("position", {"d": "1", "v": "8"}, NOW) != nil && e["departs"][0]["pos"] == 24)
verifie("simulation : case simple acceptée", memoEquilibrage.agit("cocher", {"n": "3.1"}, NOW) == nil && coche(e, "3.1"))
memoRegles.cache = nil
verifie("simulation : modèle averti", memoRegles.modele(NOW)["simulation"] == true)
global.ETATS = SANS

print("--- photos")
e = maquette(true)
global.ANNONCEE = 10
e["cases"].remove(e["cases"].find("2.5"))
memoEquilibrage.agit("cocher", {"n": "2.5"}, NOW)
releve(NOW + 10, Q_DEP)
verifie("photo : pas sur un relevé de l'ancienne durée", e["photos"]["depart"] == nil && e["seance"]["photoAttendue"] != nil)
global.ANNONCEE = 30
releve(NOW + 40, Q_DEP)
verifie("photo au premier relevé de 30 s : « départ »", e["photos"]["depart"] != nil && e["photos"]["depart"]["q"] == Q_DEP && e["seance"]["photoAttendue"] == nil)
memoEquilibrage.agit("cocher", {"n": "3.5"}, NOW + 50)
releve(NOW + 70, Q_DEP)
verifie("photo suivante : « dernière »", e["photos"]["derniere"] != nil && e["photos"]["depart"]["t"] == NOW + 40)

print("--- fichier")
neuf()
e = memoEquilibrage.etat()
verifie("fichier absent : valeurs par défaut (a22 600 x 800 à 1400, 24 huitièmes)", e["v"] == 1 && size(e["departs"]) == 6 && e["params"]["grandeOuverte"] == 24 &&
    e["departs"][0]["rads"][0]["type"] == "a22" && e["departs"][0]["rads"][0]["l"] == 800 && e["departs"][5]["rads"][0]["l"] == 1400 && e["departs"][3]["pos"] == 24 && !existe(F))
memoEquilibrage.agit("cocher", {"n": "1.1"}, NOW)
memoEquilibrage.agit("cocher", {"n": "1.2"}, NOW)
memoEquilibrage.agit("position", {"d": 2, "v": 12}, NOW)
verifie("écriture différée unique : un timer de 5 s, rien d'écrit", ecritures() == 1 && global.TIMERS["memoEcriture"][0] == 5000 && !existe(F))
tire()
var relu = json.load(lis(F))
verifie("écriture : fichier relu (2 cases, position 12)", relu != nil && relu["cases"] == ["1.1", "1.2"] && relu["departs"][1]["pos"] == 12)
memoEquilibrage.e = nil
verifie("relu au démarrage", memoEquilibrage.etat()["departs"][1]["pos"] == 12)
neuf()
ecris(F, "{\"v\": 1, \"departs\": [")
e = memoEquilibrage.etat()
verifie("fichier illisible renommé, valeurs par défaut, une erreur", e["v"] == 1 && size(e["departs"]) == 6 && existe(F + ".illisible") && !existe(F) && erreurs() == 1)
memoEquilibrage.agit("cocher", {"n": "1.1"}, NOW)
tire()
verifie("fichier illisible jamais écrasé", lis(F + ".illisible") == "{\"v\": 1, \"departs\": [")
neuf()
ecris(F, json.dump({"v": 1, "departs": [{"rads": [], "pos": 24}, {"rads": [], "pos": 24}, {"rads": [], "pos": 24}, {"rads": [], "pos": 24}, {"rads": [], "pos": 24}], "cases": "1.1"}))
e = memoEquilibrage.etat()
verifie("fichier tronqué (vigilance 3) : défauts, renommé, une erreur", size(e["departs"]) == 6 && e["cases"] == [] && existe(F + ".illisible") && erreurs() == 1)

print("--- entrées refusées (vigilance 4)")
e = maquette(true)
global.TIMERS = {}
var avantJ = json.dump(e)
var refus = [["cocher", {"n": "9.9"}], ["cocher", {}], ["position", {"d": "0", "v": "8"}], ["position", {"d": "7", "v": "8"}],
    ["position", {"d": "1", "v": "1.5"}], ["position", {"d": "1", "v": "-1"}], ["position", {"d": "1", "v": "25"}], ["position", {"d": "1", "v": "08"}],
    ["radiateur", {"d": "1", "k": "5", "champ": "h", "v": "600"}], ["radiateur", {"d": "1", "k": "1", "champ": "h", "v": "6a0"}],
    ["radiateur", {"d": "1", "k": "1", "champ": "h", "v": "5000"}], ["radiateur", {"d": "1", "k": "1", "champ": "x", "v": "600"}],
    ["radiateur", {"d": "1", "k": "1", "champ": "type", "v": "zz"}], ["radiateur", {"d": "1", "k": "3", "champ": "h", "v": "600"}],
    ["chaud", {"v": "2"}], ["parametre", {"nom": "grandeOuverte", "v": "7"}], ["parametre", {"nom": "grandeOuverte", "v": "50"}],
    ["parametre", {"nom": "grandeOuverte", "v": "13"}], ["parametre", {"nom": "minFlow", "v": "-3"}], ["parametre", {"nom": "autre", "v": "3"}],
    ["bidon", {}]]
var tousRefuses = true
for r: refus
    var rep = memoEquilibrage.agit(r[0], r[1], NOW)
    if (type(rep) != "string")    print("        accepté à tort : " + r[0] + " " + json.dump(r[1]))    tousRefuses = false    end
end
verifie("entrées refusées : un message chacune", tousRefuses)
verifie("entrées refusées : état inchangé, aucune écriture", json.dump(e) == avantJ && ecritures() == 0)
verifie("radiateur 2 ajouté au rang suivant, retiré par « aucun »", memoEquilibrage.agit("radiateur", {"d": 1, "k": 2, "champ": "type", "v": "f3"}, NOW) == nil &&
    size(e["departs"][0]["rads"]) == 2 && memoEquilibrage.agit("radiateur", {"d": "1", "k": "2", "champ": "type", "v": "aucun"}, NOW) == nil && size(e["departs"][0]["rads"]) == 1)
verifie("radiateur : hauteur acceptée", memoEquilibrage.agit("radiateur", {"d": "1", "k": "1", "champ": "h", "v": "900"}, NOW) == nil && e["departs"][0]["rads"][0]["h"] == 900)

print("--- relais refusé, faux tour, écritures")
e = maquette(false)
global.RELAIS_OK = false
verifie("2.1 refusée si le relais vers l'acquisition échoue : séance fermée, case décochée",
    type(memoEquilibrage.agit("cocher", {"n": "2.1"}, NOW)) == "string" && e["seance"]["ouverte"] == false && !coche(e, "2.1"))
e["seance"]["ouverte"] = true
verifie("4.4 refusée si le relais échoue : séance restée ouverte", type(memoEquilibrage.agit("cocher", {"n": "4.4"}, NOW)) == "string" && e["seance"]["ouverte"] == true && !coche(e, "4.4"))
e = maquette(true)
memoEquilibrage.agit("cocher", {"n": "3.5"}, NOW)
verifie("photo attendue sans relevé de 30 s annoncé : note au modèle", string.find(memoRegles.modele(NOW)["message"], "photo en attente") >= 0)
e = maquette(true)
e["photos"]["depart"] = {"t": NOW - 200, "q": Q_DEP, "l": LAMBDA_DEP}
e["photos"]["derniere"] = {"t": NOW - 50, "q": Q_DEP, "l": LAMBDA_DEP}
e["dernier"] = NOW - 100
var t2 = NOW
for k: 0 .. 4    releve(t2, Q_DEP)    t2 += 30    end
for n: ["3.3", "3.4", "3.5"]    memoEquilibrage.agit("cocher", {"n": n}, t2)    end
global.ANNONCEE = 30
releve(t2 + 30, Q_DEP)
verifie("3.3 cochée à la main sans Fait : la photo ne compte aucun tour", e["iterations"] == 0 && e["sansGain"] == 0 && e["photos"]["derniere"]["t"] == t2 + 30)
e = maquette(true)
var nEcr = 0
var t3 = NOW
for k: 0 .. 119                                            # une heure de releves, toutes les 30 s
    releve(t3, k % 8 == 0 ? q2 : Q_DEP)
    if (ecritures() > 0)    tire()    nEcr += 1    end
    t3 += 30
end
verifie("une heure de débits qui oscillent en phase 3 : conseil figé puis annulé sans écrire le fichier (" + str(nEcr) + " écritures)", nEcr == 0)

print("--- acquisition muette en pleine séance (vigilance 1), modèle")
e = maquette(true)
t = NOW
for k: 0 .. 4    releve(t, Q_DEP)    t += 30    end
t += 300                                         # plus aucun relevé : constateA fige, l'âge monte, valeur rend nil
global.T = t
memoRegles.suit(t)
m = memoRegles.modele(t)
verifie("acquisition muette (vigilance 1) : conseil figé annulé, débits effacés, « pas de mesure »", e["conseil"] == nil &&
    m["departs"][2]["q"] == nil && m["conseil"]["depart"] == nil && string.find(m["conseil"]["texte"], "Pas de mesure") == 0 && string.find(str(m["message"]), "annulé") >= 0)
releve(t + 10, Q_DEP)
verifie("acquisition revenue : 2 min de relevés exigées avant un conseil (R1)", e["conseil"] == nil && memoEquilibrage.depuis == t + 10)

print("--- conseil annulé, favorisée notée fermée")
e = maquette(true)
t = NOW
for k: 0 .. 4    releve(t, Q_DEP)    t += 30    end
global.ETATS = {"frais": true, "muets": [false, false, true, false, false, false], "imprecis": SANS["imprecis"], "simulation": false, "equilibrage": false}
releve(t, Q_DEP)
verifie("voie 3 muette : conseil annulé, aucun autre figé dans le même relevé", e["conseil"] == nil && memoEquilibrage.annonce != nil)
releve(t + 30, Q_DEP)
m = memoRegles.modele(t + 30)
verifie("conseil suivant figé au relevé d'après, l'annulation reste affichée", e["conseil"] != nil && e["conseil"]["depart"] != 3 && string.find(str(m["message"]), "annulé") >= 0)
e = maquette(true)
e["departs"][2]["pos"] = 0
stable(Q_DEP, NOW)
c = memoRegles.conseil(e, Q_DEP, NOW)
verifie("favorisée notée fermée : avis R9, jamais un geste de 0/8", c["regle"] == "R9" && c["depart"] == nil)
e = maquette(true)
memoRegles.cache = nil
m = memoRegles.modele(NOW)
verifie("modèle : phase 3, étape 3.1, 12 cochées, 6 départs nommés, positions",
    m["phase"] == 3 && m["etape"] == "3.1" && size(m["cochees"]) == 12 && size(m["departs"]) == 6 && m["departs"][1]["nom"] == "Salon + Salle à manger" && m["departs"][3]["position"] == 22)
verifie("modèle : mots et couleurs (salle de bain trop d'eau, λ max ; salon index)",
    m["departs"][2]["mot"] == "Trop d'eau" && m["departs"][2]["couleur"] == "max" && m["departs"][1]["couleur"] == "idx" && m["departs"][3]["mot"] == "Bon")
var jusque42 = []
for x: memoCases.CASES    if (x["phase"] <= 3 || x["n"] == "4.1" || x["n"] == "4.2")    jusque42.push(x["n"])    end    end
e["cases"] = jusque42
e["photos"]["derniere"] = {"t": NOW - 600, "q": Q_DEP, "l": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0]}
memoEquilibrage.change()
var m43 = memoRegles.modele(NOW)
verifie("4.3 : départ qui bouge de plus de 15 % depuis la dernière photo signalé, les autres non",
    m43["etape"] == "4.3" && string.find(m43["message"], "Salle de bain : λ bouge") >= 0 && string.find(m43["message"], "Chambre parentale : λ bouge") < 0)
e["cases"] = ["1.1", "1.2", "1.3", "1.4", "1.5", "1.6", "2.1", "2.2", "2.3", "2.4", "2.5", "2.6"]
memoEquilibrage.change()
verifie("modèle : puissances par défaut tant que 1.6 n'est pas cochée", m["puissancesDefaut"] == false && memoRegles.modele(NOW)["params"]["grandeOuverte"] == 24)
e = maquette(false)                     # phase 1 : geste calcule par suit mais pas montre ; la dalle lit sens et pas sans garde
for k: 0 .. 4    releve(NOW + 30 * k, Q_DEP)    end
m = memoRegles.modele(NOW + 120)
var geste = memoRegles.dernier != nil && memoRegles.dernier["depart"] != nil
memoRegles.dernier = nil    memoRegles.cache = nil
var m0 = memoRegles.modele(NOW + 120)
verifie("conseil vide (geste hors phase 3, aucun relevé) : clés sens et pas présentes", geste && m["phase"] == 1 && m["conseil"]["texte"] == ""
    && m["conseil"].contains("sens") && m["conseil"].contains("pas") && m0["conseil"].contains("sens") && m0["conseil"].contains("pas"))
verifie("aucune erreur journalisée hors cas du fichier", erreurs() == 0)

print("--- page /equilibrage (memoPage.traite)")
import memoPage
e = maquette(true)
var REF = "http://192.168.0.51/equilibrage"
var r = memoPage.traite("GET", {}, nil, NOW)
verifie("relais sans Referer : page qui se recharge, aucun débit ni nom", r[0] == 200 && r[2] == "text/html" && string.find(r[1], "location.replace") >= 0 &&
    string.find(r[1], "Cuisine") < 0 && string.find(r[1], "4,6") < 0 && string.find(r[1], "4.6") < 0)
verifie("relais en ?r=1 : le lien seul, sans rechargement", string.find(memoPage.traite("GET", {"r": "1"}, nil, NOW)[1], "location.replace") < 0)
verifie("page : envoyée par la route (html puis js)", memoPage.traite("GET", {}, REF, NOW)[2] == "page")
r = memoPage.traite("GET", {"f": "cases"}, REF, NOW)
var jc = json.load(r[1])
verifie("f=cases : 28 cases, 5 phases, 10 lignes « avant », types de l'estimateur",
    r[0] == 200 && r[2] == "application/json" && size(jc["cases"]) == 28 && size(jc["phases"]) == 5 && size(jc["avant"]) == 10 && jc["types"].contains("a22"))
r = memoPage.traite("GET", {"f": "etat"}, REF, NOW)
var je = json.load(r[1])
var cles = true
for k: ["phase", "etape", "cochees", "departs", "conseil", "attente", "simulation", "message", "photos", "params", "chaud", "age", "fenetre", "seance", "pression", "rapide", "rapideBouton"]
    cles = cles && je != nil && je.contains(k)
end
verifie("f=etat : clés du modèle, relevé, séance et pression", r[0] == 200 && r[2] == "application/json" && cles && size(je["departs"]) == 6)
var pr = je != nil ? je.find("pression", {}) : {}
verifie("f=etat : pression sans mesure, plage et minimum conseillés (A9e)", pr.find("etat") == "inconnu" && pr.find("texte") == "-,--"
    && pr.find("plage") == "1 à 1,8" && pr.find("min") == "1")
import pressionCircuit
pressionCircuit.recoit('{"node2":{"capteur1":{"value":0.66,"error":0}}}', global.tasmota.millis())
pr = json.load(memoPage.traite("GET", {"f": "etat"}, REF, NOW)[1]).find("pression", {})
verifie("f=etat : pression reçue, 0,66 bar basse, âge 0 min", pr.find("etat") == "basse" && pr.find("texte") == "0,66" && pr.find("age") == 0)
pressionCircuit.valeur = nil
pressionCircuit.recu = nil
global.TIMERS = {}
r = memoPage.traite("POST", {"action": "cocher", "n": "3.1"}, REF, NOW)
verifie("POST cocher 3.1 : 200, case cochée, écriture programmée", r[0] == 200 && coche(e, "3.1") && ecritures() == 1)
global.TIMERS = {}
var avantP = json.dump(e)
var tous400 = true
for a: [{"action": "bidon"}, {"action": "cocher", "n": "1.2", "x": "1"}, {"action": "position", "d": "1"}, {}, {"action": "cocher", "n": "9.9"}]
    var rp = memoPage.traite("POST", a, REF, NOW)
    var jr = json.load(rp[1])
    tous400 = tous400 && rp[0] == 400 && rp[2] == "application/json" && jr != nil && type(jr.find("erreur")) == "string"
end
verifie("POST inconnu, clé en trop, clé manquante, sans action, case inconnue : 400 et message", tous400)
verifie("POST refusés : état inchangé, aucune écriture", json.dump(e) == avantP && ecritures() == 0)
# Mesure rapide (A6b) : etat « rapide » du modele, action POST rapide (v = on|off) relayee a l'acquisition par ecranDebitsAcquisition.equilibre
global.TIMERS = {}
global.EQUILIBRES = []
je = json.load(memoPage.traite("GET", {"f": "etat"}, REF, NOW)[1])
verifie("f=etat : rapide faux sans bit 14 du mot d'etats", je != nil && je.find("rapide") == false)
global.ETATS = {"frais": true, "muets": SANS["muets"], "imprecis": SANS["imprecis"], "simulation": false, "equilibrage": true}
je = json.load(memoPage.traite("GET", {"f": "etat"}, REF, NOW)[1])
verifie("f=etat : rapide vrai avec le bit 14 (mesure rapide en cours), libelle du bouton par ecranDebitsAcquisition.boutonEquilibrage", je != nil && je.find("rapide") == true
    && je.find("rapideBouton") == "Arrêter la mesure rapide")
global.ETATS = SANS
avantP = json.dump(e)
r = memoPage.traite("POST", {"action": "rapide", "v": "on"}, REF, NOW)
verifie("POST rapide on : 200 {ok}, relaye « on » a l'acquisition, rien d'ecrit dans le memo", r[0] == 200 && r[1] == "{\"ok\":true}" && r[2] == "application/json"
    && global.EQUILIBRES == ["on"] && json.dump(e) == avantP && ecritures() == 0)
r = memoPage.traite("POST", {"action": "rapide", "v": "off"}, REF, NOW)
verifie("POST rapide off : 200, relaye « off » (ordre explicite, jamais une bascule)", r[0] == 200 && global.EQUILIBRES == ["on", "off"])
global.EQUILIBRES = []
var tous400r = true
for a: [{"action": "rapide", "v": "abc"}, {"action": "rapide", "v": "ON"}, {"action": "rapide", "v": ""}, {"action": "rapide"}, {"action": "rapide", "v": "on", "x": "1"}, {"action": "rapide", "n": "3.1"}]
    var rp = memoPage.traite("POST", a, REF, NOW)
    var jr = json.load(rp[1])
    tous400r = tous400r && rp[0] == 400 && rp[2] == "application/json" && jr != nil && type(jr.find("erreur")) == "string"
end
verifie("POST rapide : v inconnue, en majuscules, vide, absente, champ en trop ou d'une autre action : 400 et message, rien relaye", tous400r && size(global.EQUILIBRES) == 0)
global.RELAIS_OK = false
r = memoPage.traite("POST", {"action": "rapide", "v": "on"}, REF, NOW)
verifie("POST rapide, acquisition inconnue (relais refuse) : 400 avec une erreur claire, pas de faux 200", r[0] == 400 && json.load(r[1]) != nil
    && string.find(str(json.load(r[1]).find("erreur")), "acquisition") >= 0 && global.EQUILIBRES == ["on"])
global.RELAIS_OK = true
global.EQUILIBRES = []
global.ETATS = {"frais": true, "muets": SANS["muets"], "imprecis": SANS["imprecis"], "simulation": true, "equilibrage": false}
r = memoPage.traite("POST", {"action": "rapide", "v": "on"}, REF, NOW)
verifie("POST rapide on en simulation : 400 avec une erreur claire, rien relaye", r[0] == 400 && json.load(r[1]) != nil
    && string.find(str(json.load(r[1]).find("erreur")), "simulation") >= 0 && size(global.EQUILIBRES) == 0)
r = memoPage.traite("POST", {"action": "rapide", "v": "off"}, REF, NOW)
verifie("POST rapide off en simulation : 200, relaye (arreter une mesure lancee avant la simulation)", r[0] == 200 && global.EQUILIBRES == ["off"])
global.EQUILIBRES = []
global.ETATS = SANS
var noms = global.NOMS
global.NOMS = ["A<b & c", noms[1], noms[2], noms[3], noms[4], noms[5]]
memoEquilibrage.change()
r = memoPage.traite("GET", {"f": "etat"}, REF, NOW)
verifie("nom de départ avec < et & échappé dans f=etat", string.find(r[1], "A&lt;b &amp; c") >= 0 && string.find(r[1], "A<b") < 0)
global.NOMS = noms

except .. as err, msg
    print("  ECHEC exception : " + str(err) + " " + str(msg))
    global.ok = false
end
fin()
