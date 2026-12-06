# Mesure rapide pendant l'equilibrage des nourrices (plan tasks/plans/debits-pac-deux-cartes.md A6b) : `ReglageDebits
# equilibrage on` mesure toutes les `fenetreEquilibrage` s (defaut 2) au lieu de `fenetre`, puis revient seule a la fenetre
# normale apres `dureeEquilibrage` min (defaut 30) ; `off` l'arrete a la main. Le mode n'est jamais ecrit au persist (un
# redemarrage repart en fenetre normale) ; les deux reglages, si. debitsFonctions.fenetre rend la fenetre rapide pendant le
# mode : mesure (controleDebits.every_second), fraicheur ModBus et duree annoncee au 7B (bits 16 a 21) la suivent ; le bit 14
# du mot d'etats le signale au 7B. Fenetre courte = moins precise a petit debit sur les voies 3-6 (±2,3 % a 2 L/min en 2 s).
# Compile en .bec par demarrage.compile([... "debitsEquilibrage"], "modules.debits"), importe par debitsFonctions.
# Logs : charte du CLAUDE.md, cible `debits`.
var debitsEquilibrage = module("debitsEquilibrage")

debitsEquilibrage.BIT = 16384                # bit 14 du mot d'etats (1 << 14), lu par le 7B
debitsEquilibrage.FENETRE_DEFAUT = 2         # s
debitsEquilibrage.DUREE_DEFAUT = 30          # min avant l'arret automatique
debitsEquilibrage.MINUTERIE = "debitsEquilibrage"
debitsEquilibrage.fin = nil                  # tasmota.millis() de l'arret automatique ; nil = mode arrete

# Vrai pendant la mesure rapide
def debitsEquilibrage_actif()
    import debitsEquilibrage
    return debitsEquilibrage.fin != nil
end
debitsEquilibrage.actif = debitsEquilibrage_actif

# Entier du persist modules.debits.<cle> entre mini et maxi, sinon le defaut (persist edite a la main)
def debitsEquilibrage_reglage(cle, mini, maxi, defaut)
    var v = modules.contains("debits") ? modules["debits"].find(cle, defaut) : defaut
    return (type(v) == "int" && v >= mini && v <= maxi) ? v : defaut
end
debitsEquilibrage.reglage = debitsEquilibrage_reglage

def debitsEquilibrage_fenetre()
    import debitsEquilibrage
    return debitsEquilibrage.reglage("fenetreEquilibrage", 2, 60, debitsEquilibrage.FENETRE_DEFAUT)
end
debitsEquilibrage.fenetre = debitsEquilibrage_fenetre

def debitsEquilibrage_duree()
    import debitsEquilibrage
    return debitsEquilibrage.reglage("dureeEquilibrage", 1, 240, debitsEquilibrage.DUREE_DEFAUT)
end
debitsEquilibrage.duree = debitsEquilibrage_duree

# Etat pour la reponse de ReglageDebits et les pages : minutes restantes arrondies au-dessus, 0 hors mode
def debitsEquilibrage_etat()
    import debitsEquilibrage
    var f = debitsEquilibrage.fin
    var reste = f == nil ? 0 : (f - tasmota.millis() + 59999) / 60000
    return {"actif": f != nil, "restantes": reste < 0 ? 0 : reste, "fenetre": debitsEquilibrage.fenetre(), "duree": debitsEquilibrage.duree()}
end
debitsEquilibrage.etat = debitsEquilibrage_etat

# Lance (marche true, la duree repart si deja lance) ou arrete le mode ; `raison` complete le log de l'arret. Push tout de suite
# (modbus ON) : le 7B voit le bit 14 et la nouvelle duree sans attendre la fin de la fenetre en cours.
def debitsEquilibrage_change(marche, raison)
    import debitsFonctions
    import debitsEquilibrage
    tasmota.remove_timer(debitsEquilibrage.MINUTERIE)
    if (marche)
        var d = debitsEquilibrage.duree()
        debitsEquilibrage.fin = tasmota.millis() + d * 60000
        tasmota.set_timer(d * 60000, def () debitsEquilibrage.change(false, "au bout de " + str(d) + " min") end, debitsEquilibrage.MINUTERIE)
        debitsFonctions.log("EQUILIBRAGE_DEBITS: mesure rapide lancee, toutes les " + str(debitsEquilibrage.fenetre()) + " s pendant " + str(d) + " min !", LOG_LEVEL_INFO)
    else
        if (debitsEquilibrage.fin == nil)    return    end
        debitsEquilibrage.fin = nil
        debitsFonctions.log("EQUILIBRAGE_DEBITS: mesure rapide arretee " + raison + ", retour a " + str(debitsFonctions.fenetre()) + " s !", LOG_LEVEL_INFO)
    end
    if (modules["debits"].find("modbus", "OFF") == "ON")    debitsFonctions.publieModbus(debitsFonctions.debits)    end
end
debitsEquilibrage.change = debitsEquilibrage_change

# ReglageDebits equilibrage <on|off|fenetre <s>|duree <min>> ; refus journalise, rien de change
def debitsEquilibrage_commande(arg)
    import string
    import persist
    import debitsFonctions
    import debitsEquilibrage
    var p = string.split(string.tolower(str(arg)), " ", 1)
    var n = size(p) > 1 ? debitsFonctions.nombre(p[1]) : nil
    if (p[0] == "on" || p[0] == "1")
        debitsEquilibrage.change(true)
    elif (p[0] == "off" || p[0] == "0")
        debitsEquilibrage.change(false, "a la main")
    elif ((p[0] == "fenetre" && n != nil && n == int(n) && n >= 2 && n <= 60) || (p[0] == "duree" && n != nil && n == int(n) && n >= 1 && n <= 240))
        if (!modules.contains("debits"))    modules["debits"] = {}    end
        modules["debits"][p[0] + "Equilibrage"] = int(n)
        persist.save(true)
        # duree : prise au prochain lancement ; fenetre : tout de suite si le mode tourne (push de la nouvelle duree au 7B)
        if (p[0] == "fenetre" && debitsEquilibrage.actif() && modules["debits"].find("modbus", "OFF") == "ON")    debitsFonctions.publieModbus(debitsFonctions.debits)    end
    else
        debitsFonctions.log("REGLAGE_DEBITS_ERREUR: equilibrage '" + str(arg) + "' refuse : on, off, fenetre <2 a 60 s> ou duree <1 a 240 min> attendu !", LOG_LEVEL_ERREUR)
    end
end
debitsEquilibrage.commande = debitsEquilibrage_commande

# Detail de l'aide « ReglageDebits equilibrage » (appele par debitsFonctions.aideReglageDebits)
def debitsEquilibrage_aide()
    return ["Parametres : on, off, fenetre <s> (2 a 60, defaut 2) ou duree <min> (1 a 240, defaut 30).",
            "Effet : mesure toutes les <fenetre> s au lieu de la fenetre normale, arret seul apres <duree> min ; signale au 7B (bit 14).",
            "Sauvegarde : fenetre et duree au persist (modules debits fenetreEquilibrage, dureeEquilibrage) ; le mode jamais, un redemarrage l'arrete.",
            "Exemple : ReglageDebits equilibrage on"]
end
debitsEquilibrage.aide = debitsEquilibrage_aide

# Retourne le module lors de l'importation
return debitsEquilibrage
