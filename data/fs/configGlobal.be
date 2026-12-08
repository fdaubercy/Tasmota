#- TAILLE DU BINOME (genere par outils_docs/scripts_python/berry/mesure_binomes.py --ecrire, ne pas editer)
   fichier                                .be      .bec  solidifie
   configGlobal.be                    21,9 Ko   12,1 Ko     7,6 Ko
   total                              21,9 Ko   12,1 Ko     7,6 Ko  + 273 chaines
   .be : LittleFS si non solidifie (hors ce bloc). .bec : LittleFS, et ordre de grandeur de la RAM du code charge
   (berry.exe du PC). solidifie : partition app (objet xtensa -Os), pas de RAM pour le code ; chaines dans la
   table globale du firmware, en partie partagees. RAM reelle : tasmota.gc() sur une carte.
FIN TAILLE DU BINOME -#
# Définition du module
#@ solidify:configGlobal
var configGlobal = module("configGlobal")

# Mot de passe web (utilisateur admin) pose depuis serveur.web.mdp, marqueur de secret PASS_WEB substitue dans
# l'image du FS (plan acces-web-cartes, 2026-12-06). Cle absente ou mdp vide : rien (inerte). Mauvais type, ou
# marqueur non substitue (fichier envoye hors image) : erreur, rien pose. Ce fichier ne contient jamais la sequence
# du marqueur suivie de deux-points : quatre gardes des outils refusent tout fichier qui la porte (image_secrets,
# build_ota_fs, ftp_cartes_session, ota-files-uploader). WebPassword2 repond par des asterisques et
# tasmota.cmd(c, true) coupe le log « CMD: ... Data » : la valeur n'est jamais journalisee ; jamais par Backlog
# (execute plus tard, sans ce masque) ; true litteral voulu (boolMute vaut false par defaut). Rien ne relit la
# valeur ni un debordement des textes des reglages (Text overflow, avale par le masque) : la preuve est un 401 sans
# identifiants. Meme valeur a chaque demarrage : rien n'est ecrit en flash (SettingsSave compare le CRC).
# @Retourne true si la commande est envoyee.
def configGlobal_motDePasseWeb(web)
	import string
	if (web == nil)    return false    end
	var mdp = (isinstance(web, map) ? web.find("mdp", "") : nil)
	if (mdp == "")    return false    end
	if (type(mdp) != "string")
		logFonctions.log("CONTROLE_GENERAL_ERREUR: serveur.web.mdp invalide (chaine attendue) : mot de passe web non pose !", LOG_LEVEL_ERREUR)
		return false
	end
	if (string.find(mdp, "@secret") == 0)
		logFonctions.log("CONTROLE_GENERAL_ERREUR: serveur.web.mdp non substitue (marqueur de secret) : mot de passe web non pose !", LOG_LEVEL_ERREUR)
		return false
	end
	tasmota.cmd("WebPassword2 " + mdp, true)
	logFonctions.log("CONTROLE_GENERAL: Commande WebPassword2 envoyee (utilisateur admin) !", LOG_LEVEL_DEBUG)
	return true
end
configGlobal.motDePasseWeb = configGlobal_motDePasseWeb

# Fonction chargé de tester un paramètre enregistré avec celui présent en json
# paramTasmota: Commande envoyé à tasmota pour récupérer la donnée : ex=SetOption56
# paramJson: la donnée json sélectionnée: ex=data["selectSignalFort"]
# typeData: type de donnée à comparer: ex=real / int / str
# @Retourne true=changement du paramètre
def configGlobal_testeParam(paramTasmota, paramJson, typeData)
	import string
	import persist

	var resultat = false

	# type par défaut
	typeData = (typeData == "" ? "str" : typeData)
	
	if paramJson != ""
		if (typeData == "str")
			resultat = string.split(str(tasmota.cmd(paramTasmota, boolMute)[paramTasmota]), " (")[0] != str(paramJson)
		elif (typeData == "int")
			resultat = int(tasmota.cmd(paramTasmota, boolMute)[paramTasmota]) != int(paramJson)
		elif (typeData == "real")
			resultat = real(tasmota.cmd(paramTasmota, boolMute)[paramTasmota]) != real(paramJson)
		elif (typeData == "json")
			import json
			resultat = json.load(tasmota.cmd(paramTasmota, boolMute)[paramTasmota]) != json.load(paramJson)
		end

		# Si les 2 paramètres sont différents
		if resultat
			if (str(paramJson) != "")	tasmota.cmd(string.format("%s %s", paramTasmota, str(paramJson)), boolMute)	end
			return true
		else return false
		end
	else return false
	end
end
configGlobal.testeParam = configGlobal_testeParam

# Voie reseau de la carte : serveur.voieReseau = "wifi" ou "ethernet" (2026-11-02) ; cle absente : rien ne change.
# Les deux voies s'excluent, car elles portent la meme IP (serveur.IP). Appliquee a chaque demarrage : le persist
# prime sur les Settings qu'un nouveau CFG_HOLDER remet a zero. 'Ethernet x' redemarre la carte si l'etat change.
# Le Range Extender garde son etat sur les deux voies : son point d'acces sort aussi par le cable (xdrv_58).
def configGlobal_voieReseau()
	import persist

	var voie = serveur.find("voieReseau")
	if (voie == nil)	return	end
	var enregistre = false

	# Sans bloc Ethernet actif, le template n'a pas les broches : la carte perdrait tout reseau
	if (voie != "wifi" && (voie != "ethernet" || drivers.find("Ethernet", {}).find("activation", "OFF") != "ON"))
		logFonctions.log("CONTROLE_GENERAL_ERREUR: voieReseau '" + str(voie) + "' impossible (drivers.Ethernet actif ?) : retour au Wi-Fi !", LOG_LEVEL_ERREUR)
		voie = "wifi"
		serveur["voieReseau"] = voie
		enregistre = true
	end
	var ethernet = (voie == "ethernet")

	# La voie Ethernet coupait le Range Extender jusqu'au 2026-11-28 : une carte qui l'a subi retrouve son etat
	var rgx = serveur.find("rangeExtender")
	if (isinstance(rgx, map) && rgx.contains("activationAvantEthernet"))
		rgx["activation"] = rgx["activationAvantEthernet"]
		rgx.remove("activationAvantEthernet")
		enregistre = true
	end
	if (enregistre)
		persist.serveur = serveur
		persist.save(true)		# true : modif imbriquee, save() seul n'ecrit rien
	end

	if (ethernet)
		var ip = serveur.find("IP", {})
		configGlobal.testeParam("EthIPAddress", ip.find("IPAddress", ""), "str")
		configGlobal.testeParam("EthGateway", ip.find("IPGateway", ""), "str")
		configGlobal.testeParam("EthSubnetmask", ip.find("Subnet", ""), "str")
		configGlobal.testeParam("EthDNSServer1", ip.find("DNSServer", ""), "str")
	end
	if (tasmota.cmd("Wifi", boolMute).find("Wifi") != (ethernet ? "OFF" : "ON"))
		logFonctions.log("CONTROLE_GENERAL: Voie reseau " + voie + " : " + (ethernet ? "coupe" : "active") + " le Wi-Fi !", LOG_LEVEL_INFO)
		tasmota.cmd(ethernet ? "Wifi 0" : "Wifi 1", boolMute)
	end
	if (tasmota.cmd("Ethernet", boolMute).find("Ethernet") != (ethernet ? "ON" : "OFF"))
		logFonctions.log("CONTROLE_GENERAL: Voie reseau " + voie + " : " + (ethernet ? "active" : "coupe") + " l'Ethernet, redemarrage !", LOG_LEVEL_INFO)
		tasmota.cmd(ethernet ? "Ethernet 1" : "Ethernet 0", boolMute)
	end
end
configGlobal.voieReseau = configGlobal_voieReseau

# Reseaux Wi-Fi 1 et 2 du persist (serveur.wifi), poses seulement si le SSID change : un mot de passe seul (meme SSID)
# ne se change que par commande. Prefixe "_" : reponse jamais publiee sur MQTT ; Password3/4 = index 1/2 a reponse
# masquee ; appels muets et separes, jamais par Backlog (execute plus tard, sans masque) (P0-18, 2026-12-08).
def configGlobal_regleReseauxWifi(data)
	for n: 1 .. 2
		var reseau = data["reseau" + str(n)]
		if tasmota.cmd("SSId" + str(n), boolMute)["SSId" + str(n)] != reseau["nomReseauWifi"]
			if reseau["nomReseauWifi"] != "" && reseau["mdpWifi"] != ""
				logFonctions.log("CONTROLE_GENERAL: Regle le SSID & le mot de passe pour le reseau " + reseau["nomReseauWifi"] + " !", LOG_LEVEL_DEBUG)
				tasmota.cmd("_SSId" + str(n) + " " + reseau["nomReseauWifi"], true)
				tasmota.cmd("_Password" + str(n + 2) + " " + reseau["mdpWifi"], true)
				if (n == 2)    tasmota.cmd("AP 1", boolMute)    end
			end
		end
	end
end
configGlobal.regleReseauxWifi = configGlobal_regleReseauxWifi

# Paramétrage par tasmota.cmd à partir des paramètres enregistrés en json
# @json = _persist.json comprenant l'ensemble des paramètres
def configGlobal_configGlobalByJson(nbIOActivesJSON)
	import string
    import globalFonctions
	import diversFonctions
	import configModules
    import persist
	import json
	import logFonctions

	var reponseCMD
	var enregistrePersistant = false
	var data

	# En tete : une cle absente plus bas (serveur["wifi"]...) leverait avant, la carte resterait sans mot de passe
	configGlobal.motDePasseWeb(serveur.find("web"))

	var template = persist.template
	var gpioPinUtilises = []

	var ordreGPIO = []
	if (diverses.find("typeESP", "ESP32") == "ESP32")
		ordreGPIO = ["GPIO0", "GPIO1", "GPIO2", "GPIO3", "GPIO4", "GPIO5", "GPIO9", "GPIO10", "GPIO12", "GPIO13", "GPIO14", "GPIO15", "GPIO16", "GPIO17", "GPIO18", "GPIO19", "GPIO20", "GPIO21", "GPIO22", "GPIO23", "GPIO24", "GPIO25", "GPIO26", "GPIO27", "GPIO6", "GPIO7", "GPIO8", "GPIO11", "GPIO32", "GPIO33", "GPIO34", "GPIO35", "GPIO36", "GPIO37", "GPIO38", "GPIO39"]	
	elif (diverses.find("typeESP", "ESP32") == "ESP32S3")
    	ordreGPIO = ["GPIO0", "GPIO1", "GPIO2", "GPIO3", "GPIO4", "GPIO5", "GPIO6", "GPIO7", "GPIO8", "GPIO9", "GPIO10", "GPIO11", "GPIO12", "GPIO13", "GPIO14", "GPIO15", "GPIO16", "GPIO17", "GPIO18", "GPIO19", "GPIO20", "GPIO21", "GPIO33", "GPIO34", "GPIO35", "GPIO36", "GPIO37", "GPIO38", "GPIO39", "GPIO40", "GPIO41", "GPIO42", "GPIO43", "GPIO44", "GPIO45", "GPIO46", "GPIO47", "GPIO48"]	
	elif (diverses.find("typeESP", "ESP32") == "ESP32P4")
    	ordreGPIO = ["GPIO0", "GPIO1", "GPIO2", "GPIO3", "GPIO4", "GPIO5", "GPIO6", "GPIO7", "GPIO8", "GPIO9", "GPIO10", "GPIO11", "GPIO12", "GPIO13", "GPIO14", "GPIO15", "GPIO16", "GPIO17", "GPIO18", "GPIO19", "GPIO20", "GPIO21", "GPIO22", "GPIO23", "GPIO24", "GPIO25", "GPIO26", "GPIO27", "GPIO28", "GPIO29", "GPIO30", "GPIO31", "GPIO32", "GPIO33", "GPIO34", "GPIO35", "GPIO36", "GPIO37", "GPIO38", "GPIO39", "GPIO40", "GPIO41", "GPIO42", "GPIO43", "GPIO44", "GPIO45", "GPIO46", "GPIO47", "GPIO48", "GPIO49", "GPIO50", "GPIO51", "GPIO52", "GPIO53", "GPIO54"]	
	end

	# Exemples de commandes :
	# template -> resultat = {"NAME":"ESP32 Relay x8","GPIO":[0,0,161,0,32,0,0,0,230,231,229,162,0,0,0,0,0,0,0,0,0,226,227,228,0,0,0,0,224,225,0,0,0,0,0,0],"FLAG":0,"BASE":1}
	# gpio -> renvoie une liste des parametres GPIO -> resultat partiel = {"GPIO0":{"0":"Aucun"},"GPIO1":{"0":"Aucun"}}
	# gpios -> renvoie une liste des numeros représentant le type de GPIO -> resultat partiel = {"GPIOs1":{"0":"Aucun","6208":"Option A","8448":"Option E","32":"Bouton"}}
	# module -> renvoie le nom du module activé -> resultat = {"Module":{"1":"ESP32-DevKit"}}
	# modules -> renvoie les modèles enregistrés -> resultat = {"Modules":{"0":"ESP32 Relay x8","1":"ESP32-DevKit"}}

	data = serveur["wifi"]
	# Recherche du signal le plus fort
	if configGlobal.testeParam("SetOption56", data["selectSignalFort"], "")
		logFonctions.log(string.format("CONTROLE_GENERAL: %s la recherche du signal wifi le plus fort !", (data["selectSignalFort"] == "ON" ? "Active" : "Désactive")), LOG_LEVEL_DEBUG)
	end

	# Règle la puissance du wifi et le mot de passe
	if configGlobal.testeParam("WifiPower", data["power"], "int")
		logFonctions.log("CONTROLE_GENERAL: Regle la puissance du Wifi !", LOG_LEVEL_DEBUG)		
	end

	configGlobal.regleReseauxWifi(data)

	# Règle le nom du serveur
	data = serveur
	if configGlobal.testeParam("DeviceName", data["nom"], "")
		logFonctions.log("CONTROLE_GENERAL: Regle le nom du serveur !", LOG_LEVEL_DEBUG)		
	end
	
	# Règle le hostname
	if configGlobal.testeParam("Hostname", data["hostname"], "")
		logFonctions.log("CONTROLE_GENERAL: Regle le hostname !", LOG_LEVEL_DEBUG)
	end

	# Paramétrage le mDNS
	if configGlobal.testeParam("SetOption55", data["mDNS"], "")
		logFonctions.log(string.format("CONTROLE_GENERAL: %s le mDNS !", (data["mDNS"] == "ON" ? "Active" : "Désactive")), LOG_LEVEL_DEBUG)
	end

	# Paramètre l'API HTTP (SetOption128, case « HTTP API » de Configuration > Autre), ajouté le 2026-10-04.
	# OFF (défaut Tasmota) : toute page autre que l'accueil (/bc, /cs, /in, /cm...) n'est servie que si
	#     le Referer commence par http://<hostname> ou http://<IP du module> ; sinon connexion fermée
	#     sans réponse (log 'HTP: Referer ... denied').
	# ON  : plus de contrôle du Referer. Indispensable sur un ESCLAVE Range Extender consulté à travers
	#     le maître (http://<IP maître>:<routagePort>) : le Referer y porte l'adresse du maître, et seule
	#     la page d'accueil s'affichait. Contrepartie : une page web tierce ouverte sur le PC peut
	#     envoyer des commandes au module -> un WebPassword est conseillé.
	# Clé absente du persist : rien n'est modifié (testeParam ignore la valeur "").
	if configGlobal.testeParam("SetOption128", data.find("apiHTTP", ""), "")
		logFonctions.log(string.format("CONTROLE_GENERAL: %s l'API HTTP (SetOption128) : controle du Referer %s !",
							(data["apiHTTP"] == "ON" ? "Active" : "Désactive"), (data["apiHTTP"] == "ON" ? "supprime" : "retabli")), LOG_LEVEL_DEBUG)
	end

	# Règle les adresse IP / Masque de sous-reseau / Gateway / DNS Server
	if configGlobal.testeParam("IPAddress1", data["IP"]["IPAddress"], "str") && data["IP"]["IPAddress"] != ""
		logFonctions.log("CONTROLE_GENERAL: Regle l'adresse IP du module !", LOG_LEVEL_DEBUG)
	end
	if configGlobal.testeParam("IPAddress2", data["IP"]["IPGateway"], "str") && data["IP"]["IPGateway"] != ""
		logFonctions.log("CONTROLE_GENERAL: Regle l'adresse IP de la passerelle !", LOG_LEVEL_DEBUG)
	end
	if configGlobal.testeParam("IPAddress3", data["IP"]["Subnet"], "str") && data["IP"]["Subnet"] != ""
		logFonctions.log("CONTROLE_GENERAL: Regle le masque de sous-réseau !", LOG_LEVEL_DEBUG)
	end
	if configGlobal.testeParam("IPAddress4", data["IP"]["DNSServer"], "str") && data["IP"]["DNSServer"] != ""
		logFonctions.log("CONTROLE_GENERAL: Regle l'adresse IP du serveur DNS !", LOG_LEVEL_DEBUG)
	end
	configGlobal.voieReseau()

	# Règle le CORS (Cross Origin Resource Sharing)
	# Pouvoir faire des requetes XmlHttpRequest sur un autre domaine

	# Règle les paramètres MQTT
	# Active MQTT
	# Paramétrage supprimé pour permettre l'émission de messages MQTT même si le module est désactivé
	if configGlobal.testeParam("SetOption3", data["mqtt"]["activation"], "")
		logFonctions.log("CONTROLE_GENERAL: " + (tasmota.cmd("SetOption3", boolMute)["SetOption3"] == "ON" ? "Active" : "Désactive") + " les communications MQTT !", LOG_LEVEL_DEBUG)
	end

	if (data["mqtt"]["activation"] == "ON")
		# Hote & Port & Client & Utilisateur & Topic
		# Chaque parametre est teste (et applique) SEPAREMENT : l'ancienne forme
		# 'A || B && C' court-circuitait -> MqttClient n'etait JAMAIS applique si hote et port
		# etaient inchanges, et Topic jamais si MqttUser avait change. Or apres un
		# CFG_HOLDER incremente (chaque build), Tasmota reprend le client compile par defaut.
		# 'Topic' est applique en DERNIER : cette commande redemarre Tasmota.
		for param: [["MqttHost", "hote"], ["MqttPort", "port"], ["MqttClient", "client"], ["MqttUser", "utilisateur"], ["Topic", "topic"]]
			if configGlobal.testeParam(param[0], data["mqtt"].find(param[1], ""), "str")
				logFonctions.log("CONTROLE_GENERAL: Regle le parametre MQTT '" + param[0] + "' !", LOG_LEVEL_DEBUG)
			end
		end

		# Gère les abonnements aux topics de groupe
		var cmd = tasmota.cmd("groupTopic", boolMute)
		if str(cmd["GroupTopic1"]) != str(data["mqtt"]["groupTopic1"])
			tasmota.cmd("GroupTopic1" + str(data["mqtt"]["groupTopic1"]), boolMute)
			tasmota.cmd("GroupTopic2" + str(data["mqtt"]["groupTopic2"]), boolMute)
			tasmota.cmd("GroupTopic3" + str(data["mqtt"]["groupTopic3"]), boolMute)
		end
	end

    # Réglage des paramètres diverses
	# Règle la localisation & le fuseau horaire
	data = diverses

	if configGlobal.testeParam("Latitude", data["localisation"]["latitude"], "real") || configGlobal.testeParam("Longitude", data["localisation"]["longitude"], "real")
		logFonctions.log("CONTROLE_GENERAL: Regle la localisation !", LOG_LEVEL_DEBUG)
	end

	# Active ou désactive le driver correspondant aux modules Real Time Clock (DS3231, DS1307, etc...)
	if (diverses["fuseauHoraire"].find("typeReglageHeure", "NTP") == "RTC")
		if (drivers["I2C"]["environnement"].find("DS3231", {}).find("activation", "OFF") == "ON")
			# Active le Driver 26
			var reponse = tasmota.cmd(string.format("I2CDriver%i", drivers["I2C"]["environnement"]["DS3231"]["I2CDriver"]), boolMute)["I2CDriver"]
			if (string.find(reponse, "!" + str(drivers["I2C"]["environnement"]["DS3231"]["I2CDriver"])) > -1 || string.find(reponse, str(drivers["I2C"]["environnement"]["DS3231"]["I2CDriver"])) == -1)
				tasmota.cmd(string.format("I2CDriver%i ON", drivers["I2C"]["environnement"]["DS3231"]["I2CDriver"]), boolMute)
			end
		end
	end

	if (configGlobal.testeParam("Timezone", data["fuseauHoraire"]["timezone"], "int"))
		logFonctions.log("CONTROLE_GENERAL: Regle la timezone !", LOG_LEVEL_DEBUG)
	end

	logFonctions.log("CONTROLE_GENERAL: Regle le fuseau horaire !", LOG_LEVEL_DEBUG)
	tasmota.cmd(string.format("TimeStd %i,%i,%i,%i,%i,%i", 
											data["fuseauHoraire"]["TimeStd"]["Hemisphere"], data["fuseauHoraire"]["TimeStd"]["Week"], data["fuseauHoraire"]["TimeStd"]["Month"], data["fuseauHoraire"]["TimeStd"]["Day"], data["fuseauHoraire"]["TimeStd"]["Hour"], data["fuseauHoraire"]["TimeStd"]["Offset"]), 
											boolMute)	
	tasmota.cmd(string.format("TimeDst %i,%i,%i,%i,%i,%i", 
											data["fuseauHoraire"]["TimeDst"]["Hemisphere"], data["fuseauHoraire"]["TimeDst"]["Week"], data["fuseauHoraire"]["TimeDst"]["Month"], data["fuseauHoraire"]["TimeDst"]["Day"], data["fuseauHoraire"]["TimeDst"]["Hour"], data["fuseauHoraire"]["TimeDst"]["Offset"]), 
											boolMute)	

	# Réglage de l'affichage de la Température interne de l'ESP32'
	if configGlobal.testeParam("SetOption146", data.find("affichageTempESP32", "OFF"), "")
		logFonctions.log(string.format("CONTROLE_GENERAL: Règle l'affichage de la température de l'ESP32' à %s !", data.find("affichageTempESP32", "OFF")), LOG_LEVEL_DEBUG)
	end

	# Réglage de l'affichage du modèle sur le webUI
	if configGlobal.testeParam("SetOption141", (data.find("affichageNomModele", "OFF") == "ON" ? "OFF" : "ON"), "")
		logFonctions.log(string.format("CONTROLE_GENERAL: Règle l'affichage du nom de modèle' à %s !", (data.find("affichageNomModele", "OFF") == "ON" ? "OFF" : "ON")), LOG_LEVEL_DEBUG)
	end

	# Chiffres 0/1 sous les boutons de la page d'accueil (texte d'état des relais, SetOption161 : 1 = masqué). Défaut ON = affichés.
	if configGlobal.testeParam("SetOption161", (data.find("affichageEtatRelais", "ON") == "ON" ? "OFF" : "ON"), "")
		logFonctions.log(string.format("CONTROLE_GENERAL: Règle l'affichage de l'état des relais sous les boutons à %s !", data.find("affichageEtatRelais", "ON")), LOG_LEVEL_DEBUG)
	end

	# Réglage de la telePeriod
	if configGlobal.testeParam("TelePeriod", data.find("telePeriod", 300), "int")
		var periode = data.find("telePeriod", 300)

		logFonctions.log(string.format("CONTROLE_GENERAL: Règle la telePeriod à %is !", periode), LOG_LEVEL_DEBUG)
	end

	# Evite un reset sur appui long sur un bouton
	if configGlobal.testeParam("SetOption1", data["eviteResetBTN"], "")
		logFonctions.log("CONTROLE_GENERAL: Evite un reset sur appui long sur un bouton !", LOG_LEVEL_DEBUG)
		tasmota.cmd(string.format("SetOption1 %s", data["eviteResetBTN"]), boolMute)
	end
	
	# Seuils des sorties de logs (serie, web, mqtt, syslog) : profil actif de diverses.logs
	logFonctions.appliqueProfil()


	# Nb de fichiers de logs pour enregistrement dans plusieurs fichiers
	if configGlobal.testeParam("FileLog", data["logs"].find("nbLogsFiles", 0), "int")
		logFonctions.log("CONTROLE_GENERAL: " + (data["logs"].find("nbLogsFiles", 0) > 0 ? "Active" : "Désactive") + " l'enregistrement des logs " + (data["logs"].find("nbLogsFiles", 0) > 0 ? "dans maximum " + str(data["logs"].find("nbLogsFiles", 0)) + " fichiers" : "!"), LOG_LEVEL_DEBUG)
		tasmota.cmd(string.format("FileLog %i", data["logs"].find("nbLogsFiles", 0)), boolMute)
	end

	# Paramètre les relais/Switchs/Boutons/LED/CarteSD dans le modele et sur interface web en fonction des persist.json	
    # Pour les éléments non-spécifiques à certains modules & drivers
	enregistrePersistant = configModules.configDevicesByJon("modules", gpioPinUtilises, ordreGPIO, template, nbIOActivesJSON)
    enregistrePersistant = (configModules.configDevicesByJon("drivers", gpioPinUtilises, ordreGPIO, template, nbIOActivesJSON) || enregistrePersistant)

    # Mets à jour le fichier json/componentes.json
    diversFonctions.recupereTemplate(template)

	# Efface le paramétrage des GPIOs inutilisés dans le modèle
	logFonctions.log("CONTROLE_GLOBAL: gpioPinUtilises=" + str(gpioPinUtilises), LOG_LEVEL_DEBUG_PLUS)

	for gpioTemp: template["GPIO"].keys()
		var boolPinUtilise = false
	
		# On parcoure le tableau de pins utilisés à la recherche de 'ordreGPIO[gpioTemp]'
		for gpioPin: gpioPinUtilises.keys()
			if gpioPinUtilises[gpioPin] == ordreGPIO[gpioTemp]
				boolPinUtilise = true
			end
		end

		# Si 'ordreGPIO[gpioTemp]' n'est pas utilisé
		if !boolPinUtilise
			if template["GPIO"][gpioTemp] != 1 && template["GPIO"][gpioTemp] != 0
				# enregistrePersistant = true
				logFonctions.log("CONTROLE_GLOBAL: " + str(ordreGPIO[gpioTemp]) + " inutilise -> il sera reinitialise de " + str(template["GPIO"][gpioTemp]) + " a 1 !", LOG_LEVEL_DEBUG_PLUS)
				template["GPIO"][gpioTemp] = 1

                enregistrePersistant = true
			end
		end
	end

	# Enregistre le pin du modèle dans persist.json
	if enregistrePersistant
        logFonctions.log("CONTROLE_GLOBAL: template=" + str(template), LOG_LEVEL_DEBUG_PLUS)
        template["NAME"] = persist.template["NAME"]
        persist.template = template

		logFonctions.log("CONTROLE_GLOBAL: Modifie & Enregistre _persist.json !", LOG_LEVEL_DEBUG)
		persist.save() 
	end
	
	# Paramètre le nouveau modèle
	reponseCMD = tasmota.cmd("Template", boolMute)
	if reponseCMD["BASE"] != template["BASE"] || reponseCMD["NAME"] != template["NAME"] || reponseCMD["GPIO"] != template["GPIO"] || reponseCMD["FLAG"] != template["FLAG"]
		logFonctions.log("CONTROLE_GLOBAL: Parametre le nouveau modele !", LOG_LEVEL_DEBUG)
		tasmota.cmd(string.format("Template {\"BASE\": %i, \"GPIO\": %s, \"NAME\": \"%s\", \"FLAG\": %i}", template["BASE"], str(template["GPIO"]), template["NAME"], template["FLAG"]), boolMute)
	end

	# Récupère le type de modeles (template) paramétrés
	reponseCMD = tasmota.cmd("Modules", boolMute)
	for cle: reponseCMD["Modules"].keys()
		if reponseCMD["Modules"][cle] == template["NAME"] && !tasmota.cmd("Module", boolMute)["Module"].find("0", false)
			logFonctions.log(string.format("CONTROLE_GLOBAL: Active le module %s: %s !", cle, reponseCMD["Modules"][cle]), LOG_LEVEL_DEBUG)
			tasmota.cmd("Module " + str(cle), boolMute)
		end
	end

    return enregistrePersistant
end
configGlobal.configGlobalByJson = configGlobal_configGlobalByJson

# Retourne le module lors de l'importation
return configGlobal