# Retour de l'acquisition sur le point d'acces du 7B (plan tasks/plans/debits-pac-deux-cartes.md, A5b), fait par l'acquisition.
# La Waveshare voit MAISON a -49 dBm et ECRAN-DEBITS-PAC-GATEWAY a -54 dBm (balayage du 2026-11-30) : SetOption56 (« le plus
# fort », serveur.wifi.selectSignalFort) la mettait sur MAISON a chaque demarrage. Il est OFF au persist : elle reprend le
# dernier reseau vise et, en WifiConfig 5 (Wait, hors persist), l'attend sans fin sans jamais basculer seule. Un tour par
# minute (chaine de set_timer : tourne sans heure NTP, hors des callbacks frequents) :
#  - sur MAISON (AP2) avec Wi-Fi, toutes les RAPPEL_TOURS minutes : le 7B (serveur.rangeExtender.ipMaitre) a-t-il son point
#    d'acces actif (RgxState ON) ? oui : Ap 1 ;
#  - sans Wi-Fi depuis REPLI_TOURS minutes d'affilee : l'autre reseau (MAISON reste le secours du 7B coupe, et inversement).
# Chaque bascule REDEMARRE la carte (CmndAp) : compteurs repris a zero. Apres une bascule, la redirection <7B>:8080 garde l'IP
# d'avant : ouvrir une fois http://<7B>/discovery (il la repose) ; l'acquisition ne peut pas la lui demander, derriere son
# point d'acces un webclient vers le 7B echoue (-2, mesure du 2026-11-30 : son propre AP est aussi en 192.168.4.1, voir
# udpFonctions_envoiUDP). Compile en .bec par demarrage.compile ; logs : cible debits.
var debitsWifi = module("debitsWifi")

debitsWifi.PAS_MS = 60000         # un tour par minute
debitsWifi.RAPPEL_TOURS = 10      # sur MAISON : le 7B interroge toutes les 10 min (appel HTTP bloquant, 3,5 s au plus)
debitsWifi.REPLI_TOURS = 10       # sans Wi-Fi depuis 10 min : l'autre reseau (un redemarrage du 7B coupe son AP moins d'une minute)
debitsWifi.tours = 0              # tours avec Wi-Fi depuis la derniere question au 7B
debitsWifi.sansWifi = 0           # tours sans Wi-Fi d'affilee

# Arme la chaine des tours (appele par controleDebits.init)
def debitsWifi_demarre()
    import debitsWifi
    tasmota.remove_timer("debitsWifi")
    tasmota.set_timer(debitsWifi.PAS_MS, debitsWifi.tour, "debitsWifi")
end
debitsWifi.demarre = debitsWifi_demarre

# Un tour, rearme d'abord : une exception ne coupe pas la chaine
def debitsWifi_tour()
    import debitsWifi
    import debitsFonctions
    tasmota.set_timer(debitsWifi.PAS_MS, debitsWifi.tour, "debitsWifi")
    try
        debitsWifi.verifie()
    except .. as e, m
        debitsFonctions.log("DEBITS_WIFI_ERREUR: tour impossible : " + str(e) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
    end
end
debitsWifi.tour = debitsWifi_tour

# Reseau vise (1 ou 2) lu par `Ap` SANS argument (lecture seule : `Ap 0` basculerait et redemarrerait), nil si illisible
def debitsWifi_ap()
    var r = tasmota.cmd("Ap", boolMute)
    var a = classname(r) == "map" ? r.find("Ap") : nil
    if (classname(a) != "map")    return nil    end
    for k: a.keys()    return int(k)    end
    return nil
end
debitsWifi.ap = debitsWifi_ap

# Le 7B a-t-il son point d'acces actif ? GET http://<ipMaitre>/cm?cmnd=RgxState depuis MAISON, identifiants admin +
# serveur.web.mdp quand le persist en a un (plan acces-web-cartes) ; tout echec = false, une ligne d'erreur
def debitsWifi_ecranPret()
    import string
    import debitsFonctions
    var ip = serveur.find("rangeExtender", {}).find("ipMaitre", "")
    if (ip == "")    return false    end
    var w = webclient()
    var pret = false
    try
        w.set_timeouts(2000, 1500)         # reponse, connexion : 3,5 s au plus, sous les 4 s de USE_BERRY_TIMEOUT...
        w.begin("http://" + ip + "/cm?cmnd=RgxState")
        # Ecran 7B protege (P1-30) : meme mot de passe web ; marqueur non substitue = pas d'identifiants
        var mdp = serveur.find("web")
        mdp = (isinstance(mdp, map) ? mdp.find("mdp") : nil)
        if (type(mdp) == "string" && mdp != "" && string.find(mdp, "@secret") != 0)    w.set_auth("admin", mdp)    end
        tasmota.yield()                    # ... compte pour tout le tick (run_timers dans every_50ms) : yield le rearme
        var code = w.GET()
        pret = code == 200 && string.find(w.get_string(), '"RgxState":"ON"') >= 0
        if !pret    debitsFonctions.log("DEBITS_WIFI_ERREUR: le 7B (" + ip + ") repond " + str(code) + " sans point d'acces actif : l'acquisition reste sur MAISON !", LOG_LEVEL_ERREUR)    end
    except .. as e, m
        debitsFonctions.log("DEBITS_WIFI_ERREUR: 7B (" + ip + ") injoignable : " + str(e) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
    end
    try    w.close()    except .. end
    return pret
end
debitsWifi.ecranPret = debitsWifi_ecranPret

# Un tour : "rappel" (Ap 1, derriere le 7B), "repli" (l'autre reseau) ou nil
def debitsWifi_verifie()
    import debitsWifi
    import debitsFonctions
    if !tasmota.wifi().find("up", false)
        debitsWifi.sansWifi += 1
        if (debitsWifi.sansWifi < debitsWifi.REPLI_TOURS)    return nil    end
        debitsWifi.sansWifi = 0
        var a = debitsWifi.ap()
        if (a == nil)    return nil    end
        debitsFonctions.log("DEBITS_WIFI_ERREUR: Wi-Fi absent depuis " + str(debitsWifi.REPLI_TOURS) + " min sur l'AP" + str(a) + " : bascule sur l'AP" + str(3 - a) + " (redemarrage) !", LOG_LEVEL_ERREUR)
        tasmota.cmd("Ap " + str(3 - a), boolMute)
        return "repli"
    end
    debitsWifi.sansWifi = 0
    debitsWifi.tours += 1
    if (debitsWifi.tours < debitsWifi.RAPPEL_TOURS)    return nil    end
    debitsWifi.tours = 0
    if (debitsWifi.ap() != 2 || !debitsWifi.ecranPret())    return nil    end
    debitsFonctions.log("DEBITS_WIFI: point d'acces du 7B actif : retour de l'acquisition derriere lui (Ap 1, redemarrage) !", LOG_LEVEL_INFO)
    tasmota.cmd("Ap 1", boolMute)
    return "rappel"
end
debitsWifi.verifie = debitsWifi_verifie

# Retourne le module lors de l'importation
return debitsWifi
