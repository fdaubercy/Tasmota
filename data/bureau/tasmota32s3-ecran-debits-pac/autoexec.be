# Demarrage de la carte Écran Débits de PAC (env tasmota32s3-bureau-ecran-debits-pac), genere par l'assistant de creation du persist. Le deroule
# commun (globales, garde du persist, logs, carte SD, chargement protege de chaque module) est dans le module
# solidifie data/fs/demarrage.be (audit P4.2, 2026-10-25) : ce fichier ne garde que la LISTE ORDONNEE des
# modules de la carte. Ne pas le compiler en .bec (voir demarrage.be).
import demarrage
if demarrage.prologue()
    demarrage.importe(["configGlobal", "globalFonctions", "webFonctions", "modbusFonctions"])
    demarrage.compileSocle()
    demarrage.compile(["udpFonctions"], "serveur.udp")
    demarrage.compile(["rangeExtenderFonctions"], "serveur.rangeExtender")
    # ecranFonctions est solidifie ; debitsVue : vue A de la page ; ecranDebitsAcquisition : relais et duree de releve (A6i) ;
    # memoCases, memoEquilibrage, memoRegles, memoPage : memo d'equilibrage (A9), page /equilibrage ; pressionCircuit : pression
    # du circuit (A9e, abonne par controleEcranDebits.init) ; eauPac : T° eau PAC (A9f) ; courbeDebits :
    # courbe des debits a duree reglable ; ecranDebitsAide : aide de ReglageEcranDebits ; ecranCourbes : page 2 ; appel sur UNE ligne
    # (carte_modules_berry.py et banc_demarrage lisent demarrage.compile ligne par ligne)
    demarrage.compile(["ecranDebitsFonctions", "debitsVue", "ecranDebitsSimulation", "ecranDebitsAcquisition", "ecranDebitsQr", "courbeDebits", "ecranDebitsAide", "memoCases", "memoEquilibrage", "memoRegles", "memoPage", "pressionCircuit", "eauPac"], "modules.ecranDebits")
    demarrage.compile(["ecranMenu", "ecranCourbes", "ecranHaspmota", "ecranLvgl"], "modules.ecranDebits")   # menu sandwich (importe par ecranHaspmota), puis l'interface : une seule sur le FS, l'absente est ignoree
    demarrage.compile(["ecranSysteme"], "modules.ecranSysteme")   # page Systeme de l'ecran

    demarrage.charge(["controleGeneral", "controleLedTemoin", "i2c_ads1115", "i2c_mcp23017", "modBus_Conn16channels", "modBus_TasmotaSlaveModBus", "controleWeb", "fsMqtt"])
    demarrage.charge(["controleUDP"], "serveur.udp")
    demarrage.charge(["controleModbus"])
    demarrage.charge(["controleDiscovery"], "serveur.discovery")            # fiche ImAlive de l'acquisition rangee (routage :8080, IP et voie des commandes ModBus), page /discovery
    demarrage.charge(["controleRangeExtender"], "serveur.rangeExtender")
    demarrage.chargeFichier("controleEcranDebits", "modules.ecranDebits")
    demarrage.chargeFichier("controleEcranSysteme", "modules.ecranSysteme")   # apres l'ecran : interface demarree
    demarrage.charge(["qrcodePage"])
end
