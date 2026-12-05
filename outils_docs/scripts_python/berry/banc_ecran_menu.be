# Banc du menu sandwich des ecrans 7B (data/fs/ecranMenu.be, plan tasks/plans/menu-sandwich-ecrans.md A5) : objets HASPmota
# simules (attributs et compteur d'ecritures), regles des tuiles, du sandwich et du voile, fermeture apres DELAI ms sans
# toucher, trait de decompte, tuile active, etats en plus de la cave (confirmation), ecritures limitees a ce qui change.
# Lancer DEPUIS LA RACINE DU DEPOT :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_ecran_menu.be <dossier_vide> [module]
# module : (temoins) une copie modifiee de ecranMenu.be ("-" = l'original). Derniere ligne : BANC_ECRAN_MENU: OK|ECHEC
import global
import sys
import string
import os

var SORTIE = global._argv[1]
var SOURCE = size(global._argv) > 2 && global._argv[2] != "-" ? global._argv[2] : "data/fs/ecranMenu.be"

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
ecrisFichier(SORTIE + "/modules/ecranMenu.be", lis(SOURCE))
sys.path().push(SORTIE + "/modules")
sys.path().push("outils_docs/scripts_python/berry/bouchons_berry/ecran_menu")

LOG_LEVEL_ERREUR = 1
LOG_LEVEL_INFO = 2
LOG_LEVEL_DEBUG = 3
LOG_LEVEL_DEBUG_PLUS = 4
global.JOURNAL = []                      # logFonctions.log : [message, niveau]
var fauxLog = module("logFonctions")
fauxLog.log = def (m, n) global.JOURNAL.push([m, n]) end
global.logFonctions = fauxLog
global.REGLES = []                       # tasmota.add_rule : [declencheur, fonction, id]
global.REGLE_ECHOUE = false              # vrai : tasmota.add_rule leve (chemin except de demarre)
var fauxTasmota = module("tasmota")
fauxTasmota.add_rule = def (p, f, id)
    if (global.REGLE_ECHOUE)    raise "internal_error", "regle refusee"    end
    global.REGLES.push([p, f, id])
end
global.TIMERS = []                       # tasmota.set_timer : [delai ms, fonction, id] ; remove_timer retire par id
fauxTasmota.set_timer = def (ms, f, id) global.TIMERS.push([ms, f, id]) end
fauxTasmota.remove_timer = def (id)
    var l = []
    for t: global.TIMERS    if (t[2] != id)    l.push(t)    end    end
    global.TIMERS = l
end
tasmota = fauxTasmota
global.INACTIF = 0                      # ecranFonctions.inactivite() (bouchon), ms
global.PAGES = []                        # haspmota.page_show (bouchon) : [page, anim, duree]

import haspmota
import ecranMenu

# Objet HASPmota simule : attributs dans une map, chaque ecriture comptee
class Objet
    var a, ecritures
    def init(a)    self.a = a    self.ecritures = 0    end
    def member(k)    return self.a.find(k)    end
    def setmember(k, v)    self.a[k] = v    self.ecritures += 1    end
end

var IDS = []
for p: 1 .. 6    IDS.push(200 + p)    IDS.push(210 + p)    IDS.push(220 + p)    end
IDS = IDS + [230, 231, 232, 233, 234, 235, 236, 34, 35, 36, 37, 38, 39, 40]
var TUILES = [201, 202, 203, 204, 205, 206, 211, 212, 213, 214, 215, 216, 221, 222, 223, 224, 225, 226]

def o(n)    return global.("p0b" + str(n))    end
def cache(n)    return o(n).a.find("hidden") == true    end
def tousCaches(l)    for n: l    if (!cache(n))    return false    end    end    return true    end
def tousVisibles(l)    for n: l    if (cache(n))    return false    end    end    return true    end
def ecritures()    var t = 0    for n: IDS    if (o(n) != nil)    t += o(n).ecritures    end    end    return t    end
def etat()    return ecranMenu.etat()["etat"]    end
# Declenche la regle de l'objet `n` comme HASPmota (declencheur en majuscules, comme l'envoie le firmware) ; rend le nombre de regles
def touche(n, valeur)
    var nb = 0
    for r: global.REGLES
        if (r[0] == "hasp#p0b" + str(n) + "#event")    r[1](valeur, string.toupper(r[0]))    nb += 1    end
    end
    return nb
end
def erreurs()
    var nb = 0
    for j: global.JOURNAL    if (j[1] == LOG_LEVEL_ERREUR)    nb += 1    end    end
    return nb
end
# Declenche les timers en attente (fin de la garde du voile)
def declenche()
    var l = global.TIMERS
    global.TIMERS = []
    for t: l    t[1]()    end
end

# Objets neufs (comme apres un demarrage de HASPmota) : tuiles des pages 1 a 6 cachees avec leur action, voile, panneau, trait
# (610 de large), sandwich et ses traits visibles, objets de la cave (34 a 40) caches ; puis ecranMenu.demarre(enPlus)
def prepare(enPlus)
    global.REGLES = []    global.PAGES = []    global.INACTIF = 0    global.JOURNAL = []    global.TIMERS = []
    haspmota.lvh_page_cur_idx = 1
    var objs = {}
    for p: 1 .. 6
        objs[200 + p] = {"action": "p" + str(p), "hidden": true}
        objs[210 + p] = {"hidden": true}
        objs[220 + p] = {"hidden": true}
    end
    objs[230] = {"hidden": false}    objs[201]["hidden"] = false    # visibles avant demarre : demarre doit les cacher
    objs[231] = {"hidden": true}
    objs[232] = {"hidden": true, "w": 610}
    for n: [233, 234, 235, 236]    objs[n] = {}    end
    for n: [34, 35, 36, 37, 38, 39, 40]    objs[n] = {"hidden": true}    end
    for n: objs.keys()    global.("p0b" + str(n)) = Objet(objs[n])    end
    ecranMenu.demarre(enPlus)
end

var ok = true
def verifie(nom, cond)
    print((cond ? "  OK    " : "  ECHEC ") + nom)
    if (!cond)    ok = false    end
end

var F = ecranMenu.FOND    var T = ecranMenu.TEXTE    var FA = ecranMenu.FOND_ACTIF    var TA = ecranMenu.TEXTE_ACTIF

print("--- 1. Demarrage")
prepare(nil)
var ids = []
for r: global.REGLES    ids.push(r[0] + "/" + str(r[2]))    end
verifie("regles des 6 tuiles, du sandwich et du voile, id ecranMenu", size(global.REGLES) == 8 && touche(201, "x") == 1
        && touche(206, "x") == 1 && touche(233, "x") == 1 && touche(230, "x") == 1 && ids.find("hasp#p0b201#event/ecranMenu") != nil)
verifie("actions des tuiles videes (sinon HASPmota change de page avec animation)", o(201).action == "" && o(206).action == "")
verifie("ferme au demarrage : etat 0, voile, panneau, trait et tuiles caches, sandwich visible",
        etat() == 0 && tousCaches([230, 231, 232] + TUILES) && tousVisibles([233, 234, 235, 236]))
verifie("largeur pleine du trait relevee sur p0b232", ecranMenu.etat()["largeur"] == 610)
verifie("constantes : DELAI 6000, ids 200, 210, 220, 230 a 233", ecranMenu.DELAI == 6000 && ecranMenu.TUILE == 200
        && ecranMenu.SYMBOLE == 210 && ecranMenu.NOM == 220 && ecranMenu.VOILE == 230 && ecranMenu.PANNEAU == 231
        && ecranMenu.TRAIT == 232 && ecranMenu.SANDWICH == 233)
prepare(nil)
global.p0b209 = Objet({"action": "p9", "hidden": true})    global.REGLES = []    ecranMenu.demarre(nil)
verifie("tuile 209 (page 9, derniere du menu) relevee, sa regle posee", touche(209, "x") == 1
        && ecranMenu.etat()["tuiles"].find("p0b209") == "p9")
global.p0b209 = nil    prepare(nil)

print("--- 2. Ouverture, delai, trait")
touche(233, "down")
verifie("down ignore : reste ferme", etat() == 0 && cache(230))
touche(233, "up")
verifie("ouverture (up sur 233) : etat 1, voile, panneau, trait et tuiles visibles", etat() == 1 && tousVisibles([230, 231, 232] + TUILES))
verifie("sandwich actif menu ouvert (fond et traits aux couleurs actif)", o(233).bg_color == FA && o(234).bg_color == TA
        && o(236).bg_color == TA)
verifie("trait a pleine largeur a l'ouverture", o(232).w == 610)
global.INACTIF = 3000    ecranMenu.affiche()
verifie("trait a 3 000 ms : largeur pleine / 2", o(232).w == 305 && etat() == 1)
global.INACTIF = 1500    ecranMenu.affiche()
verifie("trait a 1 500 ms : 3/4 de la largeur (le trait raccourcit avec le temps)", o(232).w == 457)
global.INACTIF = 5900    ecranMenu.affiche()
verifie("ouvert a 5 900 ms", etat() == 1 && !cache(230))
global.INACTIF = 6000    ecranMenu.affiche()
verifie("ferme a 6 000 ms : etat 0, voile, panneau, trait et tuiles caches", etat() == 0 && tousCaches([230, 231, 232] + TUILES))
verifie("sandwich aux couleurs normales menu ferme", o(233).bg_color == F && o(235).bg_color == T)
verifie("aucune erreur", erreurs() == 0)
var avantFerme = ecritures()
global.INACTIF = 2000    ecranMenu.affiche()    global.INACTIF = 4000    ecranMenu.affiche()
verifie("menu ferme, inactivite qui change : aucune ecriture (ni trait ni fermeture rejouee)", ecritures() == avantFerme)
# Sur la carte, LVGL ne calcule la largeur (lv_obj_get_width lit coords) qu'au rafraichissement qui suit la creation : 0 a demarre
prepare(nil)    o(232).a["w"] = 0    global.REGLES = []    ecranMenu.demarre(nil)
verifie("largeur 0 au demarrage (mise en page pas encore faite) : pas de largeur retenue", ecranMenu.etat()["largeur"] == nil)
o(232).a["w"] = 610    touche(233, "up")
global.INACTIF = 3000    ecranMenu.affiche()
verifie("largeur relevee a l'ouverture une fois la mise en page faite : trait a 305 a 3 000 ms", o(232).w == 305)
prepare(nil)    o(232).a["w"] = 0    global.REGLES = []    ecranMenu.demarre(nil)    touche(233, "up")
var leveSans = false
try    global.INACTIF = 3000    ecranMenu.affiche()    global.INACTIF = 6000    ecranMenu.affiche()    except ..    leveSans = true    end
verifie("largeur toujours 0 : aucune exception ni erreur journalisee, trait laisse tel quel, ferme a 6 000 ms", !leveSans && o(232).w == 0
        && etat() == 0 && erreurs() == 0)
global.INACTIF = 0

print("--- 3. Toucher d'une tuile, du sandwich, du voile")
prepare(nil)
touche(233, "up")
touche(203, "down")
verifie("down sur une tuile ignore", etat() == 1 && size(global.PAGES) == 0)
touche(203, "up")
verifie("tuile touchee (up sur 203) : page_show(\"p3\", 0, 0) et etat 0", size(global.PAGES) == 1 && global.PAGES[0] == ["p3", 0, 0]
        && etat() == 0 && tousCaches([231, 232] + TUILES))
verifie("double toucher : voile garde 400 ms apres la tuile (un timer, id ecranMenuVoile)", !cache(230) && ecranMenu.GARDE == 400
        && size(global.TIMERS) == 1 && global.TIMERS[0][0] == 400 && global.TIMERS[0][2] == "ecranMenuVoile")
touche(230, "up")
verifie("double toucher : le second tombe sur le voile, aucune page changee, garde relancee sans timer empile", etat() == 0
        && size(global.PAGES) == 1 && !cache(230) && size(global.TIMERS) == 1)
declenche()
verifie("fin de la garde : voile cache", cache(230) && etat() == 0)
touche(233, "up")    touche(233, "up")
verifie("sandwich menu ouvert : se ferme", etat() == 0 && cache(231))
touche(233, "up")    touche(230, "up")
verifie("voile touche : se ferme, aucune page changee", etat() == 0 && cache(231) && size(global.PAGES) == 1)
declenche()
verifie("voile touche : cache a la fin de la garde", cache(230))
touche(233, "up")    touche(201, "up")    touche(233, "up")    declenche()
verifie("menu rouvert par le sandwich pendant la garde : la fin de la garde laisse le voile", etat() == 1 && !cache(230))
touche(233, "up")
touche(233, "up")    global.INACTIF = 4500    ecranMenu.affiche()    touche(202, "up")    global.INACTIF = 0    touche(233, "up")
verifie("reouvert apres un trait raccourci : trait a pleine largeur avant tout affiche", etat() == 1 && o(232).w == 610)

print("--- 4. Tuile active")
prepare(nil)
haspmota.lvh_page_cur_idx = 2    ecranMenu.affiche()
verifie("page 2 : couleurs actif sur 202, 212, 222 seulement", o(202).bg_color == FA && o(212).text_color == TA
        && o(222).text_color == TA && o(201).bg_color == F && o(211).text_color == T && o(223).text_color == T && o(206).bg_color == F)
haspmota.lvh_page_cur_idx = 6    ecranMenu.affiche()
verifie("page 6 (derniere tuile, bug du 2026-11-29) : couleurs actif sur 206, 216, 226 seulement", o(206).bg_color == FA
        && o(216).text_color == TA && o(226).text_color == TA && o(202).bg_color == F && o(212).text_color == T)
haspmota.lvh_page_cur_idx = 7    ecranMenu.affiche()
verifie("page 7 (hors menu) : aucune tuile active, aucune erreur", o(202).bg_color == F && o(206).bg_color == F && o(212).text_color == T
        && erreurs() == 0)
prepare(nil)
global.p0b212 = nil    haspmota.lvh_page_cur_idx = 2
var leve = false
try    ecranMenu.affiche()    except ..    leve = true    end
verifie("objet absent (symbole 212) : aucune exception ni erreur journalisee, la tuile 202 prend les couleurs actif", !leve
        && o(202).bg_color == FA && erreurs() == 0)
prepare(nil)
haspmota.lvh_page_cur_idx = 2    ecranMenu.affiche()
touche(233, "up")    touche(203, "up")    touche(233, "up")
verifie("menu rouvert juste apres la tuile 203, avant tout affiche : 203 deja aux couleurs actif, 202 normale", etat() == 1
        && o(203).bg_color == FA && o(213).text_color == TA && o(223).text_color == TA && o(202).bg_color == F && o(212).text_color == T)

print("--- 5. Ecritures limitees a ce qui change")
prepare(nil)
touche(233, "up")
global.INACTIF = 2000    ecranMenu.affiche()
var avant = ecritures()
ecranMenu.affiche()
verifie("deux affiche de suite : aucune ecriture la seconde fois", ecritures() == avant)
global.INACTIF = 4000    ecranMenu.affiche()
verifie("inactivite changee : seul le trait est reecrit", ecritures() == avant + 1 && o(232).ecritures >= 2)

print("--- 6. Etats en plus (cave : tuile Redemarrer, confirmation)")
prepare({1: [34, 39, 40], 2: [35, 36, 37, 38]})
verifie("ferme : objets en plus caches", tousCaches([34, 35, 36, 37, 38, 39, 40]))
ecranMenu.montre(1)
verifie("montre(1) : tuiles, 34, 39 et 40 visibles ; 35 a 38 caches", etat() == 1 && tousVisibles(TUILES + [34, 39, 40])
        && tousCaches([35, 36, 37, 38]))
ecranMenu.montre(2)
verifie("montre(2) : 35 a 38, voile, panneau et trait visibles ; tuiles, 34, 39 et 40 caches", etat() == 2
        && tousVisibles([35, 36, 37, 38, 230, 231, 232]) && tousCaches(TUILES + [34, 39, 40]))
global.INACTIF = 6000    ecranMenu.affiche()
verifie("confirmation fermee a 6 s : etat 0, 35 a 38 caches", etat() == 0 && tousCaches([35, 36, 37, 38, 230]))
global.INACTIF = 0    ecranMenu.montre(2)    touche(233, "up")
verifie("sandwich pendant la confirmation : ferme (etat 0), tuiles pas rouvertes", etat() == 0 && tousCaches([35, 36, 37, 38, 230] + TUILES))

print("--- 7. Erreurs de demarrage")
def journalErreur()
    var l = []
    for j: global.JOURNAL    if (j[1] == LOG_LEVEL_ERREUR)    l.push(j[0])    end    end
    return l
end
def sansException()
    try    ecranMenu.affiche()    ecranMenu.montre(1)    touche(233, "up")    except ..    return false    end
    return true
end
var l
for cas: [[{1: 5}, "liste attendue"], [{"1": [34, 39, 40]}, "cle texte"], [[1, 2], "pas une map"],
          [[[34, 39, 40], [35, 36, 37, 38]], "liste de listes"]]
    prepare(cas[0])
    l = journalErreur()
    verifie("enPlus mal forme (" + cas[1] + ") : une erreur ECRAN_MENU_ERREUR, menu actif sans etat en plus, 8 regles", size(l) == 1
            && string.find(l[0], "ECRAN_MENU_ERREUR:") == 0 && ecranMenu.etat()["actif"] && size(ecranMenu.etat()["enPlus"]) == 0
            && size(global.REGLES) == 8)
    verifie("enPlus mal forme (" + cas[1] + ") : affiche, montre et touche ne levent pas", sansException() && etat() == 0)
    touche(233, "up")    touche(203, "up")
    verifie("enPlus mal forme (" + cas[1] + ") : une tuile change encore de page", size(global.PAGES) == 1 && global.PAGES[0] == ["p3", 0, 0])
end
global.REGLE_ECHOUE = true    prepare(nil)    global.REGLE_ECHOUE = false
l = journalErreur()
verifie("exception au demarrage : une erreur ECRAN_MENU_ERREUR, menu inactif", size(l) == 1 && string.find(l[0], "ECRAN_MENU_ERREUR:") == 0
        && !ecranMenu.etat()["actif"] && sansException() && etat() == 0)
o(230).a["hidden"] = true    global.PAGES = []    global.TIMERS = []
ecranMenu.touche("up", "HASP#P0B201#EVENT")      # tuile relevee juste avant l'echec de sa regle
verifie("menu inactif : un toucher arrive quand meme ne montre pas le voile, ne change pas de page, aucun timer", cache(230)
        && size(global.PAGES) == 0 && size(global.TIMERS) == 0)
ecranMenu.ferme()
verifie("menu inactif : ferme() appele directement ne montre pas le voile (libere ne le cacherait jamais), aucun timer", cache(230)
        && size(global.TIMERS) == 0)

print("--- 8. Description sans menu (barre ou carte sans ecran du menu)")
global.REGLES = []    global.JOURNAL = []
global.p0b233 = nil    global.p0b201 = nil
ecranMenu.demarre(nil)
ecranMenu.affiche()    ecranMenu.montre(1)
verifie("sans sandwich : aucune regle, rien d'ecrit, aucune erreur", size(global.REGLES) == 0 && erreurs() == 0 && etat() == 0)

print("--- 9. Exception pendant affiche (l'interface l'appelle en premier, puis ecrit la suite)")
class ObjetQuiLeve
    def member(k)    return nil    end
    def setmember(k, v)    raise "erreur_lvgl", "essai"    end
end
prepare(nil)    touche(233, "up")
global.p0b232 = ObjetQuiLeve()    global.INACTIF = 3000
var leveAffiche = false
try    ecranMenu.affiche()    ecranMenu.affiche()    except ..    leveAffiche = true    end
l = journalErreur()
verifie("objet qui leve pendant affiche, deux secondes de suite : une seule erreur journalisee (ECRAN_MENU_ERREUR), jamais remontee",
        !leveAffiche && size(l) == 1 && string.find(l[0], "ECRAN_MENU_ERREUR: Menu non affiche") == 0)
global.p0b232 = Objet({"hidden": false, "w": 610})    ecranMenu.affiche()
global.p0b232 = ObjetQuiLeve()    global.INACTIF = 4000    ecranMenu.affiche()
verifie("affichage retabli puis nouvelle panne : l'erreur est journalisee de nouveau", size(journalErreur()) == 2)

print("BANC_ECRAN_MENU: " + (ok ? "OK" : "ECHEC"))
