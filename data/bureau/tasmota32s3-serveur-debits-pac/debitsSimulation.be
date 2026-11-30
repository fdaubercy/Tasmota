# Simulation des debits (plan tasks/plans/debits-pac-deux-cartes.md A2b) : essais de la chaine acquisition -> push UDP -> ecran
# sans debitmetre. `ReglageDebits simulation <1-6|tous> <L/min|rampe|arret|muet|absent|off>` remplace, voie par voie, les
# entrees BRUTES de debitsFonctions.mesure (impulsions des compteurs, Rate du FlowRateMeter) par des valeurs fictives : la
# chaine reelle (calcul, muets, ModBus, page) tourne ensuite sans changement. Jamais ecrit au persist : un redemarrage rend
# les vraies mesures. Signale par le bit 13 du mot d'etats ModBus (bandeau du 7B), "Simulation":true dans le JSON (debits a
# null : l'historique de la carte et le Pi n'enregistrent rien de fictif) et un bandeau sur la page d'accueil (debitsVue).
# Compile en .bec par demarrage.compile([... "debitsSimulation"], "modules.debits"), importe par debitsFonctions et
# controleDebits. Logs : charte du CLAUDE.md, cible `debits`.
var debitsSimulation = module("debitsSimulation")

debitsSimulation.BIT = 8192                  # bit 13 du mot d'etats (1 << 13), lu par ecranDebitsFonctions.etats sur le 7B
debitsSimulation.RAMPE_MAX = 12              # dent de scie 0 -> 12 L/min, +1 L/min par fenetre, voies decalees de 2 L/min
debitsSimulation.DEBIT_MAX = 25              # plage du YF-B2 (1 a 25 L/min)
# shortcut: recul de 11,5 jours de la serie a 0 d'une voie « muet », au-dela de tout seuil `muet` raisonnable du persist
debitsSimulation.RECUL_MUET = 1000000000
debitsSimulation.PROFILS = ["rampe", "arret", "muet", "absent"]
debitsSimulation.profils = [nil, nil, nil, nil, nil, nil]   # par voie : nil (vraie mesure), debit en L/min (real) ou un PROFILS
debitsSimulation.pas = 0                     # fenetres mesurees depuis le lancement de la simulation (rampe)

# Vrai si une voie au moins est simulee
def debitsSimulation_actif()
    import debitsSimulation
    for p: debitsSimulation.profils    if (p != nil)    return true    end    end
    return false
end
debitsSimulation.actif = debitsSimulation_actif

# Debit fictif de la voie i (0 a 5) pour la fenetre en cours, nil = sans mesure (« absent »)
def debitsSimulation_debit(i)
    import debitsSimulation
    var p = debitsSimulation.profils[i]
    if (p == "rampe")    return real((debitsSimulation.pas + 2 * i) % (debitsSimulation.RAMPE_MAX + 1))    end
    if (p == "absent")    return nil    end
    return (p == "arret" || p == "muet") ? 0.0 : p
end
debitsSimulation.debit = debitsSimulation_debit

# Appelee par debitsFonctions.mesure apres la lecture des entrees : remplace celles des voies simulees, `c` (4 compteurs) en
# place ; rend les Rate du FlowRateMeter a utiliser. Compteur fictif = releve precedent + q x K x duree, Rate = q x K / HZ_PAR_RATE :
# le calcul reel rend q. Hors simulation, rien ne change.
def debitsSimulation_entrees(t, c, rates, ks)
    import debitsFonctions
    import debitsSimulation
    if (!debitsSimulation.actif())    return rates    end
    if (rates != nil && !isinstance(rates, list))    rates = [rates]    end
    var rl = [rates != nil && size(rates) > 0 ? rates[0] : nil, rates != nil && size(rates) > 1 ? rates[1] : nil]
    var r = debitsFonctions.releve
    var ms = r != nil ? t - r["t"] : 0
    for i: 0 .. debitsFonctions.NB_VOIES - 1
        if (debitsSimulation.profils[i] == nil)    continue    end
        var q = debitsSimulation.debit(i)
        # serie a 0 reculee : suitMuets la declare muette des cette mesure, sans attendre `muet` minutes
        if (debitsSimulation.profils[i] == "muet")    debitsFonctions.zero[i] = t - debitsSimulation.RECUL_MUET    end
        if (i < 2)
            rl[i] = q == nil ? nil : q * ks[i] / debitsFonctions.HZ_PAR_RATE
        else
            var a = r != nil ? r["c"][i - 2] : nil
            c[i - 2] = q == nil ? nil : (a == nil ? 0 : a) + int(q * ks[i] * ms / 1000 + 0.5)
        end
    end
    debitsSimulation.pas += 1
    return rl
end
debitsSimulation.entrees = debitsSimulation_entrees

# A chaque changement de mode : releve repris sur les VRAIS compteurs a l'instant (la fenetre suivante ne melange pas un
# compteur fictif et un reel), debits d'avant effaces, series a 0 et muets des voies changees remis a zero, puis un push
# tout de suite (modbus ON) : le bandeau du 7B suit sans attendre la fenetre, les voies y sont « inconnues » jusqu'a la mesure
def debitsSimulation_rebase(voies)
    import debitsFonctions
    var c = []
    for i: 0 .. 3    c.push(gpio.counter_read(i))    end
    debitsFonctions.releve = {"t": tasmota.millis(), "c": c}
    debitsFonctions.debits = [nil, nil, nil, nil, nil, nil]
    for i: voies
        debitsFonctions.zero[i] = nil
        debitsFonctions.muets[i] = false
    end
    if (modules["debits"].find("modbus", "OFF") == "ON")    debitsFonctions.publieModbus(debitsFonctions.debits)    end
end
debitsSimulation.rebase = debitsSimulation_rebase

# ReglageDebits simulation <cible> <profil> : cible 1 a 6 ou « tous » ; profil L/min (0 a 25, virgule acceptee), rampe, arret,
# muet, absent ou off (retour a la vraie mesure). Refus journalise, profils inchanges.
def debitsSimulation_commande(cible, profil)
    import string
    import debitsFonctions
    import debitsSimulation
    var n = debitsFonctions.nombre(cible)
    var voies = []
    if (string.tolower(str(cible)) == "tous")
        voies = [0, 1, 2, 3, 4, 5]
    elif (n != nil && n == int(n) && n >= 1 && n <= debitsFonctions.NB_VOIES)
        voies = [int(n) - 1]
    else
        debitsFonctions.log("SIMULATION_DEBITS_ERREUR: voie '" + str(cible) + "' refusee : 1 a 6 ou tous attendu !", LOG_LEVEL_ERREUR)
        return
    end
    var p = string.tolower(str(profil))
    if (p == "arrêt")    p = "arret"    end
    var v = nil
    if (debitsSimulation.PROFILS.find(p) != nil)
        v = p
    elif (p != "off")
        v = debitsFonctions.nombre(profil)
        if (v == nil || v > debitsSimulation.DEBIT_MAX)
            debitsFonctions.log("SIMULATION_DEBITS_ERREUR: profil '" + str(profil) + "' refuse : L/min (0 a 25), rampe, arret, muet, absent ou off attendu !", LOG_LEVEL_ERREUR)
            return
        end
    end
    if (!debitsSimulation.actif())    debitsSimulation.pas = 0    end
    for i: voies    debitsSimulation.profils[i] = v    end
    debitsSimulation.rebase(voies)
    debitsFonctions.log("SIMULATION_DEBITS: " + (size(voies) > 1 ? "toutes les voies" : "voie " + str(voies[0] + 1)) + " : " +
                        (v == nil ? "vraie mesure" : str(v)) + (debitsSimulation.actif() ? " (simulation active)" : " (simulation arretee)") + " !", LOG_LEVEL_INFO)
end
debitsSimulation.commande = debitsSimulation_commande

# Detail de l'aide « ReglageDebits simulation » (appele par debitsFonctions.aideReglageDebits)
def debitsSimulation_aide()
    return ["Parametres : voie (1 a 6) ou tous, puis un debit en L/min (0 a 25), rampe (0 a 12 L/min, +1 par fenetre), arret, muet, absent ou off.",
            "Effet : debits fictifs a la place des capteurs, toute la chaine reelle (ModBus, ecran, page) ; bandeau SIMULATION, debits a null dans le JSON.",
            "Sauvegarde : aucune, un redemarrage rend les vraies mesures. Bouton « Simuler les débits » de la page et de l'ecran : tous rampe / tous off.",
            "Exemple : ReglageDebits simulation tous rampe"]
end
debitsSimulation.aide = debitsSimulation_aide

# Retourne le module lors de l'importation
return debitsSimulation
