# TAILLE DU BINOME : voir le bloc en tete de controleModbus.be (genere par mesure_binomes.py, ne pas editer)
# Pour l'aide au protocole ModBus : outils_docs/reference_berry/MODBUS_MODE_EMPLOI.md (mode d'emploi) et outils_docs/reference_berry/PROTOCOLE_MODBUS.md (conception)

# Rend ce module solidifiable (ajouté le 2026-07-15).
# Pour Berry, ce n'est qu'un commentaire : aucun effet sur l'appareil, le fichier
# reste utilisable tel quel sur le LittleFS.
# C'est le solidifieur du PC qui la lit (solidify_all_python.be, regex ligne ~52).
# Sans elle, un `custom_berry_solidify` sur ce fichier produit un .h VIDE (379 octets)
# sans la moindre erreur — le piège le plus coûteux de toute la chaîne.
#@ solidify:modbusFonctions

# Définition du module
#
# NE JAMAIS écrire d'appel à module suivi d'une parenthèse et d'un guillemet dans un
# commentaire de ce fichier. addEntryToModtab() (solidify-from-url.py:56) cherche ce
# motif par une regex sur le fichier ENTIER, commentaires compris, et retient la
# PREMIÈRE occurrence pour en faire un identifiant C. Un exemple en commentaire est
# donc lu comme la vraie déclaration. Constaté le 2026-07-16 : un commentaire citant
# l'ancienne forme a régénéré un modules.h invalide, et cassé le build.
#
# Le nom ci-dessous n'a plus son slash initial (retiré le 2026-07-15) : ce nom finit
# collé dans un identifiant C par l'opérateur ## (berry.h:376, be_constobj.h:272), où
# un caractère '/' est illégal — le préprocesseur refuse de coller be_native_module_
# avec lui.
#
# Sans effet sur l'appareil : `import modbusFonctions` (16 usages) charge le FICHIER
# du LittleFS et ne regarde pas ce nom. Une fois solidifié, en revanche, l'import
# cherchera dans la table native PAR NOM — et c'est ce nom-ci qui devra y répondre.
#
# À ne pas confondre avec le CHEMIN passé à gestionFileFolder.compileModule(), qui
# garde son slash : c'est un fichier sur le LittleFS, pas un nom de module.
var modbusFonctions = module("modbusFonctions")

# ETAT MUTABLE DU MODULE : dans une GLOBALE, pas dans le module. Un module solidifie est
# constant (en flash) : y ecrire a l'execution leve "'module' value has no writable
# attribute", et ses listes sont figees (queue.push impossible). La map est creee au
# premier appel avec les valeurs de depart qu'avaient les anciens attributs de module.
def modbusFonctions_etat()
    import global
    if (global._etatModbusFonctions == nil)
        global._etatModbusFonctions = {
            "serialModBus": nil,        # objet serial du bus RS485 (esclave)
            "enVol": nil,               # message envoye en attente de reponse (nil = canal RS485 libre)
            "pause": false,             # maitre : file suspendue (test de debit en cours, testeDebitConn16)
            "queue": [],                # messages en attente : [{paramMSG, typeMsg, tentatives}, ...]
            "clients": [nil, nil, nil, nil, nil, nil],   # 5 connexions TCP max (esclaves id 1 a 5)
            "nbRegistres": 0,           # Nombre de bits ou registres a lire / ecrire
            "nbOctets": 0,              # Nombre d'octets a lire / ecrire
            "nbValeurs": 0,             # Nombre de valeurs a lire / ecrire
            "echeances": {},            # ESP32-P4 : nom -> {"t": echeance millis, "f": fonction} (armeTimer)
            "tamponSerie": bytes(),     # esclave : octets RS485 recus, pas encore decoupes en trames (audit G2)
            "seqPush": 0,               # esclave : numero d'ordre du dernier push emis (pousseEtat)
            "derniersSeq": {},          # maitre : id esclave -> dernier numero d'ordre de push accepte
            "muets": {},                # maitre : adresse -> true tant que l'esclave est muet (noteAbandon)
            "abandonsSuite": {},        # maitre : adresse -> messages abandonnes de suite, sans reponse
            "busMuet": nil,             # maitre : {"adresse", "ms", "autres"} tant que la carte 16 relais ne repond plus (noteBusMuet)
            "derniereReponseSerie": 0,  # maitre : millis de la derniere reponse appariee par la voie serie (noteBusActif)
            "mesures": {},              # esclave : registre (type + id - 1) -> millis de la derniere mesure (noteMesure)
            "limites": {},              # esclave : registre -> limite de fraicheur propre en ms, sans delai de grace (declareMesure)
            "sansMesure": {},           # esclave : registre -> true tant que le capteur est signale sans mesure
            "rubansPousses": {},        # esclave : registre du ruban WS2812 -> dernier [h, s, b, animation] pousse (surveilleRubans)
            "routesFiches": {},         # maitre : {"t": millis, "voies": {adr: "UDP"}, "ips": {adr: ip}} lus dans discovery.json (voieDe)
            "ipsApprises": {},          # maitre : adresse -> {"ip", "ms"} source de la derniere trame UDP valide (noteIP)
            "routesAnnoncees": {},      # maitre : adresse -> "voie|ip" deja journalise (annonceRoute)
            "anomaliesFiches": {},      # maitre : anomalies des fiches (CONFLIT_ID, ID_INCOHERENT) deja journalisees (routesFiches)
            "tid": 0                    # maitre : dernier numero de transaction UDP attribue (0..255)
        }
    end
    return global._etatModbusFonctions
end
modbusFonctions.etat = modbusFonctions_etat

# (etat deplace dans modbusFonctions.etat()) modbusFonctions.serialModBus = nil
modbusFonctions.timeout_ReponseModBus_ms = 4000
# (etat deplace dans modbusFonctions.etat()) modbusFonctions.clients = [nil, nil, nil, nil, nil, nil]     # 5 connexions TCP possibles au max pour les 5 esclaves ModBus (id = 1 à 5)

# --- File d'attente FIFO du maitre ModBus (un seul message en vol a la fois) ---
# Remplace l'ancien couple (booleen attenteReponse + renvoi par timer nomme par
# StartAddress, qui ecrasait/perdait des messages sur collision de nom).
# Voir outils_docs/reference_berry/PROTOCOLE_MODBUS.md sections 5-6.
# (etat deplace dans modbusFonctions.etat()) modbusFonctions.queue = []            # messages en attente : [{paramMSG, typeMsg, tentatives}, ...]
# (etat deplace dans modbusFonctions.etat()) modbusFonctions.enVol = nil           # message envoye en attente de reponse (nil = canal RS485 libre)
modbusFonctions.MAX_TENTATIVES = 3    # renvois max avant abandon (jamais de blocage ni de perte muette)
modbusFonctions.MAX_FILE = 32         # messages en attente max (audit G3, 2026-09-29) : au-dela, les lectures cedent
modbusFonctions.SEUIL_MUET = 2        # messages abandonnes de suite avant de declarer un esclave muet (2026-10-10)
# Marge du timer Berry sur le delai du pont Tasmota (ModbusSerialTimeout = timeoutReponse).
# A delai egal, le timer Berry expirait ~30 ms AVANT le pont (constate le 2026-10-05) : le
# ModBusSend suivant arrivait pont occupe, etait mis de cote sans reponse ("Command Error",
# lu comme "invalide, jetee") puis le suivant echouait ("Failed") -> file desynchronisee.
modbusFonctions.MARGE_TIMEOUT_MS = 500
# Commandes sans fil (2026-10-17, PROTOCOLE_MODBUS.md §9, E2/E3) : les voies annoncees par les
# fiches sont relues au plus toutes les 60 s ; une IP apprise vaut 90 s (3 releves, comme le
# chien de garde) ; delai de reponse UDP par defaut (drivers.ModBus.timeoutReponseUDP).
modbusFonctions.CACHE_ROUTES_MS = 60000
modbusFonctions.VALIDITE_IP_MS = 90000
modbusFonctions.TIMEOUT_UDP_DEFAUT = 2000

# # *************************************************
# # * ModBus Commandes
# # *************************************************
modbusFonctions.LECTURE_COILS = 0x01
modbusFonctions.LECTURE_ENTREES_DISCRETES = 0x02
modbusFonctions.LECTURE_REGISTRES_HOLDER = 0x03
modbusFonctions.LECTURE_REGISTRES_ENTREES = 0x04
modbusFonctions.ECRITURE_COIL_UNIQUE = 0x05
modbusFonctions.ECRITURE_REGISTRE_UNIQUE = 0x06
modbusFonctions.ECRITURE_COILS = 0x0F                       # functionCode = 15
modbusFonctions.ECRITURE_REGISTRES_HOLDER = 0x10            # functionCode = 16
modbusFonctions.ISALIVE_ESCLAVE = 0x11                      # code admis par prepareTrame, sans emetteur aujourd'hui

modbusFonctions.tabFonctionsName = [
                                        "UNDEFINED",                    # 0x00
                                        "LECTURE_COILS",                # 0x01
                                        "LECTURE_ENTREES_DISCRETES",    # 0x02 
                                        "LECTURE_REGISTRES_HOLDER",     # 0x03
                                        "LECTURE_REGISTRES_ENTREES",    # 0x04
                                        "ECRITURE_COIL_UNIQUE",         # 0x05
                                        "ECRITURE_REGISTRE_UNIQUE",     # 0x06
                                        "", 
                                        "", 
                                        "", 
                                        "", 
                                        "", 
                                        "", 
                                        "", 
                                        "", 
                                        "ECRITURE_COILS",               # 0x0F 
                                        "ECRITURE_REGISTRES_HOLDER",    # 0x10
                                        "ISALIVE_ESCLAVE"               # 0x11
                                    ]

# # *************************************************
# # * Libelles de log des commandes envoyees
# # *************************************************
# Remplacent une cascade de if/elif qui ne choisissait qu'un texte de log (2026-07-24).
# Le libelle porte son propre verbe : "Demande ..." pour une lecture, "Commande ..." pour
# une ecriture - les messages emis restent identiques a ceux d'avant.
modbusFonctions.tabLibelleCommande = {
                            0x02: "Demande l'état de l'interrupteur",       # LECTURE_ENTREES_DISCRETES
                            0x06: "Commande le relai",                     # ECRITURE_REGISTRE_UNIQUE
                            0x10: "Commande les LEDS WS2812"               # ECRITURE_REGISTRES_HOLDER
                        }

# Pour 0x04 (LECTURE_REGISTRES_ENTREES), le libelle depend du registre vise.
# La clef est le 'type' d'IO Tasmota, retrouve par StartAddress - id + 1 : l'adresse ModBus
# d'un device vaut type + (id - 1), voir l'exemple documente plus bas dans ce fichier
# ("StartAddress = type + (id-1)", section lireMsgModbus).
modbusFonctions.tabLibelleRegistre = {
                            4704: "Demande de valeur de l'entrée analogique",
                             352: "Demande de valeur du compteur",
                            1312: "Demande de valeur du thermomètre",
                            1216: "Demande de valeur du thermomètre"
                        }

# # *************************************************
# # * ModBus Types de Données 
# # *************************************************
modbusFonctions.tabType = {
                            "undefined": 0,
                            "uint8": 1,
                            "uint16": 2,
                            "uint32": 3,
                            "int8": 4,
                            "int16": 5,
                            "int32": 6,
                            "float": 7,
                            "raw": 8,
                            "hex": 9,
                            "bit": 10
                        }

modbusFonctions.tabErreur = {
                                "noerror": 0,
                                "nodataexpected": 1,
                                "wrongdeviceaddress": 2,
                                "wrongfunctioncode": 3,
                                "wrongstartaddress": 4,
                                "wrongtype": 5,
                                "wrongnbRegistres": 6,
                                "wrongnbValeurs": 7,
                                "tomanydata": 8,
                                "crcerror": 9
}

# (etat deplace dans modbusFonctions.etat()) modbusFonctions.nbRegistres = 0             # Nombre de bits ou registres à lire / écrire
# (etat deplace dans modbusFonctions.etat()) modbusFonctions.nbOctets = 0                # Nombre d'octets à lire / écrire
# (etat deplace dans modbusFonctions.etat()) modbusFonctions.nbValeurs = 0               # Nombre de valeurs à lire / écrire
modbusFonctions.raw = false

modbusFonctions.MBR_MAX_REGISTERS = 64

# trame["nbValeurs"] = Nombre de valeurs à lire / écrire

def modbusFonctions_log(msg, levelDebug)
    logFonctions.log(msg, levelDebug, "modbus")
end
modbusFonctions.log = modbusFonctions_log

# Règle les paramètres des la connexion ModBus Série: Débit, TimeOut
def modbusFonctions_configModbusByJson()
    import json
    import string
    import configGlobal
    import introspect

    var modbusJSON = drivers["ModBus"]

    if (modbusJSON.find("activation", "OFF") == "ON" && drivers["ModBus"]["typeComm"].find("Serial", "OFF") == "ON")
        # Règle la communication ModBus si activée & si maitre ModBus (id = 0)
        if (modbusJSON.find("id", 99) == 0)
            try
                # Règle de débit de la ligne ModBus
                if (configGlobal.testeParam("ModbusBaudrate", modbusJSON["debit"], "int"))
                    modbusFonctions.log(string.format("CONFIG_MODBUS: Regle le Baudrate du port ModBus à %i Bauds !", modbusJSON["debit"]), LOG_LEVEL_DEBUG)
                end

                # Règle le protocole de communication ModBus
                if (configGlobal.testeParam("ModbusSerialConfig", modbusJSON["mode"], "str"))
                    modbusFonctions.log(string.format("CONFIG_MODBUS: Regle le protocole utilisé par ModBus: %s !", modbusJSON["mode"]), LOG_LEVEL_DEBUG)
                end

                # Règle le timeout d'attente d'une réponse par le maitre ModBus
                if (configGlobal.testeParam("ModbusSerialTimeout", modbusJSON["timeoutReponse"], "int"))
                    modbusFonctions.log(string.format("CONFIG_MODBUS: Règle le timeout d'attente d'une réponse par le maitre ModBus à %sms !", modbusJSON["timeoutReponse"]), LOG_LEVEL_DEBUG)
                end
            except .. as e, m
                modbusFonctions.log("CONFIG_MODBUS_ERREUR: reglage du port serie ModBus (debit, protocole, timeout) impossible : " + str(e) + " - " + str(m) + " !", LOG_LEVEL_ERREUR)
            end
        # Règle la communication ModBus si activée (Si Eslave ModBus id > 0)
        elif (modbusJSON.find("id", 0) > 0)
            # Paramétrage port RS485 : gpio_rx:4 gpio_tx:5
            modbusFonctions.etat()["serialModBus"] = serial(modbusJSON["environnement"]["pinsModBus"]["RX"]["pin"], 
                                                    modbusJSON["environnement"]["pinsModBus"]["TX"]["pin"], 
                                                    modbusJSON["debit"], introspect.get(serial, string.format("SERIAL_%s", modbusJSON["mode"])))
        end
    end
end
modbusFonctions.configModbusByJson = modbusFonctions_configModbusByJson

# Aide de la commande ReglageModbus, appelee SEULEMENT par diversFonctions.traiteAide :
# sujet == nil -> [[nom, syntaxe, resume], ...] ; sujet == nom -> lignes de detail, ou nil
def modbusFonctions_aideReglageModbus(sujet)
    import string
    if (sujet == nil)
        return [
            ["envoiMessageUDP", "envoiMessageUDP <IP> <message>", "test : envoie le message en UDP unicast a l'IP"],
            ["envoiMessagTCP", "envoiMessagTCP <IP> <message>", "test : ouvre une connexion TCP et y ecrit le message"],
            ["BaudrateModbus", "BaudrateModbus <debit>", "regle le debit du bus (commande Tasmota ModbusBaudrate)"],
            ["RecupereBaudrateConn16channels", "RecupereBaudrateConn16channels <id>", "lit le code de debit de la carte 16 relais"],
            ["ReglageBaudrateConn16channels", "ReglageBaudrateConn16channels <id> <debit|usine>", "ecrit le debit de la carte 16 relais"],
            ["TesteDebitConn16channels", "TesteDebitConn16channels <id> [debit]", "teste la carte 16 relais a un debit donne, puis revient au bus"],
            ["VerifieConn16channels", "VerifieConn16channels [corrige] [<carte>]", "retrouve l'ID et le debit de la carte 16 relais, compare au persist, corrige"],
            ["ActivationReponseCMD", "ActivationReponseCMD <ON|OFF|1|0>", "(des)active la reponse de l'esclave aux commandes ModBus"],
            ["RelaisPushMQTT", "RelaisPushMQTT [ON|OFF|1|0]", "maitre : recopie en MQTT les push UDP des esclaves (observation)"],
            ["LectureGroupee", "LectureGroupee [ON|OFF|1|0]", "esclave : sert une lecture 0x04 de plusieurs valeurs en entier"],
            ["PeriodeReleve", "PeriodeReleve [<s>]", "maitre : periode du releve des esclaves (5 a 300 s, defaut 30)"],
            ["VoieCommandes", "VoieCommandes [Serial|UDP]", "esclave : voie par laquelle il veut ses commandes, annoncee au maitre"],
            ["ImAlive", "ImAlive <ON|OFF|1|0>", "INTERNE : force le maitre a connecter ses clients ModBus TCP"]
        ]
    end
    sujet = string.toupper(sujet)
    if (sujet == "ENVOIMESSAGEUDP")
        return ["Parametres : <IP> <message> (le message peut contenir des espaces).",
                "Effet : envoie le message en UDP unicast a <IP>, sur le port UDP du module",
                "(udpFonctions.envoiUDP). Exige le service UDP actif (serveur.udp.activation ON),",
                "sinon erreur dans la reponse. Rien n'est sauvegarde. Commande de test.",
                "Exemple : ReglageModbus envoiMessageUDP 192.168.4.2 TEST"]
    elif (sujet == "ENVOIMESSAGTCP")
        return ["Nom exact : envoiMessagTCP (sans 'e' avant TCP, tel que teste dans le code).",
                "Parametres : <IP> <message> (le message peut contenir des espaces).",
                "Effet : connecte le client TCP du module a <IP> (port du serveur TCP du module),",
                "attend 250 ms puis y ecrit <message>. Rien n'est sauvegarde. Commande de test.",
                "Maitre seulement (tcp.id 0, service TCP actif) ; sinon erreur dans la reponse.",
                "Exemple : ReglageModbus envoiMessagTCP 192.168.4.2 TEST"]
    elif (sujet == "BAUDRATEMODBUS")
        return ["Parametre : <debit> en bauds (ex. 9600, 19200).",
                "Effet : execute la commande Tasmota ModbusBaudrate <debit>. Non sauvegarde ici :",
                "le debit du persist (drivers.ModBus.debit) est reapplique au demarrage.",
                "Exemple : ReglageModbus BaudrateModbus 9600"]
    elif (sujet == "RECUPEREBAUDRATECONN16CHANNELS")
        return ["Parametre : <id> = adresse ModBus de la carte 16 relais (ex. 0x01 ou 1).",
                "Effet : envoie directement (hors file) une lecture du registre 0x00FE ;",
                "la reponse arrive dans ModbusReceived (code de debit, voir ci-dessous).",
                "Codes de debit : 0=1200, 1=2400, 2=4800, 3=9600, 4=19200 bauds.",
                "Exemple : ReglageModbus RecupereBaudrateConn16channels 0x01"]
    elif (sujet == "REGLAGEBAUDRATECONN16CHANNELS")
        return ["Parametres : <id> <debit|usine> ; id de 1 a 247 ; debit = 1200, 2400, 4800, 9600, 19200 ;",
                "'usine' = code 5, retour usine (9600). Tout autre debit est refuse.",
                "Reserve au maitre ModBus serie. Ecrit le registre 0x00FE (fonction 0x06) via la file.",
                "Le nouveau debit n'est effectif qu'apres coupure d'alimentation de la carte, puis",
                "le bus doit passer au meme debit (BaudrateModbus). Reglage manuel, une seule carte.",
                "Verification : TesteDebitConn16channels <id> <nouveau debit>.",
                "Exemple : ReglageModbus ReglageBaudrateConn16channels 0x01 19200"]
    elif (sujet == "TESTEDEBITCONN16CHANNELS")
        return ["Parametres : <id> [debit] ; debit par defaut = debit du bus (drivers.ModBus.debit).",
                "Reserve au maitre ModBus serie. Suspend la file, passe le bus au <debit>, lit le",
                "registre de debit de l'esclave <id> puis l'adresse de la carte (diffusion 255,",
                "une seule carte sur le bus), journalise en clair, puis remet le debit du bus.",
                "Dure quelques secondes ; refuse si un test est deja en cours.",
                "Exemple : ReglageModbus TesteDebitConn16channels 1 9600"]
    elif (sujet == "VERIFIECONN16CHANNELS")
        return ["Parametres : [corrige] [<carte>] ; carte par defaut = la premiere Conn16channel active.",
                "Reserve au maitre ModBus serie. Suspend la file, lit le registre de debit a l'ID du",
                "persist ; sans reponse, balaie les debits (bus, puis 19200 -> 1200) en lisant l'ID par",
                "diffusion (une seule carte active). Compare a Conn16channels.<carte>.id et a",
                "drivers.ModBus.debit ; verdict dans le journal (VERIFIE_CONN16).",
                "'corrige' : ecrit le debit (0x00FE) puis l'ID (0x00FF) qui different. Un nouveau debit",
                "n'est effectif qu'apres coupure d'alimentation de la carte : relancer ensuite.",
                "Au boot si Conn16channels.<carte>.verifieAuDemarrage = ON (avec correction).",
                "Exemple : ReglageModbus VerifieConn16channels corrige"]
    elif (sujet == "ACTIVATIONREPONSECMD")
        return ["Parametre : ON ou 1 = l'esclave repond aux commandes ModBus ; OFF ou 0 = muet.",
                "Effet : sauve drivers.ModBus.activationReponseCMD dans le persist.",
                "Exemple : ReglageModbus ActivationReponseCMD OFF"]
    elif (sujet == "RELAISPUSHMQTT")
        return ["Parametre : ON ou 1 = active ; OFF ou 0 = desactive ; absent = affiche l'etat.",
                "Effet : sauve drivers.ModBus.relaisPushMQTT (OFF par defaut). Maitre seulement (id 0).",
                "Chaque push 'ModbusPushUDP' recu d'un esclave est republie tel quel, quel que soit",
                "le verdict du filtre seq, sur tele/<topic>/MODBUSPUSH : {\"ip\": ..., \"msg\": ...}.",
                "Sert a observer les push depuis le reseau maison (sniffeur ModBus, Node-RED) : les",
                "esclaves sont derriere le point d'acces du maitre, leur multicast n'en sort pas.",
                "Exemple : ReglageModbus RelaisPushMQTT ON"]
    elif (sujet == "LECTUREGROUPEE")
        return ["Parametre : ON ou 1 = active ; OFF ou 0 = desactive ; absent = affiche l'etat.",
                "Effet : sauve drivers.ModBus.lectureGroupee (OFF par defaut). Esclave seulement (id > 0).",
                "ON : une lecture 0x04 de plusieurs valeurs uint32 (Count = 2 x n registres) est servie en",
                "entier, valeur i = registre StartAddress + i (analogiques et compteurs actifs), sentinelle",
                "si la mesure n'est pas fraiche ; Count impair, plus de 40 registres ou registre sans",
                "appareil : refus journalise, aucune reponse. OFF : chemin d'avant (une valeur).",
                "Exemple : ReglageModbus LectureGroupee ON"]
    elif (sujet == "PERIODERELEVE")
        return ["Parametre : <s> entier de 5 a 300 ; absent = affiche la valeur.",
                "Effet : sauve drivers.ModBus.periodeReleve (30 s par defaut). Maitre seulement (id 0).",
                "Periode du releve des esclaves TasmotaSlaveModBus ; le chien de garde declare muet un",
                "esclave sans contact depuis 3 periodes. Pris en compte au redemarrage (cron arme au Boot).",
                "Cron '*/s' des secondes : choisir un diviseur de 60 (5, 10, 15, 20, 30) ; au-dela de",
                "59 s, le releve passe une fois par minute.",
                "Exemple : ReglageModbus PeriodeReleve 10"]
    elif (sujet == "VOIECOMMANDES")
        return ["Parametre : Serial ou UDP ; absent = affiche la voie actuelle.",
                "Effet : sauve drivers.ModBus.voieCommandes, la recopie dans la fiche locale de",
                "/json/discovery.json, puis la renvoie aussitot au maitre (ReglageUDP forceEnvoiParams",
                "si esclave, et fiche MQTT retenue si le broker est connecte). Le maitre envoie ensuite",
                "ses commandes a cet esclave par cette voie ; l'esclave repond toujours par la voie",
                "d'arrivee de la requete. Le cable RS485 reste branche : revenir a Serial suffit.",
                "Voir outils_docs/reference_berry/PROTOCOLE_MODBUS.md §9, « Commandes sans fil ».",
                "Exemple : ReglageModbus VoieCommandes UDP"]
    elif (sujet == "IMALIVE")
        return ["INTERNE : envoyee par les esclaves ModBus au maitre (UDP/MQTT) au demarrage,",
                "et par le maitre a lui-meme au boot ; rarement tapee a la main.",
                "Parametre : ON ou 1 ; OFF ou 0 = ne fait rien. Sans effet hors maitre (id 0).",
                "Effet : si ModBus TCP et serveur TCP sont actifs, cree/connecte un client TCP",
                "par esclave (id 1 a 5) publiant une adresse IP dans la table discovery.",
                "Exemple : ReglageModbus ImAlive ON"]
    end
    return nil
end
modbusFonctions.aideReglageModbus = modbusFonctions_aideReglageModbus

#- exemples:
    ReglageModbus envoiMessageUDP 0x01 TEST
    ReglageModbus envoiMessageTCP 192.168.4.2 TEST

    ReglageModbus BaudrateModbus 9600
    ReglageModbus RecupereBaudrateConn16channels 0x01
    ReglageModbus ReglageBaudrateConn16channels 0x01 19200
    ReglageModbus TesteDebitConn16channels 1 9600      => lit le debit et l'adresse de la carte a 9600 bauds, puis revient au debit du bus
    ReglageModbus VerifieConn16channels                => compare l'ID et le debit reels de la carte au persist
    ReglageModbus VerifieConn16channels corrige        => idem, puis ecrit l'ID et le debit du persist dans la carte
    ReglageModbus ActivationReponseCMD ON

    ReglageModbus ImAlive ON
-#
def modbusFonctions_reglageModbus(cmd, idx, payload, payload_json)
    import string
    import json
    import persist
    import gestionFileFolder
    import tcpFonctions
    import diversFonctions

    # Aide en console : ReglageModbus help | help <sous-commande> | sous-commande inconnue
    if diversFonctions.traiteAide("ReglageModbus", payload, modbusFonctions.aideReglageModbus, true)    return    end

    var fonction = false
    var parametres = []                # liste vide (et non false) : parametres.size() plus bas
    var reponse_cmnd = "ReglageModbus: "
    
    # Test   
    modbusFonctions.log("REGLAGE_MODBUS: -------------------- ReglageModbus -------------------", LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log("REGLAGE_MODBUS: cmd=" + str(cmd), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log("REGLAGE_MODBUS: idx=" + str(idx), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log("REGLAGE_MODBUS: payload=" + str(payload), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log("REGLAGE_MODBUS: payload_json=" + str(payload_json), LOG_LEVEL_DEBUG_PLUS)

    # Détermine la fonction appelée et ses paramètres
    if string.find(payload, " ") > - 1
        parametres = string.split(payload , " ", 1)
        fonction = parametres.pop(0)
    else fonction = payload
    end

    modbusFonctions.log("REGLAGE_MODBUS: fonction=" + str(fonction), LOG_LEVEL_DEBUG_PLUS)
	if (parametres.size() > 0)	modbusFonctions.log("REGLAGE_MODBUS: parametre1=" + str(parametres[0]), LOG_LEVEL_DEBUG_PLUS)	end
	if (parametres.size() > 1)	modbusFonctions.log("REGLAGE_MODBUS: parametre2=" + str(parametres[1]), LOG_LEVEL_DEBUG_PLUS)	end

    # Envoi de messages UDP pour test
    if (string.toupper(fonction) == string.toupper("envoiMessageUDP"))
        # Pendant UDP de envoiMessagTCP (2026-10-04) : n'envoyait rien (envoi commente) et lisait
        # parametres[1], qui n'existe jamais (split en 2 : parametres = [<tout le reste>]).
        var reste = (parametres.size() > 0 ? parametres[0] : "")
        var i = string.find(reste, " ")
        if (i <= 0)
            reponse_cmnd += "erreur=syntaxe : envoiMessageUDP <IP> <message>, "
        elif (serveur.find("udp", {}).find("activation", "OFF") != "ON")
            reponse_cmnd += "erreur=service UDP inactif (serveur.udp.activation), "
        else
            import udpFonctions
            udpFonctions.envoiUDP("UniCast", reste[0 .. i - 1], reste[i + 1 ..])
            modbusFonctions.log(string.format("REGLAGE_MODBUS: Données UDP envoyées à %s >>> %s", reste[0 .. i - 1], reste[i + 1 ..]), LOG_LEVEL_DEBUG)
            reponse_cmnd += string.format("envoiUDP=%s, ", reste[0 .. i - 1])
        end
    # Envoi de messages TCP pour test
    elif (string.toupper(fonction) == string.toupper("envoiMessagTCP"))
        # 2026-10-04 : lisait parametres[1], qui n'existe jamais (split en 2 : parametres =
        # [<tout le reste>]), et connectait a "<IP> <message>" -> exception a chaque appel.
        var reste = (parametres.size() > 0 ? parametres[0] : "")
        var i = string.find(reste, " ")
        var client = tcpFonctions.etat()["client"]
        if (i <= 0)
            reponse_cmnd += "erreur=syntaxe : envoiMessagTCP <IP> <message>, "
        elif (client == nil)
            reponse_cmnd += "erreur=pas de client TCP (maitre seulement, service TCP actif), "
        else
            var ip = reste[0 .. i - 1]
            var message = reste[i + 1 ..]
            modbusFonctions.log(string.format("REGLAGE_MODBUS: Ouverture connexion TCP sur le port %i: %s",
                                                tcpFonctions.etat()["port"], client.connect(ip, tcpFonctions.etat()["port"]) ? "OK" : "Echec"), LOG_LEVEL_DEBUG_PLUS)

            # Si le client est connecté & socket disponible
            if (client.listening() && client.connected())
                tasmota.delay(250)
                modbusFonctions.log(string.format("REGLAGE_MODBUS: Données ModBus TCP envoyées à %s >>> %s", ip, message), LOG_LEVEL_DEBUG)
                client.write(message)
                reponse_cmnd += string.format("envoiTCP=%s, ", ip)
            else
                reponse_cmnd += string.format("erreur=connexion TCP a %s impossible, ", ip)
            end
        end
    # Régle BaudRate de la liaison ModBus ModBus
    elif (string.toupper(fonction) == string.toupper("BaudrateModbus"))
        tasmota.cmd(string.format("ModbusBaudrate %s", str(parametres[0])))
    # Récupération du BaudRate de la liaison ModBus Série avec le Connecteur 16 channels
    elif (string.toupper(fonction) == string.toupper("RecupereBaudrateConn16channels"))
        tasmota.cmd(string.format("ModBusSend {\"deviceaddress\": %s, \"functioncode\": 3, \"startaddress\": 0xFE, \"type\":\"uint16\", \"count\":1}", str(parametres[0])))
    # Règle BaudRate de la liaison ModBus Série avec le Connecteur 16 channels
    elif (string.toupper(fonction) == string.toupper("ReglageBaudrateConn16channels"))
        reponse_cmnd += modbusFonctions.reglageDebitConn16(parametres) + ", "
    # Teste le debit de la carte 16 relais sans casser la file du maitre (voir testeDebitConn16)
    elif (string.toupper(fonction) == string.toupper("TesteDebitConn16channels"))
        var args = string.split(parametres[0], " ")
        var debit = size(args) > 1 ? int(args[1]) : nil
        reponse_cmnd += modbusFonctions.testeDebitConn16(int(args[0]), debit) + ", "
    # Verifie l'ID et le debit de la carte 16 relais contre le persist ; 'corrige' les ecrit (voir verifieConn16)
    elif (string.toupper(fonction) == string.toupper("VerifieConn16channels"))
        var corrige = false
        var nomCarte = nil
        for a: (parametres.size() > 0 ? string.split(parametres[0], " ") : [])
            if (string.tolower(a) == "corrige")    corrige = true
            elif (a != "")                         nomCarte = a
            end
        end
        reponse_cmnd += modbusFonctions.verifieConn16(corrige, nomCarte) + ", "
    # (Des)active la réponse de l'esclave aux commandes ModBus
    elif (string.toupper(fonction) == string.toupper("ActivationReponseCMD"))
        # Adapte le paramètre
        parametres[0] = (parametres[0] == "1" ? "ON" : (parametres[0] == "0" ? "OFF" : parametres[0]))

        # Sauvegarde le paramètre
        drivers["ModBus"]["activationReponseCMD"] = parametres[0]
        persist.save(true)   # true : modif imbriquee, save() seul n'ecrit rien (persist.be:91-92)
    # Maitre : (des)active la copie MQTT des push esclaves (voir relaiePushMQTT) ; sans parametre, lit l'etat
    elif (string.toupper(fonction) == string.toupper("RelaisPushMQTT"))
        var valeur = (parametres.size() > 0 ? string.toupper(parametres[0]) : "")
        valeur = (valeur == "1" ? "ON" : (valeur == "0" ? "OFF" : valeur))
        if (valeur == "ON" || valeur == "OFF")
            drivers["ModBus"]["relaisPushMQTT"] = valeur
            persist.save(true)
        elif (valeur != "")
            reponse_cmnd += "erreur=parametre ON, OFF, 1 ou 0, "
        end
        reponse_cmnd += string.format("relaisPushMQTT=%s, ", drivers["ModBus"].find("relaisPushMQTT", "OFF"))
        if (drivers["ModBus"].find("id", 99) != 0)    reponse_cmnd += "sans effet hors maitre (id 0), "    end
    # Esclave : (des)active la lecture groupee 0x04 (voir sertGroupe) ; sans parametre, lit l'etat
    elif (string.toupper(fonction) == string.toupper("LectureGroupee"))
        var valeur = (parametres.size() > 0 ? string.toupper(parametres[0]) : "")
        valeur = (valeur == "1" ? "ON" : (valeur == "0" ? "OFF" : valeur))
        if (valeur == "ON" || valeur == "OFF")
            drivers["ModBus"]["lectureGroupee"] = valeur
            persist.save(true)
        elif (valeur != "")
            reponse_cmnd += "erreur=parametre ON, OFF, 1 ou 0, "
        end
        reponse_cmnd += string.format("lectureGroupee=%s, ", drivers["ModBus"].find("lectureGroupee", "OFF"))
        if (drivers["ModBus"].find("id", 99) == 0)    reponse_cmnd += "sans effet sur le maitre (id 0), "    end
    # Maitre : periode du releve des esclaves (modBus_TasmotaSlaveModBus.periodeReleve) ; sans parametre, lit la valeur
    elif (string.toupper(fonction) == string.toupper("PeriodeReleve"))
        var valeur = (parametres.size() > 0 ? parametres[0] : "")
        if (valeur != "" && str(int(valeur)) == valeur && int(valeur) >= 5 && int(valeur) <= 300)
            drivers["ModBus"]["periodeReleve"] = int(valeur)
            persist.save(true)
        elif (valeur != "")
            reponse_cmnd += "erreur=parametre entier de 5 a 300 (s), "
        end
        reponse_cmnd += string.format("periodeReleve=%s s (pris en compte au redemarrage), ", str(drivers["ModBus"].find("periodeReleve", 30)))
        if (drivers["ModBus"].find("id", 99) != 0)    reponse_cmnd += "sans effet hors maitre (id 0), "    end
    # Esclave : voie de ses commandes, annoncee au maitre par sa fiche discovery (voir reglageVoieCommandes)
    elif (string.toupper(fonction) == string.toupper("VoieCommandes"))
        reponse_cmnd += modbusFonctions.reglageVoieCommandes(parametres) + ", "
    # Force le Client ModBus TCP (Maitre ModBus: id == 0) à se connecter au serveur TCP de ce module (utile si le client ne s'est pas encore connecté ou a perdu la connexion)
    elif (string.toupper(fonction) == string.toupper("ImAlive") && drivers["ModBus"].find("id", 99) == 0)
        # Adapte le paramètre
        parametres[0] = (parametres[0] == "1" ? "ON" : (parametres[0] == "0" ? "OFF" : parametres[0]))
        if (parametres[0] == "OFF")     return     end

        # Paramétrage Clients et Serveur ModBus TCP si activé
        if (drivers["ModBus"]["typeComm"].find("TCP", "OFF") == "ON" && serveur["tcp"].find("activation", "OFF") == "ON")
            # Un client TCP par esclave ModBus du groupe qui publie un serveur ModBus TCP.
            # Corrige le 2026-09-30 : la boucle lisait la fiche du maitre LUI-MEME et cherchait
            # une cle "maitre" un niveau trop bas -> avec la vraie table, aucun client n'etait cree.
            for fiche: modbusFonctions.fichesModbus()
                var id = fiche["ModBus"].find("id", 0)
                var IP = isinstance(fiche["ModBus"].find("TCP", nil), map) ? str(fiche["ModBus"]["TCP"].find("IPAddress", "")) : ""
                if (id == 0 || IP == "")    continue    end         # le maitre, ou un esclave sans ModBus TCP

                # Crée l'instance du client APRES avoir lu l'id de l'esclave (corrige le
                # 2026-09-29) : elle etait creee en tete de boucle avec l'id de
                # l'iteration PRECEDENTE (0 au 1er tour) -> clients[id] restait nil et
                # '.connected()' levait une exception. Tableau : esclaves id 1 a 5.
                if (id < 1 || id >= size(modbusFonctions.etat()["clients"]))
                    tcpFonctions.log(string.format("REGLAGE_MODBUS: id d'esclave ModBus %i hors limites (1 a %i) !", id, size(modbusFonctions.etat()["clients"]) - 1), LOG_LEVEL_ERREUR)
                    continue
                end
                if (modbusFonctions.etat()["clients"][id] == nil)     modbusFonctions.etat()["clients"][id] = tcpclientasync()      end

                # Vérifie la connexion TCP
                if (!modbusFonctions.etat()["clients"][id].connected())
                    # Connecte le client au serveur TCP
                    tcpFonctions.log(string.format("REGLAGE_MODBUS: Ouverture connexion TCP [%s] sur le port %i: %s",
                                                                IP, tcpFonctions.etat()["port"], modbusFonctions.etat()["clients"][id].connect(IP, tcpFonctions.etat()["port"]) ? "OK" : "Echec"), LOG_LEVEL_DEBUG_PLUS)

                    tasmota.delay(250)
                else tcpFonctions.log(string.format("REGLAGE_MODBUS: Le client ModBus TCP est déjà connecté à l'esclave ModBus %i [%s]", id, IP), LOG_LEVEL_DEBUG_PLUS)
                end
            end
        end
    end

    # Commande réussie
    # Réponse à la commande
    reponse_cmnd += "OK"
    tasmota.resp_cmnd(json.dump(reponse_cmnd))
end
modbusFonctions.reglageModbus = modbusFonctions_reglageModbus

# ReglageModbus VoieCommandes [Serial|UDP] (2026-10-15, PROTOCOLE_MODBUS.md §9 « Commandes sans
# fil », M0). C'est l'ESCLAVE qui declare sa voie ; le maitre la lit dans la fiche discovery. La
# fiche locale est construite au Wi-Fi#Connected (discoveryFonctions) puis relue par
# forceEnvoiParams : sans la recopie ci-dessous, le changement n'atteindrait le maitre qu'au
# prochain redemarrage. Seule la fiche du role ACTUEL est touchee (meme regle que
# discoveryFonctions.roleLocal et forceEnvoiParams) : republier une fiche perimee restee sous
# notre MAC (carte reaffectee) la ressusciterait chez le maitre. Retourne le texte de reponse.
def modbusFonctions_reglageVoieCommandes(parametres)
    import string
    import json
    import persist
    import mqtt
    import gestionFileFolder

    var valeur = (size(parametres) > 0 ? string.toupper(parametres[0]) : "")
    var voie = (valeur == "SERIAL" ? "Serial" : (valeur == "UDP" ? "UDP" : nil))
    if (voie == nil)
        var actuelle = drivers["ModBus"].find("voieCommandes", "Serial")
        return (valeur == "" ? "" : "erreur=parametre Serial ou UDP, ") + "voieCommandes=" + actuelle
    end

    drivers["ModBus"]["voieCommandes"] = voie
    persist.save(true)   # true : modif imbriquee, save() seul n'ecrit rien (persist.be:91-92)

    var idUdp = serveur.find("udp", {}).find("id", 99)
    var role = (idUdp == 0 ? "maitre" : "esclave" + str(idUdp))
    var mac = string.replace(str(serveur.find("adresseMAC", "")), ":", "")
    var fiche = nil
    try
        var table = json.load(gestionFileFolder.readFile("/json/discovery.json"))   # absent -> nil
        if (isinstance(table, map) && isinstance(table.find(mac), map) && isinstance(table[mac].find(role), map) &&
            isinstance(table[mac][role].find("ModBus"), map))
            fiche = table[mac][role]
            fiche["ModBus"]["voieCommandes"] = voie
            gestionFileFolder.writeFile("/json/discovery.json", json.dump(table))
        end
    except .. as error, message
        modbusFonctions.log(string.format("REGLAGE_VOIE_COMMANDES_ERREUR: fiche discovery non mise a jour : %s --> %s", error, message), LOG_LEVEL_ERREUR)
    end
    if (fiche == nil)
        modbusFonctions.log(string.format("REGLAGE_VOIE_COMMANDES: pas de fiche '%s' dans discovery.json : la voie partira au prochain Wi-Fi#Connected", role), LOG_LEVEL_ERREUR)
    else
        # Renvoi immediat au maitre, par les deux canaux de la fiche (UDP ImAlive, MQTT retenu)
        if (idUdp > 0 && serveur.find("udp", {}).find("activation", "OFF") == "ON")
            tasmota.cmd("ReglageUDP forceEnvoiParams ON", boolMute)
        end
        if (mqtt.connected())
            mqtt.publish(string.format("tasmota/discovery/%s/%s", mac, role), json.dump(fiche), true)
        end
    end
    modbusFonctions.log(string.format("REGLAGE_VOIE_COMMANDES: commandes ModBus attendues par la voie %s", voie), LOG_LEVEL_INFO)
    return "voieCommandes=" + voie
end
modbusFonctions.reglageVoieCommandes = modbusFonctions_reglageVoieCommandes

# Règles sur changement d'état lors du démarrage de Tasmota
def modbusFonctions_changementEtatDemarrage(value, trigger, msg)
    import string
    import mqtt
    import json
    import tcpFonctions
    import gestionFileFolder
    import udpFonctions

	# Test
	modbusFonctions.log("MODBUS_CHGT_ETAT_DEMARRAGE: -------------------- modBus changementEtatDemarrage -------------------", LOG_LEVEL_DEBUG_PLUS)
	modbusFonctions.log("MODBUS_CHGT_ETAT_DEMARRAGE: value=" + str(value), LOG_LEVEL_DEBUG_PLUS)				# value=SINGLE
	modbusFonctions.log("MODBUS_CHGT_ETAT_DEMARRAGE: trigger=" + str(trigger), LOG_LEVEL_DEBUG_PLUS)			# trigger=Button1
	modbusFonctions.log("MODBUS_CHGT_ETAT_DEMARRAGE: msg=" + str(msg), LOG_LEVEL_DEBUG_PLUS)					# msg={'Button1': {'Action': SINGLE}}
	
    if (type(value) == "instance")
		for cle: value.keys()
			value = value[cle]
		end
	end

    tasmota.yield()

	# Lorsque la connexion Wi-Fi est change
	if (trigger == "Wifi")
        if msg["WIFI"].find("Connected", 0)
        elif msg["WIFI"].find("Disonnected", 0)
        end
	# Init: Se produit une fois après le redémarrage avant que le Wi-Fi et MQTT ne soient initialisés
    # Boot: Se déclenche après la connexion du Wi-Fi et de MQTT (si activé)
    # Save: Avant redemarrage de tasmota
	elif (trigger == "System")
        if msg[trigger].find("Init", 0)
        elif msg[trigger].find("Boot", 0)
            # Maitre : verifie, et corrige, l'ID et le debit de la carte 16 relais si son bloc du
            # persist porte verifieAuDemarrage = ON. Avant le 1er sondage (15 s, modBus_Conn16channels).
            if (drivers["ModBus"].find("id", 99) == 0)
                var groupe = drivers["ModBus"].find("environnement", {}).find("Conn16channels", {})
                for cle: groupe.keys()
                    var c = groupe[cle]
                    if (type(c) != "instance" || c.find("activation", "OFF") != "ON" || c.find("verifieAuDemarrage", "OFF") != "ON")    continue    end
                    # Fermeture creee HORS de la boucle (verifieConn16Differee) : 'break' ne referme pas
                    # les variables capturees dans la boucle -> le minuteur lisait une variable declaree
                    # plus loin (une map) au lieu du nom de la carte (type_error au boot, 2026-10-06)
                    modbusFonctions.armeTimer(2000, modbusFonctions.verifieConn16Differee(cle), "verifieConn16_boot")
                    break
                end
            end

            # Paramétrage Clients et Serveur ModBus TCP si activé
            if (drivers["ModBus"]["typeComm"].find("TCP", "OFF") == "ON" && serveur["tcp"].find("activation", "OFF") == "ON")
                # Active les instances clients ModBus TCP (Si TCP activé & Maitre ModBus id = 0)
                if (drivers["ModBus"]["id"] == 0)
                    modbusFonctions.log("MODBUS_CHGT_ETAT_DEMARRAGE: Initialisation des instances Clients ModBus TCP !", LOG_LEVEL_DEBUG)

                    # Si maitre ModBus (id == 0) ==> Se connecte en tant que client TCP à l'esclave ModBus
                    tasmota.cmd("ReglageModbus ImAlive ON", boolMute)
                # Envoi une commande en UDP ou MQTT pour avertir le Client ModBus TCP de se connecter à ce serveur TCP (Si TCP activé & Esclave ModBus id > 0)
                elif (serveur["udp"].find("activation", "OFF") == "ON" &&drivers["ModBus"]["id"] > 0)
                    modbusFonctions.log("MODBUS_CHGT_ETAT_DEMARRAGE: Force le Client ModBus TCP de se connecter à ce serveur !", LOG_LEVEL_DEBUG)

                    # L'esclave renvoie au maitre ses paramètres par UDP MultiCast
                    var message = string.format("tele/%s/%s %s ON", serveur["mqtt"]["topic"], "ReglageModbus", "ImAlive")

                    # UDP Envoi Esclave -> Maitre
                    # udpFonctions.envoiUDP("UniCast", "192.168.0.43", message)	# UniCast
                    udpFonctions.envoiUDP("MultiCast", "", message)				# MultiCast

                    tasmota.set_timer(diverses["telePeriod"] * 1000, def()  
                                                                        modbusFonctions.log("MODBUS_CHGT_ETAT_DEMARRAGE: Force le Client ModBus TCP à vérifier sa connexion à ce serveur !", LOG_LEVEL_DEBUG)
                                                                        message = string.format("tele/%s/%s %s ON", serveur["mqtt"]["topic"], "ReglageModbus", "ImAlive")
                                                                        udpFonctions.envoiUDP("MultiCast", "", message)				# MultiCast
                                                                    end)
                end
            end

        elif msg[trigger].find("Save", 0)
        end
	# Se déclenche après la connexion MQTT (si activé)
    elif (trigger == "Mqtt")
        if msg["MQTT"].find("Connected", 0)
        elif msg["MQTT"].find("Disconnected", 0)
        end
	# Se déclenche un évènement sur les heures et la synchronisation NTP (si activé)
    elif (trigger == "Time")
        # A chaque fois que le NTP est initialisé et l'heure synchronisée
        if type(msg["Time"]) == "instance"
            if msg["Time"].find("Initialized", 0)
            # A chaque heure, quand le système NTP est synchronisé
            elif msg["Time"].find("Set", 0)
            end
        end
    end
end
modbusFonctions.changementEtatDemarrage = modbusFonctions_changementEtatDemarrage

# Fonction d'envoi de messages ModBus sur les différentes voies: Série RS485 / TCP / UDP
# ============================================================================
# File d'attente FIFO du maitre ModBus (RS485). Point d'entree : enfileMsg().
# Un seul message en vol ; le suivant part a la reception (termineEnVol) ou au
# timeout (surTimeout). Corrige : perte par collision de nom de timer, absence
# d'ordre FIFO, flag leve par timeout pendant qu'une reponse arrive.
# ============================================================================

# Vrai pour une LECTURE (0x01 a 0x04) : rejouable sans effet, donc dedoublonnable.
def modbusFonctions_estLecture(paramMSG)
    var fc = int(paramMSG.find("FunctionCode", 0)) & 0x7F
    return fc >= 0x01 && fc <= 0x04
end
modbusFonctions.estLecture = modbusFonctions_estLecture

# Deux lectures identiques : meme esclave, meme code, meme registre, meme quantite.
def modbusFonctions_memeLecture(a, b)
    return a.find("DeviceAddress") == b.find("DeviceAddress") && a.find("FunctionCode") == b.find("FunctionCode") &&
           a.find("StartAddress") == b.find("StartAddress") && a.find("Count", 1) == b.find("Count", 1)
end
modbusFonctions.memeLecture = modbusFonctions_memeLecture

# Enfile un message a envoyer, puis tente de pomper la file. Retourne true s'il est enfile.
# Borne (2026-09-29, audit G3) : un esclave muet coute jusqu'a MAX_TENTATIVES x timeout par
# requete, et le releve re-enfilait tout toutes les 30 s -> file sans limite, RAM qui croit,
# commandes retardees de minutes. Desormais :
#   - une LECTURE identique a une lecture deja en file (ou en vol) n'est pas re-enfilee ;
#   - file pleine (MAX_FILE) : une lecture est ecartee ; une ECRITURE (commande de relai...)
#     passe toujours, en evincant la plus ancienne lecture en attente.
def modbusFonctions_enfileMsg(paramMSG, typeMsg, voie)
    import string

    if (voie == nil)    voie = "Serial"    end

    var file = modbusFonctions.etat()["queue"]
    var lecture = modbusFonctions.estLecture(paramMSG)

    if (lecture)
        var enVol = modbusFonctions.etat()["enVol"]
        if (enVol != nil && modbusFonctions.memeLecture(enVol["paramMSG"], paramMSG))    return false    end
        for item: file
            if (modbusFonctions.memeLecture(item["paramMSG"], paramMSG))
                modbusFonctions.log(string.format("ENFILE_MSG: lecture deja en file (esclave %s, registre %s), ignoree",
                                                  str(paramMSG.find("DeviceAddress")), str(paramMSG.find("StartAddress"))), LOG_LEVEL_DEBUG_PLUS)
                return false
            end
        end
    end

    if (size(file) >= modbusFonctions.MAX_FILE)
        if (lecture)
            modbusFonctions.log(string.format("ENFILE_MSG: file pleine (%i), lecture ecartee (esclave %s, registre %s)",
                                              size(file), str(paramMSG.find("DeviceAddress")), str(paramMSG.find("StartAddress"))), LOG_LEVEL_ERREUR)
            return false
        end
        var i = 0
        while (i < size(file))
            if (modbusFonctions.estLecture(file[i]["paramMSG"]))
                file.remove(i)
                modbusFonctions.log("ENFILE_MSG: file pleine, plus ancienne lecture evincee au profit d'une ecriture", LOG_LEVEL_ERREUR)
                break
            end
            i += 1
        end
    end

    modbusFonctions.placeEnFile({"paramMSG": paramMSG, "typeMsg": typeMsg, "tentatives": 0, "voie": voie}, false)
    modbusFonctions.pompeQueue()
    return true
end
modbusFonctions.enfileMsg = modbusFonctions_enfileMsg

# Priorite aux commandes (2026-10-10) : une ECRITURE (commande de relai...) passe devant
# toutes les lectures en attente, dans l'ordre d'arrivee des ecritures entre elles. Avant, la
# file etait FIFO pure : un clic attendait derriere le releve (constate : 9 s de retard, plus
# de 16 s par lecture d'un esclave muet). 'renvoi' = message deja tente (sans reponse) :
# une ecriture repart en tete, une lecture repart devant les autres lectures, jamais devant
# une ecriture.
def modbusFonctions_placeEnFile(item, renvoi)
    var file = modbusFonctions.etat()["queue"]
    if (renvoi && !modbusFonctions.estLecture(item["paramMSG"]))
        file.insert(0, item)
        return
    end
    var rang = 0          # rang de la premiere lecture = fin des ecritures en attente
    while (rang < size(file) && !modbusFonctions.estLecture(file[rang]["paramMSG"]))    rang += 1    end
    if (modbusFonctions.estLecture(item["paramMSG"]) && !renvoi)
        file.push(item)
    else
        file.insert(rang, item)
    end
end
modbusFonctions.placeEnFile = modbusFonctions_placeEnFile

# Demande l'envoi de la tete de file. L'envoi est TOUJOURS differe (2026-10-10) : appele
# depuis la regle ModbusReceived (termineEnVol), un ModBusSend immediat s'execute DANS
# ModbusBridgeHandle (xdrv_63), qui remet ensuite modbusBridge.deviceAddress a 0 en sortant.
# La reponse a ce nouvel envoi etait alors jetee sans aucun log (USE_MODBUS_BRIDGE_TCP :
# 'nodataexpected' -> return muet) : 61 reponses sur 222 perdues, chacune payee d'un timeout
# et d'un renvoi (les 'pointes a 6 s' de la cuve, qui repond en fait en 0,3 s).
def modbusFonctions_pompeQueue()
    modbusFonctions.armeTimer(0, / -> modbusFonctions.envoieTete(), "modbus_envoi")
end
modbusFonctions.pompeQueue = modbusFonctions_pompeQueue

# Envoie la tete de file si le canal est libre (un seul message en vol).
def modbusFonctions_envoieTete()
    import json

    # La file ne concerne que le maitre (id == 0) : lui seul serialise le bus RS485.
    if (drivers["ModBus"].find("id", 99) != 0)  return end
    if (modbusFonctions.etat().find("pause", false))     return end       # test de debit en cours : le bus est prete
    if (modbusFonctions.etat()["enVol"] != nil)           return end       # un message attend deja sa reponse
    if (size(modbusFonctions.etat()["queue"]) == 0)       return end       # rien a envoyer

    var item = modbusFonctions.etat()["queue"][0]
    modbusFonctions.etat()["queue"].remove(0)
    modbusFonctions.etat()["enVol"] = item

    # Voie UDP (2026-10-17, M2) : UniCast a l'IP de l'esclave, numero de transaction (tid, M3)
    if (item.find("voie", "Serial") == "UDP")
        modbusFonctions.envoieTeteUDP(item)
        return
    end

    var reponse = tasmota.cmd("ModBusSend " + json.dump(item["paramMSG"]), boolMute)

    # Echec d'envoi : on relache, on remet en tete (retry borne) avec un petit backoff.
    if (reponse.find("ModbusSend", "") == "Failed")
        modbusFonctions.log("POMPE_QUEUE: ModBusSend=Echec -> renvoi programme", LOG_LEVEL_DEBUG_PLUS)
        modbusFonctions.echecEnvoi(item)
        return
    # Commande malformee : inutile de reessayer, on la jette et on avance.
    # NB : le pont repond AUSSI "Command Error" quand il est encore occupe (commande mise de
    # cote, envoyee plus tard) : d'ou la marge MARGE_TIMEOUT_MS sur le timer de timeout.
    elif (reponse.find("Command", "") == "Error")
        modbusFonctions.log(f"POMPE_QUEUE: commande ModBus invalide, jetee : {json.dump(item['paramMSG']):s}", LOG_LEVEL_ERREUR)
        modbusFonctions.etat()["enVol"] = nil
        modbusFonctions.pompeQueue()
        return
    end

    # Envoye : on arme UN timer de timeout (nom UNIQUE, plus de collision par StartAddress).
    modbusFonctions.log("POMPE_QUEUE: ModBusSend envoye, attente de la reponse", LOG_LEVEL_DEBUG_PLUS)
    # Delai du pont + marge : le pont doit avoir rendu la main avant le message suivant.
    modbusFonctions.armeTimer(int(drivers["ModBus"].find("timeoutReponse", 1000)) + modbusFonctions.MARGE_TIMEOUT_MS, / -> modbusFonctions.surTimeout(), "modbus_timeout")
end
modbusFonctions.envoieTete = modbusFonctions_envoieTete

# Echec d'ENVOI du message en vol (pont serie qui refuse, aucune IP pour l'UDP...) : on relache le
# canal, puis renvoi borne avec un petit backoff, ou abandon journalise.
def modbusFonctions_echecEnvoi(item)
    modbusFonctions.etat()["enVol"] = nil
    item["tentatives"] += 1
    if (item["tentatives"] < modbusFonctions.MAX_TENTATIVES)
        modbusFonctions.placeEnFile(item, true)
        modbusFonctions.armeTimer(200, / -> modbusFonctions.pompeQueue(), "modbus_repompe")
    else
        modbusFonctions.log("POMPE_QUEUE: abandon d'un message apres " + str(modbusFonctions.MAX_TENTATIVES) + " tentatives d'envoi", LOG_LEVEL_ERREUR)
        modbusFonctions.pompeQueue()
    end
end
modbusFonctions.echecEnvoi = modbusFonctions_echecEnvoi

# Emission UDP de la tete de file (2026-10-17, PROTOCOLE_MODBUS.md §9, M2 + M3) : "ModbusUDP <tid> <hexa>"
# en UniCast a l'IP de l'esclave (ipDe). Le tid est attribue au PREMIER envoi et garde pour les renvois :
# une reponse tardive au 1er essai acquitte le meme item, celle d'un item precedent est rejetee
# (apparieReponse). Delai : timeoutReponseUDP (la cuve repond en 0,3 s), sans la marge du pont serie.
def modbusFonctions_envoieTeteUDP(item)
    import udpFonctions
    import json
    import string

    var adresse = item["paramMSG"].find("DeviceAddress")
    var ip = modbusFonctions.ipDe(adresse)
    if (ip == nil)
        modbusFonctions.log(string.format("POMPE_QUEUE: aucune IP connue pour l'esclave d'ID=%s (voie UDP) : message non envoye", str(adresse)), LOG_LEVEL_ERREUR)
        modbusFonctions.echecEnvoi(item)
        return
    end
    if (item.find("tid") == nil)
        modbusFonctions.etat()["tid"] = (modbusFonctions.etat()["tid"] + 1) % 256
        item["tid"] = modbusFonctions.etat()["tid"]
    end
    # prepareTrame complete la map qu'il recoit (FunctionName, Automatique...) : une COPIE, pour que
    # l'item garde son paramMSG d'origine (renvois, et ModBusSend s'il repassait en serie).
    # Une requete de LECTURE n'a pas de valeurs : le releve la construit avec "Values": 0 (un entier,
    # forme acceptee par ModBusSend), d'autres sans "Values" ; prepareTrame attend une liste.
    var p = json.load(json.dump(item["paramMSG"]))
    if (!isinstance(p.find("Values"), list))    p["Values"] = []    end
    var trame = modbusFonctions.prepareTrame(p, "Commande")
    var message = string.format("ModbusUDP %i %s", item["tid"], trame.tohex())
    modbusFonctions.log(string.format("POMPE_QUEUE: envoi UDP a l'esclave d'ID=%s (%s, IP %s) : %s", str(adresse), ip[1], ip[0], message), LOG_LEVEL_DEBUG_PLUS)
    if (!udpFonctions.envoiUDP("UniCast", ip[0], message))
        # Un echec se logue en erreur (charte des logs) : chaque refus, pas seulement l'abandon apres
        # MAX_TENTATIVES (echecEnvoi), pour retrouver les essais rates une fois le debug eteint.
        modbusFonctions.log(string.format("POMPE_QUEUE: envoi UDP refuse vers %s -> renvoi programme", ip[0]), LOG_LEVEL_ERREUR)
        modbusFonctions.echecEnvoi(item)
        return
    end
    modbusFonctions.armeTimer(int(drivers["ModBus"].find("timeoutReponseUDP", modbusFonctions.TIMEOUT_UDP_DEFAUT)), / -> modbusFonctions.surTimeout(), "modbus_timeout")
end
modbusFonctions.envoieTeteUDP = modbusFonctions_envoieTeteUDP

# Acquitte le message en vol. Appele par les handlers recupereReponse* (ok=true) ou
# par surTimeout (ok=false). Retire/renvoie le message puis pompe le suivant.
def modbusFonctions_termineEnVol(ok)
    import string

    modbusFonctions.desarmeTimer("modbus_timeout")
    var item = modbusFonctions.etat()["enVol"]
    modbusFonctions.etat()["enVol"] = nil
    if (item != nil)
        var adresse = item["paramMSG"].find("DeviceAddress")
        var serie = (item.find("voie", "Serial") != "UDP")             # meme choix de voie qu'envoieTete
        if (ok)
            modbusFonctions.noteContactBus(adresse)
            if (serie)    modbusFonctions.noteBusActif(adresse)    end
        else
            item["tentatives"] += 1
            var muet = modbusFonctions.estMuet(adresse)
            # Esclave muet : UNE seule tentative, lecture comme commande (2026-10-10)
            if (!muet && item["tentatives"] < modbusFonctions.MAX_TENTATIVES)
                modbusFonctions.placeEnFile(item, true)                   # pas de reponse -> renvoi (ecriture en tete)
            else
                # La sonde d'un esclave deja muet echoue a chaque releve : en debug seulement.
                # Une COMMANDE perdue reste une erreur, muet ou non.
                var niveau = (muet && modbusFonctions.estLecture(item["paramMSG"])) ? LOG_LEVEL_DEBUG : LOG_LEVEL_ERREUR
                modbusFonctions.log(string.format("TERMINE_EN_VOL: abandon d'un message sans reponse apres %i tentative(s) (esclave %s%s)",
                                                  item["tentatives"], str(adresse), muet ? ", muet" : ""), niveau)
                modbusFonctions.noteAbandon(adresse)
                if (serie)    modbusFonctions.noteBusMuet(adresse)    end
            end
        end
    end
    modbusFonctions.pompeQueue()
end
modbusFonctions.termineEnVol = modbusFonctions_termineEnVol

#- ESCLAVE MUET (2026-10-10) - decide par la file elle-meme, qui connait l'adresse de chaque message.
    Declaration : SEUIL_MUET messages de suite abandonnes sans reponse (2 -> ~33 s au timeout de
        5 s, au lieu des 90 a 120 s du chien de garde). Ses lectures en attente sont retirees.
    Effet : plus aucun renvoi, lecture comme commande (une commande part UNE fois : si l'esclave
        est revenu, elle s'execute et sa reponse leve l'etat muet). Le releve des ESP32 n'en
        envoie qu'une sonde par cycle (modBus_TasmotaSlaveModBus.releveEsclaves).
    Duree : jusqu'au premier contact, reponse appariee (termineEnVol) ou push accepte
        (TasmotaSlaveModBus.noteContact).
    Le chien de garde des drivers garde son role : passer les etats constates a 'inconnu'.
-#
def modbusFonctions_estMuet(adresse)
    return modbusFonctions.etat()["muets"].find(adresse, false)
end
modbusFonctions.estMuet = modbusFonctions_estMuet

def modbusFonctions_noteContactBus(adresse)
    import string
    if (adresse == nil)    return    end
    var etat = modbusFonctions.etat()
    if (etat["abandonsSuite"].contains(adresse))    etat["abandonsSuite"].remove(adresse)    end
    if (etat["muets"].find(adresse, false))
        etat["muets"].remove(adresse)
        modbusFonctions.log(string.format("ESCLAVE_MUET: l'esclave d'ID=%i repond de nouveau, renvois retablis", adresse), LOG_LEVEL_INFO)
    end
end
modbusFonctions.noteContactBus = modbusFonctions_noteContactBus

def modbusFonctions_noteAbandon(adresse)
    import string
    if (adresse == nil)    return    end
    var etat = modbusFonctions.etat()
    var nb = etat["abandonsSuite"].find(adresse, 0) + 1
    etat["abandonsSuite"][adresse] = nb
    if (etat["muets"].find(adresse, false) || nb < modbusFonctions.SEUIL_MUET)    return    end

    etat["muets"][adresse] = true
    var file = etat["queue"]
    var retirees = 0
    var i = 0
    while (i < size(file))
        if (file[i]["paramMSG"].find("DeviceAddress") == adresse && modbusFonctions.estLecture(file[i]["paramMSG"]))
            file.remove(i)
            retirees += 1
        else
            i += 1
        end
    end
    modbusFonctions.log(string.format("ESCLAVE_MUET: esclave d'ID=%i declare muet apres %i messages abandonnes de suite : plus de renvoi, %i lecture(s) en attente retiree(s)",
                                      adresse, nb, retirees), LOG_LEVEL_ERREUR)
end
modbusFonctions.noteAbandon = modbusFonctions_noteAbandon

#- BUS SERIE MUET (2026-10-24) - la carte 16 relais repond toujours : un message abandonne sur elle est suspect.
    Constate le 2026-10-24 (05:46:00 -> 05:46:56, tas libre du P4 a 53 Ko) : 9 ModBusSend acceptes par le
        pont ('Done') et AUCUN octet sur le bus (sniffeur), la carte relais elle-meme sans reponse. Cause non
        trouvee : ce detecteur date la prochaine occurrence, sans rien corriger.
    Une erreur par episode, avec l'anciennete de la derniere reponse serie (tous esclaves) et le tas libre :
        grande anciennete = plus rien ne passe en serie (emission du maitre) ; petite = la carte seule.
    Fin d'episode : la carte relais repond ; le compte des reponses des autres esclaves serie entre-temps
        departage de meme (0 = bus muet).
-#
def modbusFonctions_noteBusActif(adresse)
    import string
    var etat = modbusFonctions.etat()
    etat["derniereReponseSerie"] = tasmota.millis()
    var episode = etat["busMuet"]
    if (episode == nil)    return    end
    if (adresse != episode["adresse"])
        episode["autres"] += 1
        return
    end
    etat["busMuet"] = nil
    modbusFonctions.log(string.format("BUS_SERIE_MUET: la carte 16 relais d'ID=%i repond de nouveau apres %i s ; %i reponse(s) d'autres esclaves serie entre-temps (0 = bus serie muet)",
                                      adresse, (tasmota.millis() - episode["ms"]) / 1000, episode["autres"]), LOG_LEVEL_INFO)
end
modbusFonctions.noteBusActif = modbusFonctions_noteBusActif

def modbusFonctions_noteBusMuet(adresse)
    import string
    var etat = modbusFonctions.etat()
    if (adresse == nil || etat["busMuet"] != nil || !modbusFonctions.estConn16(adresse))    return    end
    var maintenant = tasmota.millis()
    var derniere = etat["derniereReponseSerie"]
    var anciennete = (derniere > 0) ? str((maintenant - derniere) / 1000) : "?"
    var memoire = tasmota.memory()
    etat["busMuet"] = {"adresse": adresse, "ms": maintenant, "autres": 0}
    modbusFonctions.log(string.format("BUS_SERIE_MUET: la carte 16 relais d'ID=%i ne repond plus ; derniere reponse serie (tous esclaves) il y a %s s ; tas libre %s Ko, fragmentation %s %% : emission du maitre muette, ou carte hors tension",
                                      adresse, anciennete, str(memoire.find("heap_free")), str(memoire.find("frag"))), LOG_LEVEL_ERREUR)
end
modbusFonctions.noteBusMuet = modbusFonctions_noteBusMuet

# Le timer de timeout a expire sans reponse -> renvoi borne du message en vol.
def modbusFonctions_surTimeout()
    modbusFonctions.log("SUR_TIMEOUT: pas de reponse dans le delai imparti", LOG_LEVEL_DEBUG)
    modbusFonctions.termineEnVol(false)
end
modbusFonctions.surTimeout = modbusFonctions_surTimeout

#- TEST DU DEBIT DE LA CARTE 16 RELAIS (2026-10-04) : ReglageModbus TesteDebitConn16channels <id> [debit]

    Remplace le test tape a la main en UNE ligne dans la console (constate le 2026-10-01) :
        ModBusBaudrate 9600 ModBusSend {...0xFE...} ModBusSend {...diffusion 0xFF...}
    Sans 'Backlog', Tasmota n'execute qu'UNE commande, ModbusBaudrate, avec tout le reste pour
    argument : les deux ModBusSend ne partaient jamais. Et lances a part, ils seraient entres
    en collision avec la file du maitre (sondage 30 s), qui continuait d'emettre au debit d'essai.

    Deroulement, sequence par armeTimer (P4-safe), le bus etant prete au test :
        1. file suspendue ('pause') ; le message en vol repart en tete a la reprise ;
        2. ModbusBaudrate <debit> (defaut : debit du bus, drivers.ModBus.debit) ;
        3. lecture du registre de debit 0x00FE de l'esclave <id> ;
        4. lecture de l'adresse par diffusion (esclave 255, registre 0x00FF : UNE carte sur le bus) ;
        5. retour au debit du bus, file relancee.
    Les reponses (ModbusReceived) sont journalisees en clair, en LOG_LEVEL_INFO, quel que soit
    'debug'. Chaque etape attend timeoutReponse + 500 ms : le pont Tasmota (ModbusSerialTimeout)
    doit avoir rendu la main, sinon le ModBusSend suivant est mis de cote sans reponse.
    Rappel PROTOCOLE_MODBUS.md section 8 : un nouveau debit n'est effectif qu'apres coupure
    d'alimentation de la carte.
-#
modbusFonctions.CODES_DEBIT_CONN16 = {0: 1200, 1: 2400, 2: 4800, 3: 9600, 4: 19200}

def modbusFonctions_testeDebitConn16(id, debit)
    import string

    var mb = drivers["ModBus"]
    if (mb.find("id", 99) != 0 || mb["typeComm"].find("Serial", "OFF") != "ON")    return "test reserve au maitre ModBus serie"    end
    if (modbusFonctions.etat().find("pause", false))                               return "test de debit deja en cours"            end

    var etat = modbusFonctions.etat()
    var debitBus = int(mb.find("debit", 19200))
    if (debit == nil)    debit = debitBus    end
    var attente = int(mb.find("timeoutReponse", 1000)) + modbusFonctions.MARGE_TIMEOUT_MS

    # 1. Suspend la file. Le pont attend peut-etre encore la reponse du message en vol.
    etat["pause"] = true
    modbusFonctions.desarmeTimer("modbus_timeout")
    var delai = 200
    if (etat["enVol"] != nil)
        etat["queue"].insert(0, etat["enVol"])
        etat["enVol"] = nil
        delai = attente
    end

    var lit = def (adresse, registre)
        tasmota.cmd(string.format("ModBusSend {\"deviceaddress\":%i,\"functioncode\":3,\"startaddress\":%i,\"type\":\"uint16\",\"count\":1}", adresse, registre), boolMute)
    end
    var fin = def ()
        tasmota.cmd(string.format("ModbusBaudrate %i", debitBus), boolMute)
        tasmota.remove_rule("ModbusReceived", "testeDebitConn16")
        etat["pause"] = false
        logFonctions.log(string.format("TESTE_DEBIT_CONN16: fin du test, bus revenu a %i bauds, file relancee", debitBus), LOG_LEVEL_INFO, "modbus")
        modbusFonctions.pompeQueue()
    end

    tasmota.add_rule("ModbusReceived", def (value, trigger, msg) modbusFonctions.logReponseTestDebit(msg) end, "testeDebitConn16")
    logFonctions.log(string.format("TESTE_DEBIT_CONN16: test de l'esclave %i a %i bauds (bus a %i bauds)", id, debit, debitBus), LOG_LEVEL_INFO, "modbus")

    # 2 -> 5, chaque etape arme la suivante
    modbusFonctions.armeTimer(delai, def ()
        tasmota.cmd(string.format("ModbusBaudrate %i", debit), boolMute)
        modbusFonctions.armeTimer(300, def ()
            lit(id, 0xFE)
            modbusFonctions.armeTimer(attente, def ()
                lit(255, 0xFF)
                modbusFonctions.armeTimer(attente, fin, "testeDebitConn16")
            end, "testeDebitConn16")
        end, "testeDebitConn16")
    end, "testeDebitConn16")

    return string.format("test du debit de l'esclave %i a %i bauds lance (%i s)", id, debit, (delai + 300 + 2 * attente) / 1000)
end
modbusFonctions.testeDebitConn16 = modbusFonctions_testeDebitConn16

# Journalise une reponse recue pendant le test de debit (regle ModbusReceived temporaire).
def modbusFonctions_logReponseTestDebit(msg)
    import string
    import json

    var r = isinstance(msg, map) ? msg.find("ModbusReceived", {}) : {}
    var valeurs = r.find("Values", [])
    var v = (isinstance(valeurs, list) && size(valeurs) > 0) ? valeurs[0] : nil

    if (r.find("StartAddress") == 0xFE)
        logFonctions.log(string.format("TESTE_DEBIT_CONN16: esclave %s, registre debit = %s -> %s bauds", str(r.find("DeviceAddress")), str(v),
                          str(modbusFonctions.CODES_DEBIT_CONN16.find(v, "inconnu"))), LOG_LEVEL_INFO, "modbus")
    elif (r.find("StartAddress") == 0xFF)
        logFonctions.log(string.format("TESTE_DEBIT_CONN16: adresse de la carte (lue par diffusion) = %s", str(v)), LOG_LEVEL_INFO, "modbus")
    else
        logFonctions.log("TESTE_DEBIT_CONN16: reponse = " + json.dump(r), LOG_LEVEL_INFO, "modbus")
    end
end
modbusFonctions.logReponseTestDebit = modbusFonctions_logReponseTestDebit

#- REGLAGE DU DEBIT DE LA CARTE 16 RELAIS : ReglageModbus ReglageBaudrateConn16channels <id> <debit|usine>

    Ecrit le code de debit dans le registre 0x00FE (fonction 0x06). Trame sur le bus, pour 19200 :
        01 06 00 FE 00 04 E9 F9      (adresse 1, ecriture registre, registre 0x00FE, code 4, CRC)
    Corrige le 2026-10-04, l'ancienne version :
      - lisait parametres[1], qui n'existe pas (decoupage en 2 morceaux : fonction + reste) -> exception,
        rien n'etait envoye ;
      - envoyait le code 5 pour tout debit inconnu, commente "defaut a 9600" : 5 est le RETOUR USINE ;
      - passait par ModBusSend direct, hors file : collision avec le sondage du maitre.
    Desormais : debit refuse s'il n'est pas dans la table (le retour usine se demande par 'usine'),
    ordre ENFILE comme les autres (un seul message en vol), journalise en clair.
    Le nouveau debit n'est effectif qu'apres coupure d'alimentation de la carte, et le bus doit
    ensuite passer au meme debit (BaudrateModbus) : reglage MANUEL, une seule carte sur le bus
    (PROTOCOLE_MODBUS.md section 8). Verification : TesteDebitConn16channels <id> <nouveau debit>.
-#
def modbusFonctions_reglageDebitConn16(parametres)
    import string

    var usage = "usage : ReglageBaudrateConn16channels <id> <1200|2400|4800|9600|19200|usine>"
    var args = (isinstance(parametres, list) && size(parametres) > 0) ? string.split(parametres[0], " ") : []
    if (size(args) < 2)    return usage    end

    var mb = drivers["ModBus"]
    if (mb.find("id", 99) != 0 || mb["typeComm"].find("Serial", "OFF") != "ON")    return "reglage reserve au maitre ModBus serie"    end

    var id = int(args[0])
    if (id < 1 || id > 247)    return "adresse d'esclave refusee : " + args[0] + " (1 a 247)"    end

    var code = nil
    if (string.tolower(args[1]) == "usine")
        code = 5
    else
        for c: modbusFonctions.CODES_DEBIT_CONN16.keys()
            if (modbusFonctions.CODES_DEBIT_CONN16[c] == int(args[1]))    code = c    end
        end
    end
    if (code == nil)    return "debit refuse : " + args[1] + " ; " + usage    end

    var libelle = (code == 5) ? "retour usine (9600)" : str(modbusFonctions.CODES_DEBIT_CONN16[code]) + " bauds"
    modbusFonctions.enfileMsg({"DeviceAddress": id, "FunctionCode": modbusFonctions.ECRITURE_REGISTRE_UNIQUE,
                               "StartAddress": 0xFE, "type": "uint16", "Count": 1, "Values": [code]}, "Commande")
    logFonctions.log(string.format("REGLAGE_DEBIT_CONN16: esclave %i, registre 0x00FE <- %i (%s) ; effectif apres coupure d'alimentation de la carte",
                      id, code, libelle), LOG_LEVEL_INFO, "modbus")
    return string.format("debit de l'esclave %i -> %s (code %i) envoye", id, libelle, code)
end
modbusFonctions.reglageDebitConn16 = modbusFonctions_reglageDebitConn16

#- VERIFICATION ET MISE EN CONFORMITE DE LA CARTE 16 RELAIS (2026-10-06)
    ReglageModbus VerifieConn16channels [corrige] [<carte>]      (et au boot, voir changementEtatDemarrage)

    Retrouve l'ID et le debit REELS de la carte, les compare au persist du maitre et, avec
    'corrige', ecrit ce qui differe. Valeurs attendues :
        ID    = drivers.ModBus.environnement.Conn16channels.<carte>.id
        debit = drivers.ModBus.debit (le debit du bus)
    Deroulement, file suspendue comme pour testeDebitConn16 :
        A. au debit du bus, lecture du registre de debit 0x00FE a l'ID attendu : une reponse
           prouve l'ID et le debit d'un coup (cas normal, ~1 s) ;
        B. sinon balayage : debit du bus puis 19200 -> 1200, lecture de l'ID par diffusion
           (esclave 255, registre 0x00FF), arret a la premiere reponse, puis lecture de 0x00FE ;
        C. verdict ; avec 'corrige' : ecrit le debit (0x00FE) PUIS l'ID (0x00FF), les deux a l'ID
           ACTUEL de la carte, puis relit a l'ID attendu.
    La diffusion est sure sur le bus du garage : les esclaves Tasmota rejettent l'adresse 255
    (decrypteMSG), seule la carte repond. Elle est refusee si plusieurs Conn16channels sont actives.
    Un nouveau debit n'est effectif qu'APRES COUPURE D'ALIMENTATION de la carte : la fonction le
    signale, il faut ensuite relancer la verification. Si 0x00FE vaut deja le code attendu alors
    que la carte repond a un autre debit, la coupure est seulement en attente : rien n'est reecrit.
    Duree : ~1 s si conforme ; ~6 x (timeoutReponse + 500 ms) si la carte ne repond a aucun debit.
-#
def modbusFonctions_verifieConn16(corrige, nomCarte)
    import string
    import json

    var mb = drivers["ModBus"]
    if (mb.find("id", 99) != 0 || mb["typeComm"].find("Serial", "OFF") != "ON")    return "verification reservee au maitre ModBus serie"    end
    var etat = modbusFonctions.etat()
    if (etat.find("pause", false))                                                 return "test ou verification deja en cours"            end

    # Carte visee : <carte>, sinon la premiere active. On compte les actives (diffusion = une seule).
    var groupe = mb.find("environnement", {}).find("Conn16channels", {})
    var nbActives = 0
    for cle: groupe.keys()
        if (type(groupe[cle]) != "instance" || groupe[cle].find("activation", "OFF") != "ON")    continue    end
        nbActives += 1
        if (nomCarte == nil)    nomCarte = cle    end
    end
    var carte = (nomCarte != nil) ? groupe.find(nomCarte) : nil
    if (type(carte) != "instance")    return "aucune carte Conn16channels " + (nomCarte != nil ? "nommee " + nomCarte : "active")    end

    var idAttendu = int(carte.find("id", 0))
    var debitAttendu = int(mb.find("debit", 19200))
    var codeAttendu = nil
    for c: modbusFonctions.CODES_DEBIT_CONN16.keys()
        if (modbusFonctions.CODES_DEBIT_CONN16[c] == debitAttendu)    codeAttendu = c    end
    end
    if (idAttendu < 1 || idAttendu > 247)    return string.format("ID du persist refuse : %i (1 a 247)", idAttendu)    end
    if (codeAttendu == nil)                  return string.format("debit du persist non supporte par la carte : %i", debitAttendu)    end

    # L'ID attendu ne doit etre porte par aucun autre appareil actif du bus (cuve, rideau...)
    for nomGroupe: mb["environnement"].keys()
        var g = mb["environnement"][nomGroupe]
        if (type(g) != "instance" || nomGroupe == "pinsModBus")    continue    end
        for cle: g.keys()
            if (type(g[cle]) != "instance" || g[cle] == carte)    continue    end       # == : meme objet
            if (g[cle].find("activation", "OFF") == "ON" && g[cle].find("id", -1) == idAttendu)
                return string.format("ID %i deja porte par %s.%s : corriger le persist", idAttendu, nomGroupe, cle)
            end
        end
    end

    var debits = [debitAttendu]
    for d: [19200, 9600, 4800, 2400, 1200]
        if (d != debitAttendu)    debits.push(d)    end
    end
    var attente = int(mb.find("timeoutReponse", 1000)) + modbusFonctions.MARGE_TIMEOUT_MS
    var nom = "verifieConn16"
    var v = {"attendu": nil, "recu": false, "valeur": nil, "rang": 0, "idTrouve": nil, "debitTrouve": nil, "codeLu": nil}

    # Emet une trame HORS FILE, puis appelle suite() a la reponse (v.recu = true) ou au timeout.
    # Le timeout couvre le delai du pont Tasmota : aucune emission ne part pont occupe.
    var envoie = def (adresse, fc, registre, valeur, suite)
        v["recu"] = false
        v["valeur"] = nil
        v["attendu"] = {"fc": fc, "registre": registre, "suite": suite}
        var trame = {"deviceaddress": adresse, "functioncode": fc, "startaddress": registre, "type": "uint16", "count": 1}
        if (valeur != nil)    trame["values"] = [valeur]    end
        tasmota.cmd("ModBusSend " + json.dump(trame), boolMute)
        modbusFonctions.armeTimer(attente, def () v["attendu"] = nil  suite() end, nom)
    end

    # Regle ModbusReceived temporaire : ne retient que la reponse a la trame en cours.
    var recoit = def (msg)
        var a = v["attendu"]
        var r = isinstance(msg, map) ? msg.find("ModbusReceived", {}) : {}
        if (a == nil || r.find("FunctionCode") != a["fc"] || r.find("StartAddress") != a["registre"])    return    end
        var valeurs = r.find("Values", [])
        v["valeur"] = (isinstance(valeurs, list) && size(valeurs) > 0) ? int(valeurs[0]) : nil
        v["recu"] = (v["valeur"] != nil)
        v["attendu"] = nil
        modbusFonctions.desarmeTimer(nom)
        modbusFonctions.armeTimer(150, a["suite"], nom)       # pont libre : etape suivante sans attendre
    end

    var fin = def (verdict, niveau)
        modbusFonctions.desarmeTimer(nom)
        tasmota.cmd(string.format("ModbusBaudrate %i", debitAttendu), boolMute)
        tasmota.remove_rule("ModbusReceived", nom)
        etat["pause"] = false
        logFonctions.log("VERIFIE_CONN16: " + verdict, niveau, "modbus")
        modbusFonctions.pompeQueue()
    end

    # C. Verdict, puis corrections eventuelles (bus encore au debit ou la carte a repondu)
    var conclut = def ()
        var idOK = (v["idTrouve"] == idAttendu)
        var debitOK = (v["debitTrouve"] == debitAttendu)
        var ecritDebit = (v["codeLu"] == nil) ? !debitOK : (v["codeLu"] != codeAttendu)
        var constat = string.format("carte %s : ID %i (persist %i), debit %i bauds (persist %i), registre de debit %s",
                                    nomCarte, v["idTrouve"], idAttendu, v["debitTrouve"], debitAttendu, str(v["codeLu"]))
        if (idOK && debitOK && !ecritDebit)
            fin("conforme au persist, " + constat, LOG_LEVEL_INFO)
            return
        end
        if (!corrige)
            fin("NON conforme, " + constat + ((!ecritDebit && !debitOK) ? " ; debit deja enregistre, couper l'alimentation de la carte"
                                                                          : " ; relancer avec 'corrige' pour regler la carte"), LOG_LEVEL_ERREUR)
            return
        end

        var bilan = []
        var termine = def ()
            var aAgir = !debitOK            # un echec, ou une coupure a faire, se logue en erreur
            for b: bilan
                if (string.find(b, "ECHEC") >= 0 || string.find(b, "ne repond pas") >= 0)    aAgir = true    end
            end
            if (!debitOK)    bilan.push("COUPER L'ALIMENTATION de la carte (nouveau debit), puis relancer VerifieConn16channels")    end
            fin("corrections, " + constat + " -> " + bilan.concat(" ; "), aAgir ? LOG_LEVEL_ERREUR : LOG_LEVEL_INFO)
        end
        var corrigeId = def ()
            if (idOK)    termine()    return    end
            envoie(v["idTrouve"], modbusFonctions.ECRITURE_REGISTRE_UNIQUE, 0xFF, idAttendu, def ()
                var ecrit = v["recu"]
                envoie(idAttendu, modbusFonctions.LECTURE_REGISTRES_HOLDER, 0xFE, nil, def ()
                    if (v["recu"])     bilan.push(string.format("ID %i applique", idAttendu))
                    elif (ecrit)       bilan.push(string.format("ID %i ecrit mais la carte ne repond pas encore a cette adresse", idAttendu))
                    else               bilan.push(string.format("ECHEC de l'ecriture de l'ID %i", idAttendu))
                    end
                    termine()
                end)
            end)
        end
        if (ecritDebit)
            envoie(v["idTrouve"], modbusFonctions.ECRITURE_REGISTRE_UNIQUE, 0xFE, codeAttendu, def ()
                bilan.push(v["recu"] ? string.format("debit %i enregistre (code %i)", debitAttendu, codeAttendu)
                                     : string.format("ECHEC de l'ecriture du debit %i", debitAttendu))
                corrigeId()
            end)
        else
            corrigeId()
        end
    end

    # B. Balayage par diffusion, debit par debit
    var balaie = nil
    balaie = def ()
        if (v["rang"] >= size(debits))
            fin(string.format("carte %s muette a tous les debits %s : alimentation, cablage A/B, ou plusieurs cartes sur le bus ?", nomCarte, str(debits)), LOG_LEVEL_ERREUR)
            return
        end
        var d = debits[v["rang"]]
        v["rang"] += 1
        tasmota.cmd(string.format("ModbusBaudrate %i", d), boolMute)
        modbusFonctions.armeTimer(300, def ()
            envoie(255, modbusFonctions.LECTURE_REGISTRES_HOLDER, 0xFF, nil, def ()
                if (!v["recu"])    balaie()    return    end
                v["idTrouve"] = v["valeur"]
                v["debitTrouve"] = d
                envoie(v["idTrouve"], modbusFonctions.LECTURE_REGISTRES_HOLDER, 0xFE, nil, def ()
                    v["codeLu"] = v["recu"] ? v["valeur"] : nil
                    conclut()
                end)
            end)
        end, nom)
    end

    # A. Essai direct : ID attendu, au debit du bus
    var essaiDirect = def ()
        tasmota.cmd(string.format("ModbusBaudrate %i", debitAttendu), boolMute)
        modbusFonctions.armeTimer(300, def ()
            envoie(idAttendu, modbusFonctions.LECTURE_REGISTRES_HOLDER, 0xFE, nil, def ()
                if (v["recu"])
                    v["idTrouve"] = idAttendu
                    v["debitTrouve"] = debitAttendu
                    v["codeLu"] = v["valeur"]
                    conclut()
                elif (nbActives > 1)
                    fin(string.format("carte %s muette a l'ID %i / %i bauds, et diffusion impossible : %i cartes Conn16channels actives", nomCarte, idAttendu, debitAttendu, nbActives), LOG_LEVEL_ERREUR)
                else
                    balaie()
                end
            end)
        end, nom)
    end

    # Suspend la file. Le pont attend peut-etre encore la reponse du message en vol.
    etat["pause"] = true
    modbusFonctions.desarmeTimer("modbus_timeout")
    var delai = 200
    if (etat["enVol"] != nil)
        etat["queue"].insert(0, etat["enVol"])
        etat["enVol"] = nil
        delai = attente
    end
    tasmota.add_rule("ModbusReceived", def (value, trigger, msg) recoit(msg) end, nom)
    logFonctions.log(string.format("VERIFIE_CONN16: verification de la carte %s (persist : ID %i, %i bauds)%s", nomCarte, idAttendu, debitAttendu, corrige ? ", correction autorisee" : ""), LOG_LEVEL_INFO, "modbus")
    modbusFonctions.armeTimer(delai, essaiDirect, nom)

    return string.format("verification de la carte %s lancee%s, verdict dans le journal (VERIFIE_CONN16)", nomCarte, corrige ? " avec correction" : "")
end
modbusFonctions.verifieConn16 = modbusFonctions_verifieConn16

# Retourne la fonction a passer au minuteur du demarrage pour verifier la carte <nomCarte>.
# nomCarte est un PARAMETRE : sa capture est refermee au retour de cette fonction. Creee
# directement dans une boucle quittee par 'break', la fermeture lisait le registre reutilise
# par une variable declaree apres la boucle (piege du compilateur Berry, constate le 2026-10-06).
def modbusFonctions_verifieConn16Differee(nomCarte)
    return def ()
        modbusFonctions.log("MODBUS_CHGT_ETAT_DEMARRAGE: " + modbusFonctions.verifieConn16(true, nomCarte), LOG_LEVEL_INFO)
    end
end
modbusFonctions.verifieConn16Differee = modbusFonctions_verifieConn16Differee

# --- Timer P4-safe : set_timer() est problematique sur ESP32-P4 (le maitre de garage).
# Corrige le 2026-09-29 (audit G1) : l'emulation par add_cron("*/N ...") partait au prochain
# MULTIPLE de N secondes, soit un delai reel quelconque dans ]0 ; N] s (renvoi premature ->
# reponse attribuee au mauvais appareil), et ne tournait pas tant que l'horloge n'etait pas
# reglee (NTP). On memorise desormais une ECHEANCE en millis() (monotone), testee toutes les
# 100 ms par verifieEcheances (appelee par controleModbus.every_100ms). Ailleurs : set_timer. ---
def modbusFonctions_armeTimer(delai_ms, fonction, nom)
    if (diverses.find("typeESP", "") == "ESP32P4")
        modbusFonctions.etat()["echeances"][nom] = {"t": tasmota.millis(delai_ms), "f": fonction}
    else
        tasmota.set_timer(delai_ms, fonction, nom)
    end
end
modbusFonctions.armeTimer = modbusFonctions_armeTimer

# Declenche les echeances atteintes (ESP32-P4). Chaque echeance est retiree AVANT l'appel de
# sa fonction, qui peut en rearmer une du meme nom (surTimeout -> pompeQueue -> armeTimer).
def modbusFonctions_verifieEcheances()
    var echeances = modbusFonctions.etat()["echeances"]
    if (size(echeances) == 0)    return    end

    var dues = []
    for nom: echeances.keys()
        if (tasmota.time_reached(echeances[nom]["t"]))    dues.push(nom)    end
    end
    for nom: dues
        var e = echeances.find(nom)
        if (e != nil)
            echeances.remove(nom)
            e["f"]()
        end
    end
end
modbusFonctions.verifieEcheances = modbusFonctions_verifieEcheances

def modbusFonctions_desarmeTimer(nom)
    if (diverses.find("typeESP", "") == "ESP32P4")
        modbusFonctions.etat()["echeances"].remove(nom)
    else
        tasmota.remove_timer(nom)
    end
end
modbusFonctions.desarmeTimer = modbusFonctions_desarmeTimer

# Appariement reponse<->requete. Une trame de LECTURE ModBus RTU ne porte PAS la
# StartAddress/Count/type : sans la requete en vol, le maitre ne sait pas a quel
# registre la donnee appartient. On injecte donc ces champs depuis enVol.
# Sur un esclave (enVol == nil) : ne fait rien. Signale (sans jeter) une reponse
# hors-sequence -> rejet strict activable plus tard si besoin.
# Retourne true si 'reponse' est bien la reponse a la requete en vol, false sinon.
# REJET STRICT (2026-07-24) : l'ancienne version injectait StartAddress/Count/type de la
# requete AVANT de tester la correspondance, puis se contentait de logger. Une trame
# hors-sequence etait donc maquillee en reponse valide, et l'appelant enchainait sur
# termineEnVol(true) - acquittant une requete qui n'avait jamais eu sa reponse.
# On teste d'abord, on n'injecte qu'apres, et l'appelant doit tenir compte du retour.
def modbusFonctions_apparieReponse(reponse)
    import string

    if (modbusFonctions.etat()["enVol"] == nil)   return false end
    if (type(reponse) != "instance")    return false end
    var req = modbusFonctions.etat()["enVol"]["paramMSG"]

    # Une telemetrie spontanee de l'esclave n'est la reponse de personne : elle arrive
    # quand elle veut et porterait le meme FunctionCode qu'une requete en vol une fois le
    # bit 0x80 masque par decrypteMSG. L'acquitter volerait sa reponse a la vraie requete.
    if (reponse.find("Automatique", false))
        modbusFonctions.log("APPARIE_REPONSE: trame automatique (telemetrie) -> n'acquitte pas la requete en vol", LOG_LEVEL_DEBUG)
        return false
    end

    if (reponse.find("DeviceAddress", -1) != req.find("DeviceAddress", -1) ||
        reponse.find("FunctionCode",  -2) != req.find("FunctionCode",  -1))
        modbusFonctions.log(string.format("APPARIE_REPONSE: reponse hors-sequence rejetee (recu adr=%s fct=%s, attendu adr=%s fct=%s)",
                                            str(reponse.find("DeviceAddress", -1)), str(reponse.find("FunctionCode", -2)),
                                            str(req.find("DeviceAddress", -1)),     str(req.find("FunctionCode", -1))), LOG_LEVEL_DEBUG)
        return false
    end

    # Message UDP en vol (2026-10-17, M3) : la reponse doit porter SON numero de transaction. Une reponse
    # en retard a un message precedent du meme esclave (meme adresse, meme code) ne l'acquitte plus ; une
    # reponse venue par le serie (sans tid) non plus. Messages serie : regle inchangee.
    var tidAttendu = modbusFonctions.etat()["enVol"].find("tid")
    if (tidAttendu != nil)
        var info = reponse.find("Info")
        var tidRecu = isinstance(info, map) ? info.find("transaction") : nil
        if (tidRecu == nil || int(tidRecu) != int(tidAttendu))
            modbusFonctions.log(string.format("APPARIE_REPONSE: reponse UDP de tid %s rejetee (attendu %i, esclave %s)",
                                              str(tidRecu), tidAttendu, str(req.find("DeviceAddress", -1))), LOG_LEVEL_DEBUG)
            return false
        end
    end

    # Correspondance etablie : la trame RTU ne porte ni StartAddress ni Count, on les
    # complete depuis la requete pour que le maitre sache a quel registre elle repond.
    reponse["StartAddress"] = req.find("StartAddress", reponse.find("StartAddress", 0))
    reponse["Count"]        = req.find("Count", reponse.find("Count", 0))
    if (req.find("type") != nil)   reponse["type"] = req["type"]   end
    # Reponse de lecture 0x03/0x04 venue par le RESEAU (porte 'Info' : UDP ou TCP, 2026-10-17) : registres
    # bruts de 16 bits (decrypteMSG) -> valeurs selon le type de la requete, comme le pont serie les publie
    # (2 registres par float / uint32 / int32). Une reponse serie (pont Tasmota) arrive deja convertie.
    var fcReponse = int(reponse.find("FunctionCode", 0))
    if ((fcReponse == 0x03 || fcReponse == 0x04) && isinstance(reponse.find("Info"), map) && isinstance(reponse.find("Values"), list))
        reponse["Values"] = modbusFonctions.motsVersValeurs(reponse["Values"], str(req.find("type", "")))
    end
    return true
end
modbusFonctions.apparieReponse = modbusFonctions_apparieReponse

def modbusFonctions_envoiMsgModbus(paramMSG, typeMsg, id)
    import json
    import string

    # Valeur par défaut du type de message
    if (typeMsg == nil)    typeMsg = "Commande"     end

    # Décrit le type de commande ModBus envoyée pour le log
    if (typeMsg == "Commande")
        var libelle

        # 0x04 se distingue par le registre vise, les autres par leur seul FunctionCode
        if (paramMSG["FunctionCode"] == modbusFonctions.LECTURE_REGISTRES_ENTREES)  # 0x04
            libelle = modbusFonctions.tabLibelleRegistre.find(paramMSG["StartAddress"] - id + 1, nil)
        else
            libelle = modbusFonctions.tabLibelleCommande.find(paramMSG["FunctionCode"], nil)
        end

        if (libelle != nil)     modbusFonctions.log(string.format("ENVOI_MSG_MODBUS: %s d'ID=%i !", libelle, id), LOG_LEVEL_DEBUG)      end
    end

    # Reponse a une requete venue par l'UDP (2026-10-15, PROTOCOLE_MODBUS.md §9 « Commandes sans
    # fil », M4) : elle repart par l'UDP, a l'IP qui l'a envoyee, et par lui SEUL. Avant, la voie
    # de reponse suivait la config de l'esclave : interroge en UDP avec Serial ON, il repondait sur
    # le RS485. La reponse reutilise la requete recue (executeCmdModbus), qui porte Info.voie.
    if (typeMsg == "Reponse")
        var info = paramMSG.find("Info")
        if (isinstance(info, map) && info.find("voie") == "UDP" && info.find("remote_ip", "") != "")
            if (drivers["ModBus"].find("activationReponseCMD", "ON") == "ON")    modbusFonctions.repondUDP(paramMSG, info)    end
            return
        end
    end

    # MAITRE : une voie par destinataire (2026-10-17, PROTOCOLE_MODBUS.md §9 « Commandes sans fil », M1).
    # TOUT message (serie comme UDP) passe par la file, qui l'emet selon sa voie (envoieTete). Avant,
    # l'aiguillage etait global : Serial ON -> tout en serie, et l'UDP (multicast, hors file : ni
    # timeout ni renvoi) ne servait que si le serie etait coupe. Voie coupee sur le maitre (typeComm) :
    # message rejete et journalise - plus de repli silencieux sur l'autre voie.
    if (drivers["ModBus"].find("id", 99) == 0 && typeMsg != "Reponse")
        if (drivers["ModBus"].find("activationReponseCMD", "ON") != "ON")    return    end
        var adresse = paramMSG.find("DeviceAddress")
        var voie = modbusFonctions.voieDe(adresse)
        modbusFonctions.annonceRoute(adresse, voie)
        if (drivers["ModBus"]["typeComm"].find(voie, "OFF") != "ON")
            modbusFonctions.log(string.format("ENVOI_MSG_MODBUS: voie %s coupee sur le maitre (typeComm), message pour l'esclave d'ID=%s rejete",
                                              voie, str(adresse)), LOG_LEVEL_ERREUR)
            return
        end
        modbusFonctions.enfileMsg(paramMSG, typeMsg, voie)
        return
    end

    # Envoi la trame par port série
    if (drivers["ModBus"].find("activationReponseCMD", "ON") == "ON")
        if(drivers["ModBus"]["typeComm"].find("Serial", "OFF") == "ON")    modbusFonctions.envoiMsgModbusSerial(paramMSG, typeMsg)     end
    end

    # Envoi la trame par TCP & UDP
    # Le TCP est RESERVE au sens esclave -> maitre (typeMsg == "Reponse") : telemetrie et
    # reponses, ce pour quoi il a ete concu (cf. les 4 appels de globalFonctions.be, tous
    # des retours automatiques de capteurs). Une commande maitre -> esclave part deja par
    # le serie ci-dessus : l'emettre AUSSI en TCP la ferait executer deux fois par un
    # esclave qui ecoute les deux, et n'a aucun sens vers la carte 16 relais - peripherique
    # RS485 sans IP, donc absente de modbusFonctions.clients.
    if(typeMsg == "Reponse" && drivers["ModBus"]["typeComm"].find("TCP", "OFF") == "ON")    modbusFonctions.envoiMsgModbusTCP(modbusFonctions.prepareTrame(paramMSG, typeMsg), typeMsg)     end
    # UDP (tranche le 2026-09-29, typeComm.UDP passe a ON sur le garage) : quand le serie est
    # actif, l'UDP est RESERVE au push esclave -> maitre (modbusFonctions.pousseEtat), qui ne
    # passe pas par ici. Emettre aussi commandes et reponses en UDP les ferait arriver en
    # double : une commande serait executee deux fois, et une reponse UDP retardee pourrait
    # acquitter la requete SUIVANTE du meme esclave (meme adresse, meme code fonction).
    # L'UDP ne porte donc commandes et reponses que si le serie est coupe (repli).
    if(drivers["ModBus"]["typeComm"].find("UDP", "OFF") == "ON" && drivers["ModBus"]["typeComm"].find("Serial", "OFF") != "ON")
        modbusFonctions.envoiMsgModbusUDP(modbusFonctions.prepareTrame(paramMSG, typeMsg), typeMsg)
    end
end
modbusFonctions.envoiMsgModbus = modbusFonctions_envoiMsgModbus

# Voie ModBus des relais virtuels « ModBus_<module> » (plan binomes-berry A22) : declaree par controleModbus aupres de
# controleGeneral.declareVoie, appelee par son set_power_handler (ou par son repli si la voie n'est pas declaree).
# Ecrit l'etat du relai (registre type + idModBus - 1 sur un esclave Tasmota, idModBus sinon) par une trame 0x06.
def modbusFonctions_voieRelai(relai, cible, etat, id)
    import string
    import re
    var typeConnex = string.split(cible, "_")[0]
    var moduleConnex = string.split(cible, "_")[1]
    var groupeConnex = re.search("([a-zA-Z0-9]+[^0-9$]+)", moduleConnex)[0]
    if (!string.endswith(groupeConnex, "s"))    groupeConnex = groupeConnex + "s"    end
    var pilote = drivers.find(typeConnex, {})
    var esclave = pilote.find("environnement", {}).find(groupeConnex, {}).find(moduleConnex, {})
    if (pilote.find("activation", "OFF") != "ON" || esclave.find("activation", "OFF") != "ON")    return nil    end
    if (relai.find("idModBus", false) == false)    return nil    end
    # Composants : type 224 « Relais » et 1376 « WS2812 » (0x02 = ON), type 256 « Relais_i » (inverse)
    var valeur
    if (relai["type"] == 224 || relai["type"] == 1376)
        valeur = (etat == "ON" ? 0x02 : 0x01)
    elif (relai["type"] == 256)
        valeur = (etat == "ON" ? 0x01 : 0x02)
    end
    var trame = {"DeviceAddress": esclave["id"], "FunctionCode": 6,
                 "StartAddress": (groupeConnex == "TasmotaSlaveModBus" ? relai["type"] + relai["idModBus"] - 1 : relai["idModBus"]),
                 "type": "uint8", "Count": 1, "Values": [valeur, 0]}
    modbusFonctions.log(string.format("GESTION_RELAIS: Publie sur le réseau ModBus pour le relai n°%i !", id), LOG_LEVEL_INFO)
    modbusFonctions.envoiMsgModbus(trame, "Commande", trame["DeviceAddress"])
    return nil
end
modbusFonctions.voieRelai = modbusFonctions_voieRelai

def modbusFonctions_envoiMsgModbusSerial(paramMSG, typeMsg)
    import string
    import json
    import diversFonctions

    var reponse = {}

    # Maitre (id = 0) : jamais appele pour lui (audit P5.10, 2026-10-25) : envoiMsgModbus enfile TOUS ses
    # messages (enfileMsg -> pompeQueue, voir outils_docs/reference_berry/PROTOCOLE_MODBUS.md) et ne descend ici que pour une
    # Reponse, que le maitre n'emet pas.
    if (drivers["ModBus"].find("id", 99) == 0)
        modbusFonctions.log("ENVOI_MSG_MODBUS_SERIAL_ERREUR: maitre : Reponse non emise (le maitre n'en envoie pas) !", LOG_LEVEL_ERREUR)
        return
    #- Si Esclave ModBus (id > 0)
        Fonction 0x02 ==> Lecture des entrées discrètes (Read Discrete Inputs) : ex=Récupérer l'état de boutons, capteurs, contacts, interrupteurs.
        ex: Réponse à -> 
        Fonction 0x03 ==> Lecture des registres de maintien (Holding Registers) : ex=Valeur des consignes, paramètres, états d’un capteur, valeur d'un relai (Sur 2 octets)
        Fonction 0x04 ==> "Lecture des entrées analogiques & températures (Input Registers)"     ex=Récupérer une valeur analogique, température, humidité, compteurs etc.
        ex: Réponse à -> ModBusSend {"DeviceAddress": 2, "FunctionCode": 4, "StartAddress": 1312, "type":"float", "Count":1, "Values":0}
        ex: Réponse à -> ModBusSend {"DeviceAddress": 2, "FunctionCode": 4, "StartAddress": 4704, "type":"float", "Count":1, "Values":0}
        ex: Réponse à -> ModBusSend {"DeviceAddress": 2, "FunctionCode": 4, "StartAddress": 352, "type":"float", "Count":1, "Values":0}
        Fonction 0x05 ==> "Écriture d’une sortie digitale unique (Coil)"   ex=1 relai
        ex: Réponse à -> ModBusSend {"DeviceAddress": 1, "FunctionCode": 5, "StartAddress": 1, "type":"bit", "Count":1, "Values":[0]}
        Fonction 0x06 ==> "Écriture dans un registre (Write Single Register)"     ex= commande d'un relai de module 16 output
        ex: Réponse à -> ModBusSend {"DeviceAddress": 1, "FunctionCode": 6, "StartAddress": 1, "type":"uint8", "Count":1, "Values":[1, 0]}
                         ModBusSend {"deviceaddress": 2, "functioncode": 6, "startaddress": 0x0001, "type":"uint8", "count":1, "values":[1,0]}
        Fonction 0x10 ==> "Écriture de plusieurs registres (Write Multiple Registers)"     ex= commande d'une LED WS2812B (la couleur, la saturation, la luminosite d'une LED WS2812B)
        ModBusSend {"deviceaddress": 2, "functioncode": 16, "startaddress": 0x0001, "type":"uint16", "count":3, "values":[255, 255, 255]}
        ex: Ne récupère aucune réponse
    -#
    else
        # Prépare la trame ModBus à envoyer
        # var Trame = modbusFonctions.prepareTrame(paramMSG, typeMsg)
        tasmota.yield()

        # Envoi la trame
        reponse = modbusFonctions.prepareTrame(paramMSG, typeMsg)
        modbusFonctions.log(string.format("ENVOI_MSG_MODBUS: Message ModBus envoyé = 0x%s", reponse.tohex()), LOG_LEVEL_DEBUG_PLUS)
        modbusFonctions.etat()["serialModBus"].write(reponse)
    end
end
modbusFonctions.envoiMsgModbusSerial = modbusFonctions_envoiMsgModbusSerial

# Fiches des AUTRES modules ModBus du meme groupe MQTT, lues dans /json/discovery.json.
# Forme de la table, commune a toutes ses voies d'ecriture (discoveryFonctions.be, udpFonctions.be
# ImAlive) : {MAC: {"maitre"|"esclaveN": fiche, "config": ..., "sensors": ..., "lwt": ...}}.
# Retourne la liste des fiches (maps) qui portent un bloc 'ModBus' ; [] si la table est absente.
# Groupe : une fiche publiee avant le 2026-09-30 n'a pas de 'groupTopic' -> elle est acceptee ;
# un module sans groupTopic1 ne filtre pas.
# @avecOrigine (2026-10-18, routesFiches) : true -> chaque element est {"mac", "role", "lwt", "fiche"},
# le 'lwt' etant celui de la MAC (discovery.json[MAC]["lwt"], "" si absent).
def modbusFonctions_fichesModbus(avecOrigine)
    import json
    import string
    import re
    import gestionFileFolder

    var fiches = []
    var table = json.load(gestionFileFolder.readFile("/json/discovery.json"))     # fichier absent -> readFile rend false -> nil
    if (!isinstance(table, map))    return fiches    end

    var maMAC = string.replace(str(serveur.find("adresseMAC", "")), ":", "")
    var monGroupe = serveur.find("mqtt", {}).find("groupTopic1", "")
    var pattern = re.compile('^(maitre|esclave[0-9]+)$')

    for mac: table.keys()
        if (mac == maMAC || !isinstance(table[mac], map))    continue    end
        for role: table[mac].keys()
            var fiche = table[mac][role]
            if (pattern.match(role) == nil || !isinstance(fiche, map))    continue    end
            if (!isinstance(fiche.find("ModBus", nil), map))    continue    end
            if (monGroupe != "" && fiche.find("groupTopic", monGroupe) != monGroupe)    continue    end
            if (avecOrigine)
                fiches.push({"mac": mac, "role": role, "lwt": str(table[mac].find("lwt", "")), "fiche": fiche})
            else
                fiches.push(fiche)
            end
        end
    end
    return fiches
end
modbusFonctions.fichesModbus = modbusFonctions_fichesModbus

#- COMMANDES SANS FIL, cote maitre (2026-10-17, PROTOCOLE_MODBUS.md §9 « Commandes sans fil », E2/E3)
    Voie de chaque destinataire : "UDP" si la fiche discovery de l'esclave annonce voieCommandes "UDP"
    (c'est l'esclave qui decide, M0), sinon "Serial" - fiche absente comprise : le cable etant conserve,
    le serie est le repli sur. La carte 16 relais (Conn16channels) n'a pas d'IP : toujours "Serial".
    IP d'un esclave, la plus fraiche d'abord : IP apprise (source de sa derniere trame UDP valide, moins
    de VALIDITE_IP_MS), sinon IPAddress de sa fiche, sinon aucune (echec d'envoi).
    fichesModbus() relit discovery.json a chaque appel : voies et IP des fiches sont gardees en cache
    (routesFiches), relues au plus toutes les CACHE_ROUTES_MS.
    Plusieurs fiches pour une meme adresse (2026-10-18) : carte remplacee dont l'ancienne MAC garde sa
    fiche (retenue sur le broker), ou erreur de reglage. UNE seule est retenue (choisitFiche) ; avant,
    une fiche perimee annoncant UDP imposait l'UDP, et l'IP dependait de l'ordre de lecture.
-#
def modbusFonctions_estConn16(adresse)
    var cartes = drivers["ModBus"].find("environnement", {}).find("Conn16channels", {})
    if (!isinstance(cartes, map))    return false    end
    for cle: cartes.keys()
        # Carte INACTIVE ignoree (2026-11-29) : declaree OFF avec l'id 1 dans le persist de l'ecran des debits, elle forcait
        # l'esclave 1 en serie (voieDe) et taisait sa route (annonceRoute), alors que sa fiche annoncait l'UDP
        var c = cartes[cle]
        if (isinstance(c, map) && c.find("activation", "OFF") == "ON" && c.find("id") != nil && int(c["id"]) == int(adresse))    return true    end
    end
    return false
end
modbusFonctions.estConn16 = modbusFonctions_estConn16

# Voie declaree par une fiche : "UDP" ou "Serial" (cle absente ou autre valeur -> "Serial")
def modbusFonctions_voieFiche(fiche)
    return (str(fiche["ModBus"].find("voieCommandes", "Serial")) == "UDP" ? "UDP" : "Serial")
end
modbusFonctions.voieFiche = modbusFonctions_voieFiche

#- Choix de LA fiche d'une adresse ModBus parmi ses candidates (2026-10-18) :
    1. une seule fiche : elle, quel que soit son lwt. Le lwt n'est pas une preuve de vie : au demarrage
       une fiche peut etre 'Offline' a tort jusqu'a l'ImAlive suivant (perimeFiches, P8.6 : apres 2 x telePeriod muet) ;
       repasser l'esclave en serie couperait la liaison une fois le cable retire (decide le 2026-10-18).
    2. sinon, celles dont l'IPAddress est l'IP apprise (< VALIDITE_IP_MS) : l'esclave vient d'y repondre ;
    3. puis, parmi elles, celles dont la MAC est 'Online' (lwt) ;
    4. s'il en reste plusieurs qui different par la voie ou l'IP : conflit -> nil. Le maitre reste alors
       en serie (le cable est conserve) et routesFiches journalise CONFLIT_ID.
    @candidats : elements de fichesModbus(true). Retourne l'element retenu, ou nil.
-#
def modbusFonctions_choisitFiche(adresse, candidats)
    if (size(candidats) == 1)    return candidats[0]    end

    var reste = candidats
    var apprise = modbusFonctions.etat()["ipsApprises"].find(int(adresse))
    if (apprise != nil && !tasmota.time_reached(apprise["ms"] + modbusFonctions.VALIDITE_IP_MS))
        var memeIP = []
        for c: reste    if (str(c["fiche"].find("IPAddress", "")) == apprise["ip"])    memeIP.push(c)    end    end
        if (size(memeIP) > 0)    reste = memeIP    end
    end
    var enLigne = []
    for c: reste    if (c["lwt"] == "Online")    enLigne.push(c)    end    end
    if (size(enLigne) > 0)    reste = enLigne    end

    var premier = reste[0]
    for c: reste
        if (modbusFonctions.voieFiche(c["fiche"]) != modbusFonctions.voieFiche(premier["fiche"]) ||
            str(c["fiche"].find("IPAddress", "")) != str(premier["fiche"].find("IPAddress", "")))    return nil    end
    end
    return premier
end
modbusFonctions.choisitFiche = modbusFonctions_choisitFiche

#- Identifiants d'une fiche (2026-10-18) : le role 'esclaveN' vient de serveur.udp.id, l'adresse ModBus
    de drivers.ModBus.id, et rangeExtender.id de serveur.rangeExtender.id. Au demarrage de l'esclave,
    controleModbus puis controleRangeExtender les alignent (et redemarrent). Une fiche ou ils different
    (firmware d'avant l'alignement, fiche perimee, persist televerse sans redemarrage) est journalisee ;
    le routage reste sur ModBus.id, l'adresse que porte la trame.
    @e : element de fichesModbus(true). Retourne le texte de l'anomalie, ou nil.
-#
def modbusFonctions_incoherenceId(e)
    import string
    var idModbus = int(e["fiche"]["ModBus"].find("id", -1))
    var idRole = (e["role"] == "maitre" ? 0 : int(e["role"][7 ..]))       # "esclaveN" -> N
    var rgx = e["fiche"].find("rangeExtender")
    var idRgx = ((isinstance(rgx, map) && rgx.find("activation", "OFF") == "ON") ? int(rgx.find("id", -1)) : idModbus)
    if (idRole == idModbus && idRgx == idModbus)    return nil    end
    return string.format("ID_INCOHERENT: fiche '%s' de la MAC %s : role %i, ModBus.id %i, rangeExtender.id %i (routage sur ModBus.id) !",
                         e["role"], e["mac"], idRole, idModbus, idRgx)
end
modbusFonctions.incoherenceId = modbusFonctions_incoherenceId

def modbusFonctions_routesFiches()
    import udpFonctions
    import string
    var etat = modbusFonctions.etat()
    var r = etat["routesFiches"]
    if (r.find("t") != nil && !tasmota.time_reached(r["t"] + modbusFonctions.CACHE_ROUTES_MS))    return r    end

    var parAdresse = {}
    var anomalies = {}
    for e: modbusFonctions.fichesModbus(true)
        var ecart = modbusFonctions.incoherenceId(e)
        if (ecart != nil)    anomalies[ecart] = true    end
        var adresse = int(e["fiche"]["ModBus"].find("id", -1))
        if (adresse <= 0)    continue    end
        if (!parAdresse.contains(adresse))    parAdresse[adresse] = []    end
        parAdresse[adresse].push(e)
    end

    var voies = {}
    var ips = {}
    for adresse: parAdresse.keys()
        var e = modbusFonctions.choisitFiche(adresse, parAdresse[adresse])
        if (e == nil)
            var fiches = []
            for c: parAdresse[adresse]    fiches.push(c["mac"] + " " + modbusFonctions.voieFiche(c["fiche"]) + " " + str(c["fiche"].find("IPAddress", "")))    end
            anomalies[string.format("CONFLIT_ID: esclave d'ID=%i annonce par %i fiches discordantes (%s) : voie Serial, aucune IP !",
                                    adresse, size(fiches), fiches.concat(", "))] = true
            continue
        end
        if (modbusFonctions.voieFiche(e["fiche"]) == "UDP")    voies[adresse] = "UDP"    end
        var ip = str(e["fiche"].find("IPAddress", ""))
        if (udpFonctions.estIPv4(ip))    ips[adresse] = ip    end
    end

    # Chaque anomalie est journalisee a son apparition, une seule fois ; celles qui ont disparu sont oubliees
    var dejaVues = etat.find("anomaliesFiches", {})
    for texte: anomalies.keys()
        if (!dejaVues.contains(texte))    modbusFonctions.log(texte, LOG_LEVEL_ERREUR)    end
    end
    etat["anomaliesFiches"] = anomalies

    r = {"t": tasmota.millis(), "voies": voies, "ips": ips}
    etat["routesFiches"] = r
    return r
end
modbusFonctions.routesFiches = modbusFonctions_routesFiches

# Voie d'un destinataire : "Serial" ou "UDP". Diffusion (0) et adresses hors plage : "Serial".
def modbusFonctions_voieDe(adresse)
    if (adresse == nil || int(adresse) <= 0 || int(adresse) > 247)    return "Serial"    end
    if (modbusFonctions.estConn16(adresse))    return "Serial"    end
    return modbusFonctions.routesFiches()["voies"].find(int(adresse), "Serial")
end
modbusFonctions.voieDe = modbusFonctions_voieDe

# IP d'un esclave : [ip, "apprise" | "fiche"], ou nil si aucune n'est connue.
def modbusFonctions_ipDe(adresse)
    var apprise = modbusFonctions.etat()["ipsApprises"].find(int(adresse))
    if (apprise != nil && !tasmota.time_reached(apprise["ms"] + modbusFonctions.VALIDITE_IP_MS))    return [apprise["ip"], "apprise"]    end
    var ip = modbusFonctions.routesFiches()["ips"].find(int(adresse))
    if (ip != nil)    return [ip, "fiche"]    end
    return nil
end
modbusFonctions.ipDe = modbusFonctions_ipDe

# Maitre : retient l'IP source d'une trame UDP VALIDE de l'esclave 'adresse' (appele par
# lireMsgModbus apres decodage sans erreur, et pour un push seulement s'il est accepte par accepteSeq).
def modbusFonctions_noteIP(adresse, ip)
    import udpFonctions
    if (adresse == nil || !udpFonctions.estIPv4(ip))    return    end
    modbusFonctions.etat()["ipsApprises"][int(adresse)] = {"ip": str(ip), "ms": tasmota.millis()}
end
modbusFonctions.noteIP = modbusFonctions_noteIP

# Journalise (info) la voie et l'IP retenues pour un esclave, une fois par changement de l'une ou de
# l'autre : c'est ce que l'etape E2 fait observer. La carte 16 relais (toujours en serie) n'y figure pas.
def modbusFonctions_annonceRoute(adresse, voie)
    import string
    if (adresse == nil || int(adresse) <= 0 || int(adresse) > 247 || modbusFonctions.estConn16(adresse))    return    end
    var ip = modbusFonctions.ipDe(adresse)
    var cle = voie + "|" + (ip == nil ? "" : ip[0])
    var annoncees = modbusFonctions.etat()["routesAnnoncees"]
    if (annoncees.find(int(adresse)) == cle)    return    end
    annoncees[int(adresse)] = cle
    modbusFonctions.log(string.format("ROUTE_ESCLAVE: esclave d'ID=%i : voie %s, IP %s", int(adresse), voie,
                                      ip == nil ? "inconnue" : ip[0] + " (" + ip[1] + ")"), LOG_LEVEL_INFO)
end
modbusFonctions.annonceRoute = modbusFonctions_annonceRoute

#- Fonction d'envoi de la commande ModBus et des réponse ModBus
    par communication UDP si le paramétre est "True" dans _persist.json
    lancé après une commande 'ModBusSend' (si maitre: id == 0) OU une commande 'modbusFonctions.serialModBus.write' (si esclave: id > 0)
    depuis la fonction 'modbusFonctions.envoiMsgModbus(paramMSG, typeMsg)'
-#
def modbusFonctions_envoiMsgModbusUDP(Trame, typeMsg)
    import udpFonctions

    if (drivers["ModBus"]["typeComm"].find("UDP", "OFF") == "OFF" && serveur["udp"].find("activation", "OFF") == "OFF")    return      end
    modbusFonctions.log("ENVOI_MSG_MODBUS_UDP: ------------------ envoiMsgModbusUDP ------------------", LOG_LEVEL_DEBUG_PLUS)

    # Esclave seulement (audit P5.10, 2026-10-25) : le maitre emet par sa file (envoieTete), jamais par ici.
    # La trame part en HEXA (corrige le 2026-09-29) : Trame.tostring() donnait "bytes('...')",
    # que la reception (udpFonctions.lireUDP) ne savait pas relire. "" : envoiUDP choisit l'interface
    # (point d'acces lu dans le persist, sinon STA ; 2026-10-17, C3).
    if (drivers["ModBus"].find("id", 0) > 0)
        udpFonctions.envoiUDP("MultiCast", "", "ModbusUDP " + Trame.tohex())
    end
end
modbusFonctions.envoiMsgModbusUDP = modbusFonctions_envoiMsgModbusUDP

# Esclave : reponse UniCast a la requete recue par l'UDP (2026-10-15, M4 ; appelee par
# envoiMsgModbus). Destinataire = l'IP source de la requete (Info.remote_ip), pas une IP du
# persist : c'est l'adresse reelle du maitre sur le point d'acces. Le tid recu (Info.transaction)
# est renvoye tel quel : le maitre s'en sert pour apparier la reponse a sa requete (M3).
def modbusFonctions_repondUDP(paramMSG, info)
    import udpFonctions
    import string

    var trame = modbusFonctions.prepareTrame(paramMSG, "Reponse")
    var tid = info.find("transaction")
    var message = "ModbusUDP " + (tid != nil ? str(tid) + " " : "") + trame.tohex()
    modbusFonctions.log(string.format("REPOND_UDP: reponse a %s : %s", info["remote_ip"], message), LOG_LEVEL_DEBUG_PLUS)
    udpFonctions.envoiUDP("UniCast", info["remote_ip"], message)
end
modbusFonctions.repondUDP = modbusFonctions_repondUDP

#- Fonction d'envoi de la commande ModBus et des réponse ModBus
    par communication TCP si le paramétre est "True" dans _persist.json
    lancé après une commande 'ModBusSend' (si maitre: id == 0) OU une commande 'modbusFonctions.serialModBus.write' (si esclave: id > 0)
    depuis la fonction 'modbusFonctions.envoiMsgModbus(paramMSG, typeMsg)'

    @ Client: la connexion acceptee par le serveur TCP de l'esclave (tcpFonctions.connexionAsync,
        tcpFonctions.be:153). Esclave seulement (audit P5.10) : le maitre n'emet pas de Reponse.
-#
def modbusFonctions_envoiMsgModbusTCP(Trame, typeMsg)
    import json
    import string

    if (drivers["ModBus"]["typeComm"].find("TCP", "OFF") == "OFF")    return      end
    # TCP demande sans serveur TCP (audit P5.6, 2026-10-25 : serveur.tcp n'est plus force a ON) : avant, la
    # garde exigeait les DEUX a OFF, et l'envoi importait tcpFonctions, non charge sur la carte
    if (serveur["tcp"].find("activation", "OFF") == "OFF")
        modbusFonctions.log("ENVOI_MSG_MODBUS_TCP_ERREUR: typeComm TCP a ON mais serveur TCP a OFF : reponse non envoyee en TCP !", LOG_LEVEL_ERREUR)
        return
    end
    modbusFonctions.log("ENVOI_MSG_MODBUS_TCP: ------------------ envoiMsgModbusTCP ------------------", LOG_LEVEL_DEBUG_PLUS)

    var Client

    # Esclave seulement (audit P5.10, 2026-10-25) : envoiMsgModbus n'envoie en TCP que les Reponse, et le
    # maitre n'en emet pas. Envoi par la connexion que le maitre a ouverte sur le serveur TCP de l'esclave.
    if (drivers["ModBus"].find("id", 0) > 0)
        import tcpFonctions
        Client = tcpFonctions.etat()["connexionAsync"]

        # Si le Maitre ModBus (seul client ModBusTCP) a déjà ouvert la connexion
        if (Client != nil)
            modbusFonctions.log(string.format("ENVOI_MSG_MODBUS_TCP: Message ModBus TCP envoyé: %s %s", "ModbusTCP", Trame.tohex()), LOG_LEVEL_DEBUG_PLUS)
            Client.write(bytes().fromstring("ModbusTCP ") + Trame)
        else modbusFonctions.log("ENVOI_MSG_MODBUS_TCP: Connexion TCP avec le maitre non-initiée !", LOG_LEVEL_ERREUR)
        end
    end
end
modbusFonctions.envoiMsgModbusTCP = modbusFonctions_envoiMsgModbusTCP

# Fonction de lecture de messages ModBus sur le port RS485 (Uniquement pour les esclaves: id > 0)
# Imite le rôle de la fonction native modbus Tasmota
# Puis déclenche les règles locales (tasmota.publish_rule, rien sur MQTT depuis P2-10) ==> règle 'tasmota.add_rule('ModbusReceived')' -> vers la fonction controleModbus.recupereReponseModBus()
def modbusFonctions_lireMsgModbus(typeTitre, msg)
    import string
    import json

    # Audit P7.4 (2026-10-25) : les messages "detail" ne sont construits que s'ils seront ecrits (modele : decrypteMSG),
    # calcule apres les sorties precoces : un tick sans rien a lire n'appelle pas actif()
    var detail = false

    var paramMSG = nil

    tasmota.yield()

    # Recoit message sur le port RS485
    # Decoupage en trames (2026-09-29, audit G2) : le tampon lu toutes les 100 ms etait traite
    # comme UNE trame, puis vide (read + flush). Sur un bus partage (carte 16 relais, cuve,
    # rideau), [reponse d'un autre noeud][requete pour cet esclave] donnait une erreur CRC et
    # la requete etait perdue (timeout cote maitre). Les octets s'accumulent desormais dans
    # tamponSerie, extraitTrames en sort chaque trame RTU valide, et un silence de 100 ms (aucun
    # octet nouveau) clot les trames incompletes.
    if (typeTitre == "ModbusReceived")
        var serie = modbusFonctions.etat()["serialModBus"]
        if (serie == nil)    return    end

        # Audit M4/P9.4 (2026-10-25) : rien a lire et tampon vide (cas courant, toutes les 100 ms) ->
        # sortie sans allouer ; avant, un bytes() vide et une concatenation a chaque tick.
        var dispo = serie.available()
        var tampon = modbusFonctions.etat()["tamponSerie"]
        if (dispo == 0 && size(tampon) == 0)    return    end
        var nouveaux = (dispo > 0) ? serie.read() : nil
        var silence = (nouveaux == nil || size(nouveaux) == 0)
        if (!silence)    tampon = tampon + nouveaux    end
        if (size(tampon) == 0)    return    end
        detail = logFonctions.actif(LOG_LEVEL_DEBUG_PLUS, "modbus")
        if (size(tampon) > 512)    tampon = tampon[size(tampon) - 256 .. size(tampon) - 1]    end     # bus bruite : borne la RAM

        var decoupe = modbusFonctions.extraitTrames(tampon, silence)
        modbusFonctions.etat()["tamponSerie"] = decoupe[1]

        for trame: decoupe[0]
            #- Exemple de json à construire à la réception d'une trame
                @ Count = Nombre d'octets de données reçus ou retournés dans la réponse
                @ Length = Longueur de la tame entière avec le CRC
                @ Values = valeur ou tableau de valeur
                @ Erreur = Erreur de réception (0=OK, 1=Adresse esclave incorrecte, 2=CRC incorrect, 6=Longueur invalide : table de controleModbus.be, distincte de tabErreur)
            -#
            paramMSG = {typeTitre: {"Trame": trame, "DeviceAddress": 0, "FunctionCode": 0, "FunctionName": "", "StartAddress": 0, "Length": 0, "Count": 0, "Values": [], "CRC": 0, "Erreur": 0}}

            # Réception du message
            if detail    modbusFonctions.log("RECEPTION_MSG_MODBUS: -------------------- lireMsgModbus -------------------", LOG_LEVEL_DEBUG_PLUS)    end
            if detail    modbusFonctions.log(string.format("RECEPTION_MSG_MODBUS: Message ModBus reçu = 0x%s", trame.tohex()), LOG_LEVEL_DEBUG_PLUS)    end

            tasmota.yield()

            # Parse la trame (une trame adressee a un autre noeud sort ici en Erreur 1)
            # Erreur 1 n'est pas une faute (2026-10-10) : sur un bus partage, chaque echange des
            # autres noeuds passe ici. decrypteMSG l'a deja journalise ; on l'ignore sans bruit.
            modbusFonctions.decrypteMSG(paramMSG, typeTitre)
            if (paramMSG[typeTitre]["Erreur"] == 1)    continue    end
            if (paramMSG[typeTitre]["Erreur"] != modbusFonctions.tabErreur["noerror"])
                if detail    modbusFonctions.log("RECEPTION_MSG_MODBUS: Message ModBus reçu avec erreur", LOG_LEVEL_DEBUG_PLUS)    end
                continue
            end

            tasmota.yield()

            # Regles locales seulement (P2-10, 2026-12-07) : publish_rule, plus de RESULT sur MQTT (65 % du trafic du
            # broker, lu par personne) ; trace au niveau detail (testeur UDP)
            var recu = string.format("{\"%s\": {\"Trame\": \"%s%02X\", \"DeviceAddress\": %i, \"FunctionCode\": %i, \"FunctionName\": \"%s\", \"StartAddress\": %i, \"Length\": %i, \"Count\": %i, \"Values\": %s, \"Erreur\": %i}}", 
                                                    typeTitre,
                                                    paramMSG[typeTitre]["Trame"].tohex(), paramMSG[typeTitre]["CRC"],
                                                    paramMSG[typeTitre]["DeviceAddress"], paramMSG[typeTitre]["FunctionCode"],
                                                    paramMSG[typeTitre]["FunctionName"], paramMSG[typeTitre]["StartAddress"],
                                                    paramMSG[typeTitre]["Length"], paramMSG[typeTitre]["Count"],  
                                                    paramMSG[typeTitre]["Values"].tostring(), paramMSG[typeTitre]["Erreur"] 
                                                )
            tasmota.publish_rule(recu)
            if detail    modbusFonctions.log("RECEPTION_MSG_MODBUS: " + recu, LOG_LEVEL_DEBUG_PLUS)    end
        end
    # Recoit message sur le port TCP, ou UDP (2026-09-29 : meme trame binaire, relue par
    # udpFonctions.lireUDP). msg["Automatique"] = true marque un push d'esclave (enveloppe
    # "ModbusPushUDP") : il est republie pour que le maitre ne l'acquitte pas.
    elif (typeTitre == "ModbusReceivedTCP" || typeTitre == "ModbusReceivedUDP")
        detail = logFonctions.actif(LOG_LEVEL_DEBUG_PLUS, "modbus")
        #- Exemple de json à construire à la réception d'une trame
            @ Count = Nombre d'octets de données reçus ou retournés dans la réponse
            @ Length = Longueur de la tame entière avec le CRC
            @ Values = valeur ou tableau de valeur
            @ Erreur = Erreur de réception (0=OK, 1=Adresse esclave incorrecte, 2=CRC incorrect, 6=Longueur invalide : table de controleModbus.be, distincte de tabErreur)
        -#
        paramMSG = {typeTitre: {"Trame": "", "Info": {},"DeviceAddress": 0, "FunctionCode": 0, "FunctionName": "", "StartAddress": 0, "Length": 0, "Count": 0, "Values": [], "CRC": 0, "Erreur": 0}}
        paramMSG[typeTitre]["Trame"] = msg["Trame"] 
        paramMSG[typeTitre]["Info"] = msg["Info"] 

        # Réception du message
        if detail    modbusFonctions.log("RECEPTION_MSG_MODBUS: -------------------- lireMsgModbusTCP -------------------", LOG_LEVEL_DEBUG_PLUS)    end
        if detail    modbusFonctions.log(string.format("RECEPTION_MSG_MODBUS: Message ModBus TCP reçu = 0x%s", paramMSG[typeTitre]["Trame"].tohex()), LOG_LEVEL_DEBUG_PLUS)    end
        
        tasmota.yield()
        # Parse la trame
        modbusFonctions.decrypteMSG(paramMSG, typeTitre)
        if (paramMSG[typeTitre]["Erreur"] == 1)    return    end     # pour un autre noeud : deja journalise
        if (paramMSG[typeTitre]["Erreur"] != 0)
            if detail    modbusFonctions.log("RECEPTION_MSG_MODBUS: Message ModBus reçu avec erreur", LOG_LEVEL_DEBUG_PLUS)    end
            return
        end
        if (msg.find("Automatique", false))    paramMSG[typeTitre]["Automatique"] = true    end
        # Numero d'ordre du push (2026-09-29) : un push en double ou en retard sur un plus recent
        # du meme esclave est ecarte ici, avant publication, pour ne pas ecraser un etat plus neuf.
        if (msg.find("Automatique", false) && !modbusFonctions.accepteSeq(paramMSG[typeTitre]["DeviceAddress"], msg.find("Seq")))    return    end
        # Maitre : trame UDP valide (decodee sans erreur, push accepte) -> IP de l'esclave apprise (E2)
        if (typeTitre == "ModbusReceivedUDP" && drivers["ModBus"].find("id", 99) == 0 && isinstance(msg.find("Info"), map))
            modbusFonctions.noteIP(paramMSG[typeTitre]["DeviceAddress"], msg["Info"].find("remote_ip"))
        end

        tasmota.yield()

        # Regles locales seulement (P2-10, 2026-12-07) : publish_rule, plus de RESULT sur MQTT ; trace au niveau detail
        # "Automatique" est publie (2026-09-29) : sans lui, les regles recevaient un push
        # sans son marqueur et apparieReponse pouvait l'acquitter comme une reponse.
        var recu = string.format("{\"%s\": {\"Trame\": \"%s%02X\", \"Info\": %s, \"DeviceAddress\": %i, \"FunctionCode\": %i, \"FunctionName\": \"%s\", \"StartAddress\": %i, \"Length\": %i, \"Count\": %i, \"Values\": %s, \"Erreur\": %i, \"Automatique\": %s}}",
                                                typeTitre,
                                                paramMSG[typeTitre]["Trame"].tohex(), paramMSG[typeTitre]["CRC"], json.dump(paramMSG[typeTitre]["Info"]),
                                                paramMSG[typeTitre]["DeviceAddress"], paramMSG[typeTitre]["FunctionCode"],
                                                paramMSG[typeTitre]["FunctionName"], paramMSG[typeTitre]["StartAddress"],
                                                paramMSG[typeTitre]["Length"], paramMSG[typeTitre]["Count"],  
                                                paramMSG[typeTitre]["Values"].tostring(), paramMSG[typeTitre]["Erreur"],
                                                paramMSG[typeTitre].find("Automatique", false) ? "true" : "false"
                                            )
        tasmota.publish_rule(recu)
        if detail    modbusFonctions.log("RECEPTION_MSG_MODBUS: " + recu, LOG_LEVEL_DEBUG_PLUS)    end
    end
end
modbusFonctions.lireMsgModbus = modbusFonctions_lireMsgModbus

# Numero de relai (index Power) vise par une commande du maitre (2026-09-29).
# Le maitre adresse un relai d'esclave par StartAddress = type + idModBus - 1, avec
# type = 224 ("Relais") ou 256 ("Relais_i", logique inversee cote maitre) : l'esclave
# executait 'Power<StartAddress>' (Power224, Power256...) et aucun relai ne basculait.
# Ruban WS2812 (2026-10-11) : type 1376, meme regle. Le bouton du relai virtuel du maitre envoie
# un 0x06 au registre 1376 : l'esclave lancait 'Power1376' (commande inconnue), le ruban ne
# basculait pas. Le ruban est le relai d'id 1 de la cuve (POWER1).
# Hors de ces plages, StartAddress est pris tel quel (adressage direct historique).
def modbusFonctions_idRelai(StartAddress)
    var sa = int(StartAddress)
    if (sa >= 224 && sa < 256)    return sa - 223    end
    if (sa >= 256 && sa < 288)    return sa - 255    end
    if (sa >= 1376 && sa < 1408)    return sa - 1375    end
    return sa
end
modbusFonctions.idRelai = modbusFonctions_idRelai

# Esclave : etat REEL du ruban WS2812 (relais de type 1376) de registre 'adresse' (type + id - 1),
# lu sur le pilote light : [teinte 0-360, saturation 0-100, luminosite 0-100, animation 0-14, mode],
# echelle HSBColor ; luminosite 0 si le ruban est eteint. nil si aucun ruban actif ne porte ce
# registre (2026-10-11). Mode (2026-10-13, modeRuban) : 0 = AUTO, n = MANUEL pour encore n min,
# 0xFFFF = MANUEL sans fin. L'animation (Scheme) n'est pas dans tasmota.settings : elle est lue par
# '_Scheme' - le '_' empeche Tasmota de publier la reponse en MQTT (support_command.ino:428),
# indispensable ici, appele chaque seconde par surveilleRubans.
def modbusFonctions_etatRuban(adresse)
    import light

    # Ruban gere par ledsFonctions : sa tache de chaque seconde vient de lire '_Scheme', on reprend sa lecture
    # au lieu d'envoyer une 2e commande par seconde (2026-10-24, audit N3/P5.3). Lecture perimee ou absente -> nil.
    var animation = nil
    if (modbusFonctions.rubanGere())
        import ledsFonctions
        animation = ledsFonctions.animationRecente()
    end
    if (animation == nil)
        var reponseScheme = tasmota.cmd("_Scheme", boolMute)
        animation = (isinstance(reponseScheme, map) ? int(reponseScheme.find("Scheme", 0)) : 0)
    end

    for cle: modules.keys()
        var m = modules[cle]
        if (type(m) != "instance" || m.find("activation", "OFF") != "ON")    continue    end
        var relais = m.find("environnement", {}).find("relais")
        if (type(relais) != "instance")    continue    end

        for cleRelai: relais.keys()
            var r = relais[cleRelai]
            if (type(r) != "instance" || r.find("activation", "OFF") != "ON" || r.find("type") != 1376)    continue    end
            if (1376 + int(r.find("id", 1)) - 1 != int(adresse))    continue    end

            var etat = light.get(int(r.find("channel", 0)))
            if (etat == nil)    return [0, 0, 0, animation, modbusFonctions.modeRuban()]    end
            var bri = (etat.find("power", false) ? tasmota.scale_uint(etat.find("bri", 0), 0, 255, 0, 100) : 0)
            return [int(etat.find("hue", 0)), tasmota.scale_uint(etat.find("sat", 0), 0, 255, 0, 100), bri, animation, modbusFonctions.modeRuban()]
        end
    end
    return nil
end
modbusFonctions.etatRuban = modbusFonctions_etatRuban

# true si le ruban de la carte est gere par ledsFonctions (drivers.leds.environnement.leds.ruban actif) :
# modes AUTO/MANUEL, bouton. Sinon ledsFonctions peut etre absent du LittleFS : ne pas l'importer.
def modbusFonctions_rubanGere()
    if (drivers.find("leds", {}).find("activation", "OFF") != "ON")    return false    end
    return (drivers["leds"].find("environnement", {}).find("leds", {}).find("ruban", {}).find("activation", "OFF") == "ON")
end
modbusFonctions.rubanGere = modbusFonctions_rubanGere

# Esclave : mode du ruban pour le 5e registre (2026-10-13) : 0 = AUTO, n = MANUEL pour encore n min
# (1 au moins), 0xFFFF = MANUEL sans fin (dureeManuel 0). 0 si le ruban n'est pas gere.
def modbusFonctions_modeRuban()
    if (!modbusFonctions.rubanGere())    return 0    end
    import ledsFonctions
    if (!ledsFonctions.estManuel())    return 0    end
    var reste = ledsFonctions.resteMinutes()
    if (reste == nil)    return 0xFFFF    end
    return (reste < 1 ? 1 : (reste > 0xFFFE ? 0xFFFE : reste))
end
modbusFonctions.modeRuban = modbusFonctions_modeRuban

# Esclave : commande du maitre sur le ruban (2026-10-13). Toute commande (allumage, couleur,
# animation) est une action : le ruban passe (ou reste) en MANUEL. code 0x04 = couleur suivante de
# la palette, 0x05 = retour en AUTO (ecriture 0x06 au registre du ruban : [code, 0]).
# Retourne false si le ruban n'est pas gere (la commande s'execute alors sans mode MANUEL).
def modbusFonctions_actionRubanMaitre(code)
    if (!modbusFonctions.rubanGere())    return false    end
    import ledsFonctions
    if (code == 0x05)
        ledsFonctions.retourAuto("maitre ModBus")
    else
        ledsFonctions.passeManuel("maitre ModBus")
        if (code == 0x04)    ledsFonctions.couleurSuivante()    end
    end
    return true
end
modbusFonctions.actionRubanMaitre = modbusFonctions_actionRubanMaitre

# Push du ruban WS2812 ESCLAVE -> MAITRE (2026-10-11), appele chaque seconde par controleModbus.
# Le ruban change sans commande du maitre (la cuve le colore selon le niveau, par light.set, qui
# ne declenche aucune regle) : on compare donc l'etat du pilote light au dernier etat pousse, et
# on pousse [teinte, saturation, luminosite, animation] s'il differe. Le clignotement d'erreur ecrit les
# pixels sans toucher l'etat light : il n'est pas pousse. Un push perdu est repare par le
# releve periodique du maitre (lecture 0x03 toutes les 30 s).
def modbusFonctions_surveilleRubans()
    var pousses = modbusFonctions.etat()["rubansPousses"]
    for cle: modules.keys()
        var m = modules[cle]
        if (type(m) != "instance" || m.find("activation", "OFF") != "ON")    continue    end
        var relais = m.find("environnement", {}).find("relais")
        if (type(relais) != "instance")    continue    end
        for cleRelai: relais.keys()
            var r = relais[cleRelai]
            if (type(r) != "instance" || r.find("activation", "OFF") != "ON" || r.find("type") != 1376)    continue    end
            var adresse = 1376 + int(r.find("id", 1)) - 1
            var hsb = modbusFonctions.etatRuban(adresse)
            if (hsb == nil || hsb == pousses.find(adresse))    continue    end
            # Note l'etat seulement s'il est parti : sans UDP, nouvel essai a la seconde suivante
            if (modbusFonctions.pousseEtat(adresse, "uint16", hsb) != nil)    pousses[adresse] = hsb    end
        end
    end
end
modbusFonctions.surveilleRubans = modbusFonctions_surveilleRubans

# Esclave, lecture groupee (drivers.ModBus.lectureGroupee ON, 2026-11-09) : une requete 0x04 de 'n' valeurs uint32
# (Count = 2n registres) servie EN ENTIER : la valeur i est celle de l'analogique ou du compteur actif de registre
# StartAddress + i (type + id - 1, tous modules), la sentinelle si sa mesure n'est pas fraiche. Requete invalide
# (Count impair, plus de 40 registres, trou dans la plage) : code d'erreur pose dans paramMSG["Erreur"],
# journalise, rien n'est emis - jamais les zeros de l'ancien chemin. Retourne true : la requete est traitee ;
# false, sans rien faire, si StartAddress n'est ni une analogique ni un compteur actif (ex. DHT22 1216, deux
# floats = Count 4 envoye par le maitre) : l'ancien chemin de executeCmdModbus la sert comme avant.
def modbusFonctions_sertGroupe(paramMSG, n)
    import string

    # Registre -> appareil, en un seul parcours (meme parcours que executeCmdModbus)
    var appareils = {}
    for cle: modules.keys()
        if (type(modules[cle]) != "instance" || modules[cle].find("activation", "OFF") != "ON")    continue    end
        for famille: ["analogiques", "compteurs"]
            var liste = modules[cle]["environnement"].find(famille)
            if (type(liste) != "instance")    continue    end
            for numCapteur: liste.keys()
                var a = liste[numCapteur]
                if (type(a) == "instance" && a.find("activation", "OFF") == "ON")    appareils[a["type"] + a["id"] - 1] = a    end
            end
        end
    end
    var registre = int(paramMSG["StartAddress"])
    if (!appareils.contains(registre))    return false    end

    var nbRegistres = int(paramMSG["Count"])
    var erreur = nil
    if (nbRegistres % 2 != 0)    erreur = "wrongnbRegistres"
    elif (nbRegistres > 40)      erreur = "tomanydata"         # meme plafond que prepareTrame
    end

    var valeurs = []
    for i: 0 .. n - 1
        if (erreur != nil)    break    end
        var a = appareils.find(registre + i)
        if (a == nil)
            erreur = "wrongstartaddress"
            registre += i
            break
        end
        var frais = modbusFonctions.signaleMesure(registre + i, a.find("nom", str(registre + i)), modbusFonctions.mesureFraiche(registre + i))
        # Un int servi tel quel : en float 32 bits, real(0x7FFFFFFF) = 2^31 deborde l'int32 (sentinelle faussee)
        var v = a.find("value", 0)
        valeurs.push(frais ? (type(v) == "int" ? v : int(real(v))) : modbusFonctions.SENTINELLE_UINT32)
    end

    if (erreur != nil)
        paramMSG["Erreur"] = modbusFonctions.tabErreur[erreur]
        modbusFonctions.log(string.format("SERT_GROUPE: lecture groupee refusee (%s, registre %i, Count %i), rien n'est emis !", erreur, registre, nbRegistres), LOG_LEVEL_ERREUR)
        return true
    end

    paramMSG["type"] = "uint32"
    paramMSG["Count"] = n
    paramMSG["Values"] = valeurs
    if logFonctions.actif(LOG_LEVEL_DEBUG_PLUS, "modbus")    modbusFonctions.log(string.format("SERT_GROUPE: registres %i a %i = %s", registre, registre + n - 1, str(valeurs)), LOG_LEVEL_DEBUG_PLUS)    end
    tasmota.yield()
    modbusFonctions.envoiMsgModbus(paramMSG, "Reponse", registre)
    return true
end
modbusFonctions.sertGroupe = modbusFonctions_sertGroupe

# Fonction chargée d'éxécuter la commande ModBus
# Prépare la réponse pour l'envoyer au maitre
def modbusFonctions_executeCmdModbus(paramMSG)
    import string

    # Audit P7.4 (2026-10-25) : les messages "detail" ne sont construits que s'ils seront ecrits (modele : decrypteMSG)
    var detail = logFonctions.actif(LOG_LEVEL_DEBUG_PLUS, "modbus")

    # Initialise le tableau des valeurs
    tasmota.yield()

    if detail    modbusFonctions.log("EXECUTE_CMD_MODBUS: -------------------- executeCmdModbus -------------------", LOG_LEVEL_DEBUG_PLUS)    end
    if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: DeviceAddress = 0x%02X", paramMSG["DeviceAddress"]), LOG_LEVEL_DEBUG_PLUS)    end
    if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: StartAddress = 0x%04X", paramMSG["StartAddress"]), LOG_LEVEL_DEBUG_PLUS)    end
    if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: FunctionCode = 0x%02X ('%s')", paramMSG["FunctionCode"], paramMSG["FunctionName"]), LOG_LEVEL_DEBUG_PLUS)    end
    if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Count = %i", str(paramMSG["Count"])), LOG_LEVEL_DEBUG_PLUS)    end

    # Poursuit si l'id du module esclave correspond à celui de la trame ==> N'execute pas la commande
    if (paramMSG["DeviceAddress"] != drivers["ModBus"]["id"])   return false    end

    # Lecture groupee (cle de l'esclave) : plusieurs valeurs servies en entier, ou refusees (voir sertGroupe).
    # Sans la cle, pour une seule valeur, ou hors analogiques et compteurs (thermometres), le chemin d'avant
    # (ci-dessous) est inchange.
    if (drivers["ModBus"].find("lectureGroupee", "OFF") == "ON" && paramMSG["FunctionName"] == "LECTURE_REGISTRES_ENTREES" && int(paramMSG["Count"]) / 2 > 1 &&
        modbusFonctions.sertGroupe(paramMSG, int(paramMSG["Count"]) / 2))
        return true
    end

    #-
        Fonction 0x02 ==> Lecture des entrées discrètes (Read Discrete Inputs) : ex=Récupérer l'état de boutons, capteurs, contacts, interrupteurs.
        réponse attendue ==> 
        StartAddress = type + (id-1) (ex: 1, 2, 3, ...): ex Demande de l'état de l'interrupteur n°1=160 (0x00A0)
        Count = 1 (Attend 2 registres de 16 bits)
        ex: Réponse à -> ModBusSend {"DeviceAddress": 3, "FunctionCode": 2, "StartAddress": 160, "type":"uint8", "Count":1, "Values":0}
                    -> 03 02 01 FF E0 70
        Fonction 0x04 ==> "Lecture des entrées analogiques & températures (Input Registers)"     ex=Récupérer une valeur analogique, température, humidité, compteurs etc.
        réponse attendue ==> float: sur 4 octets, 2 registres de 16 bits
        StartAddress = type + (id-1) (ex: 1, 2, 3, ...): ex Demande T° DS18B20 n°1=1312 (0x0520)
        Count = 2 (Attend 2 registres de 16 bits)
        ex: Réponse à -> ModBusSend {"DeviceAddress": 2, "FunctionCode": 4, "StartAddress": 1312, "type":"float", "Count":1, "Values":0}
                    -> 02 04 05 20 00 01 F0 FC
    -#
    # Fonction 0x02 ==> Lecture des entrées discrètes (Read Discrete Inputs) : ex=Récupérer l'état de boutons, capteurs, contacts, interrupteurs.
    # Fonction 0x04 ==> "Lecture des entrées analogiques & températures (Input Registers)"     ex=Récupérer une valeur analogique, température, humidité, compteurs etc.
    if (paramMSG["FunctionName"] == "LECTURE_ENTREES_DISCRETES" || paramMSG["FunctionName"] == "LECTURE_REGISTRES_ENTREES")
        # Détermine le type de capteur à lire
        var typeCapteur = int(paramMSG["StartAddress"])

        # Parcours tous les modules
        for cle: modules.keys()
            #     # Parcours les éléments et capteurs pour le module
            if (type(modules[cle]) != "instance")	continue 	end	

            if (modules[cle].find("activation", "OFF") == "ON")
                for capteurs: modules[cle]["environnement"].keys()
                    if (type(modules[cle]["environnement"][capteurs]) != "instance")	continue 	end

                    for numCapteur: modules[cle]["environnement"][capteurs].keys()
                        if (type(modules[cle]["environnement"][capteurs][numCapteur]) != "instance")	continue 	end

                        if (modules[cle]["environnement"][capteurs][numCapteur].find("activation", "OFF") == "ON")
                            var typo = modules[cle]["environnement"][capteurs][numCapteur]["type"]
                            var id = modules[cle]["environnement"][capteurs][numCapteur]["id"]

                            # Capteur trouvé
                            if (typeCapteur == typo + id - 1)
                                try
                                    # functionCode = 0x04 ==> Récupère la valeur du capteur (Thermomètres ou compteur ou entrées analogiques)
                                    if (paramMSG["FunctionName"] == "LECTURE_REGISTRES_ENTREES")
                                        if (capteurs == "thermometres" || capteurs == "compteurs" || capteurs == "analogiques")
                                            var value = real(modules[cle]["environnement"][capteurs][numCapteur].find("value", 0.00))
                                            # Sans mesure fraiche : sentinelle (NaN / SENTINELLE_UINT32) au lieu de la
                                            # derniere valeur ou de 0 (voir noteMesure, 2026-10-10)
                                            var frais = modbusFonctions.signaleMesure(typeCapteur, modules[cle]["environnement"][capteurs][numCapteur].find("nom", numCapteur),
                                                                                      modbusFonctions.mesureFraiche(typeCapteur))
                                            import math

                                            paramMSG["Count"] /= 2

                                            # DS18B20
                                            if (typo == 1312)
                                                paramMSG["type"] = "float"

                                                paramMSG["Values"].push(frais ? value : math.nan)
                                                if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Demande de la valeur de %s: %.2f", modules[cle]["environnement"][capteurs][numCapteur]["nom"], real(value)), LOG_LEVEL_DEBUG_PLUS)    end
                                            # DHT22 (AM2302)
                                            elif (typo == 1216)
                                                paramMSG["type"] = "float"

                                                paramMSG["Values"].push(frais ? value : math.nan)

                                                value = real(modules[cle]["environnement"][capteurs][numCapteur].find("Humidity", 0.00))
                                                paramMSG["Values"].push(frais ? value : math.nan)

                                                if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Demande de la valeur de %s: %.2f°C / %.2f%%RH", modules[cle]["environnement"][capteurs][numCapteur]["nom"], real(paramMSG["Values"][0]), real(paramMSG["Values"][1])), LOG_LEVEL_DEBUG_PLUS)    end
                                            # COMPTEURS / ENTRÉES ANALOGIQUES
                                            elif (typo == 352 || typo == 4704)
                                                paramMSG["type"] = "uint32"

                                                # Valeur max du compteur imposée par BERRY: int32 (0x7FFFFFFF = 2 147 483 647)
                                                # Idéalement les valeurs max des compteurs sont:   0x3B9AC9FF = 999 999 999
                                                # Au dela de ce chiffre, il redémarrera a 0
                                                paramMSG["Values"].push(frais ? int(value) : modbusFonctions.SENTINELLE_UINT32)
                                                if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Demande de la valeur de %s: %u", modules[cle]["environnement"][capteurs][numCapteur]["nom"], value), LOG_LEVEL_DEBUG_PLUS)    end
                                            end
                                        end
                                    # functionCode = 0x02 ==> Récupère la valeur de l'interrupteur / capteur / bouton
                                    elif (paramMSG["FunctionName"] == "LECTURE_ENTREES_DISCRETES")
                                        if (capteurs == "interrupteurs" || capteurs == "boutons" || capteurs == "capteurs")
                                            var etat = modules[cle]["environnement"][capteurs][numCapteur]["etat"]
                                            var value = 0

                                            paramMSG["type"] = "uint8"

                                            if (modules[cle]["environnement"][capteurs][numCapteur].find("SwitchMode", 1) == 1)
                                                value = (etat == "ON" ? 0xFF : 0x00)
                                            elif (modules[cle]["environnement"][capteurs][numCapteur].find("SwitchMode", 1) == 2)
                                                value = (etat == "ON" ? 0x00 : 0xFF)
                                            end
                                            
                                            paramMSG["Values"].push(value)
                                            if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Values modifiées = %s", str(paramMSG["Values"])), LOG_LEVEL_DEBUG_PLUS)    end

                                            if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Demande de la valeur de %s: %i (%s)", modules[cle]["environnement"][capteurs][numCapteur]["nom"], int(value), etat), LOG_LEVEL_DEBUG_PLUS)    end
                                        end
                                    end

                                    # Renvoi exactement la réponse s'il accepte la commande
                                    tasmota.yield()
                                    modbusFonctions.envoiMsgModbus(paramMSG, "Reponse", typeCapteur)
                                except .. as e, m
                                    modbusFonctions.log("EXECUTE_CMD_MODBUS_ERREUR: reponse a la commande ModBus (etat des capteurs) impossible : " + str(e) + " - " + str(m) + " !", LOG_LEVEL_ERREUR)
                                end
                            end
                        end
                    end
                end
            end
        end
    # Fonction 0x03 ==> Lecture des registres de maintien (2026-10-11) : etat REEL d'un ruban
    # WS2812 (type 1376), releve par le maitre au demarrage et a chaque releve periodique.
    # Reponse sur 5 registres de 16 bits, a l'echelle de la commande HSBColor :
    # [teinte 0-360, saturation 0-100, luminosite 0-100, animation 0-14, mode] ; luminosite 0 = ruban
    # eteint ; mode : voir modeRuban. Un maitre qui en demande moins (3 avant l'animation, 4 avant
    # le mode, 2026-10-13) en recoit autant qu'il en demande, 3 au moins.
    elif (paramMSG["FunctionName"] == "LECTURE_REGISTRES_HOLDER")
        var hsb = modbusFonctions.etatRuban(paramMSG["StartAddress"])
        if (hsb == nil)
            modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: lecture 0x03 d'un ruban WS2812 inexistant (StartAddress %i)", paramMSG["StartAddress"]), LOG_LEVEL_ERREUR)
            return false
        end

        var nbRegistres = int(paramMSG.find("Count", 3))
        if (nbRegistres > 5)    nbRegistres = 5    elif (nbRegistres < 3)    nbRegistres = 3    end
        paramMSG["type"] = "uint16"
        paramMSG["Count"] = nbRegistres
        paramMSG["Values"] = hsb[0 .. nbRegistres - 1]
        if detail
            modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Etat du ruban WS2812 (registre %i) : teinte %i, saturation %i, luminosite %i, animation %i, mode %i",
                                              paramMSG["StartAddress"], hsb[0], hsb[1], hsb[2], hsb[3], hsb[4]), LOG_LEVEL_DEBUG_PLUS)
        end

        tasmota.yield()
        modbusFonctions.envoiMsgModbus(paramMSG, "Reponse", paramMSG["StartAddress"])
    # Fonction 0x01 ==> Lecture des coils (2026-09-29) : etat REEL d'un relai, releve par le
    # maitre pour le comparer a l'etat qu'il a commande. Reponse sur un bit : 1 = Power ON.
    # StartAddress = type + idModBus - 1, ramene a l'index Power par idRelai.
    elif (paramMSG["FunctionName"] == "LECTURE_COILS")
        var idRelai = modbusFonctions.idRelai(paramMSG["StartAddress"])
        var power = tasmota.get_power()
        if (idRelai < 1 || idRelai > size(power))
            modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: lecture 0x01 d'un relai inexistant (StartAddress %i -> Power%i)", paramMSG["StartAddress"], idRelai), LOG_LEVEL_ERREUR)
            return false
        end

        paramMSG["type"] = "uint8"
        paramMSG["Values"].push(power[idRelai - 1] ? 1 : 0)
        if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Etat du relai %i : %s", idRelai, power[idRelai - 1] ? "ON" : "OFF"), LOG_LEVEL_DEBUG_PLUS)    end

        tasmota.yield()
        modbusFonctions.envoiMsgModbus(paramMSG, "Reponse", paramMSG["StartAddress"])
    # Fonction 0x05 ==> "Écriture d’une sortie digitale unique (Coil)"   ex=Activer 1 relai
    # ex: Réponse à -> ModBusSend {"DeviceAddress": 1, "FunctionCode": 5, "StartAddress": 1, "type":"bit", "Count":1, "Values":[0]}
    elif (paramMSG["FunctionName"] == "ECRITURE_COIL_UNIQUE")
        if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: value = 0x%02X", paramMSG["Values"][0]), LOG_LEVEL_DEBUG_PLUS)    end

        # Ruban WS2812 : la commande du maitre le passe en MANUEL (2026-10-13)
        if (int(paramMSG["StartAddress"]) >= 1376 && int(paramMSG["StartAddress"]) < 1408)    modbusFonctions.actionRubanMaitre(0)    end

        # Execute la commande
        tasmota.cmd(string.format("Power%i %s", modbusFonctions.idRelai(paramMSG["StartAddress"]), (paramMSG["Values"][0] == 0xFF ? "ON" : "OFF")))

        # Renvoi exactement la même trame s'il accepte la commande
        if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Commande le Relai %i: %s (%s)", paramMSG["StartAddress"], str(paramMSG["Values"]), (paramMSG["Values"][0] == 0xFF ? "ON" : "OFF")), LOG_LEVEL_DEBUG_PLUS)    end

        tasmota.yield()
        modbusFonctions.envoiMsgModbus(paramMSG, "Reponse", paramMSG["StartAddress"])
    # Fonction 0x06 ==> "Écriture dans un registre (Write Single Register)"     ex=Changer une valeur analogique / Relai temporisé
    # ex: Réponse à -> ModBusSend {"DeviceAddress": 1, "FunctionCode": 6, "StartAddress": 1, "type":"bit", "Count":1, "Values":[0]}
    elif (paramMSG["FunctionName"] == "ECRITURE_REGISTRE_UNIQUE")
        var commande = paramMSG["Values"][0]
        var delai = paramMSG["Values"][1]           # 0s < delai < 255s

        paramMSG["type"] = "uint8"

        if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: commande = 0x%02X", commande), LOG_LEVEL_DEBUG_PLUS)    end
        if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: delai = 0x%02X", delai), LOG_LEVEL_DEBUG_PLUS)    end

        # Ruban WS2812 (registres 1376 a 1407), commande 0x03 = animation (2026-10-11) : le 2e octet
        # porte le numero d'animation (commande Tasmota 'Scheme', 0 = une seule couleur), envoye par
        # le menu "Animations LEDs" du maitre (modBus_TasmotaSlaveModBus.Scheme). Un seul registre :
        # la couleur que l'esclave donne lui-meme a son ruban n'est pas reecrite.
        var sa = int(paramMSG["StartAddress"])
        var ruban = (sa >= 1376 && sa < 1408)

        # Ruban WS2812, commandes 0x04 = couleur suivante de la palette, 0x05 = retour en AUTO
        # (2026-10-13, bouton et page du maitre) : pas de Power, l'esclave repond par la meme trame.
        if (ruban && (commande == 0x04 || commande == 0x05))
            var gere = modbusFonctions.actionRubanMaitre(commande)
            modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Ruban (registre %i) : %s%s", sa, (commande == 0x04 ? "couleur suivante" : "retour en AUTO"),
                                              (gere ? "" : " ignore, ruban non gere (drivers leds ruban)")), (gere ? LOG_LEVEL_DEBUG : LOG_LEVEL_ERREUR))
            tasmota.yield()
            modbusFonctions.envoiMsgModbus(paramMSG, "Reponse", sa)
            return
        end
        # Toute autre commande du maitre sur le ruban (animation, allumage) le passe en MANUEL
        if (ruban)    modbusFonctions.actionRubanMaitre(0)    end

        if (commande == 0x03 && ruban)
            var reponseScheme = tasmota.cmd(string.format("Scheme %i", delai), boolMute)
            modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Animation %i du ruban (registre %i) -> %s", delai, sa, str(reponseScheme)), LOG_LEVEL_DEBUG)
            tasmota.yield()
            modbusFonctions.envoiMsgModbus(paramMSG, "Reponse", sa)
            return
        end

        # Execute la commande
        var idRelai = modbusFonctions.idRelai(paramMSG["StartAddress"])
        tasmota.cmd(string.format("Power%i %s", idRelai, (commande == 0x02 ? "ON" : "OFF")))
        # Inverse la commande si le timer est supérieur à 0
        if (delai > 0)
            tasmota.set_timer(delai * 1000, def()   tasmota.cmd(string.format("Power%i %s", idRelai, (commande == 0x02 ? "OFF" : "ON")))  end)
        end

        # Renvoi exactement la même trame s'il accepte la commande
        if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Commande le %i: %s (délai = %d)", paramMSG["StartAddress"], (paramMSG["Values"][0] == 0xFF ? "ON" : "OFF"), delai), LOG_LEVEL_DEBUG_PLUS)    end

        tasmota.yield()
        modbusFonctions.envoiMsgModbus(paramMSG, "Reponse", paramMSG["StartAddress"])
    # Fonction 0x10 ==> "Écriture de plusieurs registres (Write Multiple Registers)"     ex= commande d'une LED WS2812B (la couleur, la saturation, la luminosite)
    # Count = Nb. de registres de 16 bits à ecrire
    # ex Réponse attendue ==> Nb. de registres de 16 bits écrits
    elif (paramMSG["FunctionName"] == "ECRITURE_REGISTRES_HOLDER")
        # Détermine le type device à modifier
        var typeDevice = int(paramMSG["StartAddress"])

        # Parcours tous les modules pour trouver et modifier le device
        for cle: modules.keys()
            # Parcours les éléments et capteurs pour le module
            if (type(modules[cle]) != "instance")	continue 	end	

            if (modules[cle].find("activation", "OFF") == "ON")
                for capteurs: modules[cle]["environnement"].keys()
                    if (type(modules[cle]["environnement"][capteurs]) != "instance")	continue 	end

                    for numCapteur: modules[cle]["environnement"][capteurs].keys()
                        if (type(modules[cle]["environnement"][capteurs][numCapteur]) != "instance")	continue 	end

                        if (modules[cle]["environnement"][capteurs][numCapteur].find("activation", "OFF") == "ON")
                            var typo = modules[cle]["environnement"][capteurs][numCapteur]["type"]
                            var id = modules[cle]["environnement"][capteurs][numCapteur]["id"]

                            # Capteur trouvé
                            if (typeDevice == typo + id - 1)
                                # LEDS WS2812B
                                if (typo == 1376)
                                    try
                                        # Enregistre les nouvelles valeurs en json
                                        var couleur = paramMSG["Values"][0]
                                        var saturation = paramMSG["Values"][1]
                                        var luminosite = paramMSG["Values"][2]

                                        paramMSG["type"] = "uint16"

                                        modules[cle]["environnement"][capteurs][numCapteur]["couleur"] = couleur
                                        modules[cle]["environnement"][capteurs][numCapteur]["saturation"] = saturation
                                        modules[cle]["environnement"][capteurs][numCapteur]["value"] = luminosite
                                        
                                        if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Modifie la couleur de %s: %i", modules[cle]["environnement"][capteurs][numCapteur]["nom"], luminosite), LOG_LEVEL_DEBUG_PLUS)    end
                                    
                                        # Couleur imposee par le maitre : le ruban passe en MANUEL (2026-10-13)
                                        modbusFonctions.actionRubanMaitre(0)

                                        # Execute les commandes
                                        var reponse  = tasmota.cmd(string.format("HSBColor %i, %i, %i", couleur, saturation, luminosite), boolMute)

                                        # Prépare les valeurs à renvoyer
                                        paramMSG["Values"][0] = int(string.split(reponse["HSBColor"], ",")[0])
                                        paramMSG["Values"][1] = int(string.split(reponse["HSBColor"], ",")[1])
                                        paramMSG["Values"][2] = int(string.split(reponse["HSBColor"], ",")[2])

                                        if detail    modbusFonctions.log(string.format("EXECUTE_CMD_MODBUS: Values = %s", str(paramMSG["Values"])), LOG_LEVEL_DEBUG_PLUS)    end

                                        # Renvoi exactement la réponse s'il accepte la commande
                                        tasmota.yield()
                                        modbusFonctions.envoiMsgModbus(paramMSG, "Reponse", typeDevice)
                                    except .. as e, m
                                        modbusFonctions.log("EXECUTE_CMD_MODBUS_ERREUR: commande de couleur du ruban (HSBColor) impossible : " + str(e) + " - " + str(m) + " !", LOG_LEVEL_ERREUR)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end
modbusFonctions.executeCmdModbus = modbusFonctions_executeCmdModbus

#- Fonction chargée de parser les caractéristiques du message ModBus
    S'appuie sur la fonction 'void ModbusBridgeHandle(void)' de 'xdrv_63_modbus_bridge.ino'
    Sort un résultat sous format json
    @typeTitre = "ModbusReceived"
    paramMSG[typeTitre]["Erreur"] permet au traitement de savoir si le message est valide ou non
-#
def modbusFonctions_decrypteMSG(paramMSG, typeTitre)
    import string
    import crc
    import json

    # Appelee a chaque trame recue (bus serie partage, UDP, TCP) : les messages "detail" ne sont
    # construits que s'ils seront ecrits. Berry construit la chaine (string.format, str(liste)) AVANT
    # d'appeler log() : sans cette garde, chaque trame allouait ~20 chaines aussitot jetees.
    var detail = logFonctions.actif(LOG_LEVEL_DEBUG_PLUS, "modbus")

    # Réception du message
    if detail    modbusFonctions.log("DECRYPTE_MSG_MODBUS: -------------------- decrypteMSG -------------------", LOG_LEVEL_DEBUG_PLUS)    end
    paramMSG[typeTitre]["Erreur"] = 0
    paramMSG[typeTitre]["Values"] = []

    # Parse la trame
    paramMSG[typeTitre]["DeviceAddress"] = paramMSG[typeTitre]["Trame"].get(0, -1)
    if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: DeviceAddress = 0x%02X", paramMSG[typeTitre]["DeviceAddress"]), LOG_LEVEL_DEBUG_PLUS)    end

    # Retourne 'Erreur=1' si l'adresse de l'esclave est incorrecte
    if (paramMSG[typeTitre]["DeviceAddress"] != drivers["ModBus"]["id"])
        # Refuse le message si l'ID de l'esclave ne correspond pas
        if (drivers["ModBus"].find("id", 0) > 0)  
            paramMSG[typeTitre]["Erreur"] = 1 
            if detail    modbusFonctions.log("DECRYPTE_MSG_MODBUS: Ce n'est pas un message pour ce module !", LOG_LEVEL_DEBUG_PLUS)    end
            return
        end
    end

    tasmota.yield()
    # Détermine la taille totale de la trame reçue
    paramMSG[typeTitre]["Length"] = paramMSG[typeTitre]["Trame"].size()
    if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Taille totale de la trame : %i octets", paramMSG[typeTitre]["Length"]), LOG_LEVEL_DEBUG_PLUS)    end

    # Extrait & Supprime le CRC
    paramMSG[typeTitre]["CRC"] = paramMSG[typeTitre]["Trame"].get(paramMSG[typeTitre]["Length"] - 2, -2)
    paramMSG[typeTitre]["crcCalcule"] = modbusFonctions.crc16modbus(paramMSG[typeTitre]["Trame"].resize(paramMSG[typeTitre]["Trame"].size() - 2))
    
    if detail
        modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: CRC reçu = 0x%04X", paramMSG[typeTitre]["CRC"]), LOG_LEVEL_DEBUG_PLUS)
        modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: CRC calculé = 0x%04X", paramMSG[typeTitre]["crcCalcule"]), LOG_LEVEL_DEBUG_PLUS)
    end

    tasmota.yield()

    # Retourne 'Erreur=2' si le CRC est inexacte
    if (paramMSG[typeTitre]["CRC"] != paramMSG[typeTitre]["crcCalcule"])
        paramMSG[typeTitre]["Erreur"] = 2
        if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Le message ModBus reçu est incomplet & le CRC est inexacte = %04X", paramMSG[typeTitre]["CRC"]), LOG_LEVEL_DEBUG_PLUS)    end
        return
    end

    # Détermine quelle est la fonction demandée pour définir la taille de la trame attendue
    # Détermine si le message ModBus TCP est une réponse automatique d'esclave ou une réponse à une commande du Maitre
    paramMSG[typeTitre]["FunctionCode"] = paramMSG[typeTitre]["Trame"].get(1, -1)

    # Le drapeau doit SURVIVRE au masquage : une fois le bit 0x80 efface, une telemetrie
    # spontanee 0x82 devient indiscernable d'une reponse a une requete 0x02 en vol, et
    # acquitterait cette requete a tort (apparieReponse s'appuie dessus).
    paramMSG[typeTitre]["Automatique"] = false
    if (paramMSG[typeTitre]["FunctionCode"] & 0x80 == 0x80)
        # Transformation pour récupérer la fonction réelle
        paramMSG[typeTitre]["FunctionCode"] &= 0x7F
        paramMSG[typeTitre]["Automatique"] = true
        if detail    modbusFonctions.log("DECRYPTE_MSG_MODBUS: Type de msg Modbus = Automatique", LOG_LEVEL_DEBUG_PLUS)    end
    else
        if detail    modbusFonctions.log("DECRYPTE_MSG_MODBUS: Type de msg Modbus = Réponse à un ordre", LOG_LEVEL_DEBUG_PLUS)    end
    end

    paramMSG[typeTitre]["FunctionName"] = modbusFonctions.tabFonctionsName[paramMSG[typeTitre]["FunctionCode"]]
    paramMSG[typeTitre]["StartAddress"] = paramMSG[typeTitre]["Trame"].get(2, -2)

    if detail
        modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: FunctionCode = 0x%02X ('%s')", paramMSG[typeTitre]["FunctionCode"], paramMSG[typeTitre]["FunctionName"]), LOG_LEVEL_DEBUG_PLUS)
        modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: StartAddress = 0x%04X", paramMSG[typeTitre]["StartAddress"]), LOG_LEVEL_DEBUG_PLUS)
    end

    # MAITRE : REPONSE d'un esclave venue par le reseau (2026-10-17, commandes sans fil E3 ; en serie,
    # c'est le pont Tasmota qui decode). La forme standard d'une reponse differe de celle d'une requete :
    #   lecture 0x01 a 0x04 : adresse, code, NOMBRE D'OCTETS, donnees, CRC (5 + n octets) ;
    #   ecriture 0x10       : adresse, code, registre, quantite, CRC (8 octets, sans donnees).
    # Seules les formes de requete etaient lues : toute reponse de lecture sortait en Erreur 6, et la
    # reponse 0x10 aussi. Lecture 0x03/0x04 : 'Values' = registres BRUTS de 16 bits, convertis selon le
    # type de la requete par apparieReponse (la trame ne dit ni le registre, ni le type). 0x05/0x06 : la
    # reponse est l'echo de la requete, lue plus bas comme avant. Les push (0x10 avec donnees) et les
    # telemetries (bit 0x80) gardent la lecture d'avant.
    if (drivers["ModBus"].find("id", 99) == 0 && !paramMSG[typeTitre]["Automatique"])
        var fc = paramMSG[typeTitre]["FunctionCode"]
        var trame = paramMSG[typeTitre]["Trame"]                # CRC deja retire (resize ci-dessus)
        var longueur = paramMSG[typeTitre]["Length"]
        if (fc >= 0x01 && fc <= 0x04)
            var nbOctets = trame.get(2, 1)
            if (longueur != 5 + nbOctets)
                paramMSG[typeTitre]["Erreur"] = 6
                # Reponse d'esclave rejetee : erreur (charte). Les appelants ne journalisent l'Erreur 6
                # qu'en detail ; un datagramme UDP arrive entier, une longueur fausse est une vraie anomalie.
                modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: reponse de lecture incomplete : %i octets recus, %i attendus", longueur, 5 + nbOctets), LOG_LEVEL_ERREUR)
                return
            end
            paramMSG[typeTitre]["StartAddress"] = 0             # complete par apparieReponse, depuis la requete
            if (fc <= 0x02)
                for i: 0 .. nbOctets - 1    paramMSG[typeTitre]["Values"].push(trame.get(3 + i, 1))    end
                paramMSG[typeTitre]["Count"] = nbOctets
            else
                for i: 0 .. (nbOctets / 2) - 1    paramMSG[typeTitre]["Values"].push(trame.get(3 + (i * 2), -2))    end
                paramMSG[typeTitre]["Count"] = nbOctets / 2
            end
            if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: reponse de lecture, Values = %s", str(paramMSG[typeTitre]["Values"])), LOG_LEVEL_DEBUG_PLUS)    end
            return
        elif (fc == 0x10 && longueur == 8)
            paramMSG[typeTitre]["Count"] = trame.get(4, -2)
            if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: reponse d'ecriture 0x10, %i registre(s)", paramMSG[typeTitre]["Count"]), LOG_LEVEL_DEBUG_PLUS)    end
            return
        end
    end

    # Récupère les valeurs reçues en fonction de la fonction
    # FunctionCode = 0x02 (Lecture de l'état d'interrupteurs/capteurs)| 0x03 | 0x04 (Lecture T°/Hum./Compteurs/Entrées analogiques)
    if (paramMSG[typeTitre]["FunctionName"] == "LECTURE_COILS" || paramMSG[typeTitre]["FunctionName"] == "LECTURE_ENTREES_DISCRETES" || paramMSG[typeTitre]["FunctionName"] == "LECTURE_REGISTRES_HOLDER" || paramMSG[typeTitre]["FunctionName"] == "LECTURE_REGISTRES_ENTREES")
        # Détermine le nombre d'octets de données attendus
        paramMSG[typeTitre]["Count"] = paramMSG[typeTitre]["Trame"].get(4, -2)
        if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Count (Nb. octets demandés) = %i", paramMSG[typeTitre]["Count"]), LOG_LEVEL_DEBUG_PLUS)    end

        # Sort de la fonction si la longueur de la trame reçue est != 8 octets
        if (paramMSG[typeTitre]["Length"] != 8)
            paramMSG[typeTitre]["Erreur"] = 6
            if detail
                modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Le message ModBus reçu est incomplet ! Longueur reçue = %i octets | Longueur attendue = %i octets",
                                                    paramMSG[typeTitre]["Length"], 8), LOG_LEVEL_DEBUG_PLUS)
            end
            return
        end
    # FunctionCode = 0x05 | 0x06 (Ecriture de la valeur de relais)
    elif (paramMSG[typeTitre]["FunctionName"] == "ECRITURE_COIL_UNIQUE" || paramMSG[typeTitre]["FunctionName"] == "ECRITURE_REGISTRE_UNIQUE")
        # Détermine le nombre d'octets de données attendus
        paramMSG[typeTitre]["Count"] = 2
        if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Count (Nb. octets demandés) = %i", paramMSG[typeTitre]["Count"]), LOG_LEVEL_DEBUG_PLUS)    end

        # Sort de la fonction si la longueur de la trame reçue est != 8 octets
        if (paramMSG[typeTitre]["Length"] != 8)
            paramMSG[typeTitre]["Erreur"] = 6
            if detail
                modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Le message ModBus reçu est incomplet ! Longueur reçue = %i octets | Longueur attendue = %i octets",
                                                    paramMSG[typeTitre]["Length"], 8), LOG_LEVEL_DEBUG_PLUS)
            end
            return
        end

        paramMSG[typeTitre]["Values"].push(paramMSG[typeTitre]["Trame"].get(4, -1))
        if(paramMSG[typeTitre]["FunctionName"] == "ECRITURE_REGISTRE_UNIQUE")   paramMSG[typeTitre]["Values"].push(paramMSG[typeTitre]["Trame"].get(5, -1))     end
    # FunctionCode = 0x10 (Ecriture de plusieurs de registres tels que LEDs WS2812B)
    elif (paramMSG[typeTitre]["FunctionName"] == "ECRITURE_REGISTRES_HOLDER")
        # Détermine le nombre de registres de données à écrire
        paramMSG[typeTitre]["Count"] = paramMSG[typeTitre]["Trame"].get(4, -2)
        if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Count (Nb. registres à écrire) = %i", paramMSG[typeTitre]["Count"]), LOG_LEVEL_DEBUG_PLUS)    end

        # Détermine le nombre d'octets/donnee à écrire
        paramMSG[typeTitre]["type"] = int(paramMSG[typeTitre]["Trame"].get(6, -1) / paramMSG[typeTitre]["Count"])
        for item: modbusFonctions.tabType.keys()
            if (modbusFonctions.tabType[item] == paramMSG[typeTitre]["type"])
                paramMSG[typeTitre]["type"] = item
                break
            end
        end
        if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Type = %s", paramMSG[typeTitre]["type"]), LOG_LEVEL_DEBUG_PLUS)    end

        # Sort de la fonction si la longueur de la trame reçue est != (9 + Count) octets
        if (paramMSG[typeTitre]["Length"] != (9 + (paramMSG[typeTitre]["Count"] * 2)))
            paramMSG[typeTitre]["Erreur"] = 6
            if detail
                modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Le message ModBus reçu est incomplet ! Longueur reçue = %i octets | Longueur attendue = %i octets",
                                                    paramMSG[typeTitre]["Length"], (9 + (paramMSG[typeTitre]["Count"] * 2))), LOG_LEVEL_DEBUG_PLUS)
            end
            return
        end

        for nb: 0 .. paramMSG[typeTitre]["Count"] - 1
            paramMSG[typeTitre]["Values"].push(paramMSG[typeTitre]["Trame"].get(7 + (nb * 2), -2))
        end
    end

    if detail    modbusFonctions.log(string.format("DECRYPTE_MSG_MODBUS: Values = %s", str(paramMSG[typeTitre]["Values"])), LOG_LEVEL_DEBUG_PLUS)    end
end
modbusFonctions.decrypteMSG = modbusFonctions_decrypteMSG

#- Prépare la Trame ModBus à partir des paramètres du message json  à envoyer
    S'appuie sur la fonction 'void CmndModbusBridgeSend(char *json_in)' de 'xdrv_63_modbus_bridge.ino'
    Récupère les données à envoyer par ModBus & Ajoute le CRC
    Se comporte différemment selon que ce message représente une commande ou une réponse
    @paramMSG = json représentant le message ModBus à envoyer
    @typeMsg = "Commande" (valeur par défaut) ou "Reponse"
-#
def modbusFonctions_prepareTrame(paramMSG, typeMsg)
    import json
    import string

    var Trame = bytes()
    var bitMode = false
    var crcCalcule = 0

    # modbusFonctions.nbValeurs = modbusBridge.count (code C++)
    # modbusFonctions.nbRegistres = modbusBridge.dataCount (code C++)
    # modbusFonctions.nbOctets = modbusBridge.byteCount (code C++)

    # Valeur par défaut du type de message
    if (typeMsg == nil)    typeMsg = "Commande"     end

    # Ecrit les valeurs en big endian par defaut (octets de poids lourds diffusés en 1er): "endian": "lsb"
    # if (paramMSG["Endian"] == nil)    paramMSG["Endian"] = "lsb"     end

    modbusFonctions.log("PREPARE_TRAME_MODBUS: ------------------ prepareTrame ------------------", LOG_LEVEL_DEBUG_PLUS)

    # Le bit 0x80 marque une TELEMETRIE spontanee esclave -> maitre (dialecte maison, voir
    # globalFonctions.be:190/232/276/371). Le nom de fonction et les regles de format se
    # lisent sur le code de BASE ; la trame emise garde le bit (:Trame.add ci-dessous),
    # c'est lui qui dit au maitre "ceci n'est pas la reponse a ta requete".
    # Sans ce masquage, tabFonctionsName[0x82] sortait des bornes (18 entrees) et levait
    # une exception : aucune telemetrie ne pouvait etre emise.
    var codeBase = paramMSG["FunctionCode"] & 0x7F
    paramMSG["Automatique"] = (codeBase != paramMSG["FunctionCode"])

    if (codeBase >= size(modbusFonctions.tabFonctionsName))
        paramMSG["FunctionName"] = "UNDEFINED"
    else
        paramMSG["FunctionName"] = modbusFonctions.tabFonctionsName[codeBase]
    end
    paramMSG["Erreur"] = 0

    # Reconstruction de la trame à envoyer
    Trame.add(paramMSG["DeviceAddress"], 1)
    Trame.add(paramMSG["FunctionCode"], 1)

    # Calcule le nombre d'octets de données à envoyer/pour réponse en fonction du type de donnée
    # Minimum, un valeur envoyée est aux format int8 (pour les coils) / int16 (pour les registres)
    modbusFonctions.etat()["nbValeurs"] = paramMSG.find("Count", 1)

    # Si functionCode = 0x01 |0x02 | 0x0F:
    # Count != Nb de registres
    # Count = Nb de bits à lire / écrire => On calcul le nombre d'octets de données à lire / écrire
    if (paramMSG["FunctionName"] == "LECTURE_COILS" || paramMSG["FunctionName"] == "LECTURE_ENTREES_DISCRETES" || paramMSG["FunctionName"] == "ECRITURE_COILS")
        bitMode = true
    end

    # Induit une erreur si DeviceAddress == 0x00, ou si le code fonction n'est pas en liste
    # blanche. Le test porte sur codeBase : un code de telemetrie (bit 0x80) est autorise
    # exactement quand son code de base l'est - sinon 0x82 (= 0x02 | 0x80) etait rejete en
    # wrongfunctioncode, et la telemetrie ne partait jamais.
    if (paramMSG.find("DeviceAddress", 0x00) == 0)
        paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongdeviceaddress"]        # Erreur = 2
    elif (codeBase > modbusFonctions.ECRITURE_REGISTRE_UNIQUE && codeBase != modbusFonctions.ECRITURE_COILS && codeBase != modbusFonctions.ECRITURE_REGISTRES_HOLDER && codeBase != modbusFonctions.ISALIVE_ESCLAVE)
        paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongfunctioncode"]         # Erreur = 3
    else
        if (paramMSG["FunctionName"] == "UNDEFINED")    paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongfunctioncode"]     end     # Erreur = 3
    end

    # Par défaut : type == "int8"
    paramMSG["type"] = paramMSG.find("type", "int8")   

    # Calcule le nombre d'octets à lire / écrire (modbusFonctions.nbOctets)
    if (bitMode)    modbusFonctions.etat()["nbOctets"] = (modbusFonctions.etat()["nbValeurs"] + 7) / 8     end

    # Calcule le nombre de registres à lire / écrire (modbusFonctions.nbRegistres)
    if (paramMSG.find("type", "") == "int8" || paramMSG.find("type", "") == "uint8")
        modbusFonctions.etat()["nbRegistres"] = (bitMode ? modbusFonctions.etat()["nbValeurs"] : ((modbusFonctions.etat()["nbValeurs"] - 1) / 2) + 1)
    elif (paramMSG.find("type", "") == "int16" || paramMSG.find("type", "") == "uint16" || paramMSG.find("type", "") == "")
        if (paramMSG.find("type", "") == "uint16")   paramMSG["type"] = "uint16"     end
        modbusFonctions.etat()["nbRegistres"] = modbusFonctions.etat()["nbValeurs"]
    elif (paramMSG.find("type", "") == "int32" || paramMSG.find("type", "") == "uint32" || paramMSG.find("type", "") == "float")
        modbusFonctions.etat()["nbRegistres"] = (bitMode ? modbusFonctions.etat()["nbValeurs"] : 2 * modbusFonctions.etat()["nbValeurs"])
    elif (paramMSG.find("type", "") == "raw")
        modbusFonctions.etat()["nbRegistres"] = (bitMode ? modbusFonctions.etat()["nbValeurs"] : ((modbusFonctions.etat()["nbValeurs"] - 1) / 2) + 1)
    elif (paramMSG.find("type", "") == "hex")
        modbusFonctions.etat()["nbRegistres"] = (bitMode ? modbusFonctions.etat()["nbValeurs"] : ((modbusFonctions.etat()["nbValeurs"] - 1) / 2) + 1)
    elif (paramMSG.find("type", "") == "bit")
        modbusFonctions.etat()["nbRegistres"] = (bitMode ? modbusFonctions.etat()["nbValeurs"] : ((modbusFonctions.etat()["nbValeurs"] - 1) / 16) + 1)
    else
        paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongtype"]
    end

    # Previent l'overflow du buffer 
    if ((!bitMode) && (modbusFonctions.etat()["nbRegistres"] > modbusFonctions.MBR_MAX_REGISTERS))
        paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongnbValeurs"]
    end

    if ((bitMode) && (modbusFonctions.etat()["nbRegistres"] > modbusFonctions.MBR_MAX_REGISTERS * 8))
        paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongnbValeurs"]
    end

    var writeDataSize = size(paramMSG["Values"])
    var writeDataSize2 = 0
    var writeData = bytes()

    # Détecte si le nombre de données demandées est valide
    # functionCode = 0x05
    if(paramMSG["FunctionName"] == "ECRITURE_COIL_UNIQUE")
        if (modbusFonctions.etat()["nbValeurs"] != 1)     paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongnbValeurs"]     end
    # functionCode = 0x06
    elif(paramMSG["FunctionName"] == "ECRITURE_REGISTRE_UNIQUE")
    # functionCode = 0x0F
    elif(paramMSG["FunctionName"] == "ECRITURE_COILS")
        if(paramMSG["type"] == "bit")
            writeDataSize2 = writeDataSize
        elif(paramMSG["type"] == "hex")
            writeDataSize2 = writeDataSize * 8
        elif(paramMSG["type"] == "int16")
            writeDataSize2 = writeDataSize * 16
        elif(paramMSG["type"] == "int32")
            writeDataSize2 = writeDataSize * 32
        end
        if (modbusFonctions.etat()["nbValeurs"] > writeDataSize2)  paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongnbValeurs"]     end
    # functionCode = 0x10
    elif(paramMSG["FunctionName"] == "ECRITURE_REGISTRES_HOLDER")
        if (modbusFonctions.etat()["nbValeurs"] > writeDataSize)     paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongnbValeurs"]     end
    end

    # Copie les données à écrire si spécifiées
    # int8 / uint8 => testés avec la fonction 0x04 | 0x06
    # int16 / uint16 => testés avec la fonction 0x04 | 0x06 | 0x10
    # int32 / uint32 => testés avec la fonction 0x04 | 0x10
    # float (même nb d'octets que uint32) => testés avec la fonction 0x04 | 0x06

    # writeDataSize > 0 : ne PAS entrer ici pour une trame SANS donnees a ecrire (2026-07-24).
    # Ce bloc dimensionne le tampon d'ECRITURE et, ce faisant, fait `nbRegistres *= 2`
    # (registres -> octets) sur une variable partagee. Les branchements de LECTURE
    # (0x03/0x04, commande) reutilisent nbRegistres comme QUANTITE de registres : sans cette
    # garde, une lecture de 16 registres emettait 0x0020 (=32) au lieu de 0x0010. Une commande
    # de lecture a Values=[] (writeDataSize == 0) et saute donc ce bloc ; les ecritures et les
    # reponses (writeDataSize > 0) le traversent inchange. Trouve par banc_test_modbus.
    # qteRegistres garde la QUANTITE de registres de 16 bits AVANT le passage en octets
    # ci-dessous : c'est elle que porte l'en-tete d'une trame 0x10 (2026-09-29).
    var qteRegistres = modbusFonctions.etat()["nbRegistres"]
    if (paramMSG["Erreur"] == modbusFonctions.tabErreur["noerror"] && type(paramMSG["Values"]) == "instance" && writeDataSize > 0)
        if (modbusFonctions.etat()["nbRegistres"] > 40)
            paramMSG["Erreur"] = modbusFonctions.tabErreur["tomanydata"]
        else
            # Alloue N octets à l'ensemble des données à inscrire
            # En mode bit (0x01/0x02/0x0F), les donnees sont des BITS empaquetes : le tampon
            # fait nbOctets = (nbValeurs + 7) / 8 octets, pas 2 octets par valeur.
            modbusFonctions.etat()["nbRegistres"] *= 2
            writeData = bytes(-(bitMode ? modbusFonctions.etat()["nbOctets"] : modbusFonctions.etat()["nbRegistres"]))

            # Parcours les valeurs
            for nb: 0 .. writeDataSize - 1
                # Sort de la boucle si il y a une erreur
                if (paramMSG["Erreur"] != modbusFonctions.tabErreur["noerror"])     break   end

                # En fonction du type de données ecrites ou attendues
                if (paramMSG["type"] == "bit")
                    # TODO
                elif (paramMSG["type"] == "hex")
                elif (paramMSG["type"] == "raw")
                elif (paramMSG["type"] == "int8" || paramMSG["type"] == "uint8")
                    # Corrige le 2026-09-29 : l'ancienne version ecrivait Values[nb] ET
                    # Values[nb + 1] a chaque tour -> index_error pour une valeur unique
                    # (push d'un interrupteur, reponse a une lecture 0x02). Un controle
                    # errone interrompait la boucle des le 1er tour, ce qui masquait le
                    # defaut pour 2 valeurs (reponse 0x06 : correcte par accident).
                    if (bitMode)
                        # Une valeur (0xFF/0x00) = un BIT, bit de poids faible d'abord :
                        # format standard, decode par le maitre serie (ModBusSend).
                        if (paramMSG["Values"][nb])
                            writeData[nb / 8] = writeData[nb / 8] | (1 << (nb % 8))
                        end
                    else
                        writeData[nb] = paramMSG["Values"][nb]      # un octet par valeur
                    end
                elif (paramMSG["type"] == "int16" || paramMSG["type"] == "uint16")
                    writeData[nb * 2] = paramMSG["Values"][nb] >> 8
                    writeData[(nb * 2) + 1] = paramMSG["Values"][nb]
                elif (paramMSG["type"] == "int32" || paramMSG["type"] == "uint32")
                    writeData[nb * 4] = paramMSG["Values"][nb] >> 24
                    writeData[(nb * 4) + 1] = paramMSG["Values"][nb] >> 16
                    writeData[(nb * 4) + 2] = paramMSG["Values"][nb] >> 8
                    writeData[(nb * 4) + 3] = paramMSG["Values"][nb]
                elif (paramMSG["type"] == "float")
                    writeData.setfloat(nb * 4, paramMSG["Values"][nb])
                    writeData.reverse(nb * 4, 4)
                else
                    paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongtype"]
                end
            end
        end

        # Adapte les données avec le protocole ModBus pour la functionCode = 0x05
        if (paramMSG["FunctionName"] == "ECRITURE_COIL_UNIQUE")
            writeData[0] = (writeData[0] ? 0xFF00 : 0x0000)         # High Byte
        end
    end

    # Post-traitement en fonction de functionCode
    # Fonction 0x01 ==> Lire les coils (bits) : ex=Etat des relais -> Chaque coil est un bit (0 ou 1) représentant une sortie numérique (variable binaire)
    # Fonction 0x02 ==> Lecture des entrées discrètes (Read Discrete Inputs) : ex=Récupérer l'état de boutons, capteurs, contacts, interrupteurs.
    # Meme format de trame pour les deux (bitMode) :
    #   Commande : StartAddress (2 octets) + quantite de BITS (2 octets)
    #   Reponse  : nombre d'OCTETS de donnees (1 octet) + donnees
    # C'est la quantite de bits (nbValeurs) qui part sur le bus, pas un nombre de registres,
    # et le compte de la reponse est nbOctets = (nbValeurs + 7) / 8, calcule en :1235.
    if (paramMSG["FunctionName"] == "LECTURE_COILS" || paramMSG["FunctionName"] == "LECTURE_ENTREES_DISCRETES")
        if (typeMsg == "Commande")
            Trame.add(paramMSG["StartAddress"], -2)     # Sur 2 octets
            Trame.add(modbusFonctions.etat()["nbValeurs"], -2)
        else
            Trame.add(modbusFonctions.etat()["nbOctets"], -1)

            # Ajoute à la trame, les données à écrire
            Trame += writeData
        end

    # Fonction 0x03 ==> Lecture des registres de maintien de 16 bits (Holding Registers)    ex=Récupérer une valeur entrée analogique, relai, etat d'une led WS2812B (la couleur, la saturation, la luminosite)
    # Format identique a 0x04 en ModBus RTU : les deux lisent des registres de 16 bits et ne
    # different que par la zone visee (holding / input). Meme trame, donc meme traitement.
    elif (paramMSG["FunctionName"] == "LECTURE_REGISTRES_HOLDER")
        if (typeMsg == "Commande")
            Trame.add(paramMSG["StartAddress"], -2)     # Sur 2 octets
            Trame.add(modbusFonctions.etat()["nbRegistres"], -2)
        else
            Trame.add(modbusFonctions.etat()["nbRegistres"], -1)

            # Ajoute à la trame, les données à écrire
            Trame += writeData
        end

    # Fonction 0x04 ==> "Lecture des entrées analogiques & températures (Input Registers)"     ex=Récupérer une valeur analogique, température, humidité, compteurs etc.
    elif (paramMSG["FunctionName"] == "LECTURE_REGISTRES_ENTREES")
        # (l'ancien `nbRegistres /= 2` correctif est devenu inutile : la garde writeDataSize > 0
        #  du bloc d'allocation empeche desormais le doublement pour une commande de lecture.)

        # Ajoute le nombre de registres demandés
        if (typeMsg == "Commande")
            Trame.add(paramMSG["StartAddress"], -2)     # Sur 2 octets
            Trame.add(modbusFonctions.etat()["nbRegistres"], -2)
        else 
            Trame.add(modbusFonctions.etat()["nbRegistres"], -1)

            # Ajoute à la trame, les données à écrire
            Trame += writeData
        end
    # Fonction 0x05 ==> "Écriture d’une sortie digitale unique (Coil)"   ex=Activer 1 relai
    # Lors de l'écriture sur un seul Coil ou un seul Registre, le nombre de registres est toujours égal à 1. Nous empêchons également l'écriture de données hors plage.
    elif (paramMSG["FunctionName"] == "ECRITURE_COIL_UNIQUE")
        modbusFonctions.etat()["nbRegistres"] = 1

        # Ajoute à la trame, les données à écrire
        Trame.add(paramMSG["StartAddress"], -2)     # Sur 2 octets
        Trame += writeData
    # Fonction 0x06 ==> "Écriture dans un registre (Write Single Register)"     ex=Relai temporisé
    # Lors de l'écriture sur un seul Coil ou un seul Registre, le nombre de registres est toujours égal à 1. Nous empêchons également l'écriture de données hors plage.
    elif (paramMSG["FunctionName"] == "ECRITURE_REGISTRE_UNIQUE")
        modbusFonctions.etat()["nbRegistres"] = 1

        # Ajoute à la trame, les données à écrire
        Trame.add(paramMSG["StartAddress"], -2)     # Sur 2 octets
        Trame += writeData
    # Fonction 0x0F ==> "Écriture multiple de Coils"        ex=Utilisé pour changer simultanément plusieurs sorties (Write Multiple Coils)
    #   Commande : StartAddress (2 octets) + quantite de BITS (2) + nb d'OCTETS (1) + donnees
    #   Reponse  : StartAddress (2 octets) + quantite de BITS (2), sans donnees (echo standard)
    # 'Values' porte les coils DEJA empaquetes (1 octet = 8 sorties), conformement au controle
    # de capacite deja pose en :1275-1285 ('hex' = 8 bits par valeur, 'int16' = 16, etc.).
    elif (paramMSG["FunctionName"] == "ECRITURE_COILS")
        Trame.add(paramMSG["StartAddress"], -2)     # Sur 2 octets
        Trame.add(modbusFonctions.etat()["nbValeurs"], -2)

        if (typeMsg == "Commande")
            # writeData est dimensionne pour des REGISTRES (2 octets par valeur, :1302-1303) :
            # en mode bit, seuls les nbOctets premiers octets portent les coils.
            if (size(writeData) < modbusFonctions.etat()["nbOctets"])
                paramMSG["Erreur"] = modbusFonctions.tabErreur["wrongnbValeurs"]
            else
                # Ajoute le nombre d'octets
                Trame.add(modbusFonctions.etat()["nbOctets"], -1)

                # Ajoute à la trame, les données à écrire
                Trame += writeData[0 .. modbusFonctions.etat()["nbOctets"] - 1]
            end
        end

    # Fonction 0x10 ==> "Écriture de plusieurs registres (Write Multiple Registers)"     ex= commande d'une LED WS2812B (la couleur, la saturation, la luminosite)
    # Format STANDARD (corrige le 2026-09-29, auparavant quantite AVANT l'adresse, en nombre
    # de VALEURS, et reponse sans adresse -> illisible par decrypteMSG qui lit le standard) :
    #   Commande : StartAddress (2) + quantite de REGISTRES (2) + nb d'OCTETS (1) + donnees
    #   Reponse  : StartAddress (2) + quantite de REGISTRES (2), sans donnees (echo standard)
    # Un float ou un uint32 = 2 registres ; un uint16 = 1 registre.
    elif (paramMSG["FunctionName"] == "ECRITURE_REGISTRES_HOLDER")
        Trame.add(paramMSG["StartAddress"], -2)     # Sur 2 octets
        Trame.add(qteRegistres, -2)

        if (typeMsg == "Commande")
            Trame.add(size(writeData), -1)          # nombre d'octets de donnees
            Trame += writeData
        end
    end

    tasmota.yield()

    crcCalcule = modbusFonctions.crc16modbus(Trame)
    Trame.add(crcCalcule, -2)

    # Détermine la taille totale de la trame reçue
    paramMSG["Length"] = size(Trame)

    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: Type de msg Modbus = %s", typeMsg), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: DeviceAddress = 0x%02X", paramMSG.find("DeviceAddress", 0)), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: FunctionCode = 0x%02X ('%s')", paramMSG.find("FunctionCode", 0), paramMSG.find("FunctionName", 0)), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: StartAddress = 0x%04X", paramMSG.find("StartAddress", 0)), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: Type de données = %s", paramMSG.find("type", "")), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: BitMode = %s", str(bitMode)), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: NbValeurs (Nombre de valeurs à lire / écrire) = %i", modbusFonctions.etat()["nbValeurs"]), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: NbRegistres (Nombre de bits ou registres à lire / écrire) = %i", modbusFonctions.etat()["nbRegistres"]), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: NbOctets (Nombre d'octets à lire / écrire) = %i", modbusFonctions.etat()["nbOctets"]), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: Values = %s", str(paramMSG.find("Values", 0))), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: WriteData = %s", writeData.tohex()), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: CRC calculé = 0x%04X", crcCalcule), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: Erreur = %i", paramMSG['Erreur']), LOG_LEVEL_DEBUG_PLUS)
    modbusFonctions.log(string.format("PREPARE_TRAME_MODBUS: Longeur de la trame = %i octets", paramMSG["Length"]), LOG_LEVEL_DEBUG_PLUS)

    return Trame
end
modbusFonctions.prepareTrame = modbusFonctions_prepareTrame

# NOTE (2026-07-16) : relanceEnvoiMsgModbus et reinitialiseFlagModBus ont ete
# SUPPRIMEES (remplacees par la file d'attente : pompeQueue/termineEnVol/surTimeout).
# Leur contournement ESP32-P4 (add_cron au lieu de set_timer) est repris par
# modbusFonctions.armeTimer(). Voir outils_docs/reference_berry/PROTOCOLE_MODBUS.md.

def modbusFonctions_crc16modbus(buf)
    var crc = 0x0000FFFF
    var polynomial = 0x0000A001

    for pos : 0 .. size(buf) - 1
        var byt = buf.get(pos)

        crc ^= byt & 0x000000FF
        for j : 0 .. 7
            if (crc & 0x00000001) == 0
                crc >>= 1
            else
                crc >>= 1
                crc ^= polynomial
            end
        end
    end

    crc = (crc >> 8) + ((crc & 0x00FF) << 8)
    return crc
end
modbusFonctions.crc16modbus = modbusFonctions_crc16modbus

# Decoupe un tampon RS485 en trames RTU (2026-09-29, audit G2). Un esclave voit passer sur le
# bus les requetes ET les reponses des autres noeuds : chaque longueur plausible pour le code
# fonction (requete, reponse, exception) est essayee, et la trame n'est retenue que si son CRC
# est juste. Un octet qui ne commence aucune trame valide est saute (resynchronisation).
# @tampon : bytes ; @silence : true si aucun octet n'est arrive depuis le dernier appel (fin
# de trame RTU) -> une trame encore incomplete est alors abandonnee au lieu d'etre attendue.
# Retourne [liste des trames (bytes, CRC compris), octets restants a garder].
def modbusFonctions_extraitTrames(tampon, silence)
    var trames = []
    var pos = 0
    var n = size(tampon)

    while (n - pos >= 4)
        var fc = tampon.get(pos + 1, 1)
        var besoin = 2                      # octets requis pour connaitre toutes les longueurs candidates
        var candidates = []
        if ((fc & 0x80) != 0)
            candidates = [5]                                            # exception
        elif (fc >= 0x01 && fc <= 0x04)
            besoin = 3
            candidates = [8]                                            # requete
            if (n - pos >= 3)    candidates.push(5 + tampon.get(pos + 2, 1))    end     # reponse
        elif (fc == 0x05 || fc == 0x06)
            candidates = [8]                                            # requete = reponse (echo)
        elif (fc == 0x0F || fc == 0x10)
            besoin = 7
            candidates = [8]                                            # reponse
            if (n - pos >= 7)    candidates.push(9 + tampon.get(pos + 6, 1))    end     # requete
        end

        var longueur = 0
        var incomplete = (n - pos < besoin)
        for l: candidates
            if (pos + l > n)
                incomplete = true
            elif (longueur == 0 && modbusFonctions.crc16modbus(tampon[pos .. pos + l - 3]) == tampon.get(pos + l - 2, -2))
                longueur = l
            end
        end

        if (longueur > 0)
            trames.push(tampon[pos .. pos + longueur - 1])
            pos += longueur
        elif (incomplete && !silence)
            break                           # la suite de la trame n'est pas encore arrivee
        else
            pos += 1                        # octet parasite ou trame tronquee : on se resynchronise
        end
    end

    # Fin de trame (silence) : les derniers octets (< 4) ne formeront plus rien
    if (silence && n - pos < 4)    pos = n    end
    return [trames, pos < n ? tampon[pos .. n - 1] : bytes()]
end
modbusFonctions.extraitTrames = modbusFonctions_extraitTrames

# Reconstruit des valeurs a partir de REGISTRES de 16 bits recus (ex. une ecriture 0x10
# decodee par decrypteMSG, dont 'Values' porte les mots bruts). Big-endian, comme a
# l'emission (prepareTrame). 2 registres par float/int32/uint32, 1 par (u)int16.
# @mots : liste d'entiers 16 bits ; @typeValeur : "float", "uint32", "int32", sinon mot brut.
def modbusFonctions_motsVersValeurs(mots, typeValeur)
    var valeurs = []
    if (typeValeur == "float" || typeValeur == "uint32" || typeValeur == "int32")
        var nb = 0
        while (nb + 1 < size(mots))
            var b = bytes()
            b.add(mots[nb], -2)
            b.add(mots[nb + 1], -2)
            if (typeValeur == "float")
                b.reverse(0, 4)                     # getfloat lit en petit-boutien
                valeurs.push(b.getfloat(0))
            else
                valeurs.push(b.get(0, -4))          # entier 32 bits big-endian
            end
            nb += 2
        end
    else
        for m : mots    valeurs.push(m)    end
    end
    return valeurs
end
modbusFonctions.motsVersValeurs = modbusFonctions_motsVersValeurs

# Push spontane ESCLAVE -> MAITRE (option B, 2026-09-29), sur changement d'etat.
# La PDU est une ECRITURE 0x10 standard : elle porte l'adresse du registre (type + id - 1),
# donc le maitre sait quel capteur a change - ce qu'une reponse 0x02/0x04 ne dit pas.
# Emise en UDP multicast dans l'enveloppe "ModbusPushUDP <trame hexa>" : c'est l'enveloppe,
# pas un bit detourne de la PDU, qui dit au maitre "ceci ne repond a aucune requete".
# Ni accuse, ni file (plan telemetrie, PROTOCOLE_MODBUS.md section 9) : une trame perdue
# est reparee par le releve periodique du maitre (option A), qui reste la source de verite.
# @StartAddress : type + id - 1 du capteur ; @typeValeur : "uint16", "float", "uint32" ;
# @valeurs : liste. Retourne la trame emise, ou nil si rien n'est parti.
def modbusFonctions_pousseEtat(StartAddress, typeValeur, valeurs)
    import string

    if (drivers["ModBus"].find("activation", "OFF") != "ON" || drivers["ModBus"].find("id", 0) <= 0)    return nil    end
    if (drivers["ModBus"]["typeComm"].find("UDP", "OFF") != "ON" || serveur["udp"].find("activation", "OFF") != "ON")    return nil    end
    # Reseau pas encore monte (2026-10-11) : la socket UDP plantait l'ESP32 au demarrage (voir
    # udpFonctions.envoiUDP). nil -> surveilleRubans reessaie a la seconde suivante.
    if (!tasmota.is_network_up())    return nil    end

    var paramMSG = {"DeviceAddress": drivers["ModBus"]["id"], "FunctionCode": modbusFonctions.ECRITURE_REGISTRES_HOLDER,
                    "StartAddress": StartAddress, "type": typeValeur, "Count": size(valeurs), "Values": valeurs}
    var trame = modbusFonctions.prepareTrame(paramMSG, "Commande")
    if (paramMSG["Erreur"] != modbusFonctions.tabErreur["noerror"])
        modbusFonctions.log(string.format("POUSSE_ETAT: trame 0x10 invalide pour le registre %i (erreur %i), non emise", StartAddress, paramMSG["Erreur"]), LOG_LEVEL_ERREUR)
        return nil
    end

    # Numero d'ordre (2026-09-29) : 1 au premier push apres demarrage, puis +1 a chaque push.
    # L'UDP peut dupliquer ou inverser deux datagrammes : le maitre ecarte tout push dont le
    # numero n'est pas plus grand que le dernier accepte (modbusFonctions.accepteSeq).
    var seq = modbusFonctions.etat().find("seqPush", 0) + 1
    modbusFonctions.etat()["seqPush"] = seq

    import udpFonctions
    if logFonctions.actif(LOG_LEVEL_DEBUG, "modbus")      # tohex a chaque mesure : construit seulement si lu
        modbusFonctions.log(string.format("POUSSE_ETAT: registre %i = %s -> maitre (UDP, seq %i) : %s", StartAddress, str(valeurs), seq, trame.tohex()), LOG_LEVEL_DEBUG)
    end
    udpFonctions.envoiUDP("MultiCast", "", string.format("ModbusPushUDP %i %s", seq, trame.tohex()))
    return trame
end
modbusFonctions.pousseEtat = modbusFonctions_pousseEtat

# Relais MQTT des push esclaves, cote MAITRE (2026-10-10). Les esclaves sont clients du point
# d'acces du maitre (NAPT, 192.168.4.0/24) : leur multicast n'en sort pas, aucun outil du reseau
# maison ne le voit. Le maitre republie donc chaque datagramme "ModbusPushUDP" recu, BRUT et quel
# que soit le verdict d'accepteSeq (l'observateur juge lui-meme doublons et retards), sur
# tele/<topic>/MODBUSPUSH : {"ip": "<emetteur>", "msg": "ModbusPushUDP <seq> <trame hexa>"}.
# Observation seulement : rien ne s'abonne a ce topic sur les modules, la boucle du plan
# telemetrie ne depend pas du broker. Garde : drivers.ModBus.relaisPushMQTT (OFF par defaut,
# ReglageModbus RelaisPushMQTT). Retourne le topic publie, ou nil si rien n'est parti.
def modbusFonctions_relaiePushMQTT(texte, ip)
    import mqtt
    import json
    import string

    if (drivers.find("ModBus", {}).find("relaisPushMQTT", "OFF") != "ON" || drivers["ModBus"].find("id", 99) != 0)    return nil    end
    var topic = serveur.find("mqtt", {}).find("topic", "")
    if (topic == "" || !mqtt.connected())    return nil    end

    topic = string.format("tele/%s/MODBUSPUSH", topic)
    # Un echec du relais ne doit jamais empecher le traitement du push par le maitre
    try
        mqtt.publish(topic, json.dump({"ip": str(ip), "msg": texte}))
    except .. as error, message
        modbusFonctions.log(string.format("RELAIE_PUSH_MQTT_ERREUR: publication sur %s impossible : %s --> %s", topic, error, message), LOG_LEVEL_ERREUR)
        return nil
    end
    modbusFonctions.log(string.format("RELAIE_PUSH_MQTT: %s -> %s", texte, topic), LOG_LEVEL_DEBUG_PLUS)
    return topic
end
modbusFonctions.relaiePushMQTT = modbusFonctions_relaiePushMQTT

# --- Capteur absent ou defaillant : la SENTINELLE (2026-10-10) ---
# Avant, l'esclave repondait find("value", 0.00) : sans mesure, le maitre lisait 0, indiscernable
# d'une vraie mesure. Une exception ModBus (0x84) n'est pas utilisable : sur le maitre serie, le pont
# Tasmota la journalise et ne publie pas ModbusReceived (xdrv_63_modbus_bridge.ino:390) -> vue comme
# un silence, 3 renvois, puis tout l'esclave declare muet pour UN capteur. La sentinelle, elle,
# traverse le pont tel quel :
#   - float (thermometres) : NaN -> le pont l'ecrit 'null' dans ModbusReceived (ext_printf.cpp),
#     Berry recoit nil ; par UDP/TCP, decrypteMSG rend un NaN ;
#   - uint32 (analogiques, compteurs) : 0x7FFFFFFF, hors plage (ADC <= 4095, ADS1115 <= 32767,
#     compteurs < 1e9).
# Les mesures arrivent par regles Tasmota, a chaque TelePeriod : un capteur qui disparait ne declenche
# plus rien et sa derniere 'value' reste en place (persist compris). D'ou la FRAICHEUR : l'esclave note
# l'heure de chaque mesure (noteMesure) ; sans mesure depuis 3 TelePeriod (90 s au moins), il repond la
# sentinelle. Delai de grace au demarrage (GRACE_DEMARRAGE_S) : tant qu'il court et qu'aucune mesure
# n'est encore arrivee, la derniere valeur enregistree est encore servie.
# 2026-10-11 : la grace etait de 3 TelePeriod (15 min) : un capteur absent des le boot (ADS1115 non
# detecte) affichait 15 min sa vieille valeur (0 mV, 0 L) comme une mesure. Or Tasmota publie le 1er
# SENSOR ~6 s apres le boot (vu dans les logs : SENSOR a Uptime 0T00:00:06) : sans mesure au bout
# de 60 s, la valeur n'en est pas une. La fraicheur en regime (3 TelePeriod) est inchangee.
modbusFonctions.SENTINELLE_UINT32 = 0x7FFFFFFF
modbusFonctions.FRAICHEUR_MIN_S = 90
modbusFonctions.GRACE_DEMARRAGE_S = 60

# Esclave : une mesure du capteur de registre 'adresse' (type + id - 1) vient d'arriver.
def modbusFonctions_noteMesure(adresse)
    modbusFonctions.etat()["mesures"][int(adresse)] = tasmota.millis()
end
modbusFonctions.noteMesure = modbusFonctions_noteMesure

# Duree (ms) au-dela de laquelle une mesure n'est plus fraiche : 3 TelePeriod, FRAICHEUR_MIN_S au moins.
def modbusFonctions_limiteFraicheur()
    var periode = 3 * int(diverses.find("telePeriod", 300))
    return (periode > modbusFonctions.FRAICHEUR_MIN_S ? periode : modbusFonctions.FRAICHEUR_MIN_S) * 1000
end
modbusFonctions.limiteFraicheur = modbusFonctions_limiteFraicheur

# Esclave : le registre 'adresse' a sa propre limite de fraicheur (ms) et sort du delai de grace : il vaut la
# sentinelle jusqu'a sa premiere mesure (2026-11-09 : debits, limite = 2 fenetres ; la limite generale tiree
# de TelePeriod est trop lache, et la grace servirait la 'value' du persist comme une mesure).
def modbusFonctions_declareMesure(adresse, limite_ms)
    modbusFonctions.etat()["limites"][int(adresse)] = int(limite_ms)
end
modbusFonctions.declareMesure = modbusFonctions_declareMesure

# Esclave : true si le capteur a une mesure fraiche (ou si le delai de grace du demarrage court, registre
# non declare par declareMesure).
def modbusFonctions_mesureFraiche(adresse)
    var limite = modbusFonctions.etat()["limites"].find(int(adresse))
    var t = modbusFonctions.etat()["mesures"].find(int(adresse))
    if (t == nil)    return limite == nil && !tasmota.time_reached(modbusFonctions.GRACE_DEMARRAGE_S * 1000)    end
    return !tasmota.time_reached(t + (limite != nil ? limite : modbusFonctions.limiteFraicheur()))
end
modbusFonctions.mesureFraiche = modbusFonctions_mesureFraiche

# Maitre (et decodage) : true si 'valeur' est la sentinelle 'pas de mesure' du type donne.
# nil = NaN converti en null par le pont serie ; NaN est la seule valeur differente d'elle-meme.
def modbusFonctions_estSansMesure(valeur, typeValeur)
    if (valeur == nil)    return true    end
    if (typeValeur == "float")    return real(valeur) != real(valeur)    end
    return int(valeur) == modbusFonctions.SENTINELLE_UINT32
end
modbusFonctions.estSansMesure = modbusFonctions_estSansMesure

# Esclave : journalise UNE fois le passage sans mesure (erreur) et le retour (info), pas a chaque
# releve (toutes les 30 s). Retourne 'frais'.
def modbusFonctions_signaleMesure(adresse, nom, frais)
    import string
    var signales = modbusFonctions.etat()["sansMesure"]
    if (!frais && !signales.find(int(adresse), false))
        signales[int(adresse)] = true
        modbusFonctions.log(string.format("CAPTEUR_SANS_MESURE: '%s' (registre %i) : aucune mesure depuis %i s (capteur absent ou defaillant), le maitre recoit la sentinelle",
                            str(nom), int(adresse), modbusFonctions.etat()["limites"].find(int(adresse), modbusFonctions.limiteFraicheur()) / 1000), LOG_LEVEL_ERREUR)
    elif (frais && signales.find(int(adresse), false))
        signales.remove(int(adresse))
        modbusFonctions.log(string.format("CAPTEUR_SANS_MESURE: '%s' (registre %i) : mesure de nouveau disponible", str(nom), int(adresse)), LOG_LEVEL_INFO)
    end
    return frais
end
modbusFonctions.signaleMesure = modbusFonctions_signaleMesure

# Filtre des pushes par numero d'ordre, cote maitre (2026-09-29). Retourne true si le push
# 'seq' de l'esclave 'id' est a traiter :
#   - seq absent (esclave d'avant le numero d'ordre) : accepte, sans filtrage ;
#   - premier push connu de cet esclave, ou seq plus grand que le dernier : accepte ;
#   - seq == 1 apres un seq plus grand, ou recul de plus de FENETRE_SEQ : l'esclave a
#     REDEMARRE (son compteur repart a 1) -> accepte, et le compteur repart de la ;
#   - sinon (doublon, ou datagramme arrive apres un plus recent) : ecarte.
# La fenetre evite qu'un redemarrage dont le push n°1 serait perdu bloque l'esclave
# jusqu'a ce que son compteur depasse l'ancien : un desordre UDP ne recule que de peu.
modbusFonctions.FENETRE_SEQ = 16
def modbusFonctions_accepteSeq(id, seq)
    import string

    if (seq == nil)    return true    end
    seq = int(seq)
    var derniers = modbusFonctions.etat()["derniersSeq"]
    var dernier = derniers.find(id)

    if (dernier == nil || seq > dernier)
        derniers[id] = seq
        return true
    end
    if ((seq == 1 && dernier > 1) || dernier - seq > modbusFonctions.FENETRE_SEQ)
        modbusFonctions.log(string.format("ACCEPTE_SEQ: esclave d'ID=%i redemarre (seq %i apres %i)", id, seq, dernier), LOG_LEVEL_INFO)
        derniers[id] = seq
        return true
    end
    modbusFonctions.log(string.format("ACCEPTE_SEQ: push ecarte de l'esclave d'ID=%i (seq %i, dernier accepte %i)", id, seq, dernier), LOG_LEVEL_DEBUG)
    return false
end
modbusFonctions.accepteSeq = modbusFonctions_accepteSeq

# Retourne le module lors de l'importation
return modbusFonctions