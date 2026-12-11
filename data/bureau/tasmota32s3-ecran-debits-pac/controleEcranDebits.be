# Driver du module metier ecranDebits : ecran tactile des 6 debits de la nourrice de chauffage ; la logique des debits est dans
# ecranDebitsFonctions.be, le generique d'ecran (veille, luminosite, choix de l'interface) dans ecranFonctions.be, le dessin dans
# l'INTERFACE presente sur le FS (choisie a la compilation, option custom_interface_ecran du cenv) : ecranHaspmota (+ pages.jsonl)
# ou ecranLvgl. Les deux presentes : HASPmota (ligne info) ; aucune : erreur, carte vivante sans ecran.
# Charge depuis le LittleFS par demarrage.chargeFichier("controleEcranDebits", "modules.ecranDebits"), seulement
# si modules.ecranDebits.activation vaut "ON" ; ecranFonctions, ecranDebitsFonctions et l'interface sont compiles avant (autoexec).
# Les valeurs viennent de la carte d'acquisition par modBus_TasmotaSlaveModBus (releve groupe ModBus, push UDP).
# Logs : charte du CLAUDE.md (logFonctions.log, sans cible : seuil `general`).

class CONTROLE_EcranDebits : Driver
    var echecs    # dernier message d'erreur par callback : une ligne par CHANGEMENT de message, pas une par tic

    # Journalise l'echec `e` `m` du callback `cle` seulement s'il differe du dernier (callbacks frequents : pas de spam)
    def echec(cle, texte, e, m)
        import ecranDebitsFonctions
        var msg = str(e) + " " + str(m)
        if (self.echecs.find(cle) == msg)    return    end
        self.echecs[cle] = msg
        ecranDebitsFonctions.log("CONTROLE_ECRAN_DEBITS_ERREUR: " + texte + " : " + msg + " !", LOG_LEVEL_ERREUR)
    end

    # Callback `cle` revenu a la normale apres une erreur : une ligne debug, puis silence
    def retabli(cle, texte)
        import ecranDebitsFonctions
        if (!self.echecs.contains(cle))    return    end
        self.echecs.remove(cle)
        ecranDebitsFonctions.log("CONTROLE_ECRAN_DEBITS: " + texte + " retabli !", LOG_LEVEL_DEBUG)
    end

    def init()
        self.echecs = {}
        import ecranFonctions
        import ecranDebitsFonctions
        ecranFonctions.bloc = "ecranDebits"    # reglages de l'ecran : modules.ecranDebits du persist
        tasmota.add_cmd("ReglageEcranDebits", ecranDebitsFonctions.reglageEcranDebits)
        # SENSOR : entrees de l'acquisition omises pendant sa simulation (bit 13), que l'historique du Pi rangerait
        # (crochet de modBus_TasmotaSlaveModBus.json_append) ; shortcut: tout esclave vise, le 7B n'en a qu'un (l'acquisition)
        import global
        global.modbusEsclaveFictif = def (nom)
            import ecranDebitsFonctions
            return ecranDebitsFonctions.etats(tasmota.rtc()["local"])["simulation"]
        end
        try
            ecranDebitsFonctions.demarreEcran(ecranFonctions.charge(["ecranHaspmota", "ecranLvgl"]))
        except .. as e, m
            ecranDebitsFonctions.log("CONTROLE_ECRAN_DEBITS_ERREUR: interface non chargee : " + str(e) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
        end
        try                                  # pression du circuit (A9e) : cave/pression du Pi de la cave, ecranFonctions.bloc pose
            import pressionCircuit
            pressionCircuit.abonne()
        except .. as e, m
            ecranDebitsFonctions.log("CONTROLE_ECRAN_DEBITS_ERREUR: pression du circuit non abonnee : " + str(e) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
        end
        ecranDebitsFonctions.log("CONTROLE_ECRAN_DEBITS: module ecranDebits charge, fenetre attendue " + str(ecranDebitsFonctions.reglage("fenetre")) + " s !", LOG_LEVEL_INFO)
    end

    # Veille et luminosite (callback frequent : jamais de log info ici) ; I2C ecrit aux seuls changements d'etat
    def every_250ms()
        import ecranFonctions
        try
            ecranFonctions.suitVeille()
            self.retabli("veille", "suivi de la veille")
        except .. as e, m
            self.echec("veille", "veille non suivie", e, m)
        end
    end

    # Rafraichit l'ecran chaque seconde (callback frequent : jamais de log info ici) ; l'interface n'ecrit que ce qui a change
    def every_second()
        import ecranDebitsFonctions
        try
            ecranDebitsFonctions.ecran()
            self.retabli("ecran", "rafraichissement de l'ecran")
        except .. as e, m
            self.echec("ecran", "ecran non rafraichi", e, m)
        end
        try                                  # memo d'equilibrage (A9) : rien sans nouveau releve
            import memoRegles
            memoRegles.suit(tasmota.rtc()["local"])
            self.retabli("memo", "suivi du memo d'equilibrage")
        except .. as e, m
            self.echec("memo", "memo d'equilibrage non suivi", e, m)
        end
    end

    # Page /equilibrage : memo d'equilibrage (A9b, memoPage.be importe a la premiere requete)
    def web_add_handler()
        import webserver
        webserver.on("/equilibrage", / -> self.memo("GET"), webserver.HTTP_GET)
        webserver.on("/equilibrage", / -> self.memo("POST"), webserver.HTTP_POST)
    end

    def memo(methode)
        import memoPage
        memoPage.route(methode)
    end

    def web_add_main_button()
        import webserver
        webserver.content_send("<p></p><form action='/equilibrage' method='get'><button>Équilibrage</button></form>")
    end

    # Referer de la requete en cours sur le meme hote qu'elle (casse libre) : la page qui l'envoie est servie par la carte
    def memeSite()
        import string
        import webserver
        var r = webserver.header("Referer")
        var h = webserver.header("Host")
        if (r == nil || h == nil)    return false    end
        r = string.tolower(r)
        h = string.tolower(h)
        return string.find(r, "http://" + h + "/") == 0 || string.find(r, "https://" + h + "/") == 0
    end

    # Page d'accueil : vue A des debits (callback de chaque rafraichissement de la page : jamais de log info ici)
    def web_sensor()
        import string
        import ecranDebitsFonctions
        import webserver
        try
            # Commandes dbSimu, dbEq, dbReg (GET) : seulement depuis une page de la carte (Referer sur le meme hote que la requete),
            # sinon un lien d'un autre site ouvert dans le navigateur les declencherait
            var ok = !(webserver.has_arg("dbSimu") || webserver.has_arg("dbEq") || webserver.has_arg("dbReg")) || self.memeSite()
            if (!ok)    ecranDebitsFonctions.log("ECRAN_DEBITS_WEB: commande de la page d'accueil ignoree : Referer d'un autre site ou absent !", LOG_LEVEL_DEBUG)    end
            # Bouton de la vue A (simulation, plan A2b) : cible portee par la requete de rafraichissement, relayee a l'acquisition
            var s = webserver.has_arg("dbSimu") ? webserver.arg("dbSimu") : nil
            if (ok && (s == "rampe" || s == "off"))
                import ecranDebitsSimulation
                ecranDebitsSimulation.commande(s)
            end
            # Bouton de la mesure rapide (A6b) : dbEq=on|off, valeurs exactes seulement (vide ou autre : ignore), relaye a l'acquisition
            var q = webserver.has_arg("dbEq") ? webserver.arg("dbEq") : nil
            if (ok && (q == "on" || q == "off"))
                import ecranDebitsAcquisition
                ecranDebitsAcquisition.equilibre(q)
            end
            # Boutons - / + des reglages (A6i) : dbReg=<cle>:<valeur>, la cible portee par le bouton ; le reste est ignore
            var r = webserver.has_arg("dbReg") ? string.split(webserver.arg("dbReg"), ":") : []
            if (ok && size(r) == 2 && (r[0] == "fenetre" || r[0] == "courbe" || r[0] == "veille" || r[0] == "luminosite"))
                ecranDebitsFonctions.fixe(r[0], ecranDebitsFonctions.entier(r[1]), true)
            end
            for l:ecranDebitsFonctions.lignesWeb(tasmota.rtc()["local"])    tasmota.web_send(l)    end
            self.retabli("web", "page d'accueil")
        except .. as e, m
            self.echec("web", "page d'accueil sans debits", e, m)
        end
    end
end

# Active le driver du module
var controleEcranDebits = CONTROLE_EcranDebits()   # var : tasmota.compile compile en mode local + strict
tasmota.add_driver(controleEcranDebits)

# Valeur du fichier charge (controle P3.3 de banc_demarrage : un controleXxx.be finit par son return)
return controleEcranDebits
