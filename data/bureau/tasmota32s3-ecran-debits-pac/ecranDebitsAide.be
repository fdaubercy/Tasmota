# Detail de l'aide de ReglageEcranDebits (ecran 7B des debits), sorti de ecranDebitsFonctions.be le 2026-12-08 (500 lignes).
# La liste resumee (sujet nil) est dans ecranDebitsFonctions.aideReglageEcranDebits, lue a chaque commande avec argument : ce
# fichier n'est importe que pour le detail d'un sujet (ReglageEcranDebits aide <sujet>) ; sans lui, seul ce detail manque.
# Le detail de simulation, equilibrage et courbe est dans leur module (ecranDebitsSimulation, ecranDebitsAcquisition, courbeDebits).
var ecranDebitsAide = module("ecranDebitsAide")

# Detail du sujet (liste de lignes), nil s'il est inconnu ou absent
def ecranDebitsAide_aide(sujet)
    import string
    if (sujet == nil)    return nil    end
    sujet = string.toupper(sujet)
    if (sujet == "SIMULATION")    import ecranDebitsSimulation    return ecranDebitsSimulation.aide()    end
    if (sujet == "EQUILIBRAGE")    import ecranDebitsAcquisition    return ecranDebitsAcquisition.aideEquilibrage()    end
    if (sujet == "COURBE")    import courbeDebits    return courbeDebits.aide()    end
    if (sujet == "FENETRE")
        return ["Parametre : duree en s (2 a 60), envoyee a l'acquisition (ReglageDebits fenetre) ; plus longue : plus precise a petit debit, plus lente.",
                "Effet : l'acquisition l'annonce dans son mot d'etats ; une voie sans mesure depuis 2 durees est « inconnu ».",
                "Sauvegarde : modules ecranDebits fenetre (secours tant que l'acquisition n'annonce rien).", "Exemple : ReglageEcranDebits fenetre 10"]
    end
    if (sujet == "VEILLE")
        return ["Parametre : minutes (0 a 120) sans toucher l'ecran avant la gradation a 10 % ; 0 = jamais.",
                "Effet : puis ecran eteint apres `extinction` minutes ; un toucher le rallume (sans actionner le bouton touche).",
                "Sauvegarde : modules ecranDebits veille (persist.save).", "Exemple : ReglageEcranDebits veille 5"]
    end
    if (sujet == "EXTINCTION")
        return ["Parametre : minutes (0 a 240) a 10 % avant d'eteindre l'ecran ; 0 = reste a 10 %.",
                "Sauvegarde : modules ecranDebits extinction (persist.save).", "Exemple : ReglageEcranDebits extinction 30"]
    end
    if (sujet == "LUMINOSITE")
        return ["Parametre : pourcentage (10 a 100), applique sans redemarrer ; aussi par la page Reglages de l'ecran.",
                "Sauvegarde : modules ecranDebits luminosite (persist.save).", "Exemple : ReglageEcranDebits luminosite 80"]
    end
    if (sujet == "PWMINVERSE")
        return ["Parametre : ON (defaut, d'apres la demo Waveshare : valeur haute du registre = ecran sombre) ou OFF.",
                "Effet : a changer si l'ecran s'assombrit quand la luminosite monte.",
                "Sauvegarde : modules ecranDebits pwmInverse (persist.save).", "Exemple : ReglageEcranDebits pwmInverse OFF"]
    end
    return nil
end
ecranDebitsAide.aide = ecranDebitsAide_aide

return ecranDebitsAide
