#- TAILLE DU BINOME (genere par outils_docs/scripts_python/berry/mesure_binomes.py --ecrire, ne pas editer)
   fichier                                .be      .bec  solidifie
   controleWeb.be                     25,3 Ko    9,9 Ko     6,6 Ko
   webFonctions.be                     3,6 Ko    1,9 Ko     1,1 Ko
   ledsPanelFonctions.be              19,9 Ko   11,0 Ko     4,0 Ko
   total                              48,9 Ko   22,8 Ko    11,7 Ko  + 361 chaines
   .be : LittleFS si non solidifie (hors ce bloc). .bec : LittleFS, et ordre de grandeur de la RAM du code charge
   (berry.exe du PC). solidifie : partition app (objet xtensa -Os), pas de RAM pour le code ; chaines dans la
   table globale du firmware, en partie partagees. RAM reelle : tasmota.gc() sur une carte.
FIN TAILLE DU BINOME -#
#- 
    - Gestion des pages internet globales sans tenir compte des modules activés en json
    - Données GET & POST utilisées :
        * module : quel chapitre du json sera demandé
    - environnement : sous-module
        * modifParam : quel est le chapitre qui sera modifié par requête
        * script : le type de script 'javascript' demandé par le serveur
        * commande : type de commande berry à réaliser

    - Attention : autoriser l'access-crossing sur le site distant si vous y accédez
    - Ajouter 'dans la section <Directory> de 'httpd.conf' d'Apache2 : Header set Access-Control-Allow-Origin "*"
    - Ajouter le fichier '/jsoncomponentes.json' dans le dossier de votre serveur 
-#

# Rendu solidifiable (2026-07-16) : la classe est portee par un module import-able
# 'controleWeb', seul moyen pour que la version en FLASH remplace le fichier du LittleFS
# (import tente load_native avant load_package). Charge par 'import' + init() depuis
# autoexec, plus par loadBerryFile (qui, lui, recompile la classe en RAM).
#@ solidify:controleWeb
var controleWeb = module("controleWeb")

class CONTROLE_WEB
    # Variables
    var formSelection
    var categorieSelection

    def init()
        import webFonctions
        
        self.formSelection = ""
        self.categorieSelection = ""

        # log("WEBSERVER: Enregistre les taches CRON !", LOG_LEVEL_DEBUG)
		# Déclenche une action tous les jours à minuit
	    # tasmota.add_cron("0 0 0 * * *", /-> self.majMinuit(), "majMinuit")

        # Ajoute les règles lancés selon l'étape de démarrage de la device tasmota
        tasmota.add_rule("System", def(value, trigger, msg) webFonctions.changementEtatDemarrage(value, trigger, msg) end)	
        # tasmota.add_rule("Wifi", def(value, trigger, msg) webFonctions.changementEtatDemarrage(value, trigger, msg) end)
        # tasmota.add_rule("Mqtt", def(value, trigger, msg) webFonctions.changementEtatDemarrage(value, trigger, msg) end)
    end

    # Reponse a /?m=1 (rafraichissement de la page d'accueil, ~2 s) : recale les curseurs du ruban
    # virtuel du maitre sur l'etat relu ou pousse par l'esclave (2026-10-12, ledsPanelFonctions).
    def web_sensor()
        if (controleGeneral.nbIOActivesJSON["WS2812"]["actives"].find("nb", 0) > controleGeneral.nbIOActivesJSON["WS2812"]["reels"].find("nb", 0))
            import ledsPanelFonctions
            ledsPanelFonctions.majCurseursVirtuels()
        end
    end

	# Envoi des parametres à la page web
	def envoiJson()
        import webFonctions
        import webserver
        import json
        import persist
        import diversFonctions
        if (!webserver.check_privileged_access())    return nil    end

		var jsonRequete = {}
		var typeModule = (webserver.has_arg('module') ? webserver.arg('module') : '')
		var categorie = (webserver.has_arg('categorie') ? webserver.arg('categorie') : '')
        var commande = (webserver.has_arg('commande') ? webserver.arg('commande') : '')

        # Test   
        webFonctions.log("ENVOI_JSON: -------------------- envoiJson -------------------", LOG_LEVEL_DEBUG_PLUS)
        webFonctions.log("ENVOI_JSON: typeModule=" + str(typeModule), LOG_LEVEL_DEBUG_PLUS)
        webFonctions.log("ENVOI_JSON: categorie=" + str(categorie), LOG_LEVEL_DEBUG_PLUS)
        webFonctions.log("ENVOI_JSON: commande=" + str(commande), LOG_LEVEL_DEBUG_PLUS)

		# Si une commande est envoyée
        if (commande != "" )
            var reponse = webFonctions.traiteCommandeHTTP(typeModule, categorie, commande)
            
            # Ne renvoie pas de json si commande = "modifParam"
            if (commande == "modifParam")
                jsonRequete.insert("Succes", reponse)
                webserver.content_response(json.dump(jsonRequete))
                return
            elif (commande == "jsonSensors")
                return
            # Vient d'executé une commande Tasmota paramétrée +/- Redémarre
            else
                jsonRequete.insert("Succes", reponse)
            end
        end

        # Détermine quelle partie du json est envoyée à la page web. Réponse envoyée PAR MORCEAUX (audit P9.8) :
        # un json.dump du persist complet coûtait ≈ 36 Ko de pic, plus que le tas libre d'un ESP32 sans PSRAM.
        # Chaque sous-clé est sérialisée puis envoyée seule : le pic tombe à la plus grosse d'entre elles.
        # Bloc demandé lu AVANT d'ouvrir la réponse : un module inconnu lève son erreur avant tout envoi.
        var bloc = nil
        if (typeModule == "serveur" || typeModule == "diverses")
            bloc = persist._p[typeModule]
        elif (typeModule != "" && !persist.modules.contains(typeModule) && persist.drivers.contains(typeModule))
            # Driver : environnement reinjecte depuis /json/driversInactifs.json s'il y est en veille
            bloc = diversFonctions.driverComplet(typeModule)
        elif (typeModule != "")
            bloc = persist.modules[typeModule]
        end

        webserver.content_open(200, "text/plain")       # même type que content_response, utilisé avant
        try
            webserver.content_send("{")
            var premier = true
            if (jsonRequete.contains("Succes"))
                webserver.content_send("\"Succes\":" + json.dump(jsonRequete["Succes"]))
                premier = false
            end
            if (typeModule != "")
                self.envoieCle(typeModule, bloc, premier)
            else
                for item: persist._p.keys()
                    if (item == "drivers")
                        # Environnement des drivers en veille reinjecte (copie : la RAM du persist n'est pas touchee),
                        # un driver à la fois
                        var veille = diversFonctions.litVeille()
                        self.envoieCle(item, persist.drivers, premier, def (nom) return diversFonctions.driverComplet(nom, veille) end)
                    else
                        self.envoieCle(item, persist._p[item], premier)
                    end
                    premier = false
                end
            end
            webserver.content_send("}")
        except .. as erreur, message
            # Réponse déjà ouverte : la fermer quand même, sinon le navigateur attend jusqu'à son délai
            webFonctions.log("ENVOI_JSON_ERREUR: Envoi interrompu : " + str(erreur) + " " + str(message) + " !", LOG_LEVEL_ERREUR)
        end
        webserver.content_close()
    end

    # Envoie '"nom":valeur' sans jamais sérialiser un map d'un bloc (audit P9.8). 'extrait' (facultatif)
    # calcule la valeur envoyée pour chaque sous-clé du premier niveau.
    def envoieCle(nom, valeur, premier, extrait)
        import webserver
        import json
        webserver.content_send((premier ? "" : ",") + json.dump(str(nom)) + ":")
        self.envoieValeur(valeur, extrait)
    end

    # Un map part clé par clé, en descendant jusqu'aux feuilles : le pic de RAM est la plus grosse feuille
    # (liste ou valeur), pas le bloc. Le reste est sérialisé tel quel.
    # Feuille dont la clé commence par « mdp » (mots de passe Wi-Fi, MQTT, FTP, AP, web) : « *** », vide gardé vide
    # (plan acces-web-cartes, 2026-12-06). Masque à l'envoi seulement : le persist en RAM n'est pas touché.
    def envoieValeur(valeur, extrait)
        import webserver
        import json
        import string
        if (!isinstance(valeur, map))
            webserver.content_send(json.dump(valeur))
            return
        end
        webserver.content_send("{")
        var debut = true
        for cle: valeur.keys()
            var v = (extrait != nil ? extrait(cle) : valeur[cle])
            if (isinstance(v, map))
                webserver.content_send((debut ? "" : ",") + json.dump(str(cle)) + ":")
                self.envoieValeur(v)
            else                        # feuille : clé et valeur en un seul envoi
                if (v != nil && v != "" && string.find(str(cle), "mdp") == 0)    v = "***"    end
                webserver.content_send((debut ? "" : ",") + json.dump(str(cle)) + ":" + json.dump(v))
            end
            debut = false
        end
        webserver.content_send("}")
    end

    # Gestion de l'affichage de la page des paramètres des capteurs pour réglage
	def affichePageParametres()
        import webserver
        import gestionFileFolder
        import string
        import webFonctions
        import persist
        if (!webserver.check_privileged_access())    return nil    end

        var titreHTML = ""
        var tempFile = ""
        var buffer = ""
        var parametres = persist.find("parametres")

		# Gère la réponse au bouton 
		# Requete XMLHttpResponse : Corps de la page
		if !webserver.has_arg("module") || !webserver.has_arg("categorie")    return      end
        
        titreHTML = "Paramètres des modules"
        self.formSelection = webserver.arg("module")
        self.categorieSelection = webserver.arg("categorie")

        # Vérifie si la catégorie est contenu dans le module
        # if self.formSelection != "serveur" && self.formSelection != "diverses"
        #     if persist.parametres["modules"]["activation"] == "ON"  && !persist.parametres["modules"][self.formSelection]["environnement"].find(self.categorieSelection, false)
        #         for cleEnv: persist.parametres["modules"][self.formSelection]["environnement"].keys()
        #             webFonctions.log(string.format("WEBSERVER: Redirection vers la page '%s' !", "/modules?module=" + self.formSelection + "&categorie=" + cleEnv), LOG_LEVEL_DEBUG)
        #             webserver.redirect("/modules?module=" + self.formSelection + "&categorie=" + cleEnv)  
        #             return
        #         end
        #     end
        # else
        #     if self.categorieSelection != "generale" && !persist.parametres[self.formSelection].find(self.categorieSelection, false)
        #         webFonctions.log(string.format("WEBSERVER: Redirection vers la page '%s' !", "/modules?module=" + self.formSelection + "&categorie=generale"), LOG_LEVEL_DEBUG)
        #         webserver.redirect("/modules?module=" + self.formSelection + "&categorie=generale")   
        #     end        
        # end

		# Démarrage la page
		webserver.content_start(titreHTML)
		webserver.content_send_style()	

        # Envoi les scripts css
        gestionFileFolder.readFileByLineAndContentSend("/sd/css/main.css")

		# Envoi le formulaire de selection de module
        tempFile = gestionFileFolder.readFile("/sd/html/formSelectParametres.html")
        buffer += "<option value='serveur' " + (self.formSelection == "serveur" ? "selected" : "") + ">Serveur</option>"
        buffer += "<option value='diverses' " + (self.formSelection == "diverses" ? "selected" : "") + ">Divers</option>"

        var tabParam = ["modules", "drivers"]
        for nb: 0 .. tabParam.size() - 1
            var cle = tabParam[nb]
            for cleModule: persist._p[cle].keys()
                if (type(persist._p[cle][cleModule]) != "instance")     continue   end	
                buffer += "<option value='" + cleModule + "' " + (self.formSelection == cleModule ? "selected" : "") + ">" + persist._p[cle][cleModule]["name"] + "</option>"
            end
        end

        tempFile = string.replace(tempFile, "##SELECT_OPTION_MODULES##", buffer)

		# Envoi la page web
        # Envoi le formulaire de selection de categorie dans le module
		if self.formSelection == "serveur"
            # Envoi le formulaire de selection de categorie dans le module
            buffer = "<div style='display:block;'>" + 
                        "<label>Catégorie :</label>" + 
                        "<select id='categorie' placeholder='Sélectionnez la catégorie'>" + 
                            "<option value='generale' " + (self.categorieSelection == "generale" ? "selected" : "") + ">Général</option>" + 
                            "<option value='wifi' " + (self.categorieSelection == "wifi" ? "selected" : "") + ">Wifi</option>" + 
                            "<option value='mqtt' " + (self.categorieSelection == "mqtt" ? "selected" : "") + ">MQTT</option>" + 
                            "<option value='web' " + (self.categorieSelection == "web" ? "selected" : "") + ">Serveur Web</option>" + 
                            "<option value='rangeExtender' " + (self.categorieSelection == "rangeExtender" ? "selected" : "") + ">Range Extender</option>" + 
                            "<option value='serveurFTP' " + (self.categorieSelection == "serveurFTP" ? "selected" : "") + ">Serveur FTP</option>" + 
                            "<option value='udp' " + (self.categorieSelection == "udp" ? "selected" : "") + ">Connexion UDP</option>" + 
                        "</select>" + 
                    "</div>"
            tempFile = string.replace(tempFile, "##SELECT_OPTION_CATEGORIES##", buffer)
            webserver.content_send(tempFile)

		# Début du formulaire
            gestionFileFolder.readFileByLineAndContentSend("/sd/html/pageParamServeur.html")

        # Envoi les scripts javascript
        #     gestionFileFolder.readFileByLineAndContentSend("/sd/js/main.js")
        #     gestionFileFolder.readFileByLineAndContentSend("/sd/js/jsParamServeur.js")
		elif self.formSelection == "diverses"
            # Envoi le formulaire de selection de categorie dans le module
            buffer = "<div style='display:block;'>" + 
                        "<label>Catégorie :</label>" + 
                        "<select id='categorie' placeholder='Sélectionnez la catégorie'>" + 
                            "<option value='generale' " + (self.categorieSelection == "generale" ? "selected" : "") + ">Général</option>" + 
                            "<option value='logs' " + (self.categorieSelection == "logs" ? "selected" : "") + ">Enregistrements Logs</option>" + 
                            "<option value='localisation' " + (self.categorieSelection == "localisation" ? "selected" : "") + ">Localisation</option>" + 
                            "<option value='fuseauHoraire' " + (self.categorieSelection == "fuseauHoraire" ? "selected" : "") + ">Fuseau Horaire</option>" + 
                        "</select>" + 
                    "</div>"
            tempFile = string.replace(tempFile, "##SELECT_OPTION_CATEGORIES##", buffer)
            webserver.content_send(tempFile)

		# Début du formulaire
            gestionFileFolder.readFileByLineAndContentSend("/sd/html/pageParamDiverses.html")

        # Envoi les scripts javascript
        #     gestionFileFolder.readFileByLineAndContentSend("/sd/js/main.js")
        #     gestionFileFolder.readFileByLineAndContentSend("/sd/js/jsParamDiverses.js")
        else
            buffer = "<div style='display:block;'>" + 
                        "<label>Catégorie :</label>" + 
                        "<select id='categorie' placeholder='Sélectionnez la catégorie'>" + 
                            "<option value='generale' " + (self.categorieSelection == "generale" ? "selected" : "") + ">Général</option>"
            if (persist._p["modules"][self.formSelection].find("logs", false))
                buffer += "<option value='logs' " + (self.categorieSelection == "logs" ? "selected" : "") + ">Enregistrements Logs</option>"
            end
            if (persist._p["modules"].find(self.formSelection, false))
                if (persist._p["modules"][self.formSelection]["environnement"].find("boutons", false))
                    buffer += "<option value='boutons' " + (self.categorieSelection == "boutons" ? "selected" : "") + ">Boutons</option>"
                end
                if (persist._p["modules"][self.formSelection]["environnement"].find("capteurs", false))
                    buffer += "<option value='capteurs' " + (self.categorieSelection == "capteurs" ? "selected" : "") + ">Capteurs</option>"
                end
                if (persist._p["modules"][self.formSelection]["environnement"].find("thermometres", false))
                    buffer += "<option value='thermometres' " + (self.categorieSelection == "thermometres" ? "selected" : "") + ">Capteurs de température</option>"
                end
                if (persist._p["modules"][self.formSelection]["environnement"].find("debitmetres", false))
                    buffer += "<option value='debitmetres' " + (self.categorieSelection == "debitmetres" ? "selected" : "") + ">Débitmètres</option>"
                end
                if (persist._p["modules"][self.formSelection]["environnement"].find("analogiques", false))
                    buffer += "<option value='debitmetanalogiquesres' " + (self.categorieSelection == "analogiques" ? "selected" : "") + ">Entrées analogiques</option>"
                end
                if (persist._p["modules"][self.formSelection]["environnement"].find("interrupteurs", false))
                    buffer += "<option value='interrupteurs' " + (self.categorieSelection == "interrupteurs" ? "selected" : "") + ">Interrupteurs</option>"
                end
                if (persist._p["modules"][self.formSelection]["environnement"].find("leds", false))
                    buffer += "<option value='leds' " + (self.categorieSelection == "leds" ? "selected" : "") + ">Leds</option>"
                end
                if (persist._p["modules"][self.formSelection]["environnement"].find("relais", false))
                    buffer += "<option value='relais' " + (self.categorieSelection == "relais" ? "selected" : "") + ">Relais</option>"
                end

            end
        #                     "<option value='pinsSDs'>Connexion Carte SD</option>" + 
        #                     "<option value='pinsEcrans'>Connexion Ecran</option>" + 
        #                     "<option value='' selected></option>" + 
            buffer += "</select>" + 
                    "</div>"

            tempFile = string.replace(tempFile, "##SELECT_OPTION_CATEGORIES##", buffer)
            webserver.content_send(tempFile)

        #     # Début du formulaire
            # gestionFileFolder.readFileByLineAndContentSend("/sd/html/pageParam.html")
            webserver.content_send("<div style='display:none;' id='componentes'>")
                gestionFileFolder.readFileByLineAndContentSend("/json/componentes.json")
            webserver.content_send("</div>")

        #     # Envoi les scripts javascript
        #     gestionFileFolder.readFileByLineAndContentSend("/sd/js/main.js")
        #     gestionFileFolder.readFileByLineAndContentSend("/sd/js/jsParam.js")
		end

		#- end of web page -#
		webserver.content_stop()	
    end

	#- Création de boutons dans le menu principal -#
    # Affiche les paramétres des leds WS2812 virtuelles
    # Affichage des réglages de SCHEME sur webUI
	def web_add_main_button()
        import webserver
        import webFonctions
		import gestionFileFolder

        # Affiche les paramétres des leds WS2812 virtuelles
        if (controleGeneral.nbIOActivesJSON["WS2812"]["actives"].find("nb", 0) > controleGeneral.nbIOActivesJSON["WS2812"]["reels"].find("nb", 0))
            webFonctions.log("WEBSERVER: Affichage des paramètres des leds virtuelles sur webUI !", LOG_LEVEL_DEBUG)
            gestionFileFolder.readFileByLineAndContentSend("/sd/html/ledVirtuel.html")
            # Curseurs a la couleur memorisee du ruban, puis recales a chaque /?m=1 (web_sensor)
            import ledsPanelFonctions
            ledsPanelFonctions.scriptCurseursVirtuels()

            # Menu "Animations LEDs" des rubans des esclaves (2026-10-11) : meme formulaire que sur
            # l'esclave ; 'scheme N' est la commande SCHEME du maitre (modBus_TasmotaSlaveModBus),
            # qui l'envoie a l'esclave par ModBus et renvoie l'animation memorisee sans parametre.
            # main.js fournit httpRequest au formulaire (absent de la page du maitre).
            gestionFileFolder.readFileByLineAndContentSend("/sd/js/main.js")
            gestionFileFolder.readFileByLineAndContentSend("/sd/html/formSelectSchemeWS2812.html")
            var reponseScheme = tasmota.cmd("Scheme", boolMute)
            var animation = (isinstance(reponseScheme, map) ? int(reponseScheme.find("Scheme", 0)) : 0)
            webserver.content_send("<script type='application/javascript'>" +
                                       "document.getElementById('scheme').value = '" + str(animation) + "';"
                                   "</script>")

            # Maitre RangeExtender : une section "Leds mirroring" par esclave a ruban, joint par son routagePort (2026-10-11)
            if (serveur.find("rangeExtender", {}).find("activation", "OFF") == "ON" && serveur["rangeExtender"].find("id", 99) == 0)
                import rangeExtenderFonctions
                rangeExtenderFonctions.afficheMiroirLedsEsclaves()
            end
        end

		tasmota.yield()

		# Détermine si des leds WS2812 sont activées
        webFonctions.log("WEBSERVER: Affichage des réglages de SCHEME sur webUI !", LOG_LEVEL_DEBUG)
		if (controleGeneral.nbIOActivesJSON["WS2812"]["reels"].find("nb", 0) > 0)
            gestionFileFolder.readFileByLineAndContentSend("/sd/js/main.js")
            gestionFileFolder.readFileByLineAndContentSend("/sd/html/formSelectSchemeWS2812.html")

            var javascript = 	"<script type='application/javascript'>" + 
                                    "document.getElementById('scheme').value = '" + str(int(tasmota.cmd("Scheme", boolMute)["Scheme"])) + "';"
                                "</script>"
            webserver.content_send(javascript)

            # Miroir du ruban de la carte, a la place du leds_panel amont (2026-10-11)
            import ledsPanelFonctions
            ledsPanelFonctions.afficheSectionLocale()
        end

        self.boutonGrafana()
    end

    # Bouton « Historique (Grafana) » de l'accueil, commun a toutes les cartes (2026-10-18, plan
    # graphiques-web A7) : cle facultative diverses.historique.grafana (URL, %topic% = topic de la carte).
    # Affiche SEULEMENT si l'historique local est inactif : sur les S3/P4 a historique, le bouton
    # « Graphiques » (historiqueFonctions) mene a /graphiques, qui porte deja ce lien.
    # Remplacement de %topic% DUPLIQUE de graphiquesFonctions.urlGrafana, a ne pas factoriser : ce module-ci
    # est solidifie et sert aussi les ESP32 classiques, graphiquesFonctions n'est que sur le LittleFS des S3/P4.
    def boutonGrafana()
        var historique = (isinstance(diverses, map) ? diverses.find("historique") : nil)
        if (!isinstance(historique, map))    return    end
        var url = historique.find("grafana", "")
        if (url == "" || url == nil || historique.find("activation", "OFF") == "ON")    return    end

        import webserver
        import string
        import json
        url = str(url)
        if (string.find(url, "%topic%") > -1)
            var reponse = tasmota.cmd("Topic", true)
            url = string.replace(url, "%topic%", (isinstance(reponse, map) ? str(reponse.find("Topic", "")) : ""))
        end
        # L'URL est posee dans un attribut onclick='...' : guillemet simple et chevron neutralises
        url = string.replace(string.replace(url, "'", "%27"), "<", "%3C")
        webserver.content_send("<p></p><button onclick='window.open(" + json.dump(url) + ",\"_blank\",\"noopener\")'>Historique (Grafana)</button>")
    end

	#- Création de boutons dans le menu 'Tools' -#
    # Bouton de gestion des paramétrage de modules
    def web_add_management_button()
        import webserver
        import webFonctions

        # Affiche le bouton de réglage des paramètres Tasmota enregistrés en json
        webFonctions.log("WEBSERVER: Affichage du bouton !", LOG_LEVEL_DEBUG)
		webserver.content_send("<p></p><button class='button bgrn' onclick='window.location.href=\"/modules?module=serveur&categorie=generale\"'>Réglages des modules</button>")
    end	

	# Charge les appels aux fonctions selon l'url
	def web_add_handler()
        import webserver

        tasmota.yield()

        webserver.on("/modules", / -> self.affichePageParametres(), webserver.HTTP_GET)	
		webserver.on("/json", / -> self.envoiJson(), webserver.HTTP_ANY)	

        # /leds et /leds_data : miroir du ruban WS2812, si la carte en porte un (2026-10-11)
        import ledsPanelFonctions
        ledsPanelFonctions.ajouteRoutes()
	end
end

# Publie la classe dans le module (solidification + import).
controleWeb.CONTROLE_WEB = CONTROLE_WEB

# init() : instancie le Driver d'affichage des pages web, l'enregistre, ajoute ses
# handlers HTTP et publie l'instance dans global.controleWeb. Remplace le code de
# niveau fichier.
# APPELEE AUTOMATIQUEMENT par 'import controleWeb' (be_module.c:285-296, module_init) :
# Berry passe le module en parametre 'm' et renvoie le resultat a la place du module.
# Ne PAS la rappeler depuis autoexec, ni lire le module par son nom global.
def controleWeb_init(m)
    var inst = m.CONTROLE_WEB()
    global.controleWeb = inst
    tasmota.add_driver(inst)
    inst.web_add_handler()
    return inst
end
controleWeb.init = controleWeb_init

# Rend le module a son import (audit S6/P3.3, 2026-10-25) : sans ce return, un controleXxx charge
# depuis le LittleFS (non solidifie) vaudrait nil et son driver ne demarrerait pas, sans erreur (piege 13).
return controleWeb
