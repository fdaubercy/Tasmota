# Aide de la commande ReglageDebits (carte d'acquisition des debits), sortie de debitsFonctions.be le 2026-12-09 (500 lignes) :
# importee seulement pour le DETAIL d'un sujet ; la liste resumee (sujet nil, lue par diversFonctions.traiteAide a chaque
# ReglageDebits avec argument) reste dans debitsFonctions.aideReglageDebits, pour que la commande marche sans ce fichier.
# Le detail de simulation et equilibrage est dans leur module (debitsSimulation, debitsEquilibrage).
var debitsAide = module("debitsAide")

# Detail du sujet `sujet` (liste de lignes), nil s'il est inconnu
def debitsAide_aide(sujet)
    import string
    sujet = string.toupper(sujet)
    if (sujet == "SIMULATION")    import debitsSimulation    return debitsSimulation.aide()    end
    if (sujet == "EQUILIBRAGE")    import debitsEquilibrage    return debitsEquilibrage.aide()    end
    if (sujet == "K")
        return ["Parametre : numero de voie (1 a 6) puis K en Hz par L/min (0,1 a 1000).",
                "Effet : debit = frequence / K. Etalonnage : K corrige = K x debit affiche / debit reel.",
                "Sauvegarde : entree de la voie, environnement.debitmetres (voies 1-2) ou compteurs (3-6) (persist.save).",
                "Exemple : ReglageDebits k 3 11.4"]
    end
    if (sujet == "NOM")
        return ["Parametre : numero de voie (1 a 6) puis le nom (espaces permis, 24 caracteres au plus).",
                "Sauvegarde : entree de la voie, environnement.debitmetres (voies 1-2) ou compteurs (3-6) (persist.save).",
                "Exemple : ReglageDebits nom 1 Salon"]
    end
    if (sujet == "FENETRE")
        return ["Parametre : duree en s (2 a 60) entre deux mesures ; plus longue = plus precise aux petits debits.",
                "Sauvegarde : modules debits fenetre (persist.save).",
                "Exemple : ReglageDebits fenetre 10"]
    end
    if (sujet == "VEILLE")
        return ["Parametre : minutes (0 a 120) sans toucher l'ecran avant sa mise en veille ; 0 = jamais.",
                "Effet : luminosite a 25 %, puis ecran eteint 30 s plus tard ; un toucher le rallume. Applique sans redemarrer.",
                "Sauvegarde : modules debits veille (persist.save).",
                "Exemple : ReglageDebits veille 5"]
    end
    return nil
end
debitsAide.aide = debitsAide_aide

return debitsAide
