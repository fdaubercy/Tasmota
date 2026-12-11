# Simulation des debits vue du 7B (plan tasks/plans/debits-pac-deux-cartes.md A2b) : la simulation vit dans l'acquisition
# (debitsSimulation.be) ; le 7B la SIGNALE (bit 13 du mot d'etats : bandeau orange a eprouvette dans l'en-tete, bouton de la
# page Reglages et de la page d'accueil) et RELAIE le bouton : `ReglageEcranDebits simulation [rampe|off]` envoie
# `ReglageDebits simulation tous <cible>` a l'acquisition, par HTTP, a l'IP que ModBus a apprise (elle est derriere le NAPT du
# 7B : le PC ni le telephone ne la joignent). Sans cible : l'inverse de l'etat lu (bit 13 frais), jamais une « bascule » envoyee
# a l'acquisition, un double appui renvoie la meme cible. Envoi differe (timer 0, ecranDebitsAcquisition.relaie) : jamais dans le toucher LVGL ni la page.
# Icone : glyphe « test-tube » de Material Design Icons (Pictogrammers, licence Apache 2.0), seul dans /sd/polices/mdi-eprouvette.ttf
# (dossier de la carte, range par ecranFonctions.rangePolices), remappe en U+E668.
# Compile en .bec par demarrage.compile([... "ecranDebitsSimulation"], "modules.ecranDebits"). Logs : cible ecranDebits.
var ecranDebitsSimulation = module("ecranDebitsSimulation")

ecranDebitsSimulation.ICONE = "\xee\x99\xa8"          # U+E668 en UTF-8
ecranDebitsSimulation.REPOS = {"opa": 0, "icone": "", "texte": "", "bouton": "Simuler les débits"}   # bandeau au repos, lu seulement : une map pour toutes les secondes

# Partie « simulation » du modele d'ecran : fond du bandeau (bg_opa), icone, texte, libelle du bouton de la page Reglages
def ecranDebitsSimulation_bandeau(sim, releve)
    import ecranDebitsSimulation
    if (!sim)    return ecranDebitsSimulation.REPOS    end
    return {"opa": 255, "icone": ecranDebitsSimulation.ICONE, "texte": "SIMULATION · " + releve, "bouton": "Arrêter la simulation"}
end
ecranDebitsSimulation.bandeau = ecranDebitsSimulation_bandeau

# ReglageEcranDebits simulation [rampe|off] (bouton p3b52, page d'accueil ?dbSimu=) : cible verifiee, relayee par ecranDebitsAcquisition
def ecranDebitsSimulation_commande(arg)
    import string
    import ecranDebitsFonctions
    import ecranDebitsAcquisition
    var cible = string.tolower(str(arg))
    if (cible == "")    cible = ecranDebitsFonctions.etats(tasmota.rtc()["local"])["simulation"] ? "off" : "rampe"    end
    if (cible != "rampe" && cible != "off")
        ecranDebitsFonctions.log("SIMULATION_ERREUR: cible '" + str(arg) + "' refusee : rampe ou off attendu !", LOG_LEVEL_ERREUR)
        return
    end
    # double appui avant l'envoi : un seul envoi, la derniere cible ; IP inconnue : erreur journalisee par relaie
    ecranDebitsAcquisition.relaie("simulation tous " + cible, 0, "ecranDebitsSimulation")
end
ecranDebitsSimulation.commande = ecranDebitsSimulation_commande

# Detail de l'aide « ReglageEcranDebits simulation » (appele par ecranDebitsAide.aide)
def ecranDebitsSimulation_aide()
    return ["Parametre : rampe, off, ou rien (l'inverse de l'etat lu dans le mot d'etats de l'acquisition).",
            "Effet : envoie ReglageDebits simulation tous <cible> a l'acquisition (IP apprise par ModBus) ; bandeau SIMULATION tant qu'elle dure.",
            "Sauvegarde : aucune. Aussi par le bouton de la page Reglages et celui de la page d'accueil.", "Exemple : ReglageEcranDebits simulation off"]
end
ecranDebitsSimulation.aide = ecranDebitsSimulation_aide

# Retourne le module lors de l'importation
return ecranDebitsSimulation
