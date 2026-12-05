# Memo d'equilibrage du 7B (plan tasks/plans/debits-pac-deux-cartes.md, A9 ; conception
# docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md) : les 28 cases en 5 phases, seule source des textes de la
# dalle (texte court) et de la page web (texte long). Textes repris de la constante PH de
# outils_docs/equilibrage_memo/maquettes_memo.html (3.1 precisee le 2026-12-05 : deux radiateurs sur un depart, partage par les tes) ;
# une case eclair (cmd o, p, f) lance une commande de la carte
# (memoEquilibrage.agit) : son texte court est son titre, son texte long sa bulle. Compile en .bec par
# demarrage.compile([...], "modules.ecranDebits"). Aucun log.

var memoCases = module("memoCases")

memoCases.PHASES = ["Préparation", "Mesures de départ", "Réglage", "Vérification", "Loi d'eau"]

# Commandes des cases eclair : [titre, bulle]
memoCases.CMD = {
    "o": ["Ouvrir la séance", "Commande de la carte : la fenêtre de mesure passe à 30 s ; la photo des débits de départ se prend en 2.5."],
    "p": ["Photo des débits", "Commande de la carte : fige la mesure actuelle et la garde pour comparer avant et après."],
    "f": ["Fermer la séance", "Commande de la carte : la fenêtre de mesure revient à sa durée d'avant la séance."]
}

# [numero, texte court, texte long, commande] ; le premier chiffre du numero est la phase
var memoCases_liste = [   # globale au nom du module (le .bec compile au niveau global)
    ["1.1", "Jour frais, hors 23 h à 5 h", "Choisir un jour sous 15 °C dehors, hors 23:00 à 5:00 et hors vendredi soir (abaissement de nuit, stockage ECS, désinfection)."],
    ["1.2", "Étalonner les 6 débitmètres", "Étalonner les 6 YF-B2 (facteur K, zéro), noter l'incertitude, fixer le seuil de bas débit (2 à 3 L/min)."],
    ["1.3", "Purger, pression, filtre", "Purger les radiateurs, contrôler la pression (plus de 1 bar), nettoyer le filtre du module."],
    ["1.4", "Têtes au max, vannes ouvertes", "Têtes thermostatiques au maximum ou retirées, tés et vannes de nourrice ouverts : noter chaque position."],
    ["1.5", "Noter les réglages d'origine", "Noter [A-02], [3-00] à [3-03], le décalage, [C-00] et [C-01]. Désactiver l'ECS."],
    ["1.6", "Saisir la puissance des départs", "Saisir la puissance de chaque départ (somme de ses radiateurs). ΔT nominal = [A-02]."],
    ["2.1", "", "", "o"],
    ["2.2", "Phase froide, relever les débits", "Phase froide : [E-04]=2, attendre 60 s, relever les débits (leur somme ne doit pas être nulle)."],
    ["2.3", "Remettre [E-04] à 0", "Remettre [E-04] à 0."],
    ["2.4", "Phase chaude, relever", "Phase chaude : thermostat haut, attendre 30 à 60 min, relever débits, départ, retour et extérieur."],
    ["2.5", "", "", "p"],
    ["2.6", "Calculer λ de chaque départ", "Calculer λ de chaque départ, désigner la plus favorisée (λ max) et l'index (λ min)."],
    ["3.1", "Régler d'abord chaque branche", "Départ qui dessert deux radiateurs ou plus (ici Cuisine + WC, Salon + Salle à manger) : partager son débit avec les tés de réglage, avant de régler la nourrice. Têtes au maximum, tés ouverts, chauffer 30 à 60 min, puis toucher ou mesurer l'entrée et la sortie de chaque radiateur. Celui dont la sortie est presque aussi chaude que l'entrée prend trop d'eau : fermer son té d'un quart de tour, attendre 20 à 30 min, recommencer jusqu'à ce que les deux perdent à peu près autant de degrés entre l'entrée et la sortie. Départ à un seul radiateur : té ouvert à fond."],
    ["3.2", "Index grande ouverte", "Laisser la branche index entièrement ouverte."],
    ["3.3", "Fermer la favorisée d'un pas", "Fermer d'un pas la vanne du départ λ max (1/8, 1/4 ou 1/2 tour selon l'écart) et noter la position."],
    ["3.4", "Attendre la stabilisation", "Attendre la stabilisation : 60 s à froid, 5 min à chaud."],
    ["3.5", "", "", "p"],
    ["3.6", "Répéter, une vanne à la fois", "Répéter 3.3 à 3.5, une vanne à la fois, jusqu'à ±10 % (15 % accepté après deux tours sans gain)."],
    ["3.7", "Noter les positions finales", "Noter les positions finales de toutes les vannes (tours)."],
    ["4.1", "Contrôle à froid", "Nouvelle phase froide ([E-04]=2) pour confirmer λ, puis [E-04]=0."],
    ["4.2", "Têtes remises, mesure à chaud", "Remettre les têtes thermostatiques en service et mesurer à chaud après 1 à 2 h."],
    ["4.3", "Essai : une branche se ferme", "Fermer une seule branche, jamais plus : les autres restent à ±15 % de leur λ, la somme des débits au-dessus du seuil."],
    ["4.4", "", "", "f"],
    ["4.5", "Contrôler les pièces à 24 h", "Contrôler les pièces à 24 h, noter les écarts de température."],
    ["5.1", "Enregistrer 3 à 7 jours", "Enregistrer 3 à 7 jours : extérieur, consigne, départ, retour, ΔT, pièces."],
    ["5.2", "Baisser la courbe de 1 à 2 K", "Si ΔT proche de [A-02] et pièces confortables : baisser la courbe de 1 à 2 K, attendre 1 à 2 jours."],
    ["5.3", "Pièce froide : voir son λ", "Si une pièce manque de chaleur : contrôler d'abord le λ de sa branche, puis seulement remonter la courbe d'un cran."],
    ["5.4", "Remettre loi d'eau et ECS", "Remettre la loi d'eau et l'ECS en service, consigner la configuration finale."]
]
memoCases.CASES = []
for c: memoCases_liste
    var k = size(c) > 3 ? c[3] : nil
    memoCases.CASES.push({"n": c[0], "phase": int(c[0][0]), "court": k != nil ? memoCases.CMD[k][0] : c[1],
        "long": k != nil ? memoCases.CMD[k][1] : c[2], "cmd": k})
end
memoCases_liste = nil

# « Avant de débuter » : texte de la phase 1 sur la page
memoCases.AVANT = ["Pression 1 à 1,8 bar à froid", "Radiateurs purgés", "Têtes thermostatiques au maximum ou retirées",
    "Tés et vannes de nourrice ouverts (positions notées)", "Filtre propre", "ECS désactivée",
    "Pas de mesure de 23:00 à 5:00 ni le vendredi soir", "Thermostat d'ambiance haut : la PAC reste en demande",
    "[A-02] noté (10 K par défaut)", "Loi d'eau notée"]

# Rang de la case `n` (« 3.3 ») dans CASES, nil si inconnue
def memoCases_indice(n)
    import memoCases
    for i: 0 .. size(memoCases.CASES) - 1
        if (memoCases.CASES[i]["n"] == n)    return i    end
    end
    return nil
end
memoCases.indice = memoCases_indice

# Retourne le module lors de l'importation
return memoCases
