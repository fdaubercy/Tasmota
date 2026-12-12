# Banc de la carte d'AFFICHAGE des debits (data/bureau/tasmota32s3-ecran-debits-pac) : lecture des 7 entrees analogiques
# virtuelles (centiemes de L/min, mot d'etats), « inconnu » apres 2 fenetres, modele d'ecran, historique de la courbe,
# veille et luminosite par l'expandeur I2C 0x24 (simule), commande ReglageEcranDebits, interface HASPmota sur les objets
# de pages.jsonl (simules), driver controleEcranDebits et choix de l'interface. Lancer DEPUIS LA RACINE DU DEPOT :
#     lib/libesp32/berry/berry.exe outils_docs/scripts_python/berry/banc_ecran_debits.be <dossier_vide> [module] [driver] [interface] [generique] [simulation] [acquisition]
# module, driver, interface, generique : (temoins) une copie modifiee de ecranDebitsFonctions.be, controleEcranDebits.be,
# ecranHaspmota.be, ecranFonctions.be
# ("-" = l'original). Derniere ligne : BANC_ECRAN_DEBITS: OK|ECHEC
import global
import sys
import string
import json
import os

var SORTIE = global._argv[1]
var CARTE = "data/bureau/tasmota32s3-ecran-debits-pac/"
def argument(i, defaut)    return size(global._argv) > i && global._argv[i] != "-" ? global._argv[i] : defaut    end
var SOURCE = argument(2, CARTE + "ecranDebitsFonctions.be")
var CONTROLE = argument(3, CARTE + "controleEcranDebits.be")
var INTERFACE = argument(4, CARTE + "ecranHaspmota.be")
var GENERIQUE = argument(5, "data/fs/ecranFonctions.be")
var SIMULATION = argument(6, CARTE + "ecranDebitsSimulation.be")   # bouton de simulation (plan A2b)
var ACQUISITION = argument(7, CARTE + "ecranDebitsAcquisition.be") # relais HTTP vers l'acquisition, duree de releve (A6i)
var QR = argument(8, CARTE + "ecranDebitsQr.be")                  # page QR code de l'ecran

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
ecris(SORTIE + "/modules/persist.be", "import global\nvar p = module('persist')\np.save = def (x) global.SAUVES += 1 end\nreturn p\n")
ecris(SORTIE + "/modules/diversFonctions.be", "import global\nvar d = module('diversFonctions')\nd.traiteAide = def (c, p, f, v) return false end\nd.ipLAN = def () return global.IP_LAN end\nreturn d\n")
ecris(SORTIE + "/modules/ecranDebitsFonctions.be", lis(SOURCE))
ecris(SORTIE + "/modules/debitsVue.be", lis(CARTE + "debitsVue.be"))      # vue A de la page d'accueil (banc_debits_vue.py)
ecris(SORTIE + "/modules/ecranHaspmota.be", lis(INTERFACE))
ecris(SORTIE + "/modules/ecranMenu.be", lis("data/fs/ecranMenu.be"))     # menu sandwich (son banc : banc_ecran_menu.py)
ecris(SORTIE + "/modules/ecranFonctions.be", lis(GENERIQUE))
ecris(SORTIE + "/modules/ecranDebitsSimulation.be", lis(SIMULATION))
ecris(SORTIE + "/modules/ecranDebitsAcquisition.be", lis(ACQUISITION))
ecris(SORTIE + "/modules/ecranDebitsQr.be", lis(QR))
ecris(SORTIE + "/modules/courbeDebits.be", lis(argument(10, CARTE + "courbeDebits.be")))   # courbe a duree reglable (A9f)
ecris(SORTIE + "/modules/ecranDebitsAide.be", lis(argument(11, CARTE + "ecranDebitsAide.be")))      # aide de ReglageEcranDebits
ecris(SORTIE + "/modules/mqtt.be", "import global\nvar m = module('mqtt')\nm.subscribe = def (t, f) global.ABONNES.push(t) end\nreturn m\n")
ecris(SORTIE + "/modules/pressionCircuit.be", lis(CARTE + "pressionCircuit.be"))   # 7e ligne de la page 1 (son banc : banc_pression_circuit.py)
ecris(SORTIE + "/modules/eauPac.be", lis(CARTE + "eauPac.be"))           # page 8 (A9f, son banc : banc_eau_pac.py)
ecris(SORTIE + "/modules/ecranCourbes.be", lis(argument(9, CARTE + "ecranCourbes.be")))   # page 2 : liste, cases, courbe (A9f)
# memo d'equilibrage (A9, banc_memo.py) : seul l'appel de every_second est verifie ici
ecris(SORTIE + "/modules/memoRegles.be", "import global\nvar m = module('memoRegles')\nm.suit = def (now) global.MEMO_SUIT.push(now) end\nreturn m\n")
ecris(SORTIE + "/modules/webserver.be", "import global\nvar w = module('webserver')\n"
      "w.has_arg = def (n) return global.ARGS.contains(n) end\nw.arg = def (n) return global.ARGS[n] end\n"
      "w.header = def (n) return global.HEADERS.find(n) end\nreturn w\n")
# demarrage.importeUn : meme code que data/fs/demarrage.be (import par le nom)
ecris(SORTIE + "/modules/demarrage.be", "var d = module('demarrage')\nd.importeUn = def (nom) return compile('return (def () import ' + nom + ' as _m return _m end)()')() end\nreturn d\n")
ecris(SORTIE + "/modules/ecranLvgl.be", "import global\nvar m = module('ecranLvgl')\nm.demarre = def () global.LVGL_DEMARRE = true return true end\nm.affiche = def (x) global.LVGL_AFFICHE = x end\nreturn m\n")
# path : exists, listdir("/") (fichiers a la racine), mkdir refuse si le parent manque ou si le dossier existe (comme LittleFS)
ecris(SORTIE + "/modules/path.be", "import global\nimport string\nvar p = module('path')\np.exists = def (f) return global.FICHIERS.find(f) != nil end\n" +
      "p.listdir = def (d) var r = [] for f: global.FICHIERS if string.find(f, '/', 1) < 0 r.push(f[1 ..]) end end return r end\n" +
      "p.mkdir = def (d) var n = string.split(d, '/')[-1] var parent = d[0 .. -(size(n) + 2)]\n" +
      "  if global.DOSSIERS.find(d) != nil || (size(parent) > 0 && global.DOSSIERS.find(parent) == nil) return false end global.DOSSIERS.push(d) return true end\nreturn p\n")
# gestionFileFolder.deplaceFichier : refuse (false, original garde) si la source manque ou si le dossier de destination n'existe pas
ecris(SORTIE + "/modules/gestionFileFolder.be", "import global\nimport string\nvar g = module('gestionFileFolder')\n" +
      "g.deplaceFichier = def (s, d) var i = global.FICHIERS.find(s) var n = string.split(d, '/')[-1]\n" +
      "  if i == nil || global.DOSSIERS.find(d[0 .. -(size(n) + 2)]) == nil return false end global.FICHIERS[i] = d global.DEPLACES.push([s, d]) return true end\nreturn g\n")
ecris(SORTIE + "/modules/display.be", "import global\nvar d = module('display')\nd.started = def () return global.ECRAN_DEMARRE end\nreturn d\n")
ecris(SORTIE + "/modules/modbusFonctions.be", "import global\nvar m = module('modbusFonctions')\nm.SENTINELLE_UINT32 = 0x7FFFFFFF\n"
      "m.ipDe = def (a) global.ID_IP = a return global.IP_ACQ == nil ? nil : [global.IP_ACQ, 'apprise'] end\nreturn m\n")
ecris(SORTIE + "/modules/haspmota.be", "import global\nvar h = module('haspmota')\nh.start = def (f) global.HASP_DEMARRE = f global.creeObjets() end\nh.lvh_page_cur_idx = 1\nh.page_show = def (a, an, d) global.PAGE_SHOW = [a, an, d] end\nh.lvh_pages = global.PAGES_HASP\n" +
      "h.parse = def (l) global.HASP_LIGNES.push(l) end\nreturn h\n")      # parse : lignes passees une a une (les objets viennent de start)
ecris(SORTIE + "/modules/lv.be", "import global\nvar l = module('lv')\nl.CHART_AXIS_PRIMARY_Y = 1\nl.CHART_AXIS_SECONDARY_Y = 2\nl.CHART_POINT_NONE = 0x7FFFFFFF\n" +
      "l.PART_INDICATOR = 0x20000\nl.PART_ITEMS = 0x50000\nl.disp = def () return global.FauxDisp() end\nl.layer_sys = def () return global.SYS end\n" +
      "l.OBJ_FLAG_CLICKABLE = 2\nl.EVENT_GESTURE = 16\nl.DIR_LEFT = 1\nl.DIR_RIGHT = 2\nl.DIR_TOP = 4\nl.indev_active = def () return global.INDEV end\n" +
      "l.get_hor_res = def () return 1024 end\nl.get_ver_res = def () return 600 end\nl.obj = def (p) return global.FauxVoile(p) end\nreturn l\n")
sys.path().push(SORTIE + "/modules")

global.JOURNAL = []
global.SAUVES = 0
global.MEMO_SUIT = []                   # heures passees a memoRegles.suit
global.ABONNES = []                     # topics passes a mqtt.subscribe
global.LOG_LEVEL_ERREUR = 1
global.LOG_LEVEL_INFO = 2
global.LOG_LEVEL_DEBUG = 3
global.LOG_LEVEL_DEBUG_PLUS = 4
global.boolMute = true
var fauxLog = module("logFonctions")
fauxLog.log = def (m, n, c) global.JOURNAL.push([m, n]) end
fauxLog.actif = def (n, c) return true end
global.logFonctions = fauxLog

global.T = 1000000                       # tasmota.rtc()["local"] : secondes ; millis = T * 1000
global.REPONSE = nil
global.DRIVERS = []
global.COMMANDES = {}
global.TIMERS = {}                       # tasmota.set_timer : identifiant -> [delai ms, fonction]
global.REGLES = []                       # [declencheur, fonction, id] de tasmota.add_rule
global.I2C = []                          # ecritures sur l'expandeur : [adresse, registre, valeur]
global.EXPANDEUR = true                  # false : wire_scan(0x24) rend nil
global.ACK = true                        # false : write rend false (pas d'ACK)
global.INACTIF = 0                       # ms sans toucher l'ecran (lv.disp().get_inactive_time())
global.FICHIERS = []                     # fichiers presents sur le FS (path.exists)
global.DOSSIERS = []                     # dossiers presents (path.mkdir) ; "/sd" = carte SD montee
global.DEPLACES = []                     # [source, destination] de gestionFileFolder.deplaceFichier
# Trames collees : le CH32 du 7B perd une trame qui suit la precedente de trop pres (essai du 2026-11-29). Une ecriture
# doit suivre un tasmota.delay >= 10 ms ; la sonde de wire_scan compte comme une trame.
global.COLLEES = 0                       # ecritures sans pause >= 10 ms juste avant
global.PAUSE_OK = false
class FauxBus
    def write(a, r, v, n)
        if !global.PAUSE_OK    global.COLLEES += 1    end
        global.PAUSE_OK = false
        global.I2C.push([a, r, v])
        return global.ACK
    end
end
var fauxTasmota = module("tasmota")
fauxTasmota.rtc = def () return {"local": global.T} end
fauxTasmota.millis = def () return global.T * 1000 end
fauxTasmota.resp_cmnd = def (r) global.REPONSE = r end
fauxTasmota.add_driver = def (d) global.DRIVERS.push(d) end
fauxTasmota.add_cmd = def (n, f) global.COMMANDES[n] = f end
fauxTasmota.add_rule = def (p, f, id) global.REGLES.push([p, f, id]) end
fauxTasmota.defer = def (f) f() end
# comme tasmota_class.be::set_timer, un second appel du meme identifiant EMPILE un timer (cle id, id+"+", ...) ; remove_timer les retire tous
fauxTasmota.set_timer = def (ms, f, id) var k = id  while global.TIMERS.contains(k)  k = str(k) + "+"  end  global.TIMERS[k] = [ms, f] end
fauxTasmota.remove_timer = def (id) var k = id  while global.TIMERS.contains(k)  global.TIMERS.remove(k)  k = str(k) + "+"  end end
fauxTasmota.wire_scan = def (a) global.PAUSE_OK = false return (a == 0x24 && global.EXPANDEUR) ? FauxBus() : nil end
fauxTasmota.delay = def (ms) global.PAUSE_OK = ms >= 10    global.NOURRIS.push(size(global.HASP_LIGNES)) end    # NOURRIS : chien de garde nourri (__wrap_delay)
fauxTasmota.yield = def () global.YIELDS.push(size(global.HASP_LIGNES)) end    # lignes deja passees a parse a chaque yield
global.IP_LAN = "192.168.0.51"            # diversFonctions.ipLAN() : "" tant que le Wi-Fi n'est pas monte
global.STATUS5 = {"StatusNET": {"Hostname": "ECRAN-DEBITS-PAC"}}
global.COMMANDES_LUES = []                # commandes passees a tasmota.cmd
global.MUTES = []                         # second argument de tasmota.cmd (boolMute)
fauxTasmota.cmd = def (c, m) global.COMMANDES_LUES.push(c) global.MUTES.push(m) return global.STATUS5 end
global.WEB = []
fauxTasmota.web_send = def (s) global.WEB.push(s) end
global.tasmota = fauxTasmota
# webclient (relais de la simulation vers l'acquisition) : URL demandees dans global.URLS, code HTTP rendu = global.CODE_HTTP
class FauxWebclient
    def set_timeouts(a, b)    global.DELAIS = [a, b]    end
    def begin(u)    global.URLS.push(u)    end
    def GET()    if (global.CODE_HTTP == "leve")    raise "io_error", "connexion refusee"    end    return global.CODE_HTTP    end
    def close()    global.FERMES += 1    end
end
global.webclient = FauxWebclient
global.FERMES = 0
global.URLS = []
global.CODE_HTTP = 200
global.IP_ACQ = "192.168.4.2"
global.ARGS = {}
global.HEADERS = {"Referer": "http://192.168.0.51/", "Host": "192.168.0.51"}   # page de la carte (dbSimu, dbEq, dbReg)
class FauxDisp    def get_inactive_time()    return global.INACTIF    end    end
global.FauxDisp = FauxDisp
global.VOILES = []
class FauxVoile
    var parent, efface, clic, _p
    def init(p)    self.parent = p    self.efface = false    self._p = self    global.VOILES.push(self)    end
    def set_style_radius(v, s) end
    def set_style_border_width(v, s) end
    def set_style_bg_opa(v, s) end
    def set_pos(x, y) end
    def set_width(w) end
    def set_height(h) end
    def set_clickable(c)    self.clic = c    end
    def has_flag(f)    return f == 2 && self.clic == true    end
    def del()    self.efface = true    end
end
global.FauxVoile = FauxVoile
# lv.layer_sys : ses enfants sont les voiles non effaces poses sur elle ; _p d'un objet = l'objet lui-meme
class FauxSys
    def enfants()    var r = []    for v: global.VOILES    if (!v.efface && v.parent == self)    r.push(v)    end    end    return r    end
    def get_child_count()    return size(self.enfants())    end
    def get_child(k)    return self.enfants()[k]    end
end
global.SYS = FauxSys()
# Pages HASPmota (haspmota.lvh_pages, map id -> page) : l'ecran de chacune note ses callbacks ; indev du geste
class FauxScr    var cbs    def init()    self.cbs = []    end    def add_event_cb(f, code, ud)    self.cbs.push([f, code])    end    end
class FauxPage    var n, _lv_scr    def init(n)    self.n = n    self._lv_scr = FauxScr()    end    def id()    return self.n    end    end
global.PAGES_HASP = {}
for n: [0, 1, 2, 7, 8]    global.PAGES_HASP[n] = FauxPage(n)    end
class FauxIndev    var dir, attend    def get_gesture_dir()    return self.dir    end    def wait_release()    self.attend = true    end    end
global.INDEV = FauxIndev()
def voileActif()
    var n = 0
    for v: global.VOILES    if (!v.efface && v.clic && v.parent == global.SYS)    n += 1    end    end
    return n
end
# Objets HASPmota (pages.jsonl) : attributs gardes dans une map, comme les membres virtuels de lvh_obj
global.ECRITURES = 0                     # ecritures d'attributs sur les objets de l'ecran
class ObjetEcran
    var attr
    def init(j)    self.attr = j    end
    def setmember(k, v)    self.attr[k] = v    global.ECRITURES += 1    end
    def member(k)    return self.attr.find(k)    end
end
class FauxChart    # objet LVGL du chart : series ajoutees, points pousses, axe
    var series, points, axe, tailles, caches, axes
    def init()    self.series = []    self.points = []    self.tailles = []    self.caches = []    self.axes = {}    end
    def add_series(c, axe)    self.series.push([c, axe])    self.points.push([])    self.caches.push(false)    return size(self.series) - 1    end
    def set_next_value(s, v)    self.points[s].push(v)    end
    def set_axis_range(a, mini, maxi)    self.axe = [a, mini, maxi]    self.axes[a] = [mini, maxi]    end
    def hide_series(s, h)    self.caches[s] = h    end
    def set_style_size(w, h, sel)    self.tailles.push(sel)    end
    def set_style_line_width(w, sel) end
end
class ObjetChart : ObjetEcran
    var _lv_obj
    def init(j)    super(self).init(j)    self._lv_obj = FauxChart()    end
    def parse_color(c)    return c    end
end
global.ECRAN_DEMARRE = false
global.HASP_DEMARRE = nil
global.HASP_LIGNES = []                  # lignes passees a haspmota.parse
global.YIELDS = []                       # nombre de lignes deja analysees a chaque tasmota.yield
global.NOURRIS = []                      # idem a chaque tasmota.delay
global.OBJETS = []
def creeObjets()
    for n: global.OBJETS    global.(n) = nil    end
    global.OBJETS = []
    for l: string.split(lis(CARTE + "pages.jsonl"), "\n")
        if (size(l) == 0)    continue    end
        var j = json.load(l)
        if (j.find("id") == nil || j["id"] == 0)    continue    end
        var nom = "p" + str(j["page"]) + "b" + str(j["id"])
        global.(nom) = j["obj"] == "chart" ? ObjetChart(j) : ObjetEcran(j)
        global.OBJETS.push(nom)
    end
end
global.creeObjets = creeObjets
class Driver end
global.Driver = Driver

# ---- Verifications --------------------------------------------------------------------------------------------
var ok = true
def verifie(nom, cond)
    print((cond ? "  OK    " : "  ECHEC ") + nom)
    if (!cond)    ok = false    end
end
def erreurs()
    var n = 0
    for l: global.JOURNAL    if (l[1] == global.LOG_LEVEL_ERREUR)    n += 1    end    end
    return n
end
def infos()
    var n = 0
    for l: global.JOURNAL    if (l[1] == global.LOG_LEVEL_INFO)    n += 1    end    end
    return n
end
def retablies()
    var n = 0
    for l: global.JOURNAL    if (l[1] == global.LOG_LEVEL_DEBUG && string.find(l[0], "ECRAN: retabli") == 0)    n += 1    end    end
    return n
end
def fenetreInconnue()
    var n = 0
    for l: global.JOURNAL    if (l[1] == global.LOG_LEVEL_DEBUG && string.find(l[0], "ECRAN_DEBITS: fenetre ?") == 0)    n += 1    end    end
    return n
end

# Vrai persist de la carte : bloc modules.ecranDebits (7 entrees analogiques virtuelles) et bloc ModBus du maitre
var persist = json.load(lis(CARTE + "_persist.json"))
global.modules = {"ecranDebits": persist["modules"]["ecranDebits"]}
global.drivers = {"ModBus": persist["drivers"]["ModBus"]}
def ana(i)    return global.modules["ecranDebits"]["environnement"]["analogiques"]["analogique" + str(i)]    end
# Pose la valeur d'une entree comme le fait modBus_TasmotaSlaveModBus : value, etatConstate, constateA (age en s)
def pose(i, valeur, age, etat)
    var e = ana(i)
    e["value"] = valeur
    e["etatConstate"] = etat == nil ? "valide" : etat
    e["constateA"] = global.T - age
end
def poseTout(v, etats, age)
    for i: 1 .. 6    pose(i, v[i - 1], age)    end
    pose(7, etats, age)
end
def efface()
    for i: 1 .. 7    var e = ana(i)    e.remove("etatConstate")    e.remove("constateA")    e["value"] = 0    end
end
def texte(n)    return global.(n).text    end

print("--- persist de la carte")
var VIRT = "ModBus_TasmotaSlaveModBus1"
var aligne = persist["modules"]["ecranDebits"]["environnement"]["analogiques"]["activation"] == "ON"
for i: 1 .. 7
    var e = ana(i)
    aligne = aligne && e["activation"] == "ON" && e["type"] == 4704 && e["id"] == i && e["idModBus"] == i && e["virtuel"] == VIRT && e["pin"] == -1
end
verifie("analogique1-7 actives, type 4704, id et idModBus 1 a 7, virtuel de l'esclave 1", aligne)
var ed = persist["modules"]["ecranDebits"]
verifie("reglages de l'ecran au persist : fenetre 10, veille 5, extinction 30, luminosite 100 (demande du 2026-11-29), pwmInverse ON", ed["fenetre"] == 10 && ed["veille"] == 5
        && ed["extinction"] == 30 && ed["luminosite"] == 100 && ed["pwmInverse"] == "ON")
var mb = persist["drivers"]["ModBus"]
verifie("maitre : id 0, RS485 du Waveshare 7B (RX 16, TX 15), 19200 8N1, periodeReleve 10, Serial et UDP", mb["id"] == 0 && mb["debit"] == 19200 && mb["mode"] == "8N1"
        && mb["environnement"]["pinsModBus"]["RX"]["pin"] == 16 && mb["environnement"]["pinsModBus"]["TX"]["pin"] == 15
        && mb["periodeReleve"] == 10 && mb["typeComm"]["Serial"] == "ON" && mb["typeComm"]["UDP"] == "ON")
var esc = mb["environnement"]["TasmotaSlaveModBus"]["TasmotaSlaveModBus1"]
verifie("esclave 1 : actif, id 1, lectureGroupee ON", esc["activation"] == "ON" && esc["id"] == 1 && esc["lectureGroupee"] == "ON")
var re = persist["serveur"]["rangeExtender"]
verifie("Range Extender maitre id 0, point d'acces ECRAN-DEBITS-PAC-GATEWAY, NAPT", re["activation"] == "ON" && re["id"] == 0
        && re["AP"]["SSID"] == "ECRAN-DEBITS-PAC-GATEWAY" && re["AP"]["routeNAPT"] == "ON")
# Waveshare ESP32-S3-Touch-LCD-7B : la dalle RGB prend presque tout (broches dans display.ini, pas dans le template) ;
# restent a la carte GPIO6, l'I2C 8/9 (tactile GT911, expandeur 0x24) et le RS485 16/15
var i2c = persist["drivers"]["I2C"]
verifie("I2C du 7B actif : SDA 8, SCL 9", i2c["activation"] == "ON"
        && i2c["environnement"]["pinsI2Cs"]["pinsI2C1"]["pin"] == 8 && i2c["environnement"]["pinsI2Cs"]["pinsI2C1"]["type"] == 640
        && i2c["environnement"]["pinsI2Cs"]["pinsI2C2"]["pin"] == 9 && i2c["environnement"]["pinsI2Cs"]["pinsI2C2"]["type"] == 608)
var LIBRES_7B = [6, 8, 9, 15, 16]
var horsCarte = []
def brochesActives(o, chemin, actif)
    if !isinstance(o, map)    return    end
    var a = actif && o.find("activation", "ON") != "OFF"
    var p = o.find("pin")
    # Option A (type 6208) : drapeau du gabarit seul, la broche reste a la dalle (support_tasmota.ino::GpioInit)
    if a && type(p) == "int" && p >= 0 && LIBRES_7B.find(p) == nil && o.find("type") != 6208    horsCarte.push(chemin + "=" + str(p))    end
    for k: o.keys()    brochesActives(o[k], chemin + "." + k, a)    end
end
brochesActives(persist["drivers"], "drivers", true)
brochesActives(persist["modules"], "modules", true)
verifie("aucune broche active hors de GPIO 6, 8, 9, 15, 16 (les autres sont a la dalle du 7B) : " + str(horsCarte), size(horsCarte) == 0)
var optA = persist["drivers"]["ecran"]["environnement"]["pinsEcrans"].find("pinsEcran3", {})
verifie("Option A3 au gabarit (type 6208, id 3, active) : sans elle uDisplay ne lit pas display.ini (xdsp_17_universal.ino::Init_uDisplay)", optA.find("activation") == "ON" && optA.find("type") == 6208 && optA.find("id") == 3 && optA.find("pin", -1) >= 0)
verifie("ecran actif (ST7262 1024x600 par display.ini)", persist["drivers"]["ecran"]["activation"] == "ON")

print("--- pages.jsonl (1024 x 600)")
var lignes = []
for l: string.split(lis(CARTE + "pages.jsonl"), "\n")    if (size(l) > 0)    lignes.push(json.load(l))    end    end
var dehors = []
var vus = {}
var doublons = []
var actions = []
var reglagesP0 = []
for j: lignes
    if (j == nil)    dehors.push("ligne illisible")    continue    end
    if (j.find("x") != nil && (j["x"] < 0 || j["y"] < 0 || j["x"] + j["w"] > 1024 || j["y"] + j["h"] > 600))    dehors.push(str(j["page"]) + "/" + str(j["id"]))    end
    if (j.find("id") != nil)
        var k = str(j["page"]) + "/" + str(j["id"])
        if (vus.contains(k))    doublons.push(k)    end
        vus[k] = true
    end
    if (j.find("action") != nil)    actions.push(j["action"])    end
    if (j["page"] == 0 && (j.contains("dimming_time") || j.contains("antiburn") || j.find("id") == 0))    reglagesP0.push(j)    end
end
verifie("chaque ligne lisible et chaque objet dans la dalle 1024 x 600 : " + str(dehors), size(dehors) == 0)
verifie("aucun objet en double : " + str(doublons), size(doublons) == 0)
verifie("tuiles du menu : Debits, T° eau PAC (p8, entre Debits et Courbes, demande du 2026-12-08), Courbes, Reglages, Equilibrage, Systeme, QR code, puis Radiateurs (p7) et Retour au memo (p4)",
        actions == ["p1", "p8", "p2", "p3", "p4", "p5", "p6", "p7", "p4"])
verifie("page 0 sans dimming_time ni antiburn ni fond (HASPmota ne gere pas la veille, layer_top transparent)", size(reglagesP0) == 0)
var barres = []
var sansContour = []
for j: lignes
    if (j == nil || j.find("page") != 1 || j.find("obj") != "bar")    continue    end
    barres.push(j["id"])
    if (j.find("bg_opa") != 255 || j.find("border_width") != 2 || j.find("pad_all") != 3)    sansContour.push(j["id"])    end
end
verifie("barres de la page 1 (6 debits + pression) : piste opaque (le theme la laisse a 20 %), contour 2 px, remplissage en retrait de 3 px : "
        + str(sansContour), size(barres) == 7 && size(sansContour) == 0)

import ecranFonctions
import ecranDebitsFonctions
var ecf = ecranFonctions
var edf = ecranDebitsFonctions
# Liste resumee de l'aide lue a CHAQUE ReglageEcranDebits avec argument : elle ne doit pas dependre de ecranDebitsAide.be (envoi
# de ecranDebitsFonctions.be seul par la page Build) ; un import rate n'est pas mis en cache, le vrai fichier est relu ensuite
ecris(SORTIE + "/modules/ecranDebitsAide.be", "raise 'import_error', 'ecranDebitsAide.be absent'\n")
var aideSans = nil
try    aideSans = edf.aideReglageEcranDebits(nil)    except .. as eA, mA    aideSans = mA    end
ecris(SORTIE + "/modules/ecranDebitsAide.be", lis(argument(11, CARTE + "ecranDebitsAide.be")))
verifie("aide resumee sans ecranDebitsAide.be : 8 sous-commandes (fenetre ... equilibrage), [cle, syntaxe, resume]",
        isinstance(aideSans, list) && size(aideSans) == 8 && aideSans[0][0] == "fenetre" && aideSans[7][0] == "equilibrage" && size(aideSans[1]) == 3)
verifie("bloc du persist non pose : reglages par defaut", ecf.reglage("veille") == 5 && edf.reglage("fenetre") == 10)
ecf.bloc = "ecranDebits"    # pose par controleEcranDebits.init
print("--- lecture des entrees")
verifie("reglages par defaut du persist : fenetre 10 s, veille 5 min", edf.reglage("fenetre") == 10 && edf.reglage("veille") == 5)
poseTout([12345, 100, 5000, 0, 7, 999999], 4096, 0)
var d = edf.debits(global.T)
verifie("12 345 centiemes = 123,45 L/min, 100 = 1 L/min, 7 = 0,07", d[0] > 123.449 && d[0] < 123.451 && d[1] == 1.0 && d[3] == 0.0 && d[4] > 0.069 && d[4] < 0.071)
pose(1, 12345, 0, "defaillant")
verifie("etatConstate defaillant : inconnu (nil)", edf.debits(global.T)[0] == nil)
pose(1, 12345, 0, "inconnu")
verifie("etatConstate inconnu (chien de garde du maitre) : inconnu", edf.debits(global.T)[0] == nil)
pose(1, 12345, 20)
verifie("mesure vieille de 2 fenetres pile (20 s) : encore valide", edf.debits(global.T)[0] != nil)
pose(1, 12345, 21)
verifie("mesure vieille de plus de 2 fenetres (21 s) : inconnu", edf.debits(global.T)[0] == nil)
global.modules["ecranDebits"]["fenetre"] = 30
verifie("fenetre 30 s : 21 s de vieillesse reste valide", edf.debits(global.T)[0] != nil)
global.modules["ecranDebits"]["fenetre"] = 10
pose(1, 12345, -60)
verifie("releve date apres maintenant (persist.save d'avant le redemarrage, heure NTP pas encore la) : inconnu", edf.debits(global.T)[0] == nil)
pose(1, 0x7FFFFFFF, 0)
verifie("sentinelle 0x7FFFFFFF : inconnu, jamais 21 474 836 L/min", edf.debits(global.T)[0] == nil)
efface()
verifie("entrees jamais mises a jour (demarrage) : toutes inconnues", edf.debits(global.T) == [nil, nil, nil, nil, nil, nil])
global.modules["ecranDebits"]["fenetre"] = "dix"
global.modules["ecranDebits"]["luminosite"] = 101
verifie("reglage illisible ou hors bornes au persist : defaut (fenetre 10, luminosite 80)", edf.reglage("fenetre") == 10 && edf.reglage("luminosite") == 80)
global.modules["ecranDebits"]["fenetre"] = 10
global.modules["ecranDebits"]["luminosite"] = 80

print("--- mot d'etats")
poseTout([100, 100, 100, 100, 100, 100], 4096 + (1 << 1) + (1 << 8), 0)
var w = edf.etats(global.T)
verifie("bit 1 = voie 2 muette, bit 8 = voie 3 imprecise, rien d'autre", w["muets"] == [false, true, false, false, false, false]
        && w["imprecis"] == [false, false, true, false, false, false])
pose(7, 4096 + 1, 21)
verifie("mot d'etats perime : non frais, aucun muet", edf.etats(global.T)["frais"] == false && edf.etats(global.T)["muets"] == [false, false, false, false, false, false])

print("--- modele d'ecran")
import courbeDebits
var cbd = courbeDebits
def raz()    cbd.histo = nil    cbd.debut = nil    cbd.points = 0    cbd.dureeVue = nil    edf.courbeMax = 1000    end
efface()
global.JOURNAL = []
edf.modele(global.T)
verifie("demarrage (rien jamais recu) : aucun message « fenetre ? »", fenetreInconnue() == 0 && erreurs() == 0)
raz()
poseTout([12345, 0, 50, 0, 20000, 7], 4096 + (1 << 1) + (1 << 8), 0)
var m = edf.modele(global.T)
var v = m["voies"]
verifie("voie 1 : « 123,45 » + « L/min », normale, part 38 %", v[0]["debit"] == "123,45" && v[0]["unite"] == "L/min" && v[0]["etat"] == "normal" && v[0]["part"] == "38 %")
verifie("barre : la plus forte (voie 5, 200 L/min) a 100, voie 1 a 62", v[4]["barre"] == 100 && v[0]["barre"] == 62)
verifie("voie 2 muette (bit 1) : « muet », sans unite ni barre", v[1]["debit"] == "muet" && v[1]["unite"] == "" && v[1]["barre"] == 0 && v[1]["etat"] == "muet")
verifie("voie 3 imprecise (bit 8)", v[2]["etat"] == "imprecis" && v[2]["debit"] == "0,50")
verifie("voie 4 a 0 : « 0,00 », « arrêt »", v[3]["debit"] == "0,00" && v[3]["part"] == "arrêt" && v[3]["etat"] == "arret")
verifie("nom des departs lu du persist, piece seule sur la dalle", v[0]["nom"] == "Cuisine + WC" && v[5]["nom"] == "Chambre Axel & Gaël")
var e3 = edf.entree(3)
var nom3 = e3["nom"]
e3.remove("nom")
verifie("voie sans nom : « Débit 3 » garde sur la dalle (pas un numero seul)", edf.nomDalle(3) == "Débit 3" && edf.nomVoie(3) == "Débit 3")
e3["nom"] = "Débit "
verifie("nom « Débit » seul : garde tel quel, pas de libelle vide", edf.nomDalle(3) == "Débit ")
e3["nom"] = nom3
verifie("total de 6 voies valides : « Total 324,0 L/min » sans « partiel »", m["total"] == "Total 324,0 L/min")
verifie("releve recu a l'instant : « relevé il y a 0 s », pastille verte", m["age"] == 0 && m["releve"] == "relevé il y a 0 s sur 10 s" && m["liaison"] == "vert")
var lw = edf.lignesWeb(global.T)
verifie("lignesWeb (vue A) : 14 lignes (pression sous le total, 4 reglages, bouton de simulation, bouton de mesure rapide en dernier), 123,45 en voie 1, voie 2 muette, voie 3 imprecise, releve il y a 0 s sur 10 s",
        size(lw) == 14 && string.find(lw[12], "dbSimu=rampe") >= 0 && string.find(lw[13], "dbEq=on") >= 0 && string.find(lw[0], ">123,45<") >= 0 && string.find(lw[1], "capteur muet ?") >= 0
        && string.find(lw[2], "imprécis") >= 0 && string.find(lw[6], "relevé il y a 0 s sur 10 s") >= 0)
verifie("lignesWeb : nom complet du persist (« Débit » garde sur la page web)", string.find(lw[0], "Débit Cuisine + WC") >= 0)
verifie("lignesWeb : pression du circuit juste sous le total (A9e), sans mesure", string.find(lw[6], "Total") >= 0
        && string.find(lw[7], "Pression du circuit") >= 0 && string.find(lw[7], "aucune mesure") >= 0
        && string.find(lw[7], "T° eau PAC aller / retour") > string.find(lw[7], "Pression du circuit"))
verifie("reglages en texte : 10 s, 30 min, 5 min, 80 %", m["reglages"]["fenetre"] == "10 s" && m["reglages"]["courbe"] == "30 min" && m["reglages"]["veille"] == "5 min"
        && m["reglages"]["luminosite"] == "80 %" && size(m["reglages"]) == 4)
# Page « QR code » : sous-map `qr` du modele, lue du fichier /json/qrcode.json et de la box, pas a chaque seconde
print("--- page QR code")
import ecranDebitsQr as edq
var QRF = SORTIE + "/qrcode.json"
edq.FICHIER = QRF
def qrRaz(contenu, ip)
    edq.cache = nil
    global.IP_LAN = ip
    global.FICHIERS = contenu == nil ? [] : [QRF]
    if (contenu != nil)    ecris(QRF, contenu)    end
    global.COMMANDES_LUES = []
    global.JOURNAL = []
end
qrRaz(nil, "192.168.0.51")
var q = edf.modele(2000)["qr"]
verifie("QR sans fichier : texte « Aucun réglage », IP de la box, IP inscrite « non réglée », etat inconnu",
    q["texte"] == "Aucun réglage" && q["ip"] == "192.168.0.51" && q["ipInscrite"] == "non réglée" && q["etat"] == "inconnu" && erreurs() == 0)
verifie("QR sans fichier : accord « Pas de réglage QR code », nom d'hote lu de Status 5 (StatusNET)",
    q["accord"] == "Pas de réglage QR code (outil des étiquettes)" && q["hostname"] == "ECRAN-DEBITS-PAC" && global.COMMANDES_LUES == ["Status 5"])
qrRaz('{"texte": "http://192.168.0.51/", "ip_inscrite": "192.168.0.51"}', "192.168.0.51")
q = edq.qr(2000)
verifie("QR IP inscrite = IP reelle : etat vert, « IP conforme à l'étiquette », texte du fichier",
    q["etat"] == "vert" && q["accord"] == "IP conforme à l'étiquette" && q["texte"] == "http://192.168.0.51/" && q["ipInscrite"] == "192.168.0.51")
qrRaz('{"texte": "http://192.168.0.51/", "ip_inscrite": "192.168.0.52"}', "192.168.0.51")
q = edq.qr(2000)
verifie("QR IP inscrite differente : etat imprecis, « IP différente de l'étiquette »", q["etat"] == "imprecis" && q["accord"] == "IP différente de l'étiquette")
qrRaz('{"texte": "http://192.168.0.51/"}', "192.168.0.51")
q = edq.qr(2000)
verifie("QR texte sans IP inscrite : etat inconnu, « IP inconnue ou non inscrite »", q["etat"] == "inconnu" && q["accord"] == "IP inconnue ou non inscrite" && q["ipInscrite"] == "non réglée")
qrRaz('{"texte": "t", "ip_inscrite": "192.168.0.51"}', "")
q = edq.qr(2000)
verifie("QR Wi-Fi pas monte (IP vide) : « inconnue », etat inconnu meme avec une IP inscrite", q["ip"] == "inconnue" && q["etat"] == "inconnu" && q["accord"] == "IP inconnue ou non inscrite")
# Cache : relu apres 60 s tant que l'IP est inconnue, apres 600 s une fois connue
ecris(QRF, '{"texte": "nouveau", "ip_inscrite": "192.168.0.51"}')
verifie("QR IP inconnue : rien de relu a 59 s", edq.qr(2059)["texte"] == "t" && size(global.COMMANDES_LUES) == 1)
verifie("QR IP inconnue : relu a 60 s", edq.qr(2060)["texte"] == "nouveau" && size(global.COMMANDES_LUES) == 2)
qrRaz('{"texte": "ancien", "ip_inscrite": "192.168.0.51"}', "192.168.0.51")
edq.qr(2000)
ecris(QRF, '{"texte": "nouveau", "ip_inscrite": "192.168.0.51"}')
verifie("QR IP connue : rien de relu a 599 s (ni fichier, ni Status 5)", edq.qr(2599)["texte"] == "ancien" && size(global.COMMANDES_LUES) == 1)
verifie("QR IP connue : relu a 600 s", edq.qr(2600)["texte"] == "nouveau" && size(global.COMMANDES_LUES) == 2)
verifie("QR horloge reculee : relu (pas de cache perime)", edq.qr(1000)["texte"] == "nouveau" && size(global.COMMANDES_LUES) == 3)
var gros = ""
for i: 1 .. 900    gros += "xxxxxxxxxx"    end
qrRaz('{"texte": "' + gros + '"}', "192.168.0.51")
q = edq.qr(2000)
verifie("QR fichier trop gros : « Aucun réglage » et une erreur", q["texte"] == "Aucun réglage" && erreurs() == 1)
qrRaz("pas du json", "192.168.0.51")
q = edq.qr(2000)
verifie("QR fichier illisible : « Aucun réglage » et une erreur, sans exception", q["texte"] == "Aucun réglage" && erreurs() == 1)
qrRaz("[1, 2]", "192.168.0.51")
q = edq.qr(2000)
verifie("QR fichier qui n'est pas un objet JSON : « Aucun réglage » et une erreur", q["texte"] == "Aucun réglage" && erreurs() == 1)
qrRaz(nil, "192.168.0.51")
edq.FICHIER = "/json/qrcode.json"
edq.cache = nil
raz()
# Cles du modele rendu (feuilles ; liste de maps : `voies[].k`) : le .py les compare a la section `modele` de ecran.json
def feuilles(x, p, res, lon)
    if isinstance(x, map)
        for k: x.keys()    feuilles(x[k], p == "" ? k : p + "." + k, res, lon)    end
    elif isinstance(x, list) && size(x) > 0 && isinstance(x[0], map)
        lon.push(p + "[]=" + str(size(x)))
        feuilles(x[0], p + "[]", res, lon)
    else
        if isinstance(x, list)    lon.push(p + "=" + str(size(x)))    end
        res.push(p)
    end
end
var cles_modele = []
var longueurs_modele = []
feuilles(m, "", cles_modele, longueurs_modele)
print("MODELE_CLES: " + cles_modele.concat(","))
print("MODELE_LONGUEURS: " + longueurs_modele.concat(","))
pose(6, 7, 99)
m = edf.modele(global.T)
verifie("voie 6 perimee : « -,-- » inconnu, barre vide, pas de part", m["voies"][5]["debit"] == "-,--" && m["voies"][5]["etat"] == "inconnu" && m["voies"][5]["barre"] == 0 && m["voies"][5]["part"] == "")
verifie("une voie inconnue : total des autres marque « partiel »", m["total"] == "Total 323,9 L/min (partiel)" || m["total"] == "Total 324,0 L/min (partiel)")
global.T += 25
m = edf.modele(global.T)
verifie("toutes perimees : « Total inconnu », releve de 25 s en rouge", m["total"] == "Total inconnu" && m["releve"] == "relevé il y a 25 s sur 10 s" && m["liaison"] == "muet")
global.T += 200
verifie("releve de plus de 2 min : en minutes", edf.modele(global.T)["releve"] == "relevé il y a 3 min sur 10 s")
efface()
verifie("aucun releve jamais recu : « aucun relevé », pastille grise", edf.modele(global.T)["releve"] == "aucun relevé" && edf.modele(global.T)["liaison"] == "inconnu")
poseTout([100, 100, 100, 100, 100, 100], 4096, 10)
pose(1, 100, 40)
pose(2, 100, -60)
verifie("age du releve : le plus RECENT des 7 (10 s), un releve date du futur ignore", edf.modele(global.T)["age"] == 10)
global.modules["ecranDebits"]["veille"] = 0
verifie("veille 0 : « jamais »", edf.modele(global.T)["reglages"]["veille"] == "jamais")
global.modules["ecranDebits"]["veille"] = 5

print("--- historique de la courbe")
raz()
poseTout([150, 250, 350, 450, 550, 650], 4096, 0)
m = edf.modele(global.T)
var h = m["historique"]
verifie("premier point tout de suite : 60 valeurs par voie, la derniere = le debit en centiemes, les autres nil",
        size(h) == 6 && size(h[0]) == 60 && h[0][59] == 150 && h[5][59] == 650 && h[0][58] == nil && m["points"] == 1)
global.T += 29
poseTout([160, 250, 350, 450, 550, 650], 4096, 0)
verifie("29 s plus tard : pas de nouveau point", edf.modele(global.T)["points"] == 1 && h[0][59] == 150)
global.T += 1
m = edf.modele(global.T)
verifie("30 s : un 2e point, le plus vieux retire", m["points"] == 2 && h[0][59] == 160 && h[0][58] == 150 && size(h[0]) == 60)
global.T += 30
poseTout([160, 250, 350, 450, 550, 650], 4096, 0)
pose(2, 250, 99)
m = edf.modele(global.T)
verifie("voie inconnue : point nil (trou dans la courbe)", h[1][59] == nil && h[0][59] == 160)
verifie("haut de l'axe : 10 L/min au moins", m["courbeMax"] == 1000)
for k: 1 .. 70
    global.T += 30
    poseTout([1234, 250, 350, 450, 550, 650], 4096, 0)
    m = edf.modele(global.T)
end
verifie("73 points : la liste reste a 60, plus de trace des premiers", size(h[0]) == 60 && h[0][0] == 1234 && m["points"] == 73)
verifie("haut de l'axe : 12,34 L/min arrondi a 14 L/min (multiple de 2)", m["courbeMax"] == 1400)
verifie("duree par defaut : 30 min, etiquettes -30 / -20 / -10 min, reglage « 30 min », historique de ecranFonctions inutilise",
        [m["axe"]["x1"], m["axe"]["x2"], m["axe"]["x3"], m["axe"]["x4"]] == ["-30 min", "-20 min", "-10 min", "maint."] && m["reglages"]["courbe"] == "30 min"
        && ecf.histo == nil)

print("--- historique generique de ecranFonctions (ecran de la cave ; le 7B a le sien, courbeDebits)")
ecf.histo = nil    ecf.histoA = nil    ecf.points = 0
verifie("premier point tout de suite, 60 valeurs par serie", ecf.echantillonne([150, 250]) && ecf.points == 1 && size(ecf.histo[0]) == 60
        && ecf.histo[0][59] == 150 && ecf.histo[0][58] == nil)
global.T += 29
verifie("29 s plus tard : pas de point", !ecf.echantillonne([160, 250]) && ecf.points == 1)
global.T += 1
verifie("30 s : un point, le plus vieux retire, 60 valeurs", ecf.echantillonne([160, 250]) && ecf.points == 2 && ecf.histo[0][59] == 160
        && ecf.histo[0][58] == 150 && size(ecf.histo[0]) == 60)
ecf.histo = nil    ecf.histoA = nil    ecf.points = 0

print("--- courbe des debits : duree reglable, un point = moyenne depuis le precedent (A9f, maquette B)")
var hAvant = h
global.modules["ecranDebits"]["courbe"] = 60
global.T += 1
poseTout([1000, 250, 350, 450, 550, 650], 4096, 0)
m = edf.modele(global.T)
h = m["historique"]
verifie("courbe 60 min : courbe videe (nouvelles listes, 60 points de plus pour tout repousser), premier point tout de suite",
        h != hAvant && m["points"] == 73 + 60 + 1 && size(h[0]) == 60 && h[0][59] == 1000 && h[0][58] == nil && h[0][0] == nil)
verifie("courbe 60 min : etiquettes -1 h / -40 min / -20 min, reglage « 1 h »",
        [m["axe"]["x1"], m["axe"]["x2"], m["axe"]["x3"]] == ["-1 h", "-40 min", "-20 min"] && m["reglages"]["courbe"] == "1 h")
for k: 1 .. 59
    global.T += 1
    poseTout([k < 30 ? 100 : 200, 250, 350, 450, 550, 650], 4096, 0)
    m = edf.modele(global.T)
end
verifie("59 s apres le point : pas encore de point (pas de 60 s)", m["points"] == 134 && h[0][59] == 1000)
global.T += 1
poseTout([200, 250, 350, 450, 550, 650], 4096, 0)
pose(2, 250, 99)
m = edf.modele(global.T)
verifie("60 s : un point = moyenne des 60 lectures (29 a 1,00 et 31 a 2,00 L/min -> 152), arrondie", m["points"] == 135 && h[0][59] == 152 && h[0][58] == 1000)
verifie("voie inconnue a la derniere seconde seulement : moyenne des 59 lectures connues", h[1][59] == 250)
for k: 1 .. 60
    global.T += 1
    poseTout([300, 250, 350, 450, 550, 650], 4096, 0)
    pose(3, 350, 99)
    m = edf.modele(global.T)
end
verifie("voie inconnue sur tout le pas : point nil (trou)", m["points"] == 136 && h[2][59] == nil && h[0][59] == 300)
global.modules["ecranDebits"]["courbe"] = 45
global.T += 1
m = edf.modele(global.T)
verifie("duree hors liste (45) dans le persist : 30 min par defaut, courbe videe", m["axe"]["x1"] == "-30 min" && m["reglages"]["courbe"] == "30 min"
        && m["points"] == 136 + 60 + 1 && m["historique"] != h)
var axes = []
for d: [120, 360, 720]
    global.modules["ecranDebits"]["courbe"] = d
    m = edf.modele(global.T)
    axes.push([m["axe"]["x1"], m["axe"]["x2"], m["axe"]["x3"], m["reglages"]["courbe"]])
end
verifie("etiquettes 2 h, 6 h, 12 h : " + str(axes), axes == [["-2 h", "-1 h 20", "-40 min", "2 h"], ["-6 h", "-4 h", "-2 h", "6 h"], ["-12 h", "-8 h", "-4 h", "12 h"]])
global.modules["ecranDebits"]["courbe"] = 720
global.T += 1
m = edf.modele(global.T)
var p720 = m["points"]
global.T += 718
m = edf.modele(global.T)
var p719 = m["points"]
global.T += 1
verifie("12 h : pas de 720 s (rien a 719 s, un point a 720 s)", p719 == p720 && edf.modele(global.T)["points"] == p720 + 1)
global.TIMERS = {}
global.SAUVES = 0
var aj = [edf.ajuste("courbe", 1), global.modules["ecranDebits"]["courbe"], edf.ajuste("courbe", -1), global.modules["ecranDebits"]["courbe"]]
verifie("boutons : + a 12 h refuse (borne), - vers 6 h, persist ecrit en differe : " + str(aj), aj == [false, 720, true, 360] && global.SAUVES == 0
        && global.TIMERS.find("ecranFonctions_sauve") != nil)
global.modules["ecranDebits"]["courbe"] = 45
verifie("duree hors liste (45) editee a la main : affichee 30 min, le bouton + mene a 1 h", edf.courant("courbe") == 30
        && edf.ajuste("courbe", 1) && global.modules["ecranDebits"]["courbe"] == 60)
global.modules["ecranDebits"]["courbe"] = 30
verifie("bouton - a 30 min refuse, + vers 1 h", !edf.ajuste("courbe", -1) && edf.ajuste("courbe", 1) && global.modules["ecranDebits"]["courbe"] == 60)
verifie("fixe : 45 refuse (hors liste, meme dans les bornes), 120 accepte", !edf.fixe("courbe", 45, false) && global.modules["ecranDebits"]["courbe"] == 60
        && edf.fixe("courbe", 120, false) && global.modules["ecranDebits"]["courbe"] == 120)
global.modules["ecranDebits"]["courbe"] = 30
raz()
for k: 1 .. 73                                   # historique d'avant cette section : 73 points a 12,34 L/min
    global.T += 30
    poseTout([1234, 250, 350, 450, 550, 650], 4096, 0)
    m = edf.modele(global.T)
end
verifie("retour a 30 min : 73 points, axe 14 L/min (etat attendu par la suite du banc)", m["points"] == 73 && m["courbeMax"] == 1400)

print("--- ecran HASPmota : demarrage")
import ecranHaspmota
import introspect
# Imports en tete de section : un import tardif dans le corps du banc (ici, juste avant « var regles = [] ») faisait lever
# « 'string' value is not callable » a berry.exe, avec tout module (vu le 2026-12-03, cause non trouvee)
import ecranMenu
import haspmota
var PAGES_CARTE = ecranHaspmota.PAGES                  # chemin sur la carte, verifie ci-dessous
ecranHaspmota.PAGES = CARTE + "pages.jsonl"            # le vrai fichier du depot, lu par open() ; path.exists suit global.FICHIERS
global.JOURNAL = []
verifie("sans pages.jsonl : non demarre, erreur journalisee", !ecranHaspmota.demarre() && global.HASP_DEMARRE == nil && erreurs() == 1)
global.FICHIERS = [ecranHaspmota.PAGES]
verifie("ecran non demarre : erreur journalisee, aucune interface retenue", !edf.demarreEcran(ecranHaspmota) && ecf.interface == nil && global.HASP_DEMARRE == nil && erreurs() == 2)
global.ECRAN_DEMARRE = true
global.REGLES = []
poseTout([12345, 0, 50, 0, 20000, 7], 4096 + (1 << 1) + (1 << 8), 0)
global.HASP_LIGNES = []    global.YIELDS = []    global.NOURRIS = []
# Voiles de veille d'avant un BrRestart (objets LVGL gardes, reference Berry perdue) : retires au demarrage, le voile suivi garde
var orphelins = [global.FauxVoile(global.SYS), global.FauxVoile(global.SYS), global.FauxVoile(global.SYS)]
for v: orphelins    v.clic = true    end
ecf.voile = orphelins[1]
var curseur = global.FauxVoile(global.SYS)    curseur.clic = false     # curseur d'indev : non cliquable, garde
verifie("ecran pret : HASPmota demarre sur l'amorce, pages lues en /json/pages.jsonl (rangement de l'image plate)", edf.demarreEcran(ecranHaspmota)
        && global.HASP_DEMARRE == "/json/pagesAmorce.jsonl" && ecranHaspmota.AMORCE == global.HASP_DEMARRE && PAGES_CARTE == "/json/pages.jsonl" && erreurs() == 2)
var attendues = []
for l: string.split(lis(ecranHaspmota.PAGES), "\n")    l = string.tr(l, "\r", "")    if (size(l) > 0 && l[0] != "#")    attendues.push(l)    end    end
var lues = []
for l: global.HASP_LIGNES    lues.push(string.tr(l, "\r\n", ""))    end
verifie("pages.jsonl ligne a ligne : chaque ligne passe par haspmota.parse, dans l'ordre (" + str(size(attendues)) + " lignes)", size(lues) > 200 && lues == attendues)
var marques = global.YIELDS + [size(lues)]
var ecart = 0
for i: 1 .. size(marques) - 1    if (marques[i] - marques[i - 1] > ecart)    ecart = marques[i] - marques[i - 1]    end    end
verifie("limite Berry de 4 s (USE_BERRY_TIMEOUT) : tasmota.yield avant la 1re ligne puis au plus toutes les 20 (6,8 s mesurees pour 308)",
        size(global.YIELDS) > 0 && global.YIELDS[0] == 0 && ecart <= 20)
verifie("chien de garde de la boucle (USE_ESP32_WDT, 5 s) : tasmota.delay a chaque yield, l'echeance Berry peut etre desarmee dans l'autoexec (essai du 2026-12-02)",
        global.NOURRIS == global.YIELDS)
var ch = global.p2b70._lv_obj
verifie("courbe : 6 series de la maquette puis aller, retour (axe principal) et pression (secondaire, 0 a 200), points sans pastille", size(ch.series) == 9 && ch.series[0] == ["#3FA7FF", 1] && ch.series[5] == ["#F5D04A", 1]
        && ch.series[6] == ["#FF5A5A", 1] && ch.series[7] == ["#3FA7FF", 1] && ch.series[8] == ["#F5D04A", 2] && ch.axes[2] == [0, 200]
        && ch.tailles == [0x20000])
var regles = []
for r: global.REGLES    regles.push(r[0])    end
var ids = true
var nBoutons = 0
var nNav = 0
var nCmd = 0
var menu = []                                    # declencheurs des regles du menu sandwich (ecranMenu.touche)
for r: global.REGLES
    if (r[1] == ecranMenu.touche)    menu.push(r[0])    ids = ids && r[2] == "ecranMenu"    continue    end
    ids = ids && r[2] == "ecranHaspmota"
    if (r[1] == ecranHaspmota.bouton)    nBoutons += 1    elif (r[1] == ecranHaspmota.navigue)    nNav += 1    elif (r[1] == ecranHaspmota.commande)    nCmd += 1    end
end
verifie("8 regles des boutons - / + (dont la courbe p3b72, p3b74), 2 sauts du memo (Radiateurs, Retour), 2 commandes (simulation, mesure rapide : hasp#pNbNN#event), id ecranHaspmota ; celles du menu, id ecranMenu",
        nBoutons == 8 && nNav == 2 && regles.find("hasp#p3b72#event") != nil && regles.find("hasp#p3b74#event") != nil && nCmd == 2 && regles.find("hasp#p3b52#event") != nil && regles.find("hasp#p3b62#event") != nil && regles.find("hasp#p3b22#event") != nil && ids)
# Chaque bouton a commande de la dalle : sa regle, son objet dans pages.jsonl (generee par l'atelier) et une sous-commande documentee
var cmdsOk = size(ecranHaspmota.COMMANDES) == 2
for idE: ecranHaspmota.COMMANDES.keys()
    var cmdE = ecranHaspmota.COMMANDES[idE]
    var sujetE = string.tolower(string.split(cmdE, " ")[1])
    var connuE = false
    for aE: edf.aideReglageEcranDebits(nil)    if (string.tolower(aE[0]) == sujetE)    connuE = true    end    end
    cmdsOk = cmdsOk && string.find(cmdE, "ReglageEcranDebits ") == 0 && connuE && regles.find("hasp#" + idE + "#event") != nil && global.(idE) != nil
end
verifie("COMMANDES de la dalle : p3b52 et p3b62, chacune avec sa regle, son objet de pages.jsonl et une sous-commande documentee par l'aide", cmdsOk)
var manque = []
for a: ["hasp#p0b201#event", "hasp#p0b202#event", "hasp#p0b203#event", "hasp#p0b204#event", "hasp#p0b205#event", "hasp#p0b206#event",
        "hasp#p0b208#event", "hasp#p0b230#event", "hasp#p0b233#event"]
    if (menu.find(a) == nil)    manque.push(a)    end
end
verifie("menu : ecranMenu.demarre appele (regles des 7 tuiles, du voile et du sandwich), plus de NAV dans l'interface " + str(manque),
        size(manque) == 0 && size(menu) == 9 && !introspect.contains(ecranHaspmota, "NAV"))
var tuiles = ecranMenu.etat()["tuiles"]
verifie("menu : actif, tuiles 201 a 206 et 208 relevees (pages p1 a p6 et p8), actions videes (sinon HASPmota anime aussi)", ecranMenu.etat()["actif"]
        && size(tuiles) == 7 && tuiles.find("p0b208") == "p8" && global.p0b208.action == "" && tuiles.find("p0b201") == "p1" && tuiles.find("p0b206") == "p6" && global.p0b201.action == "" && global.p0b206.action == "")
var vuOrph = false
for j: global.JOURNAL    if (string.find(j[0], "2 voile(s) de veille orphelin") >= 0 && j[1] == global.LOG_LEVEL_INFO)    vuOrph = true    end    end
verifie("voiles de veille orphelins d'un BrRestart retires au demarrage, le voile suivi et le curseur (non cliquable) gardes, une ligne info",
        orphelins[0].efface && orphelins[2].efface && !orphelins[1].efface && vuOrph && !curseur.efface)
ecf.voile = nil    global.VOILES = []
var cbsOk = true
for n: global.PAGES_HASP.keys()
    var c = global.PAGES_HASP[n]._lv_scr.cbs
    cbsOk = cbsOk && (n == 0 ? size(c) == 0 : (size(c) == 1 && c[0][0] == ecranHaspmota.glisse && c[0][1] == 16))
end
verifie("geste : callback EVENT_GESTURE sur l'ecran de chaque page, aucun sur la page 0 (layer_top survit a un BrRestart)", cbsOk)
def glisse(page, dir)
    haspmota.lvh_page_cur_idx = page    global.INDEV.dir = dir    global.INDEV.attend = false    global.PAGE_SHOW = nil
    ecranHaspmota.glisse(nil, nil)
    return global.PAGE_SHOW
end
verifie("glisse vers la gauche sur la page 1 : page 2 sans animation, appui du bouton annule (wait_release)", glisse(1, 1) == ["p2", 0, 0] && global.INDEV.attend)
verifie("vers la droite sur la page 1 : derniere page du menu (8), en boucle", glisse(1, 2) == ["p8", 0, 0])
verifie("vers la gauche sur la page 8 : retour a la page 1", glisse(8, 1) == ["p1", 0, 0])
verifie("vers la droite sur la page 8 : page 6 (la 7 n'est pas dans le menu)", glisse(8, 2) == ["p6", 0, 0])
verifie("page 7 (Radiateurs, hors menu) : rien, appui garde", glisse(7, 1) == nil && !global.INDEV.attend)
verifie("geste vertical : rien, appui garde", glisse(1, 4) == nil && !global.INDEV.attend)
ecranMenu.montre(1)
verifie("menu ouvert : pas de glissement", glisse(1, 1) == nil)
ecranMenu.montre(0)
haspmota.lvh_page_cur_idx = 1
global.PAGE_SHOW = nil
ecranHaspmota.navigue("up", "hasp#p0b203#event")
verifie("navigue ne connait que SAUTS : une tuile du menu n'y change pas de page", global.PAGE_SHOW == nil)
ecranHaspmota.navigue("down", "hasp#p4b186#event")
verifie("saut : rien a l'appui (down)", global.PAGE_SHOW == nil)
ecranHaspmota.navigue("up", "hasp#p4b186#event")
verifie("saut Radiateurs : page 7 sans animation (page_show(\"p7\", 0, 0))", global.PAGE_SHOW == ["p7", 0, 0])
global.PAGE_SHOW = nil
ecranMenu.montre(1)
ecranMenu.touche("up", "hasp#p0b203#event")
verifie("tuile Reglages du menu : page 3 sans animation, menu ferme", global.PAGE_SHOW == ["p3", 0, 0] && ecranMenu.etat()["etat"] == 0)
var garde = global.TIMERS.find("ecranMenuVoile")
verifie("tuile du menu : voile garde 400 ms (un second toucher ne tombe pas sur « fenetre - »), puis cache", garde != nil && garde[0] == 400
        && global.p0b230.hidden == false && (garde[1]() == nil) && global.p0b230.hidden == true)
global.TIMERS.remove("ecranMenuVoile")
var manquants = []
for k: ecranHaspmota.BOUTONS.keys()    if (global.(k) == nil || global.(k).text == nil)    manquants.push(k)    end    end
verifie("chaque bouton des regles existe dans pages.jsonl : " + str(manquants), size(manquants) == 0 && global.p3b22.text == "-" && global.p3b24.text == "+")

print("--- ecran HASPmota : affichage")
edf.ecran()
var C = edf.COULEURS
verifie("voie 1 : « 123,45 » + « L/min », couleur normale", texte("p1b13") == "123,45" && texte("p1b14") == "L/min" && global.p1b13.text_color == C["normal"] && texte("p1b15") == "38 %")
verifie("barres : voie 5 a 100, voie 1 a 62, bleu", global.p1b52.val == 100 && global.p1b12.val == 62 && global.p1b12.bg_color10 == "#3FA7FF")
verifie("voie 2 muette : « muet » rouge #FF5A5A, nom rouge, sans unite", texte("p1b23") == "muet" && global.p1b23.text_color == "#FF5A5A" && global.p1b21.text_color == "#FF5A5A" && texte("p1b24") == "")
verifie("voie 3 imprecise : orange #FFA53F (debit, barre, nom)", global.p1b33.text_color == "#FFA53F" && global.p1b32.bg_color10 == "#FFA53F" && global.p1b31.text_color == "#FFA53F")
verifie("voie 4 a l'arret : « 0,00 », « arrêt », nom normal", texte("p1b43") == "0,00" && texte("p1b45") == "arrêt" && global.p1b41.text_color == C["normal"])
verifie("contour des barres a la couleur de l'etat : normal bleu, muet rouge, imprecis orange, arret gris", global.p1b12.border_color == "#3FA7FF"
        && global.p1b22.border_color == "#FF5A5A" && global.p1b32.border_color == "#FFA53F" && global.p1b42.border_color == "#5B6B7C")
verifie("page Courbes : memes valeurs et couleurs", texte("p2b13") == "123,45" && texte("p2b23") == "muet" && global.p2b33.text_color == "#FFA53F" && texte("p2b12") == "Cuisine + WC")
verifie("en-tete : total, releve, pastille verte", texte("p0b4") == "Total 324,0 L/min" && texte("p0b3") == "relevé il y a 0 s sur 10 s" && global.p0b2.bg_color == "#3FD08A")
verifie("menu : tuile « Débits » (page 1) en bleu, symbole et nom fonces ; les autres en gris, texte clair", global.p0b201.bg_color == "#3FA7FF" && global.p0b202.bg_color == "#1F2B38"
        && global.p0b203.bg_color == "#1F2B38" && global.p0b211.text_color == "#06121F" && global.p0b221.text_color == "#06121F" && global.p0b212.text_color == "#E8EDF2")
verifie("page Reglages : 10 s, 30 min, 5 min, 80 %", texte("p3b23") == "10 s" && texte("p3b73") == "30 min" && texte("p3b33") == "5 min" && texte("p3b43") == "80 %")
verifie("courbe : les 60 points de l'historique pousses par serie au 1er affichage, axe 0 a 14 L/min", size(ch.points[0]) == 60 && ch.points[0][59] == 1234 && ch.points[0][0] == 1234
        && size(ch.points[5]) == 60 && ch.axe == [1, 0, 1400] && texte("p2b71") == "14 L/min")
pose(6, 7, 99)
global.T += 1
edf.ecran()
verifie("voie 6 perimee : « -,-- » gris #5B6B7C, barre vide, contour gris", texte("p1b63") == "-,--" && global.p1b63.text_color == "#5B6B7C" && global.p1b62.val == 0
        && global.p1b62.border_color == "#5B6B7C")
verifie("une seconde plus tard, sans nouveau point : rien pousse sur la courbe", size(ch.points[0]) == 60)
verifie("pression du circuit (A9e) : 7e ligne de la page 1 (p1b70 a p1b76), sans mesure « -,-- » gris, barre vide", global.p1b70 != nil
        && global.p1b71 != nil && global.p1b74 != nil && global.p1b76 != nil && texte("p1b73") == "-,--" && global.p1b73.text_color == "#5B6B7C" && global.p1b72.val == 0)
import pressionCircuit
pressionCircuit.recoit('{"node2":{"capteur1":{"value":0.66,"error":0}}}', global.tasmota.millis())
edf.ecran()
verifie("pression recue, 0,66 bar : valeur, barre 37 et « basse » en orange", texte("p1b73") == "0,66" && global.p1b72.val == 37
        && global.p1b72.bg_color10 == "#FFA53F" && texte("p1b75") == "basse" && global.p1b73.text_color == "#FFA53F" && global.p1b72.border_color == "#FFA53F")
global.ECRITURES = 0
edf.ecran()
verifie("rien de change (meme seconde) : aucune ecriture sur l'ecran", global.ECRITURES == 0)
global.T += 1
global.ECRITURES = 0
edf.ecran()
verifie("une seconde de plus : seul le texte du releve est reecrit", global.ECRITURES == 1 && texte("p0b3") == "relevé il y a 2 s sur 10 s")
var manquants0 = []
for n: [230, 231, 232, 233, 234, 235, 236]    if (global.("p0b" + str(n)) == nil)    manquants0.push(n)    end    end
verifie("objets du menu dans pages.jsonl : voile, panneau, trait, sandwich et ses traits " + str(manquants0), size(manquants0) == 0)
# ecranMenu.affiche appele en premier, protege par son try : une exception du menu n'empeche pas d'ecrire l'ecran, une exception de
# l'interface n'empeche pas la fermeture du menu a 6 s
var vraiColore = ecranMenu.colore
ecranMenu.colore = def () raise "erreur_menu", "essai" end
global.ECRITURES = 0
ecranHaspmota.cache = {}
var leveMenu = false
try    edf.ecran()    except ..    leveMenu = true    end
ecranMenu.colore = vraiColore
verifie("menu qui leve : exception gardee par le menu, tout l'ecran reecrit : " + str(global.ECRITURES), !leveMenu && global.ECRITURES > 40)
ecranHaspmota.cache = {}
edf.ecran()
ecranMenu.touche("up", "hasp#p0b233#event")
var vraiEcris = ecranHaspmota.ecris
ecranHaspmota.ecris = def (id, a, v) raise "erreur_ecran", "essai" end
global.INACTIF = 6000
try    edf.ecran()    except ..    end
ecranHaspmota.ecris = vraiEcris
global.INACTIF = 0
verifie("interface qui leve des sa premiere ecriture, menu ouvert depuis 6 s : menu ferme quand meme (affiche en premier)",
        ecranMenu.etat()["etat"] == 0 && global.p0b230.hidden == true)
ecranHaspmota.cache = {}
edf.ecran()
ecranMenu.touche("up", "hasp#p0b233#event")
global.INACTIF = 6000
edf.ecran()
verifie("menu ouvert puis 6 s sans toucher : ferme par l'affichage de l'interface", ecranMenu.etat()["etat"] == 0 && global.p0b230.hidden == true)
global.INACTIF = 0
import haspmota
haspmota.lvh_page_cur_idx = 3
edf.ecran()
verifie("page Reglages affichee : sa tuile passe en bleu, « Débits » en gris", global.p0b203.bg_color == "#3FA7FF" && global.p0b201.bg_color == "#1F2B38")
haspmota.lvh_page_cur_idx = 6
edf.ecran()
verifie("page QR code affichee : sa tuile (6e) passe en bleu, symbole et nom fonces, « Réglages » en gris (signale le 2026-11-29)",
        global.p0b206.bg_color == "#3FA7FF" && global.p0b216.text_color == "#06121F" && global.p0b226.text_color == "#06121F" && global.p0b203.bg_color == "#1F2B38" && global.p0b205.bg_color == "#1F2B38")
haspmota.lvh_page_cur_idx = 5
edf.ecran()
verifie("page Systeme affichee : sa tuile (5e) passe en bleu, « QR code » en gris", global.p0b205.bg_color == "#3FA7FF" && global.p0b206.bg_color == "#1F2B38")
haspmota.lvh_page_cur_idx = 1
global.T += 30
edf.ecran()
verifie("30 s : un seul point de plus par serie", size(ch.points[0]) == 61 && size(ch.points[5]) == 61 && ch.points[5][60] == 0x7FFFFFFF)
global.modules["ecranDebits"]["environnement"]["analogiques"]["analogique3"]["nom"] = "Salon"
edf.ecran()
verifie("nom change au persist : reecrit sur les deux pages", texte("p1b31") == "Salon" && texte("p2b32") == "Salon")
global.modules["ecranDebits"]["environnement"]["analogiques"]["analogique3"]["nom"] = "Débit 3"
poseTout([12345, 0, 50, 0, 20000, 7], 4096, 0)
edf.ecran()
global.HASP_DEMARRE = nil
edf.demarreEcran(ecranHaspmota)
verifie("objets neufs (redemarrage de l'interface) : tout reecrit, courbe reremplie, tuiles du menu relevees de nouveau", texte("p1b13") == "123,45"
        && size(global.p2b70._lv_obj.points[0]) == 60 && size(ecranMenu.etat()["tuiles"]) == 7 && ecranMenu.etat()["actif"])
ch = global.p2b70._lv_obj

import ecranCourbes
import eauPac
import pressionCircuit
print("--- page Courbes : liste « Débits » / « Pressions et T° Eau PAC », cases (A9f, maquette C1) ; page 8")
var regles9 = []
for r: global.REGLES    if ((r[1] == ecranCourbes.choisit || r[1] == ecranCourbes.coche) && regles9.find(r[0]) == nil)    regles9.push(r[0])    end    end
verifie("regles : liste p2b5 et 6 cases p2b11 a p2b61", regles9.find("hasp#p2b5") != nil && regles9.find("hasp#p2b11#event") != nil
        && regles9.find("hasp#p2b61#event") != nil && size(regles9) == 7)
edf.ecran()
verifie("au demarrage : liste « Débits », 6 series visibles, celles de la PAC masquees, cases cochees, axes de la PAC caches",
        ecranCourbes.liste == 0 && ch.caches == [false, false, false, false, false, false, true, true, true] && global.p2b11.text == ecranCourbes.COCHE
        && global.p2b11.bg_color == "#3FA7FF" && global.p2b76.hidden == true && global.p2b84.hidden == true && texte("p2b72") == "-30 min")
ecranCourbes.coche("up", "hasp#p2b31#event")
edf.ecran()
verifie("case 3 decochee : serie 3 masquee, case vide (fond de page), nom et valeur eteints", ch.caches[2] && !ch.caches[1]
        && global.p2b31.bg_color == "#10161E" && global.p2b31.text == "" && global.p2b31.border_color == "#FFA53F" && global.p2b32.text_color == "#5B6B7C")
ecranCourbes.coche("down", "hasp#p2b31#event")
verifie("appui non relache : rien ne change", ch.caches[2])
pressionCircuit.recoit('{"node2":{"capteur1":{"value":0.71,"error":0}},"node1":{"capteur0":{"value":35.3,"error":0},"capteur1":{"value":39.5,"error":0}}}', global.T * 1000)   # millis = T * 1000
ecranCourbes.choisit({"event": "changed", "val": 1, "text": "Pressions et T° Eau PAC"}, "hasp#p2b5")
global.T += 300                         # point de la PAC suivant (5 min), pousse la seconde d'apres
edf.ecran()
global.T += 1
edf.ecran()
verifie("liste PAC : debits masques, aller, retour, pression visibles, axe principal 0 a 60 °C", ecranCourbes.liste == 1
        && ch.caches == [true, true, true, true, true, true, false, false, false] && ch.axes[1] == [0, 600])
verifie("liste PAC : lignes aller, retour, pression (°C, bar), lignes 4 a 6 cachees", texte("p2b12") == "T° eau aller PAC" && texte("p2b13") == "35,3"
        && texte("p2b14") == "°C" && texte("p2b23") == "39,5" && texte("p2b32") == "Pression du circuit" && texte("p2b33") == "0,71" && texte("p2b34") == "bar"
        && global.p2b41.hidden == true && global.p2b64.hidden == true && global.p2b11.hidden == false && global.p2b11.bg_color == "#FF5A5A")
verifie("liste PAC : etiquettes « 60 °C », « -5 h », axe des bar visible", texte("p2b71") == "60 °C" && texte("p2b72") == "-5 h" && global.p2b76.hidden == false
        && texte("p2b76") == "2 bar")
verifie("points de la PAC pousses sur leurs series (dixiemes de °C, centiemes de bar), sans toucher aux debits", size(ch.points[6]) >= 1
        && ch.points[6][-1] == 353 && ch.points[8][-1] == 71 && size(ch.points[6]) == eauPac.points && size(ch.points[0]) > size(ch.points[6]))
ecranCourbes.courbeMax = 9999                    # haut des debits change pendant la liste PAC
edf.ecran()
verifie("liste PAC : un changement du haut des debits ne touche pas l'axe des °C", ch.axes[1] == [0, 600])
ecranCourbes.coche("up", "hasp#p2b31#event")
verifie("liste PAC, case 3 decochee : pression masquee ; la case 3 des debits reste decochee a part", ch.caches[8] && ecranCourbes.cases[0][2] == false
        && ecranCourbes.cases[1] == [true, true, false])
ecranCourbes.coche("up", "hasp#p2b51#event")
verifie("liste PAC : case 5 (ligne cachee) sans effet", ecranCourbes.cases[1] == [true, true, false])
verifie("page 8 : aller « 35,3 », pression « 0,71 » orange, ecart -4,2 °C", texte("p8b13") == "35,3" && texte("p8b33") == "0,71"
        && global.p8b33.text_color == "#FFA53F" && texte("p8b41") == "Écart aller - retour : -4,2 °C")
ecranCourbes.choisit({"event": "down", "val": 0}, "hasp#p2b5")
ecranCourbes.choisit({"event": "changed", "val": 5}, "hasp#p2b5")
verifie("liste : evenement autre que changed, ou rang hors liste, ignores", ecranCourbes.liste == 1)
ecranCourbes.choisit({"event": "changed", "val": 0}, "hasp#p2b5")
edf.ecran()
verifie("retour aux debits : axe principal rendu au haut des debits, case 3 toujours decochee, etiquettes de la PAC cachees",
        ch.axes[1] == [0, ecranCourbes.courbeMax] && ecranCourbes.courbeMax != nil && ch.caches == [false, false, true, false, false, false, true, true, true]
        && global.p2b76.hidden == true && string.find(texte("p2b71"), " L/min") > 0 && texte("p2b72") == "-30 min" && global.p2b41.hidden == false)
ecranCourbes.choisit({"event": "changed", "val": 1}, "hasp#p2b5")
global.HASP_DEMARRE = nil
edf.demarreEcran(ecranHaspmota)
ch = global.p2b70._lv_obj
verifie("redemarrage de l'interface : liste « Débits », toutes les cases recochees (choix du 2026-12-08)", ecranCourbes.liste == 0
        && ecranCourbes.cases == [[true, true, true, true, true, true], [true, true, true]] && ch.caches[2] == false)
edf.ecran()

print("--- boutons - / + de la page Reglages")
global.SAUVES = 0
ecranHaspmota.bouton("up", "hasp#p3b24#event")
verifie("fenetre + : 11 s en RAM tout de suite, persist differe de 3 s, demande a l'acquisition differee de 1,5 s (un timer chacun)",
        edf.reglage("fenetre") == 11 && global.SAUVES == 0 && size(global.TIMERS) == 2 && global.TIMERS.find("ecranFonctions_sauve")[0] == 3000
        && global.TIMERS.find("ecranDebitsFenetre")[0] == 1500)
global.TIMERS["ecranFonctions_sauve"][1]()
global.TIMERS.remove("ecranDebitsFenetre")
verifie("3 s sans nouvel appui : persist.save, le timer est consomme", global.SAUVES == 1 && edf.reglage("fenetre") == 11)
global.TIMERS = {}
ecranHaspmota.bouton("down", "hasp#p3b24#event")
verifie("appui (down) sans relache : rien", edf.reglage("fenetre") == 11)
ecranHaspmota.bouton("up", "hasp#p3b22#event")
ecranHaspmota.bouton("up", "hasp#p3b44#event")
edf.ecran()
verifie("fenetre - puis luminosite + : 10 s, 90 %, ecrits sur la page Reglages", edf.reglage("fenetre") == 10 && edf.reglage("luminosite") == 90
        && texte("p3b23") == "10 s" && texte("p3b43") == "90 %")
global.SAUVES = 0
global.TIMERS = {}      # le bouton fenetre - a laisse aussi sa demande a l'acquisition (A6i)
for k: 1 .. 12    ecranHaspmota.bouton("up", "hasp#p3b42#event")    end
verifie("luminosite - 12 fois : bornee a 10 %, AUCUNE ecriture du persist pendant les appuis, un seul timer", edf.reglage("luminosite") == 10 && global.SAUVES == 0 && size(global.TIMERS) == 1)
global.TIMERS["ecranFonctions_sauve"][1]()
verifie("puis une seule ecriture pour les 12 appuis", global.SAUVES == 1)
global.TIMERS = {}
ecranHaspmota.bouton("up", "hasp#p3b44#event")
ecranHaspmota.bouton("up", "hasp#p3b44#event")
ecranHaspmota.bouton("up", "hasp#p3b34#event")
ecranHaspmota.bouton("up", "hasp#p3b32#event")
for k: 1 .. 10    ecranHaspmota.bouton("up", "hasp#p3b32#event")    end
verifie("veille - jusqu'a 0 (jamais), bornee", edf.reglage("veille") == 0)
global.modules["ecranDebits"]["luminosite"] = 95
ecranHaspmota.bouton("up", "hasp#p3b44#event")
verifie("luminosite 95 + 10 : ramenee a 100", edf.reglage("luminosite") == 100)
global.modules["ecranDebits"]["veille"] = 5
global.modules["ecranDebits"]["luminosite"] = 80

print("--- veille et luminosite (expandeur 0x24 simule)")
global.JOURNAL = []
global.I2C = []
global.COLLEES = 0
ecf.etatVeille = nil
global.INACTIF = 0
ecf.suitVeille()
# Ordre impose par le CH32 de la carte (essai sur la dalle du 2026-11-29) : une ecriture de 0x03 annule le PWM, donc 0x05 en dernier
verifie("demarrage : EXIO2 allume (0x03 = 0xDF), puis luminosite 80 % en PWM inverse (0x05 = 51)", global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 51]] && voileActif() == 0)
global.I2C = []
ecf.suitVeille()
verifie("rien de change : aucune ecriture I2C", size(global.I2C) == 0)
global.INACTIF = 5 * 60000 - 1
ecf.suitVeille()
verifie("4 min 59 sans toucher : toujours allume", size(global.I2C) == 0)
global.INACTIF = 5 * 60000
ecf.suitVeille()
verifie("5 min sans toucher : gradation 10 % (0x05 = 229), voile pose sur layer_sys", global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 229]] && voileActif() == 1)
global.I2C = []
global.INACTIF = 35 * 60000 - 1
ecf.suitVeille()
verifie("34 min 59 : encore a 10 %", size(global.I2C) == 0)
global.INACTIF = 35 * 60000
ecf.suitVeille()
verifie("veille + 30 min : retroeclairage eteint par EXIO2 seul (0x03 = 0xDB), voile garde", global.I2C == [[0x24, 3, 0xDB]] && voileActif() == 1)
global.I2C = []
global.INACTIF = 100
ecf.suitVeille()
verifie("toucher : luminosite reglee rendue, voile retire", global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 51]] && voileActif() == 0)
global.modules["ecranDebits"]["extinction"] = 0
global.INACTIF = 600 * 60000
global.I2C = []
ecf.suitVeille()
verifie("extinction 0 : reste a 10 % meme apres 10 h", global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 229]])
global.modules["ecranDebits"]["extinction"] = 30
global.modules["ecranDebits"]["veille"] = 0
global.I2C = []
ecf.suitVeille()
verifie("veille 0 : jamais assombri, luminosite reglee rendue", global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 51]] && voileActif() == 0)
global.modules["ecranDebits"]["veille"] = 5
global.INACTIF = 0
global.modules["ecranDebits"]["pwmInverse"] = "OFF"
ecf.etatVeille = nil
global.I2C = []
ecf.suitVeille()
verifie("pwmInverse OFF : 80 % -> 0x05 = 204", global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 204]])
global.modules["ecranDebits"].remove("pwmInverse")
verifie("pwmInverse absent du persist : ON (sens de la demo Waveshare)", ecf.pwmInverse())
global.modules["ecranDebits"]["pwmInverse"] = "ON"
global.modules["ecranDebits"]["luminosite"] = 100
ecf.etatVeille = nil
global.I2C = []
ecf.suitVeille()
verifie("100 % en inverse : plein eclairage (0x05 = 0), comme le programme d'usine", global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 0]])
ecf.lumiere(1)
verifie("1 % en inverse : rapport borne a 97 % (0x05 = 247), jamais noir", global.I2C[-1] == [0x24, 5, 247])
global.modules["ecranDebits"]["luminosite"] = 80
global.EXPANDEUR = false
ecf.etatVeille = nil
global.JOURNAL = []
ecf.suitVeille()
ecf.suitVeille()
verifie("expandeur absent : une erreur, pas une a chaque appel", erreurs() == 1)
global.I2C = []
global.T += 9
ecf.suitVeille()
verifie("expandeur absent : pas de nouvel essai avant 10 s", size(global.I2C) == 0 && erreurs() == 1)
global.EXPANDEUR = true
global.T += 1
global.I2C = []
ecf.suitVeille()
verifie("10 s apres : nouvel essai, luminosite appliquee (0x05 = 51), etat memorise, retablissement en debug seulement, pas d'autre erreur",
        global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 51]] && ecf.etatVeille == 100 && erreurs() == 1 && infos() == 0 && retablies() == 1)
global.I2C = []
ecf.suitVeille()
verifie("applique : plus d'ecriture", size(global.I2C) == 0)
global.ACK = false
global.INACTIF = 5 * 60000
ecf.suitVeille()
verifie("pas d'ACK : erreur journalisee", erreurs() == 2 && ecf.etatVeille == 100)
global.I2C = []
global.T += 5
ecf.suitVeille()
ecf.suitVeille()
verifie("sans ACK : pas de nouvel essai avant 10 s (pas une ecriture a chaque tic)", size(global.I2C) == 0)
global.T += 5
ecf.suitVeille()
verifie("toujours sans ACK, 10 s apres : nouvel essai (ecriture tentee), muet (une erreur par panne)",
        size(global.I2C) > 0 && erreurs() == 2 && ecf.etatVeille == 100)
global.ACK = true
global.T += 10
ecf.suitVeille()
verifie("ACK rendu : gradation appliquee, retablissement signale", ecf.etatVeille == 10 && retablies() == 2 && erreurs() == 2)
global.INACTIF = 0
ecf.suitVeille()
var itf = ecf.interface
ecf.interface = nil
global.INACTIF = 50 * 60000
global.I2C = []
ecf.suitVeille()
verifie("sans ecran demarre : pas de veille (inactivite LVGL ignoree)", size(global.I2C) == 0)
ecf.interface = itf
global.INACTIF = 0
verifie("aucune trame collee vers le CH32 sur toute la veille (pause >= 10 ms avant chaque ecriture, sonde comprise)", global.COLLEES == 0)

print("--- ReglageEcranDebits")
global.TIMERS = {}
var r = edf.reglageEcranDebits
global.JOURNAL = []
global.SAUVES = 0
r("ReglageEcranDebits", 0, "fenetre 15", nil)
var rep = json.load(global.REPONSE)["ReglageEcranDebits"]
verifie("fenetre 15 : ecrite au persist, sauvee tout de suite, relayee a l'acquisition sans attendre, reponse avec les 6 reglages", edf.reglage("fenetre") == 15 && global.SAUVES == 1
        && size(global.TIMERS) == 1 && global.TIMERS.find("ecranDebitsFenetre")[0] == 0
        && rep["fenetre"] == 15 && rep["veille"] == 5 && rep["extinction"] == 30 && rep["luminosite"] == 80 && rep["pwmInverse"] == "ON" && rep["courbe"] == 30 && size(rep) == 6)
r("ReglageEcranDebits", 0, "fenetre 1", nil)
r("ReglageEcranDebits", 0, "fenetre 61", nil)
r("ReglageEcranDebits", 0, "fenetre abc", nil)
r("ReglageEcranDebits", 0, "fenetre 2.5", nil)
verifie("fenetre 1, 61, abc, 2.5 : refusees et journalisees, rien change", erreurs() == 4 && edf.reglage("fenetre") == 15 && global.SAUVES == 1)
r("ReglageEcranDebits", 0, "veille 10", nil)
r("ReglageEcranDebits", 0, "extinction 0", nil)
verifie("veille 10, extinction 0 : ecrites au persist", global.modules["ecranDebits"]["veille"] == 10 && global.modules["ecranDebits"]["extinction"] == 0)
r("ReglageEcranDebits", 0, "veille 121", nil)
r("ReglageEcranDebits", 0, "extinction 241", nil)
verifie("veille 121, extinction 241 : refusees", erreurs() == 6 && edf.reglage("veille") == 10)
global.I2C = []
r("ReglageEcranDebits", 0, "LUMINOSITE 50", nil)
ecf.suitVeille()
verifie("luminosite 50 : sauvee et appliquee au prochain passage (0x05 = 127)", edf.reglage("luminosite") == 50 && global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 127]])
r("ReglageEcranDebits", 0, "luminosite 9", nil)
r("ReglageEcranDebits", 0, "luminosite 101", nil)
verifie("luminosite 9 et 101 : refusees", erreurs() == 8 && edf.reglage("luminosite") == 50)
global.I2C = []
r("ReglageEcranDebits", 0, "pwmInverse off", nil)
ecf.suitVeille()
verifie("pwmInverse off : sauve OFF, reapplique (0x05 = 127)", global.modules["ecranDebits"]["pwmInverse"] == "OFF" && size(global.I2C) == 2)
r("ReglageEcranDebits", 0, "pwmInverse peut-etre", nil)
verifie("pwmInverse inconnu : refuse", erreurs() == 9 && global.modules["ecranDebits"]["pwmInverse"] == "OFF")
global.modules["ecranDebits"]["pwmInverse"] = "ON"
global.modules["ecranDebits"]["luminosite"] = 80
global.modules["ecranDebits"]["extinction"] = 30
global.modules["ecranDebits"]["veille"] = 5
var aide = edf.aideReglageEcranDebits
var cles = []
for a: aide(nil)    cles.push(a[0])    end
verifie("aide : fenetre, courbe, veille, extinction, luminosite, pwmInverse, simulation, equilibrage, detail de chacune", cles == ["fenetre", "courbe", "veille", "extinction", "luminosite", "pwmInverse", "simulation", "equilibrage"]
        && aide("courbe") != nil && string.find(aide("COURBE")[-1], "ReglageEcranDebits courbe 120") >= 0
        && aide("simulation") != nil && aide("equilibrage") != nil && size(aide("EQUILIBRAGE")) >= 3 && string.find(aide("EQUILIBRAGE")[-1], "ReglageEcranDebits equilibrage") >= 0 && aide("FENETRE") != nil && aide("veille") != nil && aide("extinction") != nil && aide("luminosite") != nil && aide("pwminverse") != nil && aide("autre") == nil)

print("--- simulation (plan debits-pac-deux-cartes A2b) : bit 13, bandeau, bouton, relais vers l'acquisition")
global.modules["ecranDebits"]["fenetre"] = 10
poseTout([100, 200, 300, 400, 500, 600], 4096, 0)
var sm = edf.modele(global.T)["simulation"]
verifie("hors simulation : bandeau transparent et vide, bouton « Simuler les débits »", !edf.etats(global.T)["simulation"]
        && sm["opa"] == 0 && sm["icone"] == "" && sm["texte"] == "" && sm["bouton"] == "Simuler les débits")
verifie("hors simulation : bandeau au repos partage (pas une map neuve par rafraichissement)", edf.modele(global.T)["simulation"] == edf.modele(global.T)["simulation"])
verifie("hors simulation : page sans bandeau, bouton vers dbSimu=rampe (avant celui de la mesure rapide)", string.find(edf.lignesWeb(global.T)[0], "SIMULATION") < 0
        && string.find(edf.lignesWeb(global.T)[-2], "dbSimu=rampe") >= 0)
poseTout([100, 200, 300, 400, 500, 600], 4096 + 8192, 0)
sm = edf.modele(global.T)["simulation"]
verifie("bit 13 frais : bandeau opaque, eprouvette U+E668, « SIMULATION · relevé il y a 0 s », bouton « Arrêter la simulation »", edf.etats(global.T)["simulation"]
        && sm["opa"] == 255 && sm["icone"] == "\xee\x99\xa8" && sm["texte"] == "SIMULATION · relevé il y a 0 s sur 10 s" && sm["bouton"] == "Arrêter la simulation")
verifie("bit 13 : page avec bandeau en tete et bouton vers dbSimu=off (avant celui de la mesure rapide)", string.find(edf.lignesWeb(global.T)[0], "SIMULATION") >= 0
        && string.find(edf.lignesWeb(global.T)[-2], "dbSimu=off") >= 0)
var lws = edf.lignesWeb(global.T)
verifie("bit 13 : bandeau, 6 voies, Total, puis la pression du circuit (A9e)", string.find(lws[7], "Total") >= 0 && string.find(lws[8], "Pression du circuit") >= 0)
edf.ecran()
verifie("dalle (HASPmota) : fond orange opaque, icone, texte, bouton orange « Arrêter la simulation »", global.p0b6.bg_opa == 255 && texte("p0b7") == "\xee\x99\xa8"
        && texte("p0b8") == "SIMULATION · relevé il y a 0 s sur 10 s" && texte("p3b52") == "Arrêter la simulation" && global.p3b52.bg_color == "#FFA53F" && global.p3b52.text_color == "#10161E")
pose(7, 4096 + 8192, 21)
verifie("mot d'etats perime : plus de bandeau (rien ne dit que la simulation dure)", !edf.etats(global.T)["simulation"] && edf.modele(global.T)["simulation"]["opa"] == 0)
global.COMMANDES_LUES = []
global.MUTES = []
ecranHaspmota.commande("down", "hasp#p3b52#event")
ecranHaspmota.commande("up", "hasp#p3b52#event")
verifie("bouton p3b52 relache : ReglageEcranDebits simulation, une fois", global.COMMANDES_LUES == ["ReglageEcranDebits simulation"])
verifie("bouton p3b52 : commande passee avec boolMute (pas d'echo de la commande en console)", global.MUTES == [true])
global.TIMERS = {}
global.URLS = []
global.JOURNAL = []
poseTout([100, 200, 300, 400, 500, 600], 4096 + 8192, 0)
r("ReglageEcranDebits", 0, "simulation", nil)
verifie("sans cible, simulation en cours : envoi differe par un timer (jamais dans le toucher ni dans la page)", size(global.TIMERS) == 1 && size(global.URLS) == 0)
r("ReglageEcranDebits", 0, "simulation", nil)
verifie("double appui avant l'envoi : un seul envoi programme (timer remplace, pas empile)", size(global.TIMERS) == 1)
global.FERMES = 0
for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
verifie("envoi a l'IP apprise de l'esclave id 1 : ReglageDebits simulation tous off, une ligne info", global.ID_IP == 1
        && global.URLS == ["http://192.168.4.2/cm?cmnd=ReglageDebits%20simulation%20tous%20off"] && infos() == 1 && erreurs() == 0)
verifie("envoi : webclient ferme, delais reponse + connexion sous les 4 s d'un appel Berry", global.FERMES == 1 && global.DELAIS[0] + global.DELAIS[1] < 4000)
global.TIMERS = {}
global.URLS = []
poseTout([100, 200, 300, 400, 500, 600], 4096, 0)
r("ReglageEcranDebits", 0, "simulation", nil)
for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
verifie("sans cible, hors simulation : tous rampe", global.URLS == ["http://192.168.4.2/cm?cmnd=ReglageDebits%20simulation%20tous%20rampe"])
global.TIMERS = {}
global.JOURNAL = []
r("ReglageEcranDebits", 0, "simulation 12", nil)
global.IP_ACQ = nil
r("ReglageEcranDebits", 0, "simulation off", nil)
verifie("cible hors rampe|off, puis IP de l'acquisition inconnue : 2 erreurs, rien programme", erreurs() == 2 && size(global.TIMERS) == 0)
global.IP_ACQ = "192.168.4.2"
global.CODE_HTTP = 401
global.JOURNAL = []
r("ReglageEcranDebits", 0, "simulation off", nil)
for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
verifie("reponse HTTP 401 de l'acquisition : une erreur, pas d'info", erreurs() == 1 && infos() == 0)
global.CODE_HTTP = "leve"
global.TIMERS = {}
global.JOURNAL = []
global.FERMES = 0
r("ReglageEcranDebits", 0, "simulation off", nil)
for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
verifie("webclient qui leve : erreur journalisee, aucune exception remontee", erreurs() == 1)
verifie("webclient qui leve : ferme quand meme (pas de socket laissee ouverte)", global.FERMES == 1)
global.CODE_HTTP = 200
global.TIMERS = {}

print("--- releve des debits : duree annoncee par l'acquisition, demandee par la dalle et la page (A6i)")
import ecranDebitsAcquisition as eda
global.TIMERS = {}
global.URLS = []
global.modules["ecranDebits"]["fenetre"] = 10
eda.demande = nil
poseTout([100, 100, 100, 100, 100, 100], 4096 + (30 << 16), 50)
verifie("duree annoncee 30 s (bits 16 a 21), reglage du 7B a 10 s : l'annonce l'emporte", eda.fenetre() == 30)
verifie("releve vieux de 50 s : valide (2 x 30 s), pastille verte, en-tete « relevé il y a 50 s sur 30 s »", edf.debits(global.T)[0] != nil
        && edf.modele(global.T)["liaison"] == "vert" && edf.modele(global.T)["releve"] == "relevé il y a 50 s sur 30 s")
poseTout([100, 100, 100, 100, 100, 100], 4096 + (30 << 16), 61)
verifie("releve vieux de 61 s : inconnu, pastille rouge", edf.debits(global.T)[0] == nil && edf.modele(global.T)["liaison"] == "muet")
poseTout([100, 100, 100, 100, 100, 100], 4096, 0)
verifie("acquisition qui n'annonce rien (bits a 0) : reglage de secours du 7B", eda.fenetre() == 10 && edf.modele(global.T)["releve"] == "relevé il y a 0 s sur 10 s")
poseTout([100, 100, 100, 100, 100, 100], 4096 + (63 << 16), 0)
verifie("duree annoncee hors 2 a 60 s : ignoree", eda.fenetre() == 10)
poseTout([100, 100, 100, 100, 100, 100], 4096 + (30 << 16), 0)
ecranHaspmota.bouton("up", "hasp#p3b24#event")
ecranHaspmota.bouton("up", "hasp#p3b24#event")
edf.ecran()
verifie("deux appuis + depuis 30 s : 32 s affiches tout de suite, UN envoi en attente (1,5 s apres le dernier appui)", texte("p3b23") == "32 s"
        && global.TIMERS.find("ecranDebitsFenetre") != nil && global.TIMERS["ecranDebitsFenetre"][0] == 1500 && !global.TIMERS.contains("ecranDebitsFenetre+"))
global.TIMERS["ecranDebitsFenetre"][1]()
verifie("envoi : ReglageDebits fenetre 32 a l'acquisition", global.URLS == ["http://192.168.4.2/cm?cmnd=ReglageDebits%20fenetre%2032"])
verifie("pas encore confirmee : la dalle garde 32 s", edf.modele(global.T)["reglages"]["fenetre"] == "32 s")
poseTout([100, 100, 100, 100, 100, 100], 4096 + (32 << 16), 0)
verifie("confirmee par le mot d'etats : demande close, 32 s lus de l'acquisition", edf.modele(global.T)["reglages"]["fenetre"] == "32 s" && eda.demande == nil)
ecranHaspmota.bouton("up", "hasp#p3b24#event")
verifie("nouvel appui : 33 s affiches", edf.modele(global.T)["reglages"]["fenetre"] == "33 s")
global.T += 31
poseTout([100, 100, 100, 100, 100, 100], 4096 + (32 << 16), 0)
verifie("demande jamais confirmee (plus de 30 s) : la dalle revient a la duree annoncee", edf.modele(global.T)["reglages"]["fenetre"] == "32 s")
poseTout([100, 100, 100, 100, 100, 100], 4096 + (60 << 16), 0)
global.TIMERS = {}
ecranHaspmota.bouton("up", "hasp#p3b24#event")
verifie("60 s annonces, + : reste a 60 s, rien demande a l'acquisition (HTTP inutile qui peut bloquer la boucle 3,5 s)",
        edf.modele(global.T)["reglages"]["fenetre"] == "60 s" && !global.TIMERS.contains("ecranDebitsFenetre") && eda.demande == nil)
global.TIMERS = {}
global.IP_ACQ = nil
global.JOURNAL = []
eda.demande = nil
poseTout([100, 100, 100, 100, 100, 100], 4096 + (30 << 16), 0)
ecranHaspmota.bouton("up", "hasp#p3b24#event")
verifie("IP de l'acquisition inconnue : une erreur, rien programme, la dalle reste sur la duree annoncee (30 s)", erreurs() == 1
        && !global.TIMERS.contains("ecranDebitsFenetre") && eda.demande == nil && edf.modele(global.T)["reglages"]["fenetre"] == "30 s")
global.IP_ACQ = "192.168.4.2"
global.TIMERS = {}
global.URLS = []
r("ReglageEcranDebits", 0, "fenetre 45", nil)
global.TIMERS["ecranDebitsFenetre"][1]()
verifie("ReglageEcranDebits fenetre 45 : relayee a l'acquisition", global.URLS == ["http://192.168.4.2/cm?cmnd=ReglageDebits%20fenetre%2045"])
eda.demande = nil
global.modules["ecranDebits"]["veille"] = 5
global.modules["ecranDebits"]["luminosite"] = 80
poseTout([100, 100, 100, 100, 100, 100], 4096 + (30 << 16), 5)
var lw6 = edf.lignesWeb(global.T)
verifie("page web : releve 30 s (- vers 29, + vers 31), courbe 30 min (+ vers 60 seul), veille 5 min (4, 6), luminosite 80 % (70, 90), simulation puis mesure rapide", size(lw6) == 14
        && string.find(lw6[8], "Relevé des débits") >= 0 && string.find(lw6[8], "dbReg=fenetre:29") >= 0 && string.find(lw6[8], "dbReg=fenetre:31") >= 0
        && string.find(lw6[8], ">30 s<") >= 0 && string.find(lw6[9], "Courbe des débits") >= 0 && string.find(lw6[9], ">30 min<") >= 0
        && string.find(lw6[9], "dbReg=courbe:60") >= 0 && string.find(lw6[9], "dbReg=courbe:") == string.find(lw6[9], "dbReg=courbe:60")
        && string.find(lw6[10], "dbReg=veille:4") >= 0 && string.find(lw6[10], "dbReg=veille:6") >= 0
        && string.find(lw6[11], "dbReg=luminosite:70") >= 0 && string.find(lw6[11], "dbReg=luminosite:90") >= 0 && string.find(lw6[12], "dbSimu=") >= 0)
verifie("pied de la page : « relevé il y a 5 s sur 30 s »", string.find(lw6[6], "relevé il y a 5 s sur 30 s") >= 0)
poseTout([100, 100, 100, 100, 100, 100], 4096 + (60 << 16), 5)
lw6 = edf.lignesWeb(global.T)
verifie("page web, 60 s : bouton + desactive, aucune cible au-dela", string.find(lw6[8], "fenetre:61") < 0 && string.find(lw6[8], "disabled") >= 0)
eda.demande = nil

print("--- age reel de la mesure : numero de mesure de l'acquisition dans les bits 22 a 27 (A6j)")
var C100 = [100, 100, 100, 100, 100, 100]
var B60 = 4096 + (60 << 16)
def releveA6j(n, age)    poseTout(C100, B60 + (n << 22), age)    return edf.modele(global.T)    end
eda.numeroVu = nil
eda.mesureA = nil
var m6j = releveA6j(5, 0)
verifie("premier numero vu (5) : heure de sa mesure inconnue, repli sur le dernier releve (0 s)", m6j["releve"] == "relevé il y a 0 s sur 60 s")
global.T += 10
m6j = releveA6j(5, 0)
verifie("numero 5 relu 10 s apres : toujours le repli (0 s), la premiere lecture n'a pas date la mesure", m6j["releve"] == "relevé il y a 0 s sur 60 s")
global.T += 10
m6j = releveA6j(6, 0)
verifie("numero 5 -> 6 au releve : nouvelle mesure, « relevé il y a 0 s sur 60 s »", m6j["releve"] == "relevé il y a 0 s sur 60 s")
global.T += 10
m6j = releveA6j(6, 0)
verifie("releve de la meme mesure 10 s plus tard : l'age continue (10 s), il ne revient pas a 0", m6j["releve"] == "relevé il y a 10 s sur 60 s")
global.T += 45
m6j = releveA6j(6, 0)
verifie("meme mesure 55 s apres : « relevé il y a 55 s sur 60 s », pastille verte (liaison jugee sur le releve)",
        m6j["releve"] == "relevé il y a 55 s sur 60 s" && m6j["liaison"] == "vert" && edf.debits(global.T)[0] != nil)
var lwA6j = edf.lignesWeb(global.T)
verifie("page d'accueil : meme age que la dalle (55 s)", string.find(lwA6j[6], "relevé il y a 55 s sur 60 s") >= 0)
global.T += 5
m6j = releveA6j(7, 0)
verifie("numero 6 -> 7 : age revenu a 0", m6j["releve"] == "relevé il y a 0 s sur 60 s")
global.T += 3
m6j = releveA6j(8, 3)
verifie("changement vu 3 s apres sa reception : age compte depuis la reception (3 s)", m6j["releve"] == "relevé il y a 3 s sur 60 s")
global.T += 60
eda.numeroVu = 63
m6j = releveA6j(0, 0)
verifie("numero 63 -> 0 : nouvelle mesure (retour a 0 du compteur sur 6 bits)", m6j["releve"] == "relevé il y a 0 s sur 60 s")
global.T += 130
m6j = releveA6j(0, 0)
verifie("meme mesure depuis 130 s, acquisition qui repond : age 2 min, pastille verte, debits connus", m6j["releve"] == "relevé il y a 2 min sur 60 s"
        && m6j["liaison"] == "vert" && edf.debits(global.T)[0] != nil)
eda.numeroVu = nil
eda.mesureA = nil
releveA6j(0, 0)
global.T += 20
m6j = releveA6j(0, 4)
verifie("acquisition d'avant (bits 22-27 toujours a 0) : repli sur le releve (4 s)", m6j["releve"] == "relevé il y a 4 s sur 60 s")
eda.mesureA = global.T + 100
eda.numeroVu = 0
m6j = releveA6j(0, 4)
verifie("heure de mesure dans le futur (heure NTP arrivee apres) : repli sur le releve", m6j["releve"] == "relevé il y a 4 s sur 60 s")
eda.mesureA = global.T - 100000
m6j = releveA6j(0, 4)
verifie("heure de mesure de plus d'un jour (datee avant l'heure NTP) : repli sur le releve", m6j["releve"] == "relevé il y a 4 s sur 60 s")
eda.numeroVu = nil
eda.mesureA = nil

print("--- mesure rapide (plan debits-pac-deux-cartes A6b) : bit 14, bouton, relais vers l'acquisition")
def urlEq(x)    return "http://192.168.4.2/cm?cmnd=ReglageDebits%20equilibrage%20" + x    end
# URL envoyees par « ReglageEcranDebits equilibrage <arg> » quand le mot d'etats est `mot` (les timers sont declenches)
def cibleEq(arg, mot)
    global.TIMERS = {}
    global.URLS = []
    poseTout([100, 200, 300, 400, 500, 600], mot, 0)
    edf.reglageEcranDebits("ReglageEcranDebits", 0, arg == "" ? "equilibrage" : "equilibrage " + arg, nil)
    for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
    return global.URLS
end
global.modules["ecranDebits"]["fenetre"] = 10
global.IP_ACQ = "192.168.4.2"
global.CODE_HTTP = 200
global.TIMERS = {}
global.URLS = []
global.JOURNAL = []
eda.demande = nil
try
    poseTout([100, 200, 300, 400, 500, 600], 4096, 0)
    var eqm = edf.modele(global.T).find("equilibrage", {})
    var eqw = edf.lignesWeb(global.T)
    verifie("hors mesure rapide : bit 14 faux, bouton « Lancer la mesure rapide », ligne de la page vers dbEq=on apres le bouton de simulation", edf.etats(global.T).find("equilibrage") == false
            && eqm.find("bouton") == "Lancer la mesure rapide" && size(eqw) == 14 && string.find(eqw[12], "dbSimu=rampe") >= 0
            && eqw[13] == "<tr><td colspan=2 style='padding-top:8px'><button onclick='la(\"&dbEq=on\");'>Lancer la mesure rapide</button></td></tr>")
    poseTout([100, 200, 300, 400, 500, 600], 4096 + 16384, 0)
    eqm = edf.modele(global.T).find("equilibrage", {})
    eqw = edf.lignesWeb(global.T)
    verifie("bit 14 frais : equilibrage vrai, simulation faux (bits independants), bouton « Arrêter la mesure rapide », ligne vers dbEq=off, fond bleu et texte sombre",
            edf.etats(global.T).find("equilibrage") == true && edf.etats(global.T)["simulation"] == false && eqm.find("bouton") == "Arrêter la mesure rapide"
            && eqw[13] == "<tr><td colspan=2 style='padding-top:8px'><button onclick='la(\"&dbEq=off\");' style='background:#3FA7FF;color:#10161E'>Arrêter la mesure rapide</button></td></tr>")
    verifie("ligne de la page : aucune accolade (la page de Tasmota remplace {s} {m} {e} {t} dans le texte)", string.find(eqw[13], "{") < 0 && string.find(eda.ligneEquilibrage(false), "{") < 0)
    poseTout([100, 200, 300, 400, 500, 600], 4096 + 8192, 0)
    verifie("bit 13 seul : simulation vraie, equilibrage faux", edf.etats(global.T).find("equilibrage") == false && edf.etats(global.T)["simulation"] == true)
    poseTout([100, 200, 300, 400, 500, 600], 4096 + 8192 + 16384 + (2 << 16), 0)
    eqw = edf.lignesWeb(global.T)
    verifie("bits 13 et 14 ensemble, duree annoncee 2 s : les deux vrais, page avec bandeau, pression sous le total, boutons de simulation puis de mesure rapide",
            edf.etats(global.T).find("equilibrage") == true && edf.etats(global.T)["simulation"] == true && eda.annoncee() == 2 && size(eqw) == 15
            && string.find(eqw[8], "Pression du circuit") >= 0 && string.find(eqw[-2], "dbSimu=off") >= 0 && string.find(eqw[-1], "dbEq=off") >= 0)
    pose(7, 4096 + 16384, 21)
    verifie("mot d'etats perime : mesure rapide inconnue (faux), bouton « Lancer la mesure rapide »", edf.etats(global.T).find("equilibrage") == false
            && edf.modele(global.T).find("equilibrage", {}).find("bouton") == "Lancer la mesure rapide")
    verifie("libelles du bouton : actif = Arrêter, sinon Lancer", eda.boutonEquilibrage(true) == "Arrêter la mesure rapide" && eda.boutonEquilibrage(false) == "Lancer la mesure rapide")
    # dalle : p3b62 (copie de p3b52 dans l'atelier), bleu quand la mesure rapide est en cours
    poseTout([100, 200, 300, 400, 500, 600], 4096 + 16384, 0)
    edf.ecran()
    verifie("dalle (HASPmota) : bouton p3b62 « Arrêter la mesure rapide », fond bleu, texte sombre", global.p3b62 != nil && texte("p3b62") == "Arrêter la mesure rapide"
            && global.p3b62.bg_color == "#3FA7FF" && global.p3b62.text_color == "#10161E")
    poseTout([100, 200, 300, 400, 500, 600], 4096, 0)
    edf.ecran()
    verifie("dalle, mesure rapide arretee : « Lancer la mesure rapide », fond #1F2B38, texte #E8EDF2", global.p3b62 != nil && texte("p3b62") == "Lancer la mesure rapide"
            && global.p3b62.bg_color == "#1F2B38" && global.p3b62.text_color == "#E8EDF2")
    global.COMMANDES_LUES = []
    global.MUTES = []
    ecranHaspmota.commande("down", "hasp#p3b62#event")
    ecranHaspmota.commande("up", "hasp#p3b62#event")
    verifie("bouton p3b62 relache : ReglageEcranDebits equilibrage, une fois, avec boolMute", global.COMMANDES_LUES == ["ReglageEcranDebits equilibrage"] && global.MUTES == [true])
    # commande : ordre explicite on|off envoye a l'acquisition, jamais une bascule
    global.TIMERS = {}
    global.URLS = []
    global.JOURNAL = []
    global.SAUVES = 0
    global.FERMES = 0
    poseTout([100, 200, 300, 400, 500, 600], 4096 + 16384, 0)
    edf.reglageEcranDebits("ReglageEcranDebits", 0, "equilibrage", nil)
    verifie("sans cible, mesure rapide en cours : envoi differe par un timer (jamais dans le toucher ni la page), rien d'ecrit au persist",
            size(global.TIMERS) == 1 && global.TIMERS.contains("ecranDebitsEquilibrage") && size(global.URLS) == 0 && global.SAUVES == 0)
    edf.reglageEcranDebits("ReglageEcranDebits", 0, "equilibrage", nil)
    verifie("double appui avant l'envoi : un seul envoi programme (timer remplace, pas empile)", size(global.TIMERS) == 1)
    for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
    verifie("envoi a l'IP apprise : ReglageDebits equilibrage off, une ligne info, webclient ferme", global.URLS == [urlEq("off")] && infos() == 1 && erreurs() == 0 && global.FERMES == 1)
    verifie("sans cible : l'inverse de l'etat lu (hors mesure rapide : on)", cibleEq("", 4096) == [urlEq("on")])
    verifie("sans cible, mesure rapide en cours : off", cibleEq("", 4096 + 16384) == [urlEq("off")])
    verifie("on explicite alors qu'elle tourne deja : on envoye (jamais l'inverse de l'etat lu)", cibleEq("on", 4096 + 16384) == [urlEq("on")])
    verifie("off explicite alors qu'elle est arretee : off envoye", cibleEq("off", 4096) == [urlEq("off")])
    # Ordre envoye, en attente du bit 14 (relecture du 2026-12-06) : libelle « demandee », cle actif = etat confirme par l'acquisition
    eda.demandeEq = nil
    poseTout([100, 200, 300, 400, 500, 600], 4096, 0)
    eda.equilibre("on")
    var eqa = edf.modele(global.T).find("equilibrage", {})
    edf.ecran()
    verifie("ordre on, bit 14 pas encore leve : « Mesure rapide demandée », actif faux, dalle sans fond bleu", eqa.find("bouton") == "Mesure rapide demandée"
            && eqa.find("actif") == false && texte("p3b62") == "Mesure rapide demandée" && global.p3b62.bg_color == "#1F2B38")
    poseTout([100, 200, 300, 400, 500, 600], 4096 + 16384, 0)
    eqa = edf.modele(global.T).find("equilibrage", {})
    verifie("bit 14 leve : demande close, « Arrêter la mesure rapide », actif vrai", eqa.find("bouton") == "Arrêter la mesure rapide"
            && eqa.find("actif") == true && eda.demandeEq == nil)
    eda.equilibre("off")
    eqa = edf.modele(global.T).find("equilibrage", {})
    edf.ecran()
    verifie("ordre off en attente : « Mesure rapide demandée », actif vrai (etat confirme), dalle encore bleue", eqa.find("bouton") == "Mesure rapide demandée"
            && eqa.find("actif") == true && texte("p3b62") == "Mesure rapide demandée" && global.p3b62.bg_color == "#3FA7FF")
    global.T += 31
    poseTout([100, 200, 300, 400, 500, 600], 4096 + 16384, 0)
    verifie("ordre jamais confirme apres 30 s : abandonne, libelle de l'etat lu", eda.boutonEquilibrage(true) == "Arrêter la mesure rapide" && eda.demandeEq == nil)
    global.T -= 31
    global.IP_ACQ = nil
    eda.equilibre("on")
    verifie("relais refuse (IP inconnue) : aucune demande en attente", eda.demandeEq == nil)
    global.IP_ACQ = "192.168.4.2"
    global.CODE_HTTP = 500
    global.TIMERS = {}
    eda.equilibre("on")
    var enAttente = eda.demandeEq != nil
    for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
    verifie("ordre refuse par l'acquisition (500) : demande close a la reponse, pas 30 s de « demandée »", enAttente && eda.demandeEq == nil)
    global.CODE_HTTP = 200
    verifie("ON et Off en majuscules : acceptes, envoyes en minuscules", cibleEq("ON", 4096) == [urlEq("on")] && cibleEq("Off", 4096 + 16384) == [urlEq("off")])
    poseTout([100, 200, 300, 400, 500, 600], 4096 + 16384, 21)
    global.TIMERS = {}
    global.URLS = []
    edf.reglageEcranDebits("ReglageEcranDebits", 0, "equilibrage", nil)
    for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
    verifie("mot d'etats perime, sans cible : etat inconnu, ordre on (jamais un off sur un etat qu'on ne connait pas)", global.URLS == [urlEq("on")])
    global.JOURNAL = []
    verifie("cible invalide (maybe) : rien envoye, une erreur EQUILIBRAGE_ERREUR", cibleEq("maybe", 4096) == [] && erreurs() == 1 && string.find(global.JOURNAL[0][0], "EQUILIBRAGE_ERREUR: ") == 0)
    global.JOURNAL = []
    verifie("cible invalide (1, 0, true) : refusee, rien envoye", cibleEq("1", 4096) == [] && cibleEq("0", 4096) == [] && cibleEq("true", 4096) == [] && erreurs() == 3)
    global.TIMERS = {}
    global.JOURNAL = []
    global.IP_ACQ = nil
    verifie("IP de l'acquisition inconnue : equilibre rend false, une erreur, rien programme", eda.equilibre("on") == false && erreurs() == 1 && size(global.TIMERS) == 0)
    global.IP_ACQ = "192.168.4.2"
    global.JOURNAL = []
    verifie("equilibre : true quand le relais est programme, false pour une cible invalide (erreur, rien programme)", eda.equilibre("off") == true && size(global.TIMERS) == 1
            && eda.equilibre("maybe") == false && erreurs() == 1 && eda.equilibre("") == true)
    global.TIMERS = {}
    var repE = json.load(global.REPONSE)["ReglageEcranDebits"]
    verifie("la reponse de ReglageEcranDebits garde ses 6 reglages (la mesure rapide n'y est pas : elle vit dans l'acquisition)", size(repE) == 6 && repE.contains("fenetre"))
except .. as eeq, meq
    verifie("mesure rapide : aucune exception (" + str(eeq) + " " + str(meq) + ")", false)
end
global.TIMERS = {}
global.URLS = []
global.JOURNAL = []

print("--- « fenetre ? » quand toutes les voies passent inconnues ensemble")
global.modules["ecranDebits"]["fenetre"] = 10
poseTout([100, 100, 100, 100, 100, 100], 4096, 0)
edf.ecran()
global.JOURNAL = []
global.T += 25
edf.ecran()
verifie("6 voies valides puis 6 perimees : un message debug « fenetre ? »", fenetreInconnue() == 1 && erreurs() == 0)
global.T += 5
edf.ecran()
verifie("toujours perimees : pas de repetition", fenetreInconnue() == 1)
poseTout([100, 100, 100, 100, 100, 100], 4096, 0)
edf.ecran()
global.T += 25
edf.ecran()
verifie("valides de nouveau puis perimees : un 2e message", fenetreInconnue() == 2)
poseTout([100, 100, 100, 100, 100, 100], 4096, 0)
edf.ecran()
global.JOURNAL = []
pose(3, 100, 99)
edf.ecran()
verifie("une seule voie perimee : pas de message", fenetreInconnue() == 0)
global.T += 25
edf.ecran()
verifie("la derniere voie connue se perd : toutes inconnues, un message", fenetreInconnue() == 1)
ecf.interface = nil
poseTout([100, 100, 100, 100, 100, 100], 4096, 0)
edf.ecran()
global.T += 25
edf.ecran()
verifie("sans ecran : les voies devenues inconnues sont quand meme signalees", fenetreInconnue() == 2)

print("--- driver controleEcranDebits et choix de l'interface")
def chargeDriver()
    ecf.bloc = nil
    global.DRIVERS = []
    global.COMMANDES = {}
    global.JOURNAL = []
    global.HASP_DEMARRE = nil
    global.LVGL_DEMARRE = nil
    ecf.interface = nil
    return compile(lis(CONTROLE))()
end
print("--- polices TTF rangees sous /sd/polices au demarrage")
global.FICHIERS = ["/RobotoCondensed-Regular.ttf", "/autoexec.be", "/json/pages.jsonl"]
global.JOURNAL = []
ecf.rangePolices()
verifie("police rangee : une ligne info", infos() == 1 && erreurs() == 0)
verifie("sans carte SD : /sd puis /sd/polices crees, la TTF deplacee, rien d'autre", global.DOSSIERS == ["/sd", "/sd/polices"]
        && global.DEPLACES == [["/RobotoCondensed-Regular.ttf", "/sd/polices/RobotoCondensed-Regular.ttf"]]
        && global.FICHIERS == ["/sd/polices/RobotoCondensed-Regular.ttf", "/autoexec.be", "/json/pages.jsonl"])
global.DEPLACES = []
ecf.rangePolices()
verifie("deja rangee : rien a deplacer au demarrage suivant", size(global.DEPLACES) == 0)
global.DOSSIERS = ["/sd"]
global.FICHIERS = ["/RobotoCondensed-Regular.ttf", ecranHaspmota.PAGES, "/ecranHaspmota.bec"]
chargeDriver()
verifie("carte SD montee (/sd existe) : rangee par le chargement de l'interface, avant HASPmota", global.DOSSIERS == ["/sd", "/sd/polices"]
        && global.DEPLACES == [["/RobotoCondensed-Regular.ttf", "/sd/polices/RobotoCondensed-Regular.ttf"]] && global.HASP_DEMARRE != nil)
global.DOSSIERS = []
global.DEPLACES = []

global.FICHIERS = [ecranHaspmota.PAGES, "/ecranHaspmota.bec"]
var pilote = chargeDriver()
verifie("ecranHaspmota.bec seul : HASPmota demarre, commande declaree, driver ajoute, bloc ecranDebits", ecf.bloc == "ecranDebits" && size(global.DRIVERS) == 1 && global.COMMANDES.contains("ReglageEcranDebits")
        && global.HASP_DEMARRE == ecranHaspmota.AMORCE && str(ecf.interface) == str(ecranHaspmota) && erreurs() == 0 && infos() == 1)
verifie("init : abonne a cave/pression (pression du circuit, A9e)", global.ABONNES.find("cave/pression") != nil)
poseTout([100, 200, 300, 400, 500, 600], 4096 + 8192, 0)
var fictifSimu = global.contains("modbusEsclaveFictif") ? global.modbusEsclaveFictif("TasmotaSlaveModBus1") : nil
poseTout([100, 200, 300, 400, 500, 600], 4096, 0)
verifie("init : crochet du SENSOR pose (modBus_TasmotaSlaveModBus.json_append), vrai en simulation (bit 13), faux sinon", fictifSimu == true
        && global.modbusEsclaveFictif("TasmotaSlaveModBus1") == false)
global.FICHIERS = [ecranHaspmota.PAGES, "/ecranHaspmota.be", "/ecranLvgl.bec"]
chargeDriver()
verifie("les deux interfaces : HASPmota retenue, une ligne info de plus", str(ecf.interface) == str(ecranHaspmota) && global.LVGL_DEMARRE == nil && infos() == 2 && erreurs() == 0)
global.FICHIERS = ["/ecranLvgl.be"]
chargeDriver()
import ecranLvgl
verifie("ecranLvgl seul : interface LVGL demarree et affichee", global.LVGL_DEMARRE && str(ecf.interface) == str(ecranLvgl) && global.HASP_DEMARRE == nil && global.LVGL_AFFICHE != nil)
global.FICHIERS = ["/json/pages.jsonl"]
chargeDriver()
verifie("aucune interface : erreur, carte vivante (commande et driver la quand meme)", erreurs() == 1 && ecf.interface == nil
        && size(global.DRIVERS) == 1 && global.COMMANDES.contains("ReglageEcranDebits"))
global.FICHIERS = [ecranHaspmota.PAGES, "/ecranHaspmota.bec"]
pilote = chargeDriver()
poseTout([54321, 100, 100, 100, 100, 100], 4096, 0)
global.JOURNAL = []
pilote.every_second()
verifie("every_second : l'ecran est rafraichi, aucun log dans ce callback frequent", texte("p1b13") == "543,21" && size(global.JOURNAL) == 0)
verifie("every_second : memoRegles.suit appele a l'heure locale", size(global.MEMO_SUIT) > 0 && global.MEMO_SUIT[-1] == global.T)
global.WEB = []
pilote.web_sensor()
verifie("web_sensor : 14 lignes de la vue A (pression du circuit, boutons de simulation et de mesure rapide compris) envoyees, aucun log", size(global.WEB) == 14 && string.find(global.WEB[0], ">543,21<") >= 0 && size(global.JOURNAL) == 0)
global.ARGS = {"dbSimu": "rampe"}
global.TIMERS = {}
global.URLS = []
pilote.web_sensor()
for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
verifie("web_sensor : dbSimu=rampe relaie ReglageDebits simulation tous rampe a l'acquisition", global.URLS == ["http://192.168.4.2/cm?cmnd=ReglageDebits%20simulation%20tous%20rampe"])
global.ARGS = {"dbSimu": ""}
global.TIMERS = {}
pilote.web_sensor()
verifie("web_sensor : dbSimu vide ignore (pas de bascule par une URL tronquee)", size(global.TIMERS) == 0)
for cibleW: ["on", "off"]
    global.ARGS = {"dbEq": cibleW}
    global.TIMERS = {}
    global.URLS = []
    pilote.web_sensor()
    for k: global.TIMERS.keys()    global.TIMERS[k][1]()    end
    verifie("web_sensor : dbEq=" + cibleW + " relaie ReglageDebits equilibrage " + cibleW + " a l'acquisition", global.URLS == ["http://192.168.4.2/cm?cmnd=ReglageDebits%20equilibrage%20" + cibleW])
end
global.TIMERS = {}
global.URLS = []
for cibleW: ["", "ON", "abc", "1", "on ", "toggle"]
    global.ARGS = {"dbEq": cibleW}
    pilote.web_sensor()
end
verifie("web_sensor : dbEq vide, en majuscules ou quelconque ignore (valeurs exactes on et off seulement, pas de bascule par une URL tronquee)", size(global.TIMERS) == 0 && size(global.URLS) == 0)
# Commande portee par un lien d'un autre site (relecture du 2026-12-06) : ignoree ; la page est envoyee quand meme
var veilleAvant = edf.reglage("veille")
for h: [{"Referer": "http://exemple.com/piege.html", "Host": "192.168.0.51"}, {"Host": "192.168.0.51"},
        {"Referer": "http://192.168.0.51.exemple.com/", "Host": "192.168.0.51"}, {"Referer": "http://192.168.0.51/"}]
    global.HEADERS = h
    for a: [{"dbEq": "on"}, {"dbSimu": "rampe"}, {"dbReg": "veille:" + str(veilleAvant + 1)}]
        global.ARGS = a
        global.WEB = []
        pilote.web_sensor()
    end
end
verifie("web_sensor : Referer d'un autre site, absent, faux prefixe ou Host absent : dbEq, dbSimu, dbReg ignores, page envoyee",
        size(global.TIMERS) == 0 && size(global.URLS) == 0 && edf.reglage("veille") == veilleAvant && size(global.WEB) == 14)
global.HEADERS = {"Referer": "HTTP://Ecran-Debits.local/?m=1", "Host": "ecran-debits.local"}
global.ARGS = {"dbEq": "on"}
pilote.web_sensor()
verifie("web_sensor : Referer du meme hote (casse libre, chemin quelconque) : dbEq accepte", global.TIMERS.contains("ecranDebitsEquilibrage"))
global.HEADERS = {"Referer": "http://192.168.0.51/", "Host": "192.168.0.51"}
global.TIMERS = {}
global.URLS = []
global.ARGS = {"dbReg": "luminosite:70"}
global.SAUVES = 0
pilote.web_sensor()
verifie("web_sensor : dbReg=luminosite:70 applique, persist ecrit en differe (pas a chaque clic)", edf.reglage("luminosite") == 70
        && global.SAUVES == 0 && global.TIMERS.contains("ecranFonctions_sauve"))
global.TIMERS = {}
global.URLS = []
global.ARGS = {"dbReg": "fenetre:31"}
pilote.web_sensor()
global.TIMERS["ecranDebitsFenetre"][1]()
verifie("web_sensor : dbReg=fenetre:31 relaye ReglageDebits fenetre 31", global.URLS == ["http://192.168.4.2/cm?cmnd=ReglageDebits%20fenetre%2031"])
global.ARGS = {"dbReg": "courbe:45"}
pilote.web_sensor()
var cb45 = global.modules["ecranDebits"].find("courbe")
global.ARGS = {"dbReg": "courbe:120"}
pilote.web_sensor()
verifie("web_sensor : dbReg=courbe:120 applique (courbe:45, hors liste, ignore)", cb45 != 45 && edf.reglage("courbe") == 120)
global.modules["ecranDebits"]["courbe"] = 30
global.TIMERS = {}
global.URLS = []
var ext = edf.reglage("extinction")
for a: ["fenetre:61", "veille:abc", "pwmInverse:1", "luminosite", "fenetre:", "", "extinction:" + str(ext + 1)]
    global.ARGS = {"dbReg": a}
    pilote.web_sensor()
end
verifie("web_sensor : dbReg hors bornes, illisible, cle inconnue ou absente de la dalle (extinction) : ignore", size(global.URLS) == 0
        && !global.TIMERS.contains("ecranDebitsFenetre") && edf.reglage("luminosite") == 70 && edf.reglage("veille") == 5 && edf.reglage("extinction") == ext)
global.ARGS = {}
global.modules["ecranDebits"]["fenetre"] = 10      # dbReg=fenetre:31 a aussi ecrit le secours du persist
eda.demande = nil
global.T += 25
pilote.every_second()
verifie("25 s sans nouvelle mesure : la voie passe a « -,-- »", texte("p1b13") == "-,--")
global.I2C = []
ecf.etatVeille = nil
global.INACTIF = 6 * 60000
global.JOURNAL = []
pilote.every_250ms()
verifie("every_250ms : veille suivie (gradation), aucun log", global.I2C == [[0x24, 3, 0xDF], [0x24, 5, 229]] && size(global.JOURNAL) == 0)
global.INACTIF = 0

print("--- persist edite a la main : une ligne d'erreur par changement de message, pas par tic")
var sain = global.modules["ecranDebits"]
global.modules["ecranDebits"] = 12            # pas une map
global.JOURNAL = []
for k: 1 .. 4    pilote.every_250ms()    end
verifie("every_250ms : 4 tics sur un persist illisible, une seule erreur (le callback ne leve plus)", erreurs() == 1)
for k: 1 .. 4    pilote.every_second()    end
verifie("every_second : 4 tics, une seule erreur de plus (message propre a l'ecran)", erreurs() == 2)
global.modules["ecranDebits"] = "texte"
pilote.every_second()
verifie("every_second : le message change (autre type de persist) : une nouvelle ligne", erreurs() == 3)
global.JOURNAL = []
pilote.web_sensor()
pilote.web_sensor()
verifie("web_sensor : persist illisible, aucune exception remontee, une seule erreur sur deux appels", erreurs() == 1)
global.modules["ecranDebits"] = sain
global.JOURNAL = []
pilote.every_second()
pilote.every_250ms()
verifie("persist remis : une ligne debug « retabli » par callback, aucune erreur ni info", erreurs() == 0 && infos() == 0 && size(global.JOURNAL) == 2 && global.JOURNAL[0][1] == global.LOG_LEVEL_DEBUG)
pilote.every_second()
pilote.every_250ms()
verifie("puis le silence", size(global.JOURNAL) == 2)

print("--- pression et T° eau PAC en echec : une ligne par partie, oubliee apres un succes ; suivi de la pression chaque seconde")
import pressionCircuit as pcE
import eauPac as epE
def omises()    var n = 0    for l: global.JOURNAL    if (string.find(l[0], "partie omise") >= 0)    n += 1    end    end    return n    end
def panneE(ms)    raise "essai", "panne"    end
var lwP = pcE.ligneWeb
var lwE = epE.ligneWeb
var echE = epE.echantillonne
pcE.depuis = nil
global.JOURNAL = []
pcE.ligneWeb = panneE
edf.lignesWeb(global.T)
edf.lignesWeb(global.T)
verifie("page d'accueil : pression en echec deux fois, une ligne", omises() == 1)
pcE.ligneWeb = lwP
edf.lignesWeb(global.T)
pcE.ligneWeb = panneE
edf.lignesWeb(global.T)
verifie("page d'accueil retablie puis de nouveau en echec (meme message) : une ligne de plus", omises() == 2)
pcE.ligneWeb = lwP
epE.ligneWeb = panneE
edf.lignesWeb(global.T)
verifie("T° eau PAC en echec, meme message qu'une autre partie : sa propre ligne", omises() == 3)
epE.ligneWeb = lwE
edf.lignesWeb(global.T)
epE.ligneWeb = panneE
edf.lignesWeb(global.T)
verifie("T° eau PAC retablies puis de nouveau en echec : une ligne de plus", omises() == 4)
epE.ligneWeb = lwE
epE.echantillonne = panneE
edf.ecran()
edf.ecran()
verifie("courbe de la PAC en echec deux fois : une ligne", omises() == 5)
epE.echantillonne = echE
edf.ecran()
epE.echantillonne = panneE
edf.ecran()
verifie("courbe de la PAC retablie puis de nouveau en echec : une ligne de plus", omises() == 6)
epE.echantillonne = echE
verifie("ecran() suit la pression chaque seconde (pressionCircuit.suit, sans page 1)", pcE.depuis != nil)
edf.echecPression("essai", "e", "m")
edf.echecPression("essai", "e", "m")
edf.retabliPression("essai")
edf.retabliPression("essai")
edf.echecPression("essai", "e", "m")
verifie("echecPression / retabliPression directs : 2 lignes, retablir deux fois sans effet", omises() == 8)

print("--- mineurs")
var leve = false
try    ecf.setmember("inexistant", 1)    except ..    leve = true    end
verifie("ecranFonctions : ecrire un nom d'etat inconnu leve une exception (plus d'echec silencieux)", leve)
verifie("ecranFonctions : un nom connu s'ecrit toujours", (def () ecf.points = 7 return ecf.points == 7 end)())
ecf.points = 0
var bloc0 = ecf.bloc
ecf.bloc = "autreBloc"
global.modules["autreBloc"] = {}
global.JOURNAL = []
r("ReglageEcranDebits", 0, "pwmInverse OFF", nil)
verifie("pwmInverse : ecrit dans le bloc de ecranFonctions.bloc, pas dans « ecranDebits » en dur", global.modules["autreBloc"].find("pwmInverse") == "OFF"
        && global.modules["ecranDebits"].find("pwmInverse") == "ON" && erreurs() == 0)
global.modules.remove("autreBloc")
ecf.bloc = bloc0
var sauve = global.modules["ecranDebits"]
global.modules.remove("ecranDebits")
verifie("entree : persist sans le bloc ecranDebits (ou sans environnement) : nil, sans exception", edf.entree(1) == nil)
global.modules["ecranDebits"] = {}
verifie("entree : bloc sans environnement : nil", edf.entree(1) == nil)
global.modules["ecranDebits"] = sauve

print("--- demarrage : purge des voiles et pose des gestes isolees")
def demarreIsole()
    global.JOURNAL = []    global.REGLES = []
    for n: global.PAGES_HASP.keys()    global.PAGES_HASP[n]._lv_scr.cbs = []    end
    var r = ecranHaspmota.demarre()
    var regles = []    for x: global.REGLES    regles.push(x[0])    end
    return [r, regles]
end
def journalise(motif)    for j: global.JOURNAL    if (string.find(j[0], motif) >= 0 && j[1] == global.LOG_LEVEL_ERREUR)    return true    end    end    return false    end
var sysBon = global.SYS
global.SYS = nil                                  # lv.layer_sys() rend nil : la purge leve
var rv = demarreIsole()
global.SYS = sysBon
verifie("purge des voiles en echec : erreur journalisee, demarrage poursuivi (gestes poses, regles du memo)",
        rv[0] && journalise("ECRAN_HASPMOTA_ERREUR: voiles de veille") && size(global.PAGES_HASP[1]._lv_scr.cbs) == 1 && rv[1].find("hasp#p7b31") != nil)
var pagesBon = haspmota.lvh_pages
haspmota.lvh_pages = {1: "page sans ecran"}       # p.id() leve : la pose des gestes echoue
var rg = demarreIsole()
haspmota.lvh_pages = pagesBon
verifie("pose des gestes en echec : erreur journalisee, demarrage poursuivi (regles du memo posees)",
        rg[0] && journalise("ECRAN_HASPMOTA_ERREUR: glissement") && rg[1].find("hasp#p7b31") != nil && rg[1].find("hasp#p4b130#event") != nil)

print(ok ? "BANC_ECRAN_DEBITS: OK" : "BANC_ECRAN_DEBITS: ECHEC")
