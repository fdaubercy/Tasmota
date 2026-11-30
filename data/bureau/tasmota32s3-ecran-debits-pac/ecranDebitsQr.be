# Page « QR code » de l'ecran 7B (sous-map "qr" du modele de ecranDebitsFonctions) : meme contenu que la page web /qrcode (qrcodePage.be).
# Texte et IP inscrite : /json/qrcode.json, ecrit par l'outil des etiquettes (7970). IP reelle : diversFonctions.ipLAN. Lu une fois,
# puis relu toutes les 60 s tant que l'IP est inconnue (Wi-Fi pas monte) et toutes les 10 min ensuite : jamais a chaque seconde.
# Un reglage de plus de MAX octets (image en data URI) n'est pas lu : la RAM de la carte compte plus que ce QR code.
# Sorti de ecranDebitsFonctions.be le 2026-11-30 (limite des 500 lignes, A6i). Compile en .bec par
# demarrage.compile([... "ecranDebitsQr"], "modules.ecranDebits"). Logs : cible ecranDebits (ecranDebitsFonctions.log).
var ecranDebitsQr = module("ecranDebitsQr")

ecranDebitsQr.FICHIER = "/json/qrcode.json"
ecranDebitsQr.MAX = 8192
ecranDebitsQr.cache = nil

# {"texte", "ipInscrite"} du fichier ; chaines vides si absent, trop gros ou illisible (erreur journalisee sauf absence)
def ecranDebitsQr_fichier()
    import json
    import path
    import ecranDebitsFonctions
    import ecranDebitsQr
    var r = {"texte": "", "ipInscrite": ""}
    if (!path.exists(ecranDebitsQr.FICHIER))    return r    end
    try
        var f = open(ecranDebitsQr.FICHIER, "r")
        var taille = f.size()
        var brut = taille <= ecranDebitsQr.MAX ? f.read() : ""
        f.close()
        if (brut == "")
            ecranDebitsFonctions.log("ECRAN_DEBITS_ERREUR: qrcode.json de " + str(taille) + " octets : trop gros pour l'ecran !", LOG_LEVEL_ERREUR)
            return r
        end
        var d = json.load(brut)
        if (isinstance(d, map))
            r["texte"] = str(d.find("texte", ""))
            r["ipInscrite"] = str(d.find("ip_inscrite", ""))
        else
            ecranDebitsFonctions.log("ECRAN_DEBITS_ERREUR: qrcode.json n'est pas un objet JSON !", LOG_LEVEL_ERREUR)
        end
    except .. as erreur, message
        ecranDebitsFonctions.log("ECRAN_DEBITS_ERREUR: qrcode.json illisible : " + str(erreur) + " " + str(message) + " !", LOG_LEVEL_ERREUR)
    end
    return r
end
ecranDebitsQr.fichier = ecranDebitsQr_fichier

# Sous-map "qr" du modele : {"texte", "hostname", "ip", "ipInscrite", "accord", "etat"} ; etat = cle de COULEURS de la pastille
def ecranDebitsQr_qr(now)
    import diversFonctions
    import ecranDebitsQr
    var c = ecranDebitsQr.cache
    if (c != nil && now >= c["lu"] && now - c["lu"] < (c["ip"] == "" ? 60 : 600))    return c["modele"]    end
    var fic = ecranDebitsQr.fichier()
    var ip = diversFonctions.ipLAN()
    var status = tasmota.cmd("Status 5", true)
    var reseau = (isinstance(status, map) ? status.find("StatusNET", {}) : {})
    var accord = "Pas de réglage QR code (outil des étiquettes)"
    var etat = "inconnu"
    if (fic["ipInscrite"] != "" && ip != "")
        etat = fic["ipInscrite"] == ip ? "vert" : "imprecis"
        accord = etat == "vert" ? "IP conforme à l'étiquette" : "IP différente de l'étiquette"
    elif (fic["texte"] != "")
        accord = "IP inconnue ou non inscrite"
    end
    var m = {"texte": fic["texte"] == "" ? "Aucun réglage" : fic["texte"], "hostname": str(reseau.find("Hostname", "")),
             "ip": ip == "" ? "inconnue" : ip, "ipInscrite": fic["ipInscrite"] == "" ? "non réglée" : fic["ipInscrite"],
             "accord": accord, "etat": etat}
    ecranDebitsQr.cache = {"lu": now, "ip": ip, "modele": m}
    return m
end
ecranDebitsQr.qr = ecranDebitsQr_qr

# Retourne le module lors de l'importation
return ecranDebitsQr
