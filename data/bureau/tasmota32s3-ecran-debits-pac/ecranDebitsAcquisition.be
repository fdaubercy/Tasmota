# Le 7B et l'acquisition (plan tasks/plans/debits-pac-deux-cartes.md, A2b, A6b et A6i) : relais HTTP des commandes vers
# l'acquisition (simulation, mesure rapide, duree de releve), et duree de releve des debits. L'acquisition est derriere le NAPT du 7B : le PC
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
ecranDebitsAcquisition.demandeEq = nil        # [mesure rapide demandee (bool), tasmota.millis()] en attente du bit 14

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

# Age de la MESURE de l'acquisition (A6j) : le numero de mesure (bits 22 a 27 du mot d'etats) change a chaque mesure ; l'heure
# de reception (constateA de l'entree 7) du releve qui l'a fait changer est l'heure de la mesure. Appele chaque seconde par
# ecranDebitsFonctions.modele : le changement est vu au plus 1 s apres sa reception. Repli sur ecranDebitsFonctions.age (dernier
# releve) tant qu'aucun changement n'a ete vu (demarrage, acquisition d'avant qui laisse ces bits a 0) ou si l'heure notee est
# dans le futur ou vieille de plus d'un jour (heure NTP arrivee entre-temps). La fraicheur (pastille, « inconnu ») reste jugee sur le releve.
ecranDebitsAcquisition.numeroVu = nil      # dernier numero de mesure lu
ecranDebitsAcquisition.mesureA = nil       # heure (s) de la mesure portant ce numero, nil si inconnue
def ecranDebitsAcquisition_ageMesure(now)
    import ecranDebitsAcquisition
    import ecranDebitsFonctions
    import modbusFonctions
    var e = ecranDebitsFonctions.entree(ecranDebitsFonctions.NB_VOIES + 1)
    var v = e == nil ? nil : e.find("value")
    var c = e == nil ? nil : e.find("constateA")
    if (type(v) == "int" && v >= 0 && v != modbusFonctions.SENTINELLE_UINT32 && type(c) == "int")
        var n = (v >> 22) & 0x3F
        if (ecranDebitsAcquisition.numeroVu != nil && n != ecranDebitsAcquisition.numeroVu)    ecranDebitsAcquisition.mesureA = c    end
        ecranDebitsAcquisition.numeroVu = n
    end
    var t = ecranDebitsAcquisition.mesureA
    return (t == nil || t > now || now - t > 86400) ? ecranDebitsFonctions.age(now) : now - t
end
ecranDebitsAcquisition.ageMesure = ecranDebitsAcquisition_ageMesure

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
    var ok = false
    try
        w.set_timeouts(2000, 1500)         # reponse, connexion : sous USE_BERRY_TIMEOUT (4 s par appel Berry)
        w.begin(url)
        var code = w.GET()
        ok = code == 200
        if (ok)
            ecranDebitsFonctions.log("RELAIS_ACQUISITION: « " + commande + " » envoye a l'acquisition (" + ip + ") !", LOG_LEVEL_INFO)
        else
            ecranDebitsFonctions.log("RELAIS_ACQUISITION_ERREUR: l'acquisition (" + ip + ") repond " + str(code) + " a « " + commande + " » !", LOG_LEVEL_ERREUR)
        end
    except .. as err, m
        ecranDebitsFonctions.log("RELAIS_ACQUISITION_ERREUR: acquisition (" + ip + ") injoignable : " + str(err) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
    end
    try    w.close()    except .. end
    if (!ok && string.find(commande, "equilibrage") == 0)    # ordre de mesure rapide refuse : plus de « demandée »
        import ecranDebitsAcquisition
        ecranDebitsAcquisition.demandeEq = nil
    end
end
ecranDebitsAcquisition.envoie = ecranDebitsAcquisition_envoie

# Mesure rapide de l'acquisition (A6b ; bit 14 du mot d'etats, `ReglageDebits equilibrage on|off` la-bas) : cible `on` ou `off` (casse
# libre), vide = l'inverse de l'etat lu (bit 14 frais, sinon on). Ordre explicite, jamais une « bascule » envoyee a l'acquisition : un
# push perdu ou un double appui n'inverse pas l'ordre. Rend false (erreur journalisee) si la cible est refusee ou l'IP inconnue
def ecranDebitsAcquisition_equilibre(arg)
    import string
    import ecranDebitsFonctions
    import ecranDebitsAcquisition
    var cible = string.tolower(str(arg))
    if (cible == "")    cible = ecranDebitsFonctions.etats(tasmota.rtc()["local"])["equilibrage"] ? "off" : "on"    end
    if (cible != "on" && cible != "off")
        ecranDebitsFonctions.log("EQUILIBRAGE_ERREUR: cible '" + str(arg) + "' refusee : on ou off attendu !", LOG_LEVEL_ERREUR)
        return false
    end
    var ok = ecranDebitsAcquisition.relaie("equilibrage " + cible, 0, "ecranDebitsEquilibrage")
    ecranDebitsAcquisition.demandeEq = ok ? [cible == "on", tasmota.millis()] : nil
    return ok
end
ecranDebitsAcquisition.equilibre = ecranDebitsAcquisition_equilibre

# Libelle du bouton de la mesure rapide (dalle, accueil, memo) pour l'etat `actif` lu (bit 14) : « demandee » tant que l'ordre envoye
# n'est ni confirme par le bit 14 ni abandonne (ATTENTE_MS)
def ecranDebitsAcquisition_boutonEquilibrage(actif)
    import ecranDebitsAcquisition
    var q = ecranDebitsAcquisition.demandeEq
    if (q != nil && (q[0] == actif || tasmota.millis() - q[1] > ecranDebitsAcquisition.ATTENTE_MS))
        ecranDebitsAcquisition.demandeEq = nil
        q = nil
    end
    if (q != nil)    return "Mesure rapide demandée"    end
    return actif ? "Arrêter la mesure rapide" : "Lancer la mesure rapide"
end
ecranDebitsAcquisition.boutonEquilibrage = ecranDebitsAcquisition_boutonEquilibrage

# Ligne de la page d'accueil : meme forme que le bouton de simulation de debitsVue.lignes (copie partagee avec l'acquisition, intouchee),
# bleu quand la mesure rapide est en cours ; requete de rafraichissement `&dbEq=on|off`, lue par controleEcranDebits.web_sensor
def ecranDebitsAcquisition_ligneEquilibrage(actif)
    import string
    import ecranDebitsAcquisition
    return string.format("<tr><td colspan=2 style='padding-top:8px'><button onclick='la(\"&dbEq=%s\");'%s>%s</button></td></tr>",
        actif ? "off" : "on", actif ? " style='background:#3FA7FF;color:#10161E'" : "", ecranDebitsAcquisition.boutonEquilibrage(actif))
end
ecranDebitsAcquisition.ligneEquilibrage = ecranDebitsAcquisition_ligneEquilibrage

# Detail de l'aide « ReglageEcranDebits equilibrage » (appele par ecranDebitsAide.aide)
def ecranDebitsAcquisition_aideEquilibrage()
    return ["Parametre : on, off, ou rien (l'inverse de l'etat lu : bit 14 du mot d'etats de l'acquisition).",
            "Effet : envoie ReglageDebits equilibrage <on|off> a l'acquisition (IP apprise par ModBus) : releve toutes les 2 s, arret seul apres 30 min.",
            "Sauvegarde : aucune. Aussi par le bouton de la page Reglages, celui de la page d'accueil et celui de /equilibrage.", "Exemple : ReglageEcranDebits equilibrage on"]
end
ecranDebitsAcquisition.aideEquilibrage = ecranDebitsAcquisition_aideEquilibrage

# Retourne le module lors de l'importation
return ecranDebitsAcquisition
