# Le 7B et l'acquisition (plan tasks/plans/debits-pac-deux-cartes.md, A2b et A6i) : relais HTTP des commandes vers
# l'acquisition (simulation, duree de releve), et duree de releve des debits. L'acquisition est derriere le NAPT du 7B : le PC
# ni le telephone ne la joignent, le 7B lui envoie `ReglageDebits <commande>` a l'IP que ModBus a apprise.
# Duree de releve (« Relevé des débits » de la dalle et de la page) : l'acquisition est la SEULE source. Elle l'annonce dans
# les bits 16 a 21 du mot d'etats (entree 7, push et releve RS485) ; la dalle et la page la DEMANDENT par le relais ; le reglage
# modules.ecranDebits.fenetre du persist du 7B n'est plus qu'un secours tant que rien n'est annonce (acquisition d'avant).
# Compile en .bec par demarrage.compile([... "ecranDebitsAcquisition"], "modules.ecranDebits"). Logs : cible ecranDebits.
var ecranDebitsAcquisition = module("ecranDebitsAcquisition")

ecranDebitsAcquisition.ID_DEFAUT = 1          # esclave ModBus de l'acquisition si l'entree 1 ne le dit pas
ecranDebitsAcquisition.DELAI_APPUI = 1500     # ms apres le dernier appui - / + avant d'envoyer la duree demandee
ecranDebitsAcquisition.ATTENTE_MS = 30000     # demande non confirmee par le mot d'etats apres ce delai : abandonnee
ecranDebitsAcquisition.demande = nil          # [duree demandee (s), tasmota.millis()] en attente de confirmation

# Duree annoncee par l'acquisition : bits 16 a 21 de la valeur BRUTE de l'entree 7 (sa fraicheur depend de cette duree), nil
# si l'acquisition n'annonce rien (0) ou hors 2 a 60 s
def ecranDebitsAcquisition_annoncee()
    import ecranDebitsFonctions
    import modbusFonctions
    var e = ecranDebitsFonctions.entree(ecranDebitsFonctions.NB_VOIES + 1)
    var v = e == nil ? nil : e.find("value")
    if (type(v) != "int" || v < 0 || v == modbusFonctions.SENTINELLE_UINT32)    return nil    end
    var f = (v >> 16) & 0x3F
    return (f >= 2 && f <= 60) ? f : nil
end
ecranDebitsAcquisition.annoncee = ecranDebitsAcquisition_annoncee

# Duree de releve de l'acquisition en s : annoncee, sinon le reglage de secours du persist du 7B
def ecranDebitsAcquisition_fenetre()
    import ecranDebitsAcquisition
    import ecranDebitsFonctions
    var a = ecranDebitsAcquisition.annoncee()
    return a != nil ? a : ecranDebitsFonctions.reglage("fenetre")
end
ecranDebitsAcquisition.fenetre = ecranDebitsAcquisition_fenetre

# Duree a afficher : la demande en cours, close quand l'acquisition l'annonce ou apres ATTENTE_MS ; sinon la duree de releve
def ecranDebitsAcquisition_affichee()
    import ecranDebitsAcquisition
    var d = ecranDebitsAcquisition.demande
    if (d != nil && (d[0] == ecranDebitsAcquisition.annoncee() || tasmota.millis() - d[1] > ecranDebitsAcquisition.ATTENTE_MS))
        ecranDebitsAcquisition.demande = nil
        d = nil
    end
    return d != nil ? d[0] : ecranDebitsAcquisition.fenetre()
end
ecranDebitsAcquisition.affichee = ecranDebitsAcquisition_affichee

# Demande la duree `s` (entier deja borne par ecranDebitsFonctions.fixe) a l'acquisition, envoyee `delai` ms plus tard (un appui
# de plus repousse l'envoi) ; IP inconnue : demande abandonnee, la dalle reste sur la duree annoncee
def ecranDebitsAcquisition_demandeFenetre(s, delai)
    import ecranDebitsAcquisition
    ecranDebitsAcquisition.demande = [s, tasmota.millis()]
    if (ecranDebitsAcquisition.relaie("fenetre " + str(s), delai, "ecranDebitsFenetre"))    return true    end
    ecranDebitsAcquisition.demande = nil
    return false
end
ecranDebitsAcquisition.demandeFenetre = ecranDebitsAcquisition_demandeFenetre

# Programme l'envoi de `ReglageDebits <commande>` a l'acquisition dans `delai` ms, un seul en attente par identifiant `id`
# (jamais dans le toucher LVGL ni dans la page) ; false si son IP est inconnue
def ecranDebitsAcquisition_relaie(commande, delai, id)
    import modbusFonctions
    import ecranDebitsFonctions
    import ecranDebitsAcquisition
    var e = ecranDebitsFonctions.entree(1)
    var esclave = e != nil ? e.find("idModBus", ecranDebitsAcquisition.ID_DEFAUT) : ecranDebitsAcquisition.ID_DEFAUT
    var ip = modbusFonctions.ipDe(esclave)
    if (ip == nil)
        ecranDebitsFonctions.log("RELAIS_ACQUISITION_ERREUR: IP de l'acquisition (esclave " + str(esclave) + ") inconnue, jamais entendue par ModBus !", LOG_LEVEL_ERREUR)
        return false
    end
    tasmota.remove_timer(id)
    tasmota.set_timer(delai, def () ecranDebitsAcquisition.envoie(ip[0], commande) end, id)
    return true
end
ecranDebitsAcquisition.relaie = ecranDebitsAcquisition_relaie

# Envoie la commande a l'acquisition ; reponse 200 : une ligne info, sinon une erreur (acquisition muette, mot de passe web...)
# shortcut: sans identifiants, l'acquisition n'a pas de mot de passe web (essais du 2026-11-29 et 30) ; sinon 401 journalise
def ecranDebitsAcquisition_envoie(ip, commande)
    import string
    import ecranDebitsFonctions
    var url = "http://" + ip + "/cm?cmnd=ReglageDebits%20" + string.replace(commande, " ", "%20")
    var w = webclient()
    try
        w.set_timeouts(2000, 1500)         # reponse, connexion : sous USE_BERRY_TIMEOUT (4 s par appel Berry)
        w.begin(url)
        var code = w.GET()
        if (code == 200)
            ecranDebitsFonctions.log("RELAIS_ACQUISITION: « " + commande + " » envoye a l'acquisition (" + ip + ") !", LOG_LEVEL_INFO)
        else
            ecranDebitsFonctions.log("RELAIS_ACQUISITION_ERREUR: l'acquisition (" + ip + ") repond " + str(code) + " a « " + commande + " » !", LOG_LEVEL_ERREUR)
        end
    except .. as err, m
        ecranDebitsFonctions.log("RELAIS_ACQUISITION_ERREUR: acquisition (" + ip + ") injoignable : " + str(err) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
    end
    try    w.close()    except .. end
end
ecranDebitsAcquisition.envoie = ecranDebitsAcquisition_envoie

# Retourne le module lors de l'importation
return ecranDebitsAcquisition
