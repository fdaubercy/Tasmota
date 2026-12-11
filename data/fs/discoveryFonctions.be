# TAILLE DU BINOME : voir le bloc en tete de controleDiscovery.be (genere par mesure_binomes.py, ne pas editer)
#@ solidify:discoveryFonctions
var discoveryFonctions = module("discoveryFonctions")
# Une fonction qui en appelle une autre du module l'importe d'abord : la globale `discoveryFonctions` n'existe que si
# controleDiscovery_init l'a publiee (un maitre sans controleDiscovery plantait a chaque ImAlive, 7B le 2026-11-29)

# Etat modifiable du module, dans une GLOBALE (solidification 2026-09-27). Un module
# solidifie est constant (en flash) : y ecrire leve "'module' value has no writable
# attribute", et ses listes sont figees. La map est creee au premier appel avec les
# valeurs de depart qu'avaient les anciens attributs du module.
def discoveryFonctions_etat()
    import global
    if (global._etatDiscoveryFonctions == nil)
        global._etatDiscoveryFonctions = {}
    end
    return global._etatDiscoveryFonctions
end
discoveryFonctions.etat = discoveryFonctions_etat


def discoveryFonctions_log(msg, levelDebug)
    logFonctions.log(msg, levelDebug, "discovery")
end
discoveryFonctions.log = discoveryFonctions_log

# Role de CE module dans la decouverte, tire du _persist.json (serveur['udp']['id']) :
# 0 -> 'maitre', N > 0 -> 'esclaveN'. C'est la cle sous laquelle il range et publie sa fiche.
def discoveryFonctions_roleLocal()
    import string

    var id = serveur["udp"].find("id", 99)
    if (id > 0)         return "esclave" + str(id)
    elif (id == 0)      return "maitre"
    end
    # Dernier nombre de l'adresse IP locale du module Tasmota
    return "module" + string.split(serveur["IP"]["IPAddress"], ".")[-1]
end
discoveryFonctions.roleLocal = discoveryFonctions_roleLocal

# Mode « annonce seule » (2026-11-21). La carte publie et range TOUJOURS sa propre fiche (regles Wifi, Eth et Mqtt de
# controleDiscovery : un esclave l'envoie au maitre par ImAlive en la lisant dans son discovery.json). Ce que ce mode
# coupe, c'est l'ECOUTE des autres cartes (abonnements 'tasmota/discovery/+/#' et LWT) : chaque message relit et reparse
# toute la table (~14 Ko pour 13 cartes), au-dela de ce que tient un ESP32 sans PSRAM (limite Berry ~57 Ko, boucle de
# redemarrage constatee sur le projecteur de barbecue). Sans ecoute, la carte reste listee chez les autres (decouverte
# native de Tasmota) mais sa propre page /discovery ne montre qu'elle.
# Persist serveur.discovery.ecoute : "ON" ou "OFF" impose le choix ; absent ou "AUTO" -> ON seulement avec PSRAM
# (tasmota.memory() ne porte la cle 'psram' que sur une carte qui en a une).
def discoveryFonctions_ecoute()
    var choix = serveur.find("discovery", {}).find("ecoute", "AUTO")
    if (choix == "ON")     return true     end
    if (choix == "OFF")    return false    end
    return (tasmota.memory().find("psram") != nil)
end
discoveryFonctions.ecoute = discoveryFonctions_ecoute

# Egalite de CONTENU de deux valeurs JSON (maps et listes comparees recursivement).
# En Berry, '==' entre deux maps compare les OBJETS : json.load(x) == json.load(x) vaut false.
# Les tests "le met a jour si different" etaient donc toujours vrais : discovery.json etait
# reecrit a CHAQUE message, d'ou une rafale d'ecritures flash a chaque connexion MQTT
# (messages retenus du broker), constatee sur la cuve le 2026-10-05.
def discoveryFonctions_memeValeur(a, b)
    import discoveryFonctions
    if (isinstance(a, map))
        if (!isinstance(b, map) || a.size() != b.size())    return false    end
        for cle: a.keys()
            if (!b.contains(cle) || !discoveryFonctions.memeValeur(a[cle], b[cle]))    return false    end
        end
        return true
    elif (isinstance(a, list))
        if (!isinstance(b, list) || a.size() != b.size())    return false    end
        var i = 0
        while (i < a.size())
            if (!discoveryFonctions.memeValeur(a[i], b[i]))    return false    end
            i += 1
        end
        return true
    end
    return a == b
end
discoveryFonctions.memeValeur = discoveryFonctions_memeValeur

# Charge /json/discovery.json en UNE lecture (l'ancien code le relisait 3 a 4 fois par message).
# Rend {} si le fichier est absent, vide ou illisible.
def discoveryFonctions_lisTable()
    import discoveryFonctions
    import gestionFileFolder
    import json

    var fichier = gestionFileFolder.readFile("/json/discovery.json")
    if (fichier == false || fichier == nil || fichier == "")    return {}    end
    var table = json.load(fichier)
    if (isinstance(table, map))    return table    end
    discoveryFonctions.log("DISCOVERY_ERREUR: /json/discovery.json illisible, table vide utilisee !", LOG_LEVEL_ERREUR)
    return {}
end
discoveryFonctions.lisTable = discoveryFonctions_lisTable

# Maitre : range la fiche d'un ImAlive recu (udpFonctions.reglageUDP) sous sa MAC, forme {MAC: {role: {...}}}.
# Un ImAlive recu prouve que l'esclave est joignable en UDP : 'lwt' = Online (pendant de udpFonctions.perimeFiches).
# Purge l'entree racine {role: ...} laissee par l'ancienne version. N'ECRIT le fichier que si quelque chose
# change (audit N2/P5.2, 2026-10-24 : chaque ImAlive le reecrivait, une ecriture flash par esclave et par
# telePeriod). Retourne true si discovery.json a ete reecrit.
def discoveryFonctions_rangeFicheImAlive(mac, role, fiche)
    import discoveryFonctions
    import gestionFileFolder
    import json

    var table = discoveryFonctions.lisTable()
    var modifie = false
    if (!isinstance(table.find(mac), map))    table[mac] = {}    modifie = true    end
    var entree = table[mac]
    if (!discoveryFonctions.memeValeur(entree.find(role), fiche))    entree[role] = fiche    modifie = true    end
    if (entree.find("lwt") != "Online")    entree["lwt"] = "Online"    modifie = true    end
    if (table.contains(role))    table.remove(role)    modifie = true    end

    if (modifie)    gestionFileFolder.writeFile("/json/discovery.json", json.dump(table))    end
    return modifie
end
discoveryFonctions.rangeFicheImAlive = discoveryFonctions_rangeFicheImAlive

# Fiches ANCIENNES : plusieurs MAC publient la MEME fiche (meme hostname 'hn' ET meme nom 'dn'
# dans 'config') -- carte remplacee dont les messages retenus restent sur le broker. Constate
# le 2026-10-05 : 3 MAC 'RIDEAU-GARAGE', 2 MAC 'SERVEUR-RLY-CAVE', qui se chassaient de la table
# a chaque reconnexion (la derniere arrivee gagnait, pas la plus recente).
# Critere : l'heure du dernier releve 'sensors' (sn.Time) de chaque MAC, gardee en RAM. Est
# ancienne une MAC dont le releve est plus vieux que celui d'une autre MAC de meme fiche.
# Heure inconnue ou horloge non reglee (1970) -> aucune decision pour cette MAC.
# Effet : retiree de discovery.json ; le MAITRE efface en plus ses messages retenus sur le
# broker (charge vide retenue), ce qui la retire aussi de la table des autres modules.
# Appelee a la reception de chaque 'sensors' (pas de timer : set_timer est peu fiable sur P4).
def discoveryFonctions_purgeAnciennes(item, payload)
    import discoveryFonctions
    import json
    import string
    import mqtt
    import gestionFileFolder

    var releve = json.load(payload)
    var heure = isinstance(releve, map) && isinstance(releve.find("sn"), map) ? releve["sn"].find("Time") : nil
    if (type(heure) != "string" || string.find(heure, "1970") == 0)    return    end

    var heures = discoveryFonctions.etat().find("heuresSensors")
    if (heures == nil)
        heures = {}
        discoveryFonctions.etat()["heuresSensors"] = heures
    end
    heures[item] = heure

    var table = discoveryFonctions.lisTable()
    var entree = table.find(item)
    if (!isinstance(entree, map) || !isinstance(entree.find("config"), map))    return    end
    var cfg = entree["config"]

    # MACs de meme fiche dont l'heure de releve est connue
    var groupe = [item]
    for cle: table.keys()
        var autre = table[cle]
        if (cle != item && heures.contains(cle) && isinstance(autre, map) && isinstance(autre.find("config"), map))
            if (autre["config"].find("hn") == cfg.find("hn") && autre["config"].find("dn") == cfg.find("dn"))
                groupe.push(cle)
            end
        end
    end
    if (size(groupe) < 2)    return    end

    var recente = item
    for cle: groupe
        if (heures[cle] > heures[recente])    recente = cle    end
    end

    var macLocale = string.toupper(string.replace(serveur.find("adresseMAC", ""), ":", ""))
    var maitre = (discoveryFonctions.roleLocal() == "maitre")
    var modifie = false
    for cle: groupe
        if (cle == recente || cle == macLocale || !(heures[cle] < heures[recente]))    continue    end

        logFonctions.log(string.format("DISCOVERY_PURGE: MAC %s (releve du %s) : fiche '%s' ancienne, la plus recente est %s (releve du %s)%s",
                                       cle, heures[cle], str(cfg.find("hn")), recente, heures[recente],
                                       maitre ? " -> messages retenus effaces du broker" : ""), LOG_LEVEL_INFO, "discovery")
        if (maitre)
            var sujets = ["config", "sensors"]
            for k: table[cle].keys()
                if (k != "config" && k != "sensors" && k != "lwt")    sujets.push(k)    end      # fiches de role (maitre, esclaveN...)
            end
            for k: sujets
                mqtt.publish("tasmota/discovery/" + cle + "/" + k, "", true)
            end
        end
        table.remove(cle)
        heures.remove(cle)
        modifie = true
    end

    if (modifie)    gestionFileFolder.writeFile("/json/discovery.json", json.dump(table))    end
end
discoveryFonctions.purgeAnciennes = discoveryFonctions_purgeAnciennes

# Aide de la commande ReglageDiscovery, appelee SEULEMENT par diversFonctions.traiteAide :
# sujet == nil -> [[nom, syntaxe, resume], ...] ; sujet == nom -> lignes de detail, ou nil
def discoveryFonctions_aideReglageDiscovery(sujet)
    import string
    if (sujet == nil)
        return []     # aucune sous-commande (les logs se reglent avec ReglageLog)
    end
    return nil
end
discoveryFonctions.aideReglageDiscovery = discoveryFonctions_aideReglageDiscovery

def discoveryFonctions_reglageDiscovery(cmd, idx, payload, payload_json)
    import discoveryFonctions
    import string
    import json
    import persist
    import diversFonctions

    if diversFonctions.traiteAide("ReglageDiscovery", payload, discoveryFonctions.aideReglageDiscovery, true)    return    end

    var fonction = false
    var parametres = []                # liste vide (et non false) : parametres.size() plus bas
    var reponse_cmnd = "ReglageDiscovery: "
    
    # Test   
    discoveryFonctions.log("REGLAGE_DISCOVERY: -------------------- ReglageDiscovery -------------------", LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("REGLAGE_DISCOVERY: cmd=" + str(cmd), LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("REGLAGE_DISCOVERY: idx=" + str(idx), LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("REGLAGE_DISCOVERY: payload=" + str(payload), LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("REGLAGE_DISCOVERY: payload_json=" + str(payload_json), LOG_LEVEL_DEBUG_PLUS)

    # Détermine la fonction appelée et ses paramètres
    if string.find(payload, " ") > - 1
        parametres = string.split(payload , " ", 1)
        fonction = parametres.pop(0)
    else fonction = payload
    end

    discoveryFonctions.log("REGLAGE_DISCOVERY: fonction=" + str(fonction), LOG_LEVEL_DEBUG_PLUS)
    if (parametres.size() > 0)	discoveryFonctions.log("REGLAGE_DISCOVERY: parametre1=" + str(parametres[0]), LOG_LEVEL_DEBUG_PLUS)	end
    if (parametres.size() > 1)	discoveryFonctions.log("REGLAGE_DISCOVERY: parametre2=" + str(parametres[1]), LOG_LEVEL_DEBUG_PLUS)	end

    # Commande réussie
    # Réponse à la commande
    reponse_cmnd += "OK"
    tasmota.resp_cmnd(json.dump(reponse_cmnd))
end
discoveryFonctions.reglageDiscovery = discoveryFonctions_reglageDiscovery

# Règles sur changement d'état lors du démarrage de Tasmota
def discoveryFonctions_changementEtatDemarrage(value, trigger, msg)
    import discoveryFonctions
    import persist
    import string
    import json
    import mqtt
    import gestionFileFolder
    import diversFonctions

    # Test
    discoveryFonctions.log("DISCOVERY_CHGT_ETAT_DEMARRAGE: -------------------- Discovery changementEtatDemarrage -------------------", LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("DISCOVERY_CHGT_ETAT_DEMARRAGE: value=" + str(value), LOG_LEVEL_DEBUG_PLUS)				# value=SINGLE
    discoveryFonctions.log("DISCOVERY_CHGT_ETAT_DEMARRAGE: trigger=" + str(trigger), LOG_LEVEL_DEBUG_PLUS)			# trigger=Button1
    discoveryFonctions.log("DISCOVERY_CHGT_ETAT_DEMARRAGE: msg=" + str(msg), LOG_LEVEL_DEBUG_PLUS)					# msg={'Button1': {'Action': SINGLE}}

    # Pas de deballage de 'value' (inutilise ici), comme globalFonctions et udpFonctions : l'ancienne boucle
    # 'for cle: value.keys() value = value[cle] end' reindexait la valeur precedente des la 2e cle et levait
    # sur le bloc Wifi de la reponse a 'State' (P4 du garage, 06/12).

    tasmota.yield()

    # Lorsque la connexion Wi-Fi, ou Ethernet (2026-11-08 : en voie Ethernet, Wifi#Connected ne vient jamais), est etablie.
    # find et non msg["WIFI"] : la regle Wifi recoit aussi tout JSON portant une cle 'Wifi' (telemetrie STATE...).
    if (trigger == "Wifi" || trigger == "Eth")
        var etatReseau = msg.find(trigger == "Wifi" ? "WIFI" : "ETH")
        if (isinstance(etatReseau, map) && etatReseau.find("Connected", 0))
            var boolJsonModifie = false

            # Enregistre adresse MAC en json persist ; jamais une MAC nulle (P4 Wi-Fi coupe : Status 5 lit celle
            # du coprocesseur C6) : la carte changerait de cle dans la decouverte
            var status = tasmota.cmd("Status 5", boolMute)
            var mac = status["StatusNET"]["Mac"]
            if (mac != "00:00:00:00:00:00" && serveur.find("adresseMAC", "00:00:00:00:00:00") != mac)
                serveur["adresseMAC"] = mac
                persist.serveur = serveur
                persist.save()
            end
            # IP du LAN : StatusNET.IPAddress vaut 0.0.0.0 Wi-Fi coupe
            var ipLocale = diversFonctions.ipLAN()
            if (ipLocale == "")    ipLocale = status["StatusNET"]["IPAddress"]    end

            # Prépare le json à envoyer aux autres modules pour les fonction Discovery
            var data = {}
            data.insert(string.replace(serveur.find("adresseMAC", "000000000000"), ":", ""), {})

            var item = discoveryFonctions.roleLocal()

            var jsonData = data[string.replace(serveur["adresseMAC"], ":", "")]

            jsonData.insert(item, {})

            # COPIES VOLONTAIRES (audit N22/P5.15, decide le 2026-10-24 : on les garde) : id = rangeExtender.id
            # = ModBus.id (alignes au boot par controleRangeExtender), routagePort = 8080 + id - 1, IPAddress
            # recopiee sous ModBus.TCP/UDP. Toutes ecrites ici depuis la meme valeur : ne pas en modifier
            # une seule. Format garde pour les cartes non reflashees et les outils PC (page /discovery, sniffeur MQTT).
            jsonData[item].insert("id", serveur["udp"]["id"])
            jsonData[item].insert("nom", serveur["nom"])

            tasmota.yield()

            jsonData[item].insert("IPAddress", ipLocale)
            jsonData[item].insert("adresseMAC", serveur.find("adresseMAC", mac))
            jsonData[item].insert("host", status["StatusNET"]["Hostname"] + ".local")
            jsonData[item].insert("topic", serveur["mqtt"]["topic"])
            # Groupe MQTT (2026-09-30) : la decouverte ecoute TOUT le broker (toutes les pieces).
            # Les lecteurs qui cherchent un module par son id ModBus (modbusFonctions.fichesModbus)
            # ne retiennent que les fiches de LEUR groupe, pour ne pas confondre deux esclaves
            # de meme id installes dans deux pieces.
            jsonData[item].insert("groupTopic", serveur["mqtt"].find("groupTopic1", ""))
            jsonData[item].insert("typeReglageHeure", diverses["fuseauHoraire"].find("typeReglageHeure", "NTP"))

            # Si c'est un module RangeExtender (maitre ou esclave)
            if (serveur["rangeExtender"].find("activation", "OFF") == "ON")
                jsonData[item].insert("typeConnection", "RangeExtender")

                jsonData[item].insert("rangeExtender", {})
                jsonData[item]["rangeExtender"].insert("activation", serveur["rangeExtender"]["activation"])
                jsonData[item]["rangeExtender"].insert("id", serveur["rangeExtender"]["id"])
                jsonData[item]["rangeExtender"].insert("routagePort", 8080 + serveur["rangeExtender"]["id"] - 1)
                jsonData[item]["rangeExtender"].insert("ipMaitre", serveur["rangeExtender"].find("ipMaitre", ""))
            else jsonData[item].insert("typeConnection", "WiFiClassique")
            end

            # Si c'est un module ModBus (maitre ou esclave)
            if (drivers["ModBus"].find("activation", "OFF") == "ON")
                jsonData[item].insert("ModBus", {})
                jsonData[item]["ModBus"].insert("activation", drivers["ModBus"]["activation"])
                jsonData[item]["ModBus"].insert("id", drivers["ModBus"]["id"])
                # Voie par laquelle CE module veut recevoir ses commandes ModBus (2026-10-15) :
                # c'est l'esclave qui la declare, le maitre la lit ici (PROTOCOLE_MODBUS.md §9,
                # « Commandes sans fil », M0). Cle absente du persist -> "Serial" (le cable).
                jsonData[item]["ModBus"].insert("voieCommandes", drivers["ModBus"].find("voieCommandes", "Serial"))

                if (drivers["ModBus"]["typeComm"].find("Serial", "OFF") == "ON")
                    jsonData[item]["ModBus"].insert("Serial", {})

                    jsonData[item]["ModBus"]["Serial"].insert("activation", drivers["ModBus"]["typeComm"].find("Serial", "OFF"))
                    jsonData[item]["ModBus"]["Serial"].insert("timeoutReponse", drivers["ModBus"].find("timeoutReponse", 3000))
                    jsonData[item]["ModBus"]["Serial"].insert("debit", drivers["ModBus"].find("debit", 9600))
                    jsonData[item]["ModBus"]["Serial"].insert("mode", drivers["ModBus"].find("mode", "8N1"))
                end

                if (drivers["ModBus"]["typeComm"].find("TCP", "OFF") == "ON")
                    jsonData[item]["ModBus"].insert("TCP", {})

                    jsonData[item]["ModBus"]["TCP"].insert("activation", drivers["ModBus"]["typeComm"].find("TCP", "OFF"))
                    jsonData[item]["ModBus"]["TCP"].insert("port", 502)
                    jsonData[item]["ModBus"]["TCP"].insert("IPAddress", ipLocale)
                end

                if (drivers["ModBus"]["typeComm"].find("UDP", "OFF") == "ON")
                    jsonData[item]["ModBus"].insert("UDP", {})
                    jsonData[item]["ModBus"]["UDP"].insert("activation", drivers["ModBus"]["typeComm"].find("UDP", "OFF"))
                    jsonData[item]["ModBus"]["UDP"].insert("IPAddress", ipLocale)
                end

                if (drivers["ModBus"]["typeComm"].find("MQTT", "OFF") == "ON")
                    jsonData[item]["ModBus"].insert("MQTT", {})
                    jsonData[item]["ModBus"]["MQTT"].insert("activation", drivers["ModBus"]["typeComm"].find("MQTT", "OFF"))
                end
            end

            tasmota.yield()

            try
                # Compare ce json aux données enregistrées dans '/json/discovery.json'
                var jsonDiscovery = discoveryFonctions.lisTable()

                tasmota.yield()

                # Si l'adresse MAC est absente
                if (!jsonDiscovery.find(string.replace(serveur.find("adresseMAC", "000000000000"), ":", ""), false))
                    jsonDiscovery.insert(string.replace(serveur.find("adresseMAC", "000000000000"), ":", ""), jsonData)
                    boolJsonModifie = true
                else
                    # Si l'item existe déjà dans jsonDiscovery, on met à jour les données
                    if (jsonDiscovery[string.replace(serveur.find("adresseMAC", "000000000000"), ":", "")].find(item, false))
                        # Si les 2 json sont différents (contenu, pas identite des maps)
                        if (!discoveryFonctions.memeValeur(jsonDiscovery[string.replace(serveur.find("adresseMAC", "000000000000"), ":", "")][item], jsonData[item]))
                            jsonDiscovery[string.replace(serveur.find("adresseMAC", "000000000000"), ":", "")][item] = jsonData[item]
                            boolJsonModifie = true
                        end
                    # Sinon, on ajoute le nouvel item
                    else
                        jsonDiscovery[string.replace(serveur.find("adresseMAC", "000000000000"), ":", "")].insert(item, jsonData[item])
                        boolJsonModifie = true
                    end
                end

                # Écriture du JSON mis à jour dans le fichier
                if (boolJsonModifie)    gestionFileFolder.writeFile("/json/discovery.json", json.dump(jsonDiscovery))   end

                # Décharge le json
                jsonDiscovery = {}
                jsonData = {}
            except .. as error, message
                discoveryFonctions.log(string.format("DISCOVERY_CHGT_ETAT_DEMARRAGE_ERREUR: %s --> %s", error, message), LOG_LEVEL_ERREUR)
            end
        end
    # Se déclenche après la connexion MQTT (si activé)
    elif (trigger == "Mqtt")
        if msg["MQTT"].find("Connected", 0)
            var item = discoveryFonctions.roleLocal()

            try
                # Table '/json/discovery.json' lue une seule fois (audit M3/P9.3 : elle l'etait 3 fois)
                var jsonDiscovery = discoveryFonctions.lisTable()

                # Table non vide : republie (retenue) la fiche de ce module
                if (size(jsonDiscovery) > 0)
                    # On publie le json modifié si c'est un esclave RangeExtender
                    mqtt.publish(string.format("tasmota/discovery/%s/%s", string.replace(serveur.find("adresseMAC", "000000000000"), ":", ""), item), json.dump(jsonDiscovery[string.replace(serveur.find("adresseMAC", "000000000000"), ":", "")][item]), true)
                end
            except .. as error, message
                discoveryFonctions.log(string.format("DISCOVERY_CHGT_ETAT_DEMARRAGE_ERREUR: %s --> %s", error, message), LOG_LEVEL_ERREUR)
            end
        elif msg["MQTT"].find("Disconnected", 0)
        end
    end
end
discoveryFonctions.changementEtatDemarrage = discoveryFonctions_changementEtatDemarrage

# récupère les données MQTT reçues
# pour les messages liés à la découverte des modules Tasmota sur le réseau local
def discoveryFonctions_mqtt_discovery(topic, idx, data, databytes)
    import discoveryFonctions
    import gestionFileFolder
    import json
    import string
    import mqtt
    import re

    # Test
    discoveryFonctions.log("DISCOVERY_MQTT_DATA: -------------------- Discovery mqtt_discovery -------------------", LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("DISCOVERY_MQTT_DATA: topic=" + str(topic), LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("DISCOVERY_MQTT_DATA: data=" + str(data), LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("DISCOVERY_MQTT_DATA: databytes=" + str(databytes), LOG_LEVEL_DEBUG_PLUS)

    # Uniquementpour discovery
    if (string.find(topic, "tasmota/discovery/") == -1)
        return false
    end

    # Découpe le topic MQTT
    var topicParts = string.split(topic, "/")
    var typeData = topicParts[string.count(topic, "/")]
    var item = topicParts[string.count(topic, "/") - 1]
    discoveryFonctions.log("DISCOVERY_MQTT_DATA: typeData=" + typeData, LOG_LEVEL_DEBUG_PLUS)

    # Fiche perimee : un role (maitre/esclaveN/moduleN) publie sous NOTRE MAC qui n'est pas
    # notre role actuel. Cas reel (2026-10-03) : carte reaffectee de SERVEUR-RLY-CAVE (maitre)
    # en CAPTEURS-CUVE (esclave2) ; le broker gardait l'ancienne fiche 'maitre' retenue,
    # rangee a chaque reconnexion dans discovery.json puis annoncee au maitre par ImAlive.
    # -> on efface le message retenu sur le broker (publication vide retenue).
    var effacement = (data == nil || size(data) == 0)
    var macLocale = string.toupper(string.replace(serveur.find("adresseMAC", ""), ":", ""))
    var perimee = (string.toupper(item) == macLocale && typeData != discoveryFonctions.roleLocal() &&
                   re.compile('^(maitre|esclave[0-9]+|module[0-9]+)$').match(typeData) != nil)
    if (perimee && !effacement)
        logFonctions.log("DISCOVERY_MQTT_DATA: Fiche '" + typeData + "' perimee sous notre MAC (role actuel '" + discoveryFonctions.roleLocal() + "') : effacement sur le broker", LOG_LEVEL_INFO, "discovery")
        mqtt.publish(topic, "", true)
    end

    # Fiche perimee ou message d'effacement (charge vide, recu par TOUS les modules) :
    # retire l'entree de discovery.json au lieu d'y ranger nil
    if (perimee || effacement)
        try
            var fichier = gestionFileFolder.readFile("/json/discovery.json")
            var jsonEfface = (fichier != false && fichier != "") ? json.load(fichier) : nil
            if (isinstance(jsonEfface, map) && isinstance(jsonEfface.find(item), map) && jsonEfface[item].contains(typeData))
                jsonEfface[item].remove(typeData)
                gestionFileFolder.writeFile("/json/discovery.json", json.dump(jsonEfface))
                discoveryFonctions.log("DISCOVERY_MQTT_DATA: '" + typeData + "' de " + item + " retire de discovery.json", LOG_LEVEL_DEBUG_PLUS)
            end
        except .. as error, message
            discoveryFonctions.log(string.format("DISCOVERY_MQTT_DATA_ERREUR: %s --> %s", error, message), LOG_LEVEL_ERREUR)
        end
        return true
    end

    # 'sensors' (releves periodiques : heure, temperatures...) n'est lu par AUCUN script et
    # change a chaque publication : le ranger reecrivait discovery.json a chaque message.
    # Son heure de releve sert seulement a reperer les fiches anciennes (purgeAnciennes).
    if (typeData == "sensors")
        discoveryFonctions.log("DISCOVERY_MQTT_DATA: 'sensors' ignore (non range dans discovery.json)", LOG_LEVEL_DEBUG_PLUS)
        try
            discoveryFonctions.purgeAnciennes(item, data)
        except .. as error, message
            discoveryFonctions.log(string.format("DISCOVERY_PURGE_ERREUR: %s --> %s", error, message), LOG_LEVEL_ERREUR)
        end
        return true
    end

    data = json.load(data)
    if (data == nil)
        logFonctions.log("DISCOVERY_MQTT_DATA: Charge JSON illisible sur " + str(topic) + ", ignoree", LOG_LEVEL_ERREUR, "discovery")
        return true
    end

    if (typeData == "config")   discoveryFonctions.log("DISCOVERY_MQTT_DATA: hostname=" + str(data.find('dn')), LOG_LEVEL_DEBUG_PLUS)     end

    try
        # UNE lecture du fichier ; ecriture SEULEMENT si le contenu change (la plupart des
        # messages retenus renvoyes a la connexion MQTT sont identiques a ce qui est range).
        var jsonDiscovery = discoveryFonctions.lisTable()
        var modifie = false

        tasmota.yield()

        if (!isinstance(jsonDiscovery.find(item), map))
            jsonDiscovery[item] = {}
            modifie = true
        end
        var entree = jsonDiscovery[item]
        if (!discoveryFonctions.memeValeur(entree.find(typeData), data))
            entree[typeData] = data
            modifie = true
        end

        # 'lwt' pose a "Online" seulement s'il est ABSENT : sinon c'est le topic LWT qui decide.
        # (Avant : forcer "Online" a chaque fiche retenue, puis le LWT retenu "Offline" juste
        # apres -> deux ecritures par module hors ligne a chaque reconnexion, 2026-10-05.)
        # Les doublons (autre MAC, meme fiche) ne sont plus retires ici -- ils se chassaient
        # mutuellement : voir purgeAnciennes, qui garde la plus recente.
        if (typeData == "config" && !entree.contains("lwt"))
            entree["lwt"] = "Online"
            modifie = true
        end

        tasmota.yield()

        if (modifie)
            gestionFileFolder.writeFile("/json/discovery.json", json.dump(jsonDiscovery))
            discoveryFonctions.log("DISCOVERY_MQTT_DATA: discovery.json mis a jour ('" + typeData + "' de " + item + ")", LOG_LEVEL_DEBUG_PLUS)
        else
            discoveryFonctions.log("DISCOVERY_MQTT_DATA: '" + typeData + "' de " + item + " inchange, pas d'ecriture", LOG_LEVEL_DEBUG_PLUS)
        end

        return true
    except .. as error, message
        discoveryFonctions.log(string.format("DISCOVERY_MQTT_DATA_ERREUR: %s --> %s", error, message), LOG_LEVEL_ERREUR)
    end
end
discoveryFonctions.mqtt_discovery = discoveryFonctions_mqtt_discovery


# récupère les données MQTT reçues
# pour les messages LWT sur le réseau local
def discoveryFonctions_mqtt_lwt(topic, idx, data, databytes)
    import discoveryFonctions
    import json
    import string
    import mqtt
    import re
    import gestionFileFolder

    # Test
    discoveryFonctions.log("DISCOVERY_MQTT_DATA: -------------------- Discovery mqtt_lwt -------------------", LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("DISCOVERY_MQTT_DATA: topic=" + str(topic), LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("DISCOVERY_MQTT_DATA: data=" + str(data), LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("DISCOVERY_MQTT_DATA: databytes=" + str(databytes), LOG_LEVEL_DEBUG_PLUS)

    # Uniquementpour discovery
    if (string.find(topic, "LWT") == -1)
        return false
    end

    var boolJsonModifie = false
    # Découpe le topic MQTT
    # var m = re.match("^tele/(.+)/LWT$", topic)
    var m = re.match("^[^/]+/(.+)/LWT$", topic)
    var topicLWT = ""
    if (m)  topicLWT = m[1]     end

    try
        # Charge 'json/discovery.json' (une seule lecture)
        var jsonDiscovery = discoveryFonctions.lisTable()

        tasmota.yield()

        # Parcours le json discovery pour trouver le module Tasmota correspondant au topic du message LWT
        for item: jsonDiscovery.keys()
            if (jsonDiscovery[item].find("config", false))
                if (jsonDiscovery[item]["config"]["t"] == topicLWT)
                    # Si LWT existe dans le json discovery, le met à jour, sinon l'ajoute
                    if (jsonDiscovery[item].find("lwt", false))
                        if (jsonDiscovery[item]["lwt"] != data)
                            jsonDiscovery[item]["lwt"] = data
                            boolJsonModifie = true
                        end
                    else
                        jsonDiscovery[item].insert("lwt", data)
                        boolJsonModifie = true
                    end

                    break
                end
            end
        end
        tasmota.yield()

        # Le met à jour si différent
        if (boolJsonModifie)    gestionFileFolder.writeFile("/json/discovery.json", json.dump(jsonDiscovery))   end
        tasmota.yield()

        jsonDiscovery = {}
        return true
    except .. as error, message
        discoveryFonctions.log(string.format("DISCOVERY_MQTT_LWT_ERREUR: %s --> %s", error, message), LOG_LEVEL_ERREUR)
    end
end
discoveryFonctions.mqtt_lwt = discoveryFonctions_mqtt_lwt

# RSSI d'une station de RgxClients en entier, nil s'il manque ou n'est pas un nombre
def discoveryFonctions_rssi(station)
    var v = station.find("RSSI")
    return (type(v) == 'int' || type(v) == 'real') ? int(v) : nil
end
discoveryFonctions.rssi = discoveryFonctions_rssi

# Maitre Range Extender : etat reseau de chaque esclave (audit R4/R6, P8.8, 2026-10-25), en croisant par MAC
# RgxClients (stations associees au point d'acces du maitre : {MAC sans ':': {IPAddress, RSSI}}) et les fiches
# esclaveN de discovery.json ('lwt' = UDP vivant, tenu par les ImAlive et udpFonctions.perimeFiches). Lecture
# seule. Rend une liste de {"mac", "nom", "etat", "detail", "rssi"} (rssi nil hors point d'acces), etat parmi :
#   ok      associe au point d'acces et UDP vivant      muet    associe mais UDP muet (pas d'ImAlive)
#   ip      associe, IP differente de celle de la fiche  absent  fiche Range Extender non associee : panne Wi-Fi ou alimentation
#   fantome fiche non associee dont l'IP est tenue par une AUTRE MAC associee (carte remplacee ?)
#   box     esclave en Wi-Fi classique (sur la box) : hors point d'acces, UDP vivant ou muet dans 'detail'
#   inconnu station associee sans fiche esclave
# Une entree sans fiche esclaveN (module vu par la seule decouverte MQTT) n'est pas classee.
def discoveryFonctions_etatReseau(table, rgx)
    import discoveryFonctions
    import re
    import rangeExtenderFonctions
    var r = []
    if (!isinstance(table, map))    table = {}    end
    if (!isinstance(rgx, map))    rgx = {}    end
    var patternEsclave = re.compile('^esclave[0-9]+$')
    var ipAssociees = {}                    # IP -> MAC des stations associees
    for mac: rgx.keys()
        if (isinstance(rgx[mac], map))    ipAssociees[str(rgx[mac].find("IPAddress", ""))] = mac    end
    end
    var vues = {}
    for mac: table.keys()
        var entree = table[mac]
        if (!isinstance(entree, map))    continue    end
        var fiche = nil
        for role: entree.keys()
            if (patternEsclave.match(role) != nil && isinstance(entree[role], map))    fiche = entree[role]    break    end
        end
        # Esclave d'un autre maitre (fiche recue par le broker commun) : pas sur notre point d'acces, rien a croiser
        if (fiche == nil || !rangeExtenderFonctions.monEsclave(fiche))    continue    end
        vues[mac] = true
        var config = entree.find("config")
        var nom = str(fiche.find("nom", isinstance(config, map) ? config.find("dn", mac) : mac))
        var ip = str(fiche.find("IPAddress", ""))
        var vivant = (entree.find("lwt") == "Online")
        var station = rgx.find(mac)
        var etat = ""
        var detail = ""
        var rssi = nil
        if (isinstance(station, map))
            var ipWifi = str(station.find("IPAddress", ""))
            rssi = discoveryFonctions.rssi(station)
            if (ip != "" && ipWifi != ip)
                etat = "ip"    detail = "IP de la fiche " + ip + ", du point d'accès " + ipWifi
            elif (vivant)
                etat = "ok"    detail = "Wi-Fi associé, UDP vivant"
            else
                etat = "muet"    detail = "Wi-Fi associé, aucun ImAlive récent"
            end
        elif (fiche.find("typeConnection", "") == "RangeExtender")
            var autre = ipAssociees.find(ip)
            if (autre != nil)
                etat = "fantome"    detail = "Son IP " + ip + " est tenue par " + str(autre) + " (carte remplacée ?)"
            else
                etat = "absent"    detail = "Absent du point d'accès : panne Wi-Fi ou d'alimentation"
            end
        else
            etat = "box"    detail = "Hors point d'accès (" + str(fiche.find("typeConnection", "?")) + "), UDP " + (vivant ? "vivant" : "muet")
        end
        r.push({"mac": mac, "nom": nom, "etat": etat, "detail": detail, "rssi": rssi})
    end
    for mac: rgx.keys()
        if (!vues.contains(mac) && isinstance(rgx[mac], map))
            r.push({"mac": mac, "nom": "?", "etat": "inconnu", "rssi": discoveryFonctions.rssi(rgx[mac]),
                    "detail": "Associé (" + str(rgx[mac].find("IPAddress", "")) + "), sans fiche ImAlive"})
        end
    end
    return r
end
discoveryFonctions.etatReseau = discoveryFonctions_etatReseau

# Tableau d'etat reseau de la page /discovery, sur le maitre Range Extender seulement (P8.8).
# Une carte par esclave (classes esc-* de /sd/css/main.css) : liseré et badge a la couleur de l'etat, signal en barres.
# liens : {MAC: url de sa page} (calcule par affichePageDiscovery), carte cliquable si l'esclave y figure
def discoveryFonctions_afficheEtatReseau(table, liens)
    import discoveryFonctions
    import webserver
    if (serveur.find("rangeExtender", {}).find("activation", "OFF") != "ON" || serveur["rangeExtender"].find("id", 99) != 0)    return    end
    var reponse = tasmota.cmd("RgxClients", boolMute)
    var lignes = discoveryFonctions.etatReseau(table, isinstance(reponse, map) ? reponse.find("RgxClients") : nil)
    if (size(lignes) == 0)    return    end
    var couleurs = {"ok": "#47c266", "muet": "#e5a50a", "ip": "#e5a50a", "absent": "#d43535", "fantome": "#d43535", "box": "#888", "inconnu": "#888"}
    var badges = {"ok": "&#10003; EN LIGNE", "muet": "! UDP MUET", "ip": "! IP", "absent": "&#10005; ABSENT",
                  "fantome": "&#9888; FANTÔME", "box": "&#8962; BOX", "inconnu": "? INCONNU"}
    webserver.content_send("<div style='padding:0px 5px;'><h3><hr>État réseau des esclaves<hr></h3>")
    for l: lignes
        var c = couleurs.find(l["etat"], "#888")
        var signal = ""
        if (l.find("rssi") != nil)
            var r = l["rssi"]
            var n = r >= -55 ? 4 : (r >= -65 ? 3 : (r >= -75 ? 2 : 1))
            signal = "<span class='esc-sig esc-n" + str(n) + "'><i></i><i></i><i></i><i></i></span><span class='esc-dbm'>" + str(r) + " dBm</span>"
        end
        webserver.content_send(discoveryFonctions.carte(isinstance(liens, map) ? liens.find(l["mac"]) : nil, c, l["nom"],
                               signal + "<span class='esc-b' style='background:" + c + ";'>" + badges.find(l["etat"], "?") + "</span>",
                               l["mac"], l["detail"], false))
    end
    webserver.content_send("</div>")
end
discoveryFonctions.afficheEtatReseau = discoveryFonctions_afficheEtatReseau

# Carte d'un module (classes esc-* de /sd/css/main.css) : lien vers sa page, dans un nouvel onglet, si url ; grise si horsLigne
def discoveryFonctions_carte(url, couleur, nom, entete, ligne, detail, horsLigne)
    var classe = "esc-l" + (horsLigne ? " esc-off" : "")
    return (url ? "<a class='" + classe + "' target='_blank' href='" + url + "'" : "<div class='" + classe + "'") +
           " style='border-color:" + couleur + ";'><div class='esc-h'><span class='esc-nom'>" + nom + "</span>" + entete +
           (url ? "<span class='esc-fl'>&#8250;</span>" : "") + "</div><div class='esc-m'>" + ligne + "</div><div class='esc-d'>" +
           detail + "</div>" + (url ? "</a>" : "</div>")
end
discoveryFonctions.carte = discoveryFonctions_carte

# Gestion de l'affichage de la page des modules découverts
def discoveryFonctions_affichePageDiscovery()
    import discoveryFonctions
    import webserver
    import gestionFileFolder
    import json
    import string
    import re
    if (!webserver.check_privileged_access())    return nil    end

    # Test
    discoveryFonctions.log("AFFICHE_DISCOVERY: -------------------- controleDiscovery affichePageDiscovery -------------------", LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("AFFICHE_DISCOVERY: Referer = " +  (webserver.header("Referer") != nil ? webserver.header("Referer") : ""), LOG_LEVEL_DEBUG_PLUS)
    discoveryFonctions.log("AFFICHE_DISCOVERY: Host = " + webserver.header("Host"), LOG_LEVEL_DEBUG_PLUS)

    var titreHTML = "Modules Tasmotas connectés au réseau local"
    var url_host = webserver.header("Host")
    var typeURL = "local"
    var i = 0
    var portLocal = 80
    var portDistant = 10000

    # Détermine si c'est une connection locale ou distante
    # Connexion en locale par l'IP
    if (string.find(url_host, "192.168.0.") > -1)
        typeURL = "local"
    # Connexion en locale par le nom de domaine
    elif (string.find(url_host, ".local") > -1)
        typeURL = "localDNS"
    # Connexion distante par le nom de domaine de la freebox
    elif (string.find(url_host, ".freeboxos.fr") > -1)
        typeURL = "freeboxDNS"
    # Connexion par le RangeExtender
    elif (string.find(url_host, "192.168.4.") > -1)
        typeURL = "rangeExtender"
    end
    discoveryFonctions.log("AFFICHE_DISCOVERY: type de connexion: = " + typeURL, LOG_LEVEL_DEBUG_PLUS)

    # Démarrage la page
    webserver.content_start(titreHTML)
    webserver.content_send_style(gestionFileFolder.readFile("/sd/css/main.css"))

    try
        # On parcours le fichier
        # Table lue une seule fois (audit M3/P9.3 : elle l'etait 3 fois). Vide ou illisible : la page
        # est quand meme terminee (avant : ni modules ni content_stop, page tronquee).
        var jsonDiscovery = discoveryFonctions.lisTable()

        # Titre de la page
        webserver.content_send("<div style=\"padding:0px 5px;text-align:center;\"><h3><hr>Modules Tasmota connectés <br/>au réseau local<hr></h3></div>")

        var IP = ""
        var titre = ""
        # Sur le maitre Range Extender, les esclaves ont leur carte dans « Etat reseau des esclaves » : pas de doublon ici
        var maitreRE = (serveur.find("rangeExtender", {}).find("activation", "OFF") == "ON" && serveur["rangeExtender"].find("id", 99) == 0)
        var macLocale = string.toupper(string.replace(serveur.find("adresseMAC", ""), ":", ""))
        var liens = {}                      # MAC -> url de la page de l'esclave, pour ses cartes d'etat reseau
        var enLigne = []
        var horsLigne = []                  # cartes des modules hors ligne, affichees apres celles en ligne

        discoveryFonctions.log("AFFICHE_DISCOVERY: Parcoure les modules Tasmota enregistrés sur le réseau local !", LOG_LEVEL_DEBUG_PLUS)
        for item: jsonDiscovery.keys()
            # Une entree sans bloc 'config' (module jamais vu par la decouverte MQTT native,
            # ou ancienne fiche ImAlive rangee a la racine) n'a ni nom ni IP a afficher :
            # on la saute. L'acces direct levait une exception qui tronquait la page (2026-09-30).
            if (!isinstance(jsonDiscovery[item], map) || !isinstance(jsonDiscovery[item].find("config", nil), map))
                discoveryFonctions.log(f"AFFICHE_DISCOVERY: - Entree '{item:s}' sans bloc 'config', ignoree", LOG_LEVEL_DEBUG_PLUS)
                continue
            end

            titre = jsonDiscovery[item]['config']['dn']
            discoveryFonctions.log(f"AFFICHE_DISCOVERY: - Pour le module Tasmota '{titre:s}':", LOG_LEVEL_DEBUG_PLUS)
            i = i + 1

            portDistant = 10000 + int(string.split(jsonDiscovery[item]["config"]["ip"], ".")[3])            # portDistant = 10000 + last octet of local IP
            portLocal = 80

            if (typeURL == "local")
                IP = jsonDiscovery[item]["config"]["ip"]
            elif (typeURL == "localDNS")
                IP = jsonDiscovery[item]["config"]["hn"] + ".local"
            elif (typeURL == "freeboxDNS")
                IP = string.split(url_host, ":")[0]
            end

            # Teste s'il s'agit d'un module RangeExtender
            var pattern = re.compile('^(maitre|esclave[0-9]+)$')
            var esclave = false
            var maitre = false

            for role: jsonDiscovery[item].keys()
                if (pattern.match(role) != nil)
                    if (role == "maitre")    maitre = true    else    esclave = true    end
                    if (jsonDiscovery[item][role].find("rangeExtender", false))
                        discoveryFonctions.log(f"AFFICHE_DISCOVERY:\t * RangeExtender existant !", LOG_LEVEL_DEBUG_PLUS)
                        # Si esclave RangeExtender (id > 0)
                        if (jsonDiscovery[item][role]["rangeExtender"].find("activation", "OFF") == "ON" && jsonDiscovery[item][role]["rangeExtender"].find("id", 0) > 0)
                            discoveryFonctions.log(f'AFFICHE_DISCOVERY:\t * RangeExtender activé (id = {jsonDiscovery[item][role]["rangeExtender"].find("id", 0):i})', LOG_LEVEL_DEBUG_PLUS)

                            portLocal = jsonDiscovery[item][role]["rangeExtender"].find("routagePort", 8080)
                            # ipMaitre est vide tant que l'esclave n'a pas recu 'ReglageUDP ipMaitre' du
                            # maitre : l'indexation [3] levait alors une exception qui tronquait la page.
                            var ipMaitre = str(jsonDiscovery[item][role]["rangeExtender"].find("ipMaitre", ""))
                            if (size(string.split(ipMaitre, ".")) == 4)
                                portDistant = 10000 + int(string.split(ipMaitre, ".")[3]) + 8080 + jsonDiscovery[item][role]["rangeExtender"].find("id", 0) - 1        # portDistant = 10000 + last octet of local IP + 8080 + id - 1
                            end

                            if (typeURL == "local")
                                IP = (jsonDiscovery[item][role]["rangeExtender"].find("ipMaitre", "") == "" ? jsonDiscovery[item][role]["rangeExtender"]["ipMaitre"] : jsonDiscovery[item][role]["rangeExtender"]["ipMaitre"])
                            elif (typeURL == "freeboxDNS")
                                IP = string.split(url_host, ":")[0]         #  IP = http://fdaubercy.freeboxos.fr
                            end

                            # Active le routage NAPT si pas encore fait (si id == 0, c'est le maître)
                            if (maitreRE)                   # maitre Range Extender ACTIF (avant : id 0 seul, vrai aussi sur une carte sans Range Extender)
                                import rangeExtenderFonctions
                                discoveryFonctions.log(f'AFFICHE_DISCOVERY:\t * Active le routage NAPT vers le module {titre:s} ({jsonDiscovery[item][role]["IPAddress"]:s}) sur le port {portLocal:d} !', LOG_LEVEL_DEBUG)
                                # Par rangeExtenderFonctions.redirige (2026-10-04) : un RgxPort a chaque affichage
                                # de cette page creait un doublon dans la table NAPT de 10 cases du maitre.
                                # Esclave d'un autre maitre (monEsclave, 2026-11-30) : sa page passe par son maitre
                                if (rangeExtenderFonctions.monEsclave(jsonDiscovery[item][role]))
                                    rangeExtenderFonctions.redirige(portLocal, jsonDiscovery[item][role]["IPAddress"])
                                end
                            end
                        end
                    end
                end
            end

            discoveryFonctions.log(f'AFFICHE_DISCOVERY:\t * IP = {IP:s}', LOG_LEVEL_DEBUG_PLUS)
            discoveryFonctions.log(f'AFFICHE_DISCOVERY:\t * portLocal = {portLocal:i}', LOG_LEVEL_DEBUG_PLUS)
            discoveryFonctions.log(f'AFFICHE_DISCOVERY:\t * portDistant = {portDistant:i}', LOG_LEVEL_DEBUG_PLUS)

            var url = string.format("http://%s:%i", IP, (typeURL == "freeboxDNS" ? portDistant : portLocal))
            if (maitreRE && esclave)
                liens[item] = url
                continue
            end
            # La table peut garder un LWT perime pour ce module : il sert la page, il est donc en ligne
            var moi = (item == macLocale)
            var actif = moi || jsonDiscovery[item].find("lwt") == "Online"
            var config = jsonDiscovery[item]["config"]
            var liste = actif ? enLigne : horsLigne
            liste.push(discoveryFonctions.carte(url, actif ? "#47c266" : "#d43535",
                    str(titre) + (moi ? "<span class='esc-moi'>ce module</span>" : ""),
                    "<span class='esc-b' style='background:" + (actif ? "#47c266;'>&#10003; EN LIGNE" : "#d43535;'>&#10005; HORS LIGNE") + "</span>",
                    str(config.find("ip", "")) + " · " + str(config.find("hn", "")),
                    str(config.find("md", "")) + " · " + str(config.find("sw", "")) + (maitre ? " · maître" : ""), !actif))
        end
        webserver.content_send("<div style='padding:0px 5px;'>")
        for c: enLigne    webserver.content_send(c)    end
        for c: horsLigne    webserver.content_send(c)    end
        webserver.content_send("</div>")

        # Etat reseau des esclaves (maitre Range Extender, P8.8)
        discoveryFonctions.afficheEtatReseau(jsonDiscovery, liens)

        # On ajoute les autres éléments de base d'une page Tasmota
        webserver.content_send("<div></div><p></p>")
        webserver.content_send("<form id=\"but1\" style=\"display:block;margin-top: 15px;\" action=\"mn\" method=\"get\"><button name=\"\">Tools</button></form> <p></p>")
        webserver.content_send("<form id=\"but2\" style=\"display:block;\" action=\".\" method=\"get\"><button name=\"\">Menu principal</button></form> <p></p>")

        #- end of web page -#
        webserver.content_stop()	
    except .. as error, message
        discoveryFonctions.log(string.format("AFFICHE_DISCOVERY_ERREUR: %s --> %s", error, message), LOG_LEVEL_ERREUR)
    end
end
discoveryFonctions.affichePageDiscovery = discoveryFonctions_affichePageDiscovery

# Retourne le module lors de l'importation
return discoveryFonctions