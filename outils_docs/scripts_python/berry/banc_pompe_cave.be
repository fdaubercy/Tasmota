# Banc de test Berry de la MARCHE MANUELLE de la pompe vide-cave (plan ecran-cave-vues-commandes, A2, 2026-11-12) :
#   data/fs/globalFonctions.be   (commandeRelaisLies, modifEtatRelai, changementEtatCapteur : les VRAIS)
#   data/fs/controleGeneral.be   (init, set_power_handler, finTimerRelai : les VRAIS, instancies par controleGeneral.init)
# Persist lu : data/cave/tasmota32s3-serveur-rly/_persist.json (module pompeVideCave et ses cles reelles).
#
# Lancer par son enveloppe : python outils_docs/scripts_python/berry/banc_pompe_cave.py   (code de sortie 0 = vert)
# Directement, depuis la racine : lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_pompe_cave.be
# (verdict = DERNIERE ligne, BANC_POMPE_CAVE: OK | ECHEC (n)).
#
# CE QU'IL PROUVE : un appui sur le bouton (relaisLie.desactiveCapteurs = ON) coupe les flotteurs pendant la
# marche et les rend a l'arret (second appui, fin de minuterie) et au demarrage ; sans la cle, rien ne change.
# NE TESTE PAS : le vrai firmware (le Power du bouchon appelle set_power_handler en synchrone, comme on le
# croit du firmware, sans l'avoir mesure), le TCA9554, les entrees physiques, la page web.
import global
import sys
import string
import json

var SOURCES = "data/fs"
sys.path().push(SOURCES)
sys.path().push("outils_docs/scripts_python/berry/bouchons_berry/pompe_cave")

var LOG_LEVEL_ERREUR = 1
var LOG_LEVEL_INFO = 2
var LOG_LEVEL_DEBUG = 3
var LOG_LEVEL_DEBUG_PLUS = 4
var boolMute = true
class Driver end
import logFonctions
global.logFonctions = logFonctions
import configDevices
import mqtt

var cg = nil                                       # instance de CONTROLE_GENERAL du scenario
var modules = {}
var drivers = {}
var diverses = {}
var serveur = {}
var PERSIST = nil
var NBRELAIS = 4

class TasmotaStub
    var puissance, timers, cmds, t, sw, reponse, nbLectures, rules
    def init() self.puissance = [false, false, false, false] self.timers = {} self.cmds = [] self.t = 1000000 self.sw = {} self.reponse = "" self.nbLectures = 0 self.rules = [] end
    def response_append(s) self.reponse += s end
    def yield() end
    def millis(n) return 0 end
    def time_reached(t) return true end
    def read_sensors()
        self.nbLectures += 1
        self.reponse = ""                               # comme l_read_sensors du firmware : ResponseClear() avant de rebatir SENSOR
        return json.dump(self.sw)
    end
    def memory() return {"program": 100, "program_free": 50, "heap_free": 1} end
    def rtc() return {"local": self.t, "utc": self.t} end
    def add_driver(d) end
    def add_rule(a, b, c) self.rules.push([a, b, c]) end
    def add_cmd(n, f) end
    def add_cron(c, f, id) end
    def remove_cron(id) end
    def remove_timer(id) self.timers.remove(id) end
    def set_timer(ms, f, id) self.timers[id != nil ? id : "anonyme"] = [ms, f] end
    def get_power() return self.puissance end
    def cmd(s, m)
        self.cmds.push(s)
        var r = string.split(s, " ")
        if size(r) == 2 && string.find(r[0], "Power") == 0
            var i = int(r[0][5 ..]) - 1
            self.puissance[i] = (r[1] == "ON")
            var masque = 0
            for k: 0 .. NBRELAIS - 1    if self.puissance[k]    masque += (1 << k)    end    end
            cg.set_power_handler("Power", masque)       # le firmware appelle le handler dans la foulee
        end
        return {}
    end
end
var tasmota = TasmotaStub()
global.tasmota = tasmota

# compile() est strict : un global du firmware que le fichier nomme et que le banc ne declare pas est declare
# a nil, puis on recompile (20 essais au plus), comme banc_test_modbus.be.
def charge_fichier(chemin)
    var f = open(chemin, "r")
    var src = f.read()
    f.close()
    for essai: 1 .. 20
        try
            return compile(src)()
        except .. as e, m
            var r = string.split(str(m), "'")
            if (e != "syntax_error" || size(r) < 3 || string.find(str(m), "undeclared") < 0)
                print(">>> " + chemin + " non charge :", e, m)
                return nil
            end
            global.(r[1]) = nil
        end
    end
end

var echecs = 0
var nbControles = 0
def verifie(nom, attendu, obtenu)
    nbControles += 1
    var ok = (str(attendu) == str(obtenu))
    print((ok ? "  ok   " : "  ECHEC ") + nom + (ok ? "" : " : attendu " + str(attendu) + ", obtenu " + str(obtenu)))
    if !ok    echecs += 1    end
end

def lis(chemin)
    var f = open(chemin, "r")
    var s = f.read()
    f.close()
    return s
end

# Etat neuf pour chaque scenario. suspendus : capteurs deja suspendus (persist d'avant un redemarrage).
var GF = nil
var DRV = nil
def chargeDriver()
    # le driver de la carte : module solidifiable, dont 'import' appelle init(m) au firmware (data/cave/.../controlePompeVideCave.be)
    var M = charge_fichier("data/cave/tasmota32s3-serveur-rly/controlePompeVideCave.be")
    if (M != nil)    M.init(M)    end
    DRV = global.controlePompeVideCave
end
var CG = nil
def monte(suspendus, sansCle)
    PERSIST = json.load(lis("data/cave/tasmota32s3-serveur-rly/_persist.json"))
    modules = PERSIST["modules"]
    drivers = PERSIST["drivers"]
    diverses = PERSIST["diverses"]
    serveur = PERSIST["serveur"]
    var pompe = modules["pompeVideCave"]["environnement"]
    pompe["relais"]["relai1"]["virtuel"] = "OFF"          # pas de TCA9554 ni de trame ModBus dans le banc
    if sansCle
        for b: ["bouton1", "bouton2"]    pompe["boutons"][b]["relaisLie"].remove("desactiveCapteurs")    end
    end
    for c: suspendus
        pompe["capteurs"][c]["activation"] = "OFF"
        pompe["capteurs"][c]["suspendu"] = "ON"
    end
    tasmota.puissance = [false, false, false, false]
    tasmota.timers = {}
    tasmota.cmds = []
    tasmota.t = 1000000
    tasmota.sw = {}
    tasmota.reponse = ""
    tasmota.nbLectures = 0
    tasmota.rules = []
    mqtt.relie = false
    mqtt.publies.clear()
    logFonctions.journal.clear()
    logFonctions.declarees.clear()
    configDevices.activationAuBranchement = nil
    GF = charge_fichier(SOURCES + "/globalFonctions.be")
    global.globalFonctions = GF
    CG = charge_fichier(SOURCES + "/controleGeneral.be")
    cg = CG.init(CG)                                   # ce que fait 'import controleGeneral' au firmware
    global.controleGeneral = cg
    chargeDriver()
end
def pompe() return modules["pompeVideCave"]["environnement"] end
def etatCapteurs()
    var c = pompe()["capteurs"]
    return c["capteur1"]["activation"] + "/" + c["capteur2"]["activation"] + "/" + str(c["capteur1"].find("suspendu")) + "/" + str(c["capteur2"].find("suspendu"))
end
def appuiBouton() GF.commandeRelaisLies("pompeVideCave", pompe()["boutons"]["bouton1"], "TOGGLE", false) end
def flotteur(cle, valeur) GF.changementEtatCapteur(valeur, "Switch" + str(pompe()["capteurs"][cle]["id"]), nil, "pompeVideCave", cle) end

print("--- appui_bouton_desactive_flotteurs")
monte([], false)
verifie("cible de log declaree : pompe -> modules.pompeVideCave", "[['pompe', 'modules.pompeVideCave']]", str(logFonctions.declarees))
def idsFlotteurs()
    var ids = []
    for r: tasmota.rules
        if (r[0] == "Switch1#Action" || r[0] == "Switch2#Action")    ids.push(r[0] + "=" + str(r[2]))    end
    end
    return ids
end
# configDevices retire ses regles SwitchN#Action sans id : sans id propre, il emporterait celles du driver
verifie("regles des flotteurs posees avec un id", "['Switch1#Action=pompeVideCave_Bas', 'Switch2#Action=pompeVideCave_Haut']", str(idsFlotteurs()))
appuiBouton()
verifie("relais 1 ON", true, tasmota.puissance[0])
verifie("capteurs OFF et suspendu ON", "OFF/OFF/ON/ON", etatCapteurs())

print("--- flotteur_bas_ignore_en_manuel")
flotteur("capteur1", "ON")
flotteur("capteur1", "OFF")                            # le niveau bas retombe : sans la desactivation, le relais serait coupe
verifie("relais 1 reste ON", true, tasmota.puissance[0])

print("--- second_appui_reactive")
appuiBouton()
verifie("relais 1 OFF", false, tasmota.puissance[0])
verifie("capteurs ON, plus de suspendu", "ON/ON/nil/nil", etatCapteurs())

print("--- minuterie_reactive")
monte([], false)
appuiBouton()
verifie("pendant la marche : capteurs OFF et suspendu ON", "OFF/OFF/ON/ON", etatCapteurs())
verifie("minuterie armee (120 s)", 120000, tasmota.timers.find("timer_relai1", [nil])[0])
tasmota.timers["timer_relai1"][1]()                    # la minuterie arrive a son terme
verifie("relais 1 OFF a la fin", false, tasmota.puissance[0])
verifie("capteurs ON, plus de suspendu", "ON/ON/nil/nil", etatCapteurs())

print("--- demarrage_reactive")
monte(["capteur1", "capteur2"], false)
verifie("capteurs ON, sans suspendu, apres init()", "ON/ON/nil/nil", etatCapteurs())
verifie("capteurs deja ON quand init() branche les regles", "ON/ON", configDevices.activationAuBranchement)

print("--- sans_cle_inchange")
monte([], true)
appuiBouton()
verifie("relais 1 ON", true, tasmota.puissance[0])
verifie("capteurs jamais touches", "ON/ON/nil/nil", etatCapteurs())
appuiBouton()
verifie("relais 1 OFF, capteurs toujours intacts", "false/ON/ON/nil/nil", str(tasmota.puissance[0]) + "/" + etatCapteurs())

# --- A3 : pannes des flotteurs et etat publie -------------------------------------------------------
# Etat des flotteurs : lu par read_sensors (controleGeneral) et rejoue comme evenement SwitchN#Action (regles du driver)
def sw(bas, haut)
    tasmota.sw = {"Switch1": bas, "Switch2": haut}
    for r: tasmota.rules
        if (r[0] == "Switch1#Action")    r[1](bas, r[0], nil)    end
        if (r[0] == "Switch2#Action")    r[1](haut, r[0], nil)    end
    end
end
def tick(dt) tasmota.t += dt  DRV.every_second() end
def relai() return pompe()["relais"]["relai1"] end
def alerte() return relai()["alerte"] end
def depart() GF.modifEtatRelai("pompeVideCave", 1, "ON", "ON", false, true, 0) end
# Marche automatique menee a terme par la minuterie de 120 s
def cycleMinuterie()
    depart()
    tick(0)
    tick(120)
    tasmota.timers["timer_relai1"][1]()
    tick(0)
end
# Marche manuelle (bouton) coupee par la minuterie
def cycleManuel()
    appuiBouton()
    tick(0)
    tick(120)
    tasmota.timers["timer_relai1"][1]()
    tick(0)
end
def evenements() var l = [] for p: mqtt.publies    l.push(json.load(p)["Evenement"])    end return str(l) end

print("--- incoherence_apres_anti_rebond")
monte([], false)
mqtt.relie = true
sw("OFF", "ON")
tick(0)
tick(4)
verifie("pas d'alerte avant 5 s", "", alerte())
tick(2)
verifie("alerte incoherence apres 6 s", true, string.find(alerte(), "ncoherence") >= 0)
var erreursPompe = []
for l: logFonctions.journal    if (l[0] == LOG_LEVEL_ERREUR)    erreursPompe.push(l[2])    end    end
verifie("erreur de la pompe loguee sous la cible pompe", true, size(erreursPompe) > 0 && erreursPompe.find("pompe") != nil && erreursPompe.find(nil) == nil)
verifie("publiee sur la voie ALERTE_POMPE", "['incoherence']", evenements())
tick(10)
verifie("une seule publication", "['incoherence']", evenements())

print("--- incoherence_breve_ignoree")
monte([], false)
sw("OFF", "ON")
tick(0)
tick(3)
sw("ON", "ON")
tick(1)
sw("OFF", "ON")
tick(0)
tick(3)
verifie("deux episodes de 3 s : pas d'alerte", "", alerte())
sw("OFF", "OFF")
tick(10)
verifie("plus incoherent ensuite : toujours pas d'alerte", "", alerte())

print("--- flotteur_bas_apres_n_arrets")
monte([], false)
mqtt.relie = true
sw("ON", "OFF")
cycleMinuterie()
cycleMinuterie()
verifie("2 arrets : pas d'alerte", "", alerte())
cycleMinuterie()
verifie("3 arrets : alerte flotteurBas", true, string.find(alerte(), "bas") >= 0)
verifie("publiee", "['flotteurBas']", evenements())
cycleMinuterie()
verifie("4e arret : l'alerte reste", true, string.find(alerte(), "bas") >= 0)
verifie("sans nouvelle publication", "['flotteurBas']", evenements())
DRV.acquitte()
cycleMinuterie()
cycleMinuterie()
verifie("acquittement : compteur remis a 0", "", alerte())
cycleMinuterie()
verifie("3 arrets apres l'acquittement : alerte", true, string.find(alerte(), "bas") >= 0)

print("--- arret_court_ne_compte_pas")
monte([], false)
sw("ON", "OFF")
for i: 1 .. 4
    depart()
    tick(0)
    tick(10)
    GF.modifEtatRelai("pompeVideCave", 1, "OFF", "OFF", false, true, 0)
    tick(0)
end
verifie("arrets a 10 s (pas la minuterie) : pas d'alerte", "", alerte())

print("--- arret_normal_remet_compteur")
monte([], false)
sw("ON", "OFF")
cycleMinuterie()
cycleMinuterie()
sw("OFF", "OFF")
cycleMinuterie()                                      # arret avec le bas retombe
sw("ON", "OFF")
cycleMinuterie()
verifie("1 arret apres la remise a 0 : pas d'alerte", "", alerte())
cycleMinuterie()
verifie("2 arrets apres la remise a 0 : pas d'alerte", "", alerte())

print("--- manuel_ne_compte_pas")
monte([], false)
sw("ON", "OFF")
cycleManuel()
cycleManuel()
cycleManuel()
cycleManuel()
verifie("4 marches manuelles : pas d'alerte", "", alerte())

print("--- json_append_porte_pompe_vide_cave")
monte([], false)
sw("ON", "OFF")
tasmota.reponse = '{"Time":"x","Switch1":"ON"'                    # SENSOR en cours de construction par la telemetrie
DRV.json_append()
verifie("json_append ne vide pas le tampon SENSOR (pas de read_sensors)", '{"Time":"x","Switch1":"ON",', tasmota.reponse[0 .. 26])
var j = json.load(tasmota.reponse + "}")["PompeVideCave"]
verifie("pompe, manuel, niveaux, alerte", "OFF/OFF/ON/OFF/", str(j["Pompe"]) + "/" + j["Manuel"] + "/" + j["Niveaux"]["Bas"] + "/" + j["Niveaux"]["Haut"] + "/" + j["Alerte"])
appuiBouton()
tasmota.reponse = ""
for c: ["capteur1", "capteur2"]    pompe()["capteurs"][c].remove("etat")    end
tasmota.rules = []
chargeDriver()                                         # aucun evenement ni etat memorise : niveaux inconnus
DRV.json_append()
j = json.load("{" + tasmota.reponse[1 ..] + "}")["PompeVideCave"]
verifie("marche manuelle, niveaux inconnus", "ON/ON/?/?", j["Pompe"] + "/" + j["Manuel"] + "/" + j["Niveaux"]["Bas"] + "/" + j["Niveaux"]["Haut"])
relai()["alerte"] = "texte d'alerte"
tasmota.reponse = ""
DRV.json_append()
j = json.load("{" + tasmota.reponse[1 ..] + "}")["PompeVideCave"]
verifie("alerte recopiee", "texte d'alerte", j["Alerte"])

print("--- capteur_off_volontaire_reste_off")
monte([], false)
pompe()["capteurs"]["capteur1"]["activation"] = "OFF"          # coupe a la main par l'utilisateur
appuiBouton()
verifie("pendant la marche : seul capteur2 suspendu", "OFF/OFF/nil/ON", etatCapteurs())
appuiBouton()
verifie("apres : capteur1 reste OFF, capteur2 revient", "OFF/ON/nil/nil", etatCapteurs())

print("--- fin_manuelle_garde_alerte_si_haut_actif")
monte([], false)
sw("OFF", "ON")
appuiBouton()
relai()["alerte"] = "defaut en cours"
appuiBouton()                                          # fin manuelle, haut encore ON
verifie("l'alerte defaut n'est pas effacee", "defaut en cours", alerte())

print("--- fin_minuterie_manuelle_niveau_haut_on")
monte([], false)
sw("OFF", "ON")
appuiBouton()
tasmota.timers["timer_relai1"][1]()
verifie("relance automatique reprise (1/3)", 1, cg.relances.find("pompeVideCave_1", 0))
verifie("minuterie de relance armee", true, tasmota.timers.contains("relance_relai1"))

print("--- no_read_sensors_en_every_second")
monte([], false)
sw("OFF", "ON")
var avant = tasmota.nbLectures
for i: 1 .. 6    tick(1)    end
verifie("aucune lecture de la telemetrie en 6 ticks", avant, tasmota.nbLectures)
DRV.json_append()
verifie("ni dans json_append", avant, tasmota.nbLectures)

print("--- sans_relance_ne_leve_pas")
monte([], false)
relai().remove("relance")
chargeDriver()
sw("OFF", "ON")
tick(0)
tick(10)
verifie("pannes sans relance : rien, pas d'exception", "", alerte())
DRV.json_append()
verifie("json_append repond quand meme", true, string.find(tasmota.reponse, "PompeVideCave") >= 0)

print("--- hysteresis_humidite")
# Bornes [65, 75] du thermometre AM2301 : >= 75 -> ordre ON, <= 65 -> ordre OFF, entre les deux -> aucun ordre ; une temperature ne commande rien
# (globalFonctions.be::changementEtatCapteur). commandeRelaisLies est remplacee par un enregistreur : on lit les ordres envoyes au relais lie.
monte([], false)
var ordres = []
GF.commandeRelaisLies = def(m, d, v, t) ordres.push(str(v)) end
def humidite(v) GF.changementEtatCapteur(v, "AM2301#Humidity", nil, "Thermo-Hygrometre", "thermometre1") end
def temperature(v) GF.changementEtatCapteur(v, "AM2301#Temperature", nil, "Thermo-Hygrometre", "thermometre1") end
verifie("ventilation sans minuterie (elle la coupait toutes les 2 min)", 0, modules["Thermo-Hygrometre"]["environnement"]["relais"]["relai1"]["timer"])
verifie("limites du persist", "[65, 75]", str(modules["Thermo-Hygrometre"]["environnement"]["thermometres"]["thermometre1"]["limites"]))
humidite(80)
verifie("80 % (>= 75) : ON", "['ON']", str(ordres))
humidite(70)
verifie("70 % (entre les bornes) : aucun ordre de plus", "['ON']", str(ordres))
humidite(74)
verifie("74 % (juste sous la haute) : aucun ordre de plus", "['ON']", str(ordres))
humidite(65)
verifie("65 % (<= 65) : OFF", "['ON', 'OFF']", str(ordres))
humidite(70)
verifie("remontee a 70 % : aucun ordre de plus", "['ON', 'OFF']", str(ordres))
humidite(75)
verifie("75 % (borne haute comprise) : ON", "['ON', 'OFF', 'ON']", str(ordres))
temperature(20)
verifie("une temperature de 20 ne commande rien", "['ON', 'OFF', 'ON']", str(ordres))
humidite(30)
verifie("30 % : OFF", "['ON', 'OFF', 'ON', 'OFF']", str(ordres))

print("--- bouton_poussoir_repete")
# Un poussoir envoie toujours SINGLE : chaque appui doit commander les relais lies (avant le correctif, seul le 1er etait traite, l'etat restant SINGLE).
# Un bouton en mode interrupteur (valeurs ON puis OFF) reste filtre quand la valeur ne change pas.
monte([], false)
var appuis = []
GF.commandeRelaisLies = def(m, d, v, t) appuis.push(str(v)) end
def poussoir(v) GF.changementEtatCapteur(v, "Button1#Action", nil, "pompeVideCave", "bouton1") end
poussoir("SINGLE")
verifie("1er appui SINGLE : ordre envoye", "['SINGLE']", str(appuis))
poussoir("SINGLE")
verifie("2e appui SINGLE : ordre envoye aussi", "['SINGLE', 'SINGLE']", str(appuis))
poussoir("SINGLE")
verifie("3e appui SINGLE : ordre envoye aussi", "['SINGLE', 'SINGLE', 'SINGLE']", str(appuis))
poussoir("HOLD")
verifie("appui long HOLD : ordre envoye", "['SINGLE', 'SINGLE', 'SINGLE', 'HOLD']", str(appuis))
appuis = []
GF.commandeRelaisLies = def(m, d, v, t) appuis.push(str(v)) end
poussoir("ON")
poussoir("ON")
poussoir("OFF")
verifie("mode interrupteur : ON, ON, OFF donne ON puis OFF", "['ON', 'OFF']", str(appuis))

print("--- relance_longue_apres_les_relances_rapides")
monte([], false)
sw("ON", "ON")
depart()
for i: 1 .. 3
    tasmota.timers["timer_relai1"][1]()
    tasmota.timers["relance_relai1"][1]()
end
verifie("3 relances rapides faites", 3, cg.relances.find("pompeVideCave_1", 0))
verifie("pas d'alerte avant la 4e fin de minuterie", "", alerte())
tasmota.timers["timer_relai1"][1]()
verifie("alerte posee a la 4e fin de minuterie", true, alerte() != "")
verifie("alerte annonce la nouvelle tentative", true, string.find(alerte(), "Nouvelle tentative dans 10 min") >= 0)
verifie("relance longue armee a 10 min", 600000, tasmota.timers.find("relance_relai1", [nil])[0])
verifie("compteur garde a 3", 3, cg.relances.find("pompeVideCave_1", 0))
tasmota.timers["relance_relai1"][1]()
verifie("pompe relancee apres 10 min", "ON", relai()["etat"])
tasmota.timers["timer_relai1"][1]()
verifie("et encore une relance longue", 600000, tasmota.timers.find("relance_relai1", [nil])[0])
sw("ON", "OFF")
tasmota.timers["relance_relai1"][1]()
verifie("niveau haut retombe : alerte effacee", "", alerte())
verifie("niveau haut retombe : compteur remis a zero", 0, cg.relances.find("pompeVideCave_1", 0))
verifie("niveau haut retombe : plus de minuterie de relance", false, tasmota.timers.contains("relance_relai1"))

print("--- relance_longue_acquittee")
monte([], false)
sw("ON", "ON")
depart()
for i: 1 .. 3
    tasmota.timers["timer_relai1"][1]()
    tasmota.timers["relance_relai1"][1]()
end
tasmota.timers["timer_relai1"][1]()
DRV.acquitte()
verifie("AcquittePompe annule la relance en attente", false, tasmota.timers.contains("relance_relai1"))
verifie("AcquittePompe efface l'alerte", "", alerte())

print("--- pauseApresMax_zero_ancien_comportement")
monte([], false)
relai()["relance"]["pauseApresMax"] = 0
sw("ON", "ON")
depart()
for i: 1 .. 3
    tasmota.timers["timer_relai1"][1]()
    tasmota.timers["relance_relai1"][1]()
end
tasmota.remove_timer("relance_relai1")                  # le faux tasmota ne retire pas un timer deja declenche
tasmota.timers["timer_relai1"][1]()
verifie("pauseApresMax 0 : pompe arretee", true, string.find(alerte(), "Pompe arretee") >= 0)
verifie("pauseApresMax 0 : aucune relance armee", false, tasmota.timers.contains("relance_relai1"))
verifie("pauseApresMax 0 : compteur remis a zero", 0, cg.relances.find("pompeVideCave_1", 0))

print("--- delai_sans_mise_en_route_valide")
# Bug du 2026-11-26 (cave ESP32) : configDevices pose timestamp.ON avant le NTP (rtc = secondes depuis le boot),
# set_power_handler en tirait un delai de 1,8 milliard de s (29 927 793 min a l'ecran)
monte([], false)
relai()["timestamp"]["ON"] = 1
relai()["timestamp"]["delai"] = 0
tasmota.t = 1795667586
depart()
verifie("delai non calcule depuis une heure non synchronisee", 0, relai()["timestamp"]["delai"])
GF.modifEtatRelai("pompeVideCave", 1, "OFF", "OFF", false, true, 0)
tasmota.t += 600
depart()
verifie("delai entre deux mises en route reelles", 600, relai()["timestamp"]["delai"])

print("--- voies_relais_declarees")
# Registre des voies (plan binomes-berry A22) : l'ordre d'un relais virtuel part par la voie declaree de son prefixe
monte([], false)
var ordres = []
cg.declareVoie("ModBus", def (r, cible, e, id) ordres.push(cible + "/" + e + "/" + str(id)) end)
cg.declareVoie("MQTT", def (r, cible, e, id) ordres.push(cible + "/" + e) return "hors_ligne" end)
relai()["virtuel"] = "ModBus_TasmotaSlaveModBus1"
depart()
verifie("voie ModBus declaree : ordre ON du relai 1", "['ModBus_TasmotaSlaveModBus1/ON/1']", str(ordres))
relai()["virtuel"] = "MQTT_pompe"
relai()["repli"] = "ModBus_TasmotaSlaveModBus1"
ordres.clear()
GF.modifEtatRelai("pompeVideCave", 1, "OFF", "OFF", false, true, 0)
verifie("voie MQTT hors ligne : repli sur la voie ModBus", "['MQTT_pompe/OFF', 'ModBus_TasmotaSlaveModBus1/OFF/1']", str(ordres))

print("--- voie_non_declaree_code_d_avant")
monte([], false)                                       # aucune voie declaree, pas de driver de liaison MQTT
relai()["virtuel"] = "MQTT_pompe"
depart()
var erreursVoie = 0
for l: logFonctions.journal    if (l[0] == LOG_LEVEL_ERREUR && string.find(l[1], "Voie MQTT inactive") >= 0)    erreursVoie += 1    end    end
verifie("MQTT non declare : erreur « voie MQTT inactive » du code d'avant", 1, erreursVoie)
# Relais I2C_TCA9554 (cave S3, grenier) : idModBus -1, aucune voie ; avant le registre, key_error sur drivers.I2C...TCAs
monte([], false)
relai()["virtuel"] = "I2C_TCA95541"
relai()["idModBus"] = -1
depart()
verifie("relais I2C_ sans voie : etat ON enregistre, sans exception", "ON", relai()["etat"])

print("BANC_POMPE_CAVE: " + (echecs == 0 ? "OK" : "ECHEC (" + str(echecs) + ")") + " (" + str(nbControles) + " controles)")
