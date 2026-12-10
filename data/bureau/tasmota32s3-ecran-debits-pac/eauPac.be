# T° de l'eau aller et retour de la PAC sur le 7B (plan tasks/plans/debits-pac-deux-cartes.md, A9f). Source : le message
# cave/pression du Pi de la cave (voir pressionCircuit.be), qui porte depuis le 2026-12-08 node1.capteur0 (aller) et
# node1.capteur1 (retour) reduits a {"value": °C au dixieme, "error"} ; sans node1 (ancien flux) : rien ne change ici.
# error : 0 normal ; 1 a 3 panne du noeud MySensors ; 2 avec value null : sonde muette depuis 15 min (marquee par le noeud
# a9e00001 du flux, seulement dans cave/pression) ; 4 alarme de plage du Pi, ignoree (valeur gardee). Le Pi envoie une mesure
# toutes les 5 min environ.
# Lu par pressionCircuit.recoit (un seul abonnement au topic). Affiche : page 8 de la dalle (ecrit : objets p8b11 a p8b42), ligne
# de la page web du 7B (ligneWeb, sous la pression), et l'historique des 3 series de la liste « Pressions et T° Eau PAC » de la
# page Courbes (ecranCourbes.be) : un point toutes les 5 min, 60 points (5 h), tenu quelle que soit la liste montree.
# Compile en .bec par demarrage.compile([...], "modules.ecranDebits"). Logs : cible ecranDebits. Banc : berry/banc_eau_pac.py
var eauPac = module("eauPac")

eauPac.SONDES = ["capteur0", "capteur1"]        # node1 : aller, retour
eauPac.NOMS = ["T° eau aller PAC", "T° eau retour PAC"]
eauPac.MAX = 60                                 # haut des barres de la page 8 (°C)
eauPac.PEREMPTION = 900000                      # ms sans message avant « inconnu » (15 min, 3 messages perdus)
eauPac.PERIODE = 300000                         # ms entre deux points de la courbe
eauPac.POINTS = 60                              # 5 h ; meme nombre que la courbe des debits (point_count de p2b70)
eauPac.COULEURS = {"normal": "#3FA7FF", "erreur": "#FF5A5A", "inconnu": "#5B6B7C", "blanc": "#E8EDF2", "gris": "#9FB3C8"}
eauPac.WEB = {"normal": "#E8EDF2", "bleu": "#3FA7FF", "erreur": "#FF5A5A", "inconnu": "#5B6B7C", "gris": "#999"}

# Dernieres mesures : valeurs (°C, nil sans mesure), erreurs (champ error), recu (tasmota.millis() du dernier message avec node1)
eauPac.valeurs = [nil, nil]
eauPac.erreurs = [0, 0]
eauPac.recu = nil
# Courbe : histo = [aller, retour, pression], listes d'entiers (dixiemes de °C, centiemes de bar, nil = inconnu) du plus vieux au
# plus recent ; points = points ajoutes depuis le demarrage ; dernier = ms du dernier point
eauPac.histo = [[], [], []]
eauPac.points = 0
eauPac.dernier = nil

def eauPac_log(msg, niveau)
    logFonctions.log(msg, niveau, "ecranDebits")
end
eauPac.log = eauPac_log

# Perime a `ms` : heure oubliee, sinon ms - recu deborderait apres 24,8 jours de silence (millis sur 32 bits), vieille valeur vue
# fraiche ; valeurs effacees, sinon un message partiel ferait ressortir celle de la sonde illisible. Appele par le suivi de chaque
# seconde et avant chaque reception (un message partiel peut arriver avant le suivi)
def eauPac_oublie(ms)
    import eauPac
    if (eauPac.recu != nil && eauPac.PEREMPTION < ms - eauPac.recu)
        eauPac.recu = nil
        eauPac.valeurs = [nil, nil]
        eauPac.erreurs = [0, 0]
    end
end
eauPac.oublie = eauPac_oublie

# Message du Pi deja lu (map de pressionCircuit.recoit) a `ms` : garde les sondes lisibles ; true si node1 en portait une
def eauPac_recoit(m, ms)
    import eauPac
    eauPac.oublie(ms)    # avant lecture
    var n = isinstance(m, map) ? m.find("node1") : nil
    if (!isinstance(n, map))    return false    end      # pression seule : ancien flux
    var lu = false
    for i: 0 .. 1
        var c = n.find(eauPac.SONDES[i])
        if (!isinstance(c, map))    continue    end
        var v = c.find("value")
        var e = c.find("error", 0)
        e = (type(e) == "int" || type(e) == "real") ? int(e) : 0
        if (type(v) != "int" && type(v) != "real" && !(v == nil && e >= 1 && e <= 3))
            eauPac.log("EAU_PAC_ERREUR: " + eauPac.NOMS[i] + " sans valeur numerique (node1." + eauPac.SONDES[i] + ".value) !", LOG_LEVEL_ERREUR)
            continue
        end
        eauPac.valeurs[i] = v == nil ? nil : real(v)
        eauPac.erreurs[i] = e
        lu = true
    end
    if (lu)    eauPac.recu = ms    end
    return lu
end
eauPac.recoit = eauPac_recoit

# Etat de la sonde i a `ms` : {etat (normal, erreur, inconnu), valeur, texte, barre (0..100), couleur}
def eauPac_etat(i, ms)
    import pressionCircuit
    import eauPac
    var v = eauPac.valeurs[i]
    var e = "normal"
    if (eauPac.recu == nil || ms - eauPac.recu > eauPac.PEREMPTION)
        e = "inconnu"
    elif ((eauPac.erreurs[i] >= 1 && eauPac.erreurs[i] <= 3) || v == nil)
        e = "erreur"
    end
    var ok = e == "normal"
    var barre = ok ? int((v > eauPac.MAX ? eauPac.MAX : (v < 0 ? 0 : v)) * 100 / eauPac.MAX + 0.5) : 0
    return {"etat": e, "valeur": ok ? v : nil, "texte": ok ? pressionCircuit.virgule(v, "%.1f") : "-,-", "barre": barre,
            "couleur": eauPac.COULEURS[e]}
end
eauPac.etat = eauPac_etat

# Ecart aller - retour en texte (« -7,9 ») ; nil si une sonde n'a pas de valeur
def eauPac_ecart(ms)
    import pressionCircuit
    import eauPac
    var a = eauPac.etat(0, ms)["valeur"]
    var r = eauPac.etat(1, ms)["valeur"]
    return (a == nil || r == nil) ? nil : pressionCircuit.virgule(a - r, "%.1f")
end
eauPac.ecart = eauPac_ecart

# Un point toutes les PERIODE ms (le premier tout de suite), appele chaque seconde par ecranDebitsFonctions.ecran : aller, retour,
# pression ; sonde ou capteur en panne ou sans mesure = nil (trou dans la courbe)
def eauPac_echantillonne(ms)
    import pressionCircuit
    import eauPac
    eauPac.oublie(ms)
    if (eauPac.dernier != nil && ms - eauPac.dernier < eauPac.PERIODE)    return false    end
    eauPac.dernier = ms
    var px = pressionCircuit.etat(ms)
    var p = px["etat"] == "erreur" ? nil : px["valeur"]
    var pts = []
    for i: 0 .. 1
        var v = eauPac.etat(i, ms)["valeur"]
        pts.push(v == nil ? nil : int(v * 10 + (v < 0 ? -0.5 : 0.5)))
    end
    pts.push(p == nil ? nil : int(p * 100 + 0.5))
    for i: 0 .. 2
        eauPac.histo[i].push(pts[i])
        if (size(eauPac.histo[i]) > eauPac.POINTS)    eauPac.histo[i].remove(0)    end
    end
    eauPac.points += 1
    return true
end
eauPac.echantillonne = eauPac_echantillonne

# Page 8 (chaque seconde) : lignes 1 et 2 (sondes) et 3 (pression) : p8b<k>2 barre, <k>3 valeur, <k>5 note ; p8b41 ecart,
# p8b42 age des mesures
def eauPac_ecrit(ecris, ms)
    import string
    import pressionCircuit
    import eauPac
    var c = eauPac.COULEURS
    for i: 0 .. 1
        var x = eauPac.etat(i, ms)
        var b = "p8b" + str(i + 1)              # ligne i+1 : objets p8b<i+1>2 a p8b<i+1>5
        var bleu = x["etat"] == "normal"
        ecris(b + "2", "val", x["barre"])
        ecris(b + "2", "bg_color10", x["couleur"])
        ecris(b + "2", "border_color", x["couleur"])
        ecris(b + "3", "text", x["texte"])
        ecris(b + "3", "text_color", bleu ? c["blanc"] : x["couleur"])
        ecris(b + "5", "text", bleu ? "barre de 0 à 60 °C" : (x["etat"] == "erreur" ? "erreur sonde" : "aucune mesure"))
        ecris(b + "5", "text_color", bleu ? c["gris"] : x["couleur"])
    end
    var p = pressionCircuit.etat(ms)
    var e = p["etat"]
    ecris("p8b32", "val", p["barre"])
    ecris("p8b32", "bg_color10", p["couleur"])
    ecris("p8b32", "border_color", p["couleur"])
    ecris("p8b33", "text", p["texte"])
    ecris("p8b33", "text_color", e == "normal" ? c["blanc"] : p["couleur"])
    ecris("p8b35", "text", e == "inconnu" ? "aucune mesure" : (e == "normal" ? "" : p["mot"] + ", ") + pressionCircuit.plage() + " bar conseillé")
    ecris("p8b35", "text_color", e == "normal" ? c["gris"] : p["couleur"])
    var d = eauPac.ecart(ms)
    ecris("p8b41", "text", "Écart aller - retour : " + (d == nil ? "-,-" : d) + " °C")
    ecris("p8b42", "text", eauPac.recu == nil ? "Aucune mesure des sondes du Pi de la cave" :
        string.format("Mesures du Pi de la cave il y a %d min (une toutes les 5 min)", (ms - eauPac.recu) / 60000))
end
eauPac.ecrit = eauPac_ecrit

# Ligne <tr> de la page web, sous la pression : « T° eau PAC  45,3 / 53,2 °C », note : ecart, ou panne
def eauPac_ligneWeb(ms)
    import string
    import eauPac
    var w = eauPac.WEB
    var a = eauPac.etat(0, ms)
    var r = eauPac.etat(1, ms)
    var ok = a["etat"] == "normal" && r["etat"] == "normal"
    var e = a["etat"] != "normal" ? a["etat"] : r["etat"]
    var d = eauPac.ecart(ms)
    var note = ok ? "écart " + d + " °C" : (e == "erreur" ? "erreur sonde" : "aucune mesure")
    return string.format('<tr><td colspan=2 style="padding:6px 0 3px"><div style="display:flex;align-items:baseline;gap:6px">'
        '<span style="width:9px;height:9px;border-radius:50%%;background:%s;flex:none;align-self:center"></span>'
        '<span style="flex:1">T° eau PAC aller / retour</span><b style="font-size:1.2em;color:%s">%s / %s</b><span style="color:%s;font-size:.8em">°C</span></div>'
        '<div style="margin-left:15px;text-align:right;font-size:.72em;color:%s">%s</div></td></tr>',
        ok ? w["bleu"] : w[e], ok ? w["normal"] : w[e], a["texte"], r["texte"], w["gris"], ok ? w["gris"] : w[e], note)
end
eauPac.ligneWeb = eauPac_ligneWeb

return eauPac
