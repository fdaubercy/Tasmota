# Pression du circuit de chauffage sur le 7B (plan tasks/plans/debits-pac-deux-cartes.md, A9e). Source : le Pi de la cave
# (flux Node-RED du serveur de cave) publie toutes les 5 min sur cave/pression un JSON {"node2": {"capteur1":
# {"value": 0.68, "error": 0}}} : la pression est node2.capteur1.value. cave/pression est cave/capteurs reduit a ces deux
# champs (noeud a9e00001 du flux, 2026-12-05) : cave/capteurs fait 2,8 Ko, au-dela du tampon MQTT du firmware
# (MQTT_MAX_PACKET_SIZE 2048, la carte coupait sa connexion a chaque message), et son timestamp_majCompteur (ms, 13 chiffres)
# depasse les entiers de 32 bits de Berry sur l'ESP32 : json.load rend alors nil pour tout le message.
# Depuis le 2026-12-08, le message porte aussi node1 (T° eau aller et retour PAC) : passe a eauPac.recoit (A9f).
# Champ error (noeuds 3c819bea, 45ca785f et 25cba95c du flux, lus le 2026-12-05) : 0 = normal ; 1, 2, 3 = panne annoncee par
# le noeud MySensors (ecart de plus de 2 bar entre deux mesures, capteur deconnecte, pression nulle) ; 4 = alarme de plage du
# Pi (valeur sous 0,6 ou au-dessus de 1,8 bar, capteur en etat de marche) : l'etat se deduit alors de la valeur.
# Capteur muet depuis 5 min : le Pi ne republie plus sa valeur, value = null et error = 2 (noeud b53b13ff, regle du 2026-12-05).
# Le 7B s'abonne (abonne, appele par controleEcranDebits.init) et affiche :
#   - page 1 de la dalle : 7e ligne sous les six departs (objets p1b70 a p1b77 ; ecrit() met a jour
#     la barre p1b72, la valeur p1b73 et l'etat p1b75, les autres sont fixes) ;
#   - page web du 7B : ligne sous le Total (ligneWeb, inseree par ecranDebitsFonctions.lignesWeb) ;
#   - memo d'equilibrage : case 1.3 de la dalle (dalle) et de la page web (memoPage.etat).
# Etats : normal ; basse sous le minimum et haute au-dessus du maximum (orange) ; erreur si le Pi annonce une panne (rouge) ;
# inconnu sans message depuis `peremption` minutes (gris, -,--). Barre de 0 au maximum conseille, pleine au-dela.
# Reglages facultatifs, bloc modules.ecranDebits du persist : "pression": {"topic", "min", "max", "peremption"} ; valeur absente
# ou invalide = DEFAUTS. Compile en .bec par demarrage.compile([...], "modules.ecranDebits"). Logs : cible ecranDebits.
# Banc : outils_docs/scripts_python/berry/banc_pression_circuit.py

var pressionCircuit = module("pressionCircuit")

pressionCircuit.TOPIC = "cave/pression"
pressionCircuit.DEFAUTS = {"topic": pressionCircuit.TOPIC, "min": 1, "max": 1.8, "peremption": 15}
# Ecran : palette de ecranDebitsFonctions.COULEURS (bleu, imprecis, muet, inconnu, normal) ; page : celle de debitsVue.COULEURS
pressionCircuit.COULEURS = {"normal": "#3FA7FF", "basse": "#FFA53F", "haute": "#FFA53F", "erreur": "#FF5A5A", "inconnu": "#5B6B7C",
                            "blanc": "#E8EDF2"}
pressionCircuit.WEB = {"normal": "#E8EDF2", "bleu": "#3FA7FF", "basse": "#FFA53F", "haute": "#FFA53F", "erreur": "#FF5A5A",
                       "inconnu": "#5B6B7C", "gris": "#999", "fond": "#3a3a3a", "repere": "#9FB3C8"}
pressionCircuit.MOTS = {"basse": "basse", "haute": "haute", "erreur": "erreur capteur"}

# Derniere mesure : valeur (bar, nil avant le premier message), erreur (champ error du Pi), recu (tasmota.millis(), remis a nil
# a la perte) ; perdue : la perte des messages est deja journalisee (une ligne par perte, remise a false a la reception) ;
# depuis : tasmota.millis() du premier suivi (suit), pour signaler un Pi muet depuis le demarrage
pressionCircuit.valeur = nil
pressionCircuit.erreur = 0
pressionCircuit.recu = nil
pressionCircuit.perdue = false
pressionCircuit.depuis = nil

def pressionCircuit_log(msg, niveau)
    logFonctions.log(msg, niveau, "ecranDebits")
end
pressionCircuit.log = pressionCircuit_log

# Reglage `cle` du bloc "pression" du persist, ou son defaut : topic = texte non vide, min/max/peremption = nombre > 0
def pressionCircuit_reglage(cle)
    import ecranFonctions
    import pressionCircuit
    var defaut = pressionCircuit.DEFAUTS[cle]
    var p = ecranFonctions.persist()
    p = isinstance(p, map) ? p.find("pression") : nil
    if (!isinstance(p, map))    return defaut    end
    var v = p.find(cle)
    if (cle == "topic")    return (type(v) == "string" && size(v) > 0) ? v : defaut    end
    return ((type(v) == "int" || type(v) == "real") && v > 0) ? v : defaut
end
pressionCircuit.reglage = pressionCircuit_reglage

# Message du Pi recu a `ms` : garde la valeur et l'heure ; message inutilisable = erreur journalisee, rien ne change
def pressionCircuit_recoit(texte, ms)
    import json
    import string
    import pressionCircuit
    var m = json.load(texte)
    if (m == nil)
        pressionCircuit.log("PRESSION_CIRCUIT_ERREUR: Message illisible (JSON invalide, ou entier de plus de 32 bits) !", LOG_LEVEL_ERREUR)
        return false
    end
    try                                                  # T° eau PAC du meme message (A9f) : une panne n'empeche pas la pression
        import eauPac
        eauPac.recoit(m, ms)
    except .. as er, msg
        pressionCircuit.log("PRESSION_CIRCUIT_ERREUR: T° eau PAC non lues : " + str(er) + " " + str(msg) + " !", LOG_LEVEL_ERREUR)
    end
    var n = isinstance(m, map) ? m.find("node2") : nil
    var c = isinstance(n, map) ? n.find("capteur1") : nil
    var v = isinstance(c, map) ? c.find("value") : nil
    var e = isinstance(c, map) ? c.find("error", 0) : 0    # false avant la premiere mesure du Pi
    e = (type(e) == "int" || type(e) == "real") ? int(e) : 0
    var panne = e >= 1 && e <= 3                         # dont value null et error 2 : capteur muet, non republie par le Pi
    if (type(v) != "int" && type(v) != "real")
        if (!(panne && v == nil))
            pressionCircuit.log("PRESSION_CIRCUIT_ERREUR: Message sans pression numerique (node2.capteur1.value) !", LOG_LEVEL_ERREUR)
            return false
        end
    end
    pressionCircuit.valeur = v == nil ? nil : real(v)
    pressionCircuit.erreur = e
    pressionCircuit.recu = ms
    pressionCircuit.perdue = false
    pressionCircuit.log("PRESSION_CIRCUIT: Pression recue : " + (v == nil ? "aucune" : string.format("%.2f bar", v)) + " (error " +
        str(e) + ") !", LOG_LEVEL_DEBUG)
    return true
end
pressionCircuit.recoit = pressionCircuit_recoit

# Nombre a virgule : 1.8 -> "1,8" (fmt "%g"), 0.66 -> "0,66" (fmt "%.2f")
def pressionCircuit_virgule(x, fmt)
    import string
    return string.tr(string.format(fmt, real(x)), ".", ",")
end
pressionCircuit.virgule = pressionCircuit_virgule

# Plage conseillee : "1 à 1,8"
def pressionCircuit_plage()
    import pressionCircuit
    return pressionCircuit.virgule(pressionCircuit.reglage("min"), "%g") + " à " + pressionCircuit.virgule(pressionCircuit.reglage("max"), "%g")
end
pressionCircuit.plage = pressionCircuit_plage

# Etat a `ms` : {etat, valeur, texte, barre (0..100), couleur (ecran), mot, age (minutes, nil sans message)}. Entiers Berry de
# 32 bits sur l'ESP32 : ms - recu reste exact au debordement de tasmota.millis() (arithmetique modulo 2^32)
def pressionCircuit_etat(ms)
    import pressionCircuit
    var v = pressionCircuit.valeur
    var age = pressionCircuit.recu == nil ? 0 : ms - pressionCircuit.recu
    var m = pressionCircuit.reglage("max")
    var e = "normal"
    if (pressionCircuit.recu == nil || age > pressionCircuit.reglage("peremption") * 60000)
        e = "inconnu"
    elif (pressionCircuit.erreur >= 1 && pressionCircuit.erreur <= 3)
        e = "erreur"
    elif (v < pressionCircuit.reglage("min"))
        e = "basse"
    elif (v > m)
        e = "haute"
    end
    var barre = 0
    if (e != "inconnu" && v != nil)
        barre = int((v > m ? m : v) * 100 / m + 0.5)
        if (barre < 0)    barre = 0    end
    end
    return {"etat": e, "valeur": e == "inconnu" ? nil : v, "texte": v == nil || e == "inconnu" ? "-,--" : pressionCircuit.virgule(v, "%.2f"),
            "barre": barre, "couleur": pressionCircuit.COULEURS[e], "mot": pressionCircuit.MOTS.find(e, ""),
            "age": pressionCircuit.recu == nil ? nil : age / 60000}
end
pressionCircuit.etat = pressionCircuit_etat

# Ligne <tr> de la page web, au style des lignes de debitsVue.lignes (pastille, nom, valeur, unite, barre fine, note) ;
# repere vertical au minimum conseille
def pressionCircuit_ligneWeb(ms)
    import string
    import pressionCircuit
    var x = pressionCircuit.etat(ms)
    var w = pressionCircuit.WEB
    var e = x["etat"]
    var normal = e == "normal"
    var note = "aucune mesure"
    if (e == "basse" || e == "haute")    note = e + ", " + pressionCircuit.plage() + " bar"
    elif (e == "erreur")    note = "erreur capteur"
    elif (normal)    note = x["age"] < 1 ? "à l'instant" : string.format("il y a %d min", x["age"])
    end
    var repere = int(pressionCircuit.reglage("min") * 100 / pressionCircuit.reglage("max") + 0.5)
    return string.format('<tr><td colspan=2 style="padding:8px 0 3px"><div style="display:flex;align-items:baseline;gap:6px">'
        '<span style="width:9px;height:9px;border-radius:50%%;background:%s;flex:none;align-self:center"></span>'
        '<span style="flex:1">Pression du circuit</span><b style="font-size:1.2em;color:%s">%s</b><span style="color:%s;font-size:.8em">bar</span></div>'
        '<div style="display:flex;align-items:center;gap:6px;margin-left:15px"><div style="flex:1;height:5px;background:%s;border-radius:3px;position:relative">'
        '<div style="height:5px;width:%d%%;background:%s;border-radius:3px"></div>'
        '<div style="position:absolute;left:%d%%;top:-3px;width:2px;height:11px;background:%s"></div></div>'
        '<span style="font-size:.72em;color:%s;min-width:6.5em;text-align:right">%s</span></div></td></tr>',
        normal ? w["bleu"] : w[e], normal ? w["normal"] : w[e], x["texte"], w["gris"], w["fond"], x["barre"], normal ? w["bleu"] : w[e],
        repere > 100 ? 100 : repere, w["repere"], normal ? w["gris"] : w[e], note)
end
pressionCircuit.ligneWeb = pressionCircuit_ligneWeb

# Ligne 1.3 de la dalle du memo : [texte, couleur]. Sans mesure, le texte court de la case tel quel ; sinon le mot
# « pression » retire (la ligne fait 300 px) et la valeur ajoutee avec la plage conseillee
def pressionCircuit_dalle(court, ms)
    import string
    import pressionCircuit
    var x = pressionCircuit.etat(ms)
    var blanc = pressionCircuit.COULEURS["blanc"]
    if (x["etat"] == "inconnu")    return [court, blanc]    end
    return [string.replace(court, "pression, ", "") + " · " + x["texte"] + " bar (" + pressionCircuit.plage() + ")",
            x["etat"] == "normal" ? blanc : x["couleur"]]
end
pressionCircuit.dalle = pressionCircuit_dalle

# 7e ligne de la page 1 (chaque seconde) : barre p1b72, valeur p1b73, etat p1b75 (74 px : « erreur » au lieu de « erreur
# capteur ») ; rien n'est journalise ici (la perte est suivie par suit)
def pressionCircuit_ecrit(ecris, ms)
    import pressionCircuit
    var x = pressionCircuit.etat(ms)
    ecris("p1b72", "val", x["barre"])
    ecris("p1b72", "bg_color10", x["couleur"])
    ecris("p1b72", "border_color", x["couleur"])       # contour a la couleur de l'etat, comme les debits
    ecris("p1b73", "text", x["texte"])
    ecris("p1b73", "text_color", x["couleur"])
    ecris("p1b75", "text", x["etat"] == "erreur" ? "erreur" : x["mot"])
    ecris("p1b75", "text_color", x["couleur"])
end
pressionCircuit.ecrit = pressionCircuit_ecrit

# Suivi de chaque seconde (ecranDebitsFonctions.ecran, avec ou sans ecran) : perte des messages du Pi journalisee une fois,
# apres une mesure (plus de `peremption` min sans message) ou depuis le demarrage (aucun message en `peremption` min). A la
# perte, l'heure de reception est oubliee : ms - recu deborderait apres 24,8 jours de silence et la vieille valeur
# redeviendrait fraiche
def pressionCircuit_suit(ms)
    import pressionCircuit
    if (pressionCircuit.perdue)    return    end
    if (pressionCircuit.depuis == nil)    pressionCircuit.depuis = ms    end
    var per = pressionCircuit.reglage("peremption") * 60000
    var r = pressionCircuit.recu
    if (r != nil ? ms - r <= per : ms - pressionCircuit.depuis <= per)    return    end
    pressionCircuit.perdue = true
    pressionCircuit.recu = nil
    pressionCircuit.log("PRESSION_CIRCUIT_ERREUR: Aucune mesure du Pi de la cave depuis " + (r != nil ? str(pressionCircuit.reglage("peremption")) +
        " min" : "le demarrage") + " (" + pressionCircuit.reglage("topic") + ") !", LOG_LEVEL_ERREUR)
end
pressionCircuit.suit = pressionCircuit_suit

# Abonnement au topic du Pi (le module mqtt le renouvelle a chaque reconnexion au broker)
def pressionCircuit_abonne()
    import mqtt
    import pressionCircuit
    mqtt.subscribe(pressionCircuit.reglage("topic"), def (t, i, s, b) pressionCircuit.recoit(s, tasmota.millis()) return true end)
    pressionCircuit.log("PRESSION_CIRCUIT: Abonnement a " + pressionCircuit.reglage("topic") + " !", LOG_LEVEL_DEBUG)
end
pressionCircuit.abonne = pressionCircuit_abonne

return pressionCircuit
