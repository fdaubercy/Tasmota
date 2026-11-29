# Banc du module debitsVue (vue A des debits, copie identique dans les dossiers de l'acquisition et de l'ecran 7B) :
# lignes du tableau des capteurs de la page d'accueil. Lancer DEPUIS LA RACINE DU DEPOT :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_debits_vue.be <dossier_vide> [fichier_module]
# fichier_module : (temoin) une copie modifiee de debitsVue.be. Ecrit <dossier>/vue_a.html (lignes de la maquette).
# Derniere ligne : BANC_DEBITS_VUE: OK|ECHEC
import global
import sys
import string
import os

var SORTIE = global._argv[1]
var SOURCE = size(global._argv) > 2 ? global._argv[2] : "data/bureau/tasmota32s3-serveur-debits-pac/debitsVue.be"
var ok = true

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
def verifie(nom, cond)
    print((cond ? "  OK    " : "  ECHEC ") + nom)
    if (!cond)    ok = false    end
end
def contient(s, morceaux)
    for m: morceaux
        if (string.find(s, m) < 0)    return false    end
    end
    return true
end
def compte(s, m)
    var n = 0
    var i = string.find(s, m)
    while i >= 0
        n += 1
        i = string.find(s, m, i + size(m))
    end
    return n
end
def voie(nom, q, muet, imprecis)    return {"nom": nom, "q": q, "muet": muet, "imprecis": imprecis}    end
def colle(lignes)
    var s = ""
    for l: lignes    s += l    end
    return s
end

os.mkdir(SORTIE + "/modules")
try
    ecris(SORTIE + "/modules/debitsVue.be", lis(SOURCE))
except .. as e, m
    print("module illisible : " + str(e) + " " + str(m))
    print("BANC_DEBITS_VUE: ECHEC")
    return
end
sys.path().push(SORTIE + "/modules")
import debitsVue

# Jeu de la maquette (outils_docs/debits_page_web/maquettes_page_web.html) : total 13,50, plus forte voie 4,18
var MAQUETTE = [voie("Débit 1", 3.42, false, false), voie("Débit 2", 2.86, false, false), voie("Débit 3", 0.64, false, true),
                voie("Débit 4", 4.18, false, false), voie("Débit 5", 0.0, true, false), voie("Débit 6", 2.40, false, false)]

print("--- etat d'une voie")
verifie("etat : inconnu, muet, arret, imprecis, normal",
        debitsVue.etat(voie("a", nil, true, true)) == "inconnu" && debitsVue.etat(voie("a", 0.0, true, false)) == "muet"
        && debitsVue.etat(voie("a", 0.0, false, false)) == "arret" && debitsVue.etat(voie("a", 0.5, false, true)) == "imprecis"
        && debitsVue.etat(voie("a", 2.0, false, false)) == "normal")

print("--- lignes de la maquette")
var l = debitsVue.lignes(MAQUETTE, 10, 4)
ecris(SORTIE + "/vue_a.html", colle(l))
verifie("7 lignes (6 voies + pied)", size(l) == 7)
verifie("voie 1 normale : 3,42, 25 %, barre 82 %, pastille bleue, chiffre clair",
        contient(l[0], ["Débit 1", ">3,42<", ">25 %<", "width:82%", "background:#3FA7FF", "color:#E8EDF2"]))
verifie("voie 3 imprecise : 0,64, « 5 % · imprécis », orange, barre 15 %",
        contient(l[2], [">0,64<", ">5 % · imprécis<", "color:#FFA53F", "width:15%;background:#FFA53F"]))
verifie("voie 4 la plus forte : barre pleine", contient(l[3], ["width:100%"]))
verifie("voie 5 muette : 0,00, « capteur muet ? », rouge, barre vide",
        contient(l[4], [">0,00<", ">capteur muet ?<", "color:#FF5A5A", "width:0%"]))
verifie("pied : total 13,50, fenetre et age", contient(l[6], [">Total<", ">13,50<", "mesure toutes les 10 s · il y a 4 s"])
        && string.find(l[6], "partiel") < 0)

print("--- etats isoles")
var a = debitsVue.lignes([voie("A", 0.0, false, false), voie("B", 2.0, false, false)], 10, 4)
verifie("arret : « arrêt », gris bleu, sans part", contient(a[0], [">arrêt<", "color:#9FB3C8"]) && string.find(a[0], " %") < 0)
var u = debitsVue.lignes([voie("A", nil, false, false), voie("B", 2.0, false, false)], 10, 4)
verifie("inconnu : « -,-- », « pas de mesure », gris", contient(u[0], [">-,--<", ">pas de mesure<", "color:#5B6B7C"]))
verifie("total partiel : une voie inconnue, une connue", contient(u[2], [">2,00<", "L/min (partiel)"]))

print("--- cas limites")
var vides = []
var arrets = []
for i: 1 .. 6
    vides.push(voie("Débit " + str(i), nil, false, false))
    arrets.push(voie("Débit " + str(i), 0.0, false, false))
end
var tv = debitsVue.lignes(vides, 10, nil)
verifie("tout inconnu : six « -,-- » et un total « -,-- », sans « partiel »", compte(colle(tv), ">-,--<") == 7 && string.find(colle(tv), "partiel") < 0)
verifie("age inconnu : « aucune mesure »", contient(tv[6], ["aucune mesure"]) && string.find(tv[6], "il y a") < 0)
var ta = debitsVue.lignes(arrets, 10, 4)
var sansPart = true
for i: 0 .. 5
    if (string.find(ta[i], " %") >= 0 || !contient(ta[i], ["width:0%"]))    sansPart = false    end
end
verifie("tout a l'arret : aucune part, barres vides, total 0,00", sansPart && contient(ta[6], [">0,00<"]))
verifie("age de 119 s : en secondes", contient(debitsVue.lignes(MAQUETTE, 10, 119)[6], ["il y a 119 s"]))
verifie("age de 150 s : en minutes", contient(debitsVue.lignes(MAQUETTE, 10, 150)[6], ["il y a 2 min"]))
var en = debitsVue.lignes([voie("<b>A&B{m}", 1.5, false, false)], 10, 4)
verifie("nom echappe : &lt;b>A&amp;B&#123;m}", contient(en[0], ["&lt;b>A&amp;B&#123;m}"]))
verifie("aucune accolade dans la sortie", string.find(colle(en) + colle(l) + colle(tv), "{") < 0)

print(ok ? "BANC_DEBITS_VUE: OK" : "BANC_DEBITS_VUE: ECHEC")
