# Memo d'equilibrage du 7B (plan tasks/plans/debits-pac-deux-cartes.md, A9b ; conception
# docs/superpowers/specs/2026-11-30-memo-equilibrage-design.md, § La page web) : route /equilibrage du 7B.
#     GET  /equilibrage           -> /sd/html/memo.html puis /sd/js/memo.js (ranges depuis le dossier de la carte au demarrage
#                                    par gestionFileFolder.listeEtRepartitLesFichiers)
#     GET  /equilibrage?f=cases   -> JSON {phases, cases, avant, types} (une fois)
#     GET  /equilibrage?f=etat    -> JSON du modele (memoRegles.modele), releve, seance, radiateurs ; noms, conseil et message
#                                    echappes (debitsVue.echappe), inseres par innerHTML dans la page
#     POST /equilibrage           -> memoEquilibrage.agit : 200 {"ok": true}, ou 400 {"erreur"} sans rien ecrire
#                                    action=rapide (v = on|off, A6b) : mesure rapide de l'acquisition, ecranDebitsAcquisition.equilibre
#                                    (relais HTTP ; rien d'ecrit dans le memo) ; 400 si v est autre ou si l'acquisition est inconnue
# Acces privilegie comme /equilibrage de l'acquisition (equilibragePage.be::route) : sans Referer (favori), page de relais
# SANS DONNEE qui se recharge ; ensuite webserver.check_privileged_access(). POST : liste blanche des champs par action.
# Compile en .bec par demarrage.compile([...], "modules.ecranDebits"), importe a la premiere requete. Logs : cible ecranDebits.

var memoPage = module("memoPage")

memoPage.PAGE = "/sd/html/memo.html"
memoPage.CODE = "/sd/js/memo.js"
memoPage.JSON = "application/json"
# Champs admis par action (hors « action ») ; un champ manquant est refuse par memoEquilibrage.agit
memoPage.CHAMPS = {"cocher": ["n"], "fait": [], "radiateur": ["d", "k", "champ", "v"], "position": ["d", "v"], "chaud": ["v"],
    "parametre": ["nom", "v"], "nouvelle": [], "rapide": ["v"]}

# Favori ou lien tape : aucune donnee, rechargement en ?r=1 (avec Referer cette fois) ; deja en ?r=1 : le lien seul
def memoPage_relais(r)
    return "<!doctype html><meta charset='utf-8'><title>Équilibrage</title>" + (r ? "" : "<script>location.replace('/equilibrage?r=1')</script>") +
        "<p><a href='/equilibrage'>Ouvrir le mémo d'équilibrage</a></p>"
end
memoPage.relais = memoPage_relais

def memoPage_cases()
    import memoCases
    import memoRegles
    return {"phases": memoCases.PHASES, "cases": memoCases.CASES, "avant": memoCases.AVANT, "types": memoRegles.TYPES}
end
memoPage.cases = memoPage_cases

# Modele pour la page : copie (le modele est partage avec la dalle) ou noms, conseil et message sont echappes
def memoPage_etat(now)
    import memoRegles
    import memoEquilibrage
    import ecranDebitsFonctions
    import ecranDebitsAcquisition
    import debitsVue
    var m = memoRegles.modele(now)
    var e = memoEquilibrage.etat()
    var r = {}
    for k: m.keys()    r[k] = m[k]    end
    var deps = []
    for i: 0 .. 5
        var d = {}
        for k: m["departs"][i].keys()    d[k] = m["departs"][i][k]    end
        d["nom"] = debitsVue.echappe(d["nom"])
        d["rads"] = e["departs"][i]["rads"]
        deps.push(d)
    end
    r["departs"] = deps
    r["conseil"] = {"texte": debitsVue.echappe(m["conseil"]["texte"]), "depart": m["conseil"]["depart"], "grise": m["conseil"]["grise"]}
    r["message"] = debitsVue.echappe(m["message"])
    r["age"] = ecranDebitsFonctions.age(now)
    r["rapide"] = ecranDebitsFonctions.etats(now)["equilibrage"]   # mesure rapide en cours (bit 14 frais)
    r["rapideBouton"] = ecranDebitsAcquisition.boutonEquilibrage(r["rapide"])   # libelle, « demandee » en attente du bit 14
    r["fenetre"] = ecranDebitsAcquisition.affichee()
    r["seance"] = {"ouverte": e["seance"]["ouverte"], "fenetreAvant": e["seance"]["fenetreAvant"]}
    var pr = {"etat": "inconnu", "texte": "-,--", "age": nil, "plage": "", "min": ""}
    try                                   # pression du circuit (A9e) : pastille, prerequis, bulle de la case 1.3
        import pressionCircuit
        var p = pressionCircuit.etat(tasmota.millis())
        pr = {"etat": p["etat"], "texte": p["texte"], "age": p["age"], "plage": pressionCircuit.plage(),
              "min": pressionCircuit.virgule(pressionCircuit.reglage("min"), "%g")}
        ecranDebitsFonctions.retabliPression("memo")
    except .. as er, ms
        ecranDebitsFonctions.echecPression("memo", er, ms)
    end
    r["pression"] = pr
    return r
end
memoPage.etat = memoPage_etat

# Reponse a `methode` ("GET" ou "POST") avec les arguments `args` (map de chaines) : [code, corps, type] ; type "page" :
# la route envoie memo.html puis memo.js
def memoPage_traite(methode, args, referer, now)
    import json
    import memoPage
    import memoEquilibrage
    if (methode == "GET")
        if (referer == nil)    return [200, memoPage.relais(args.contains("r")), "text/html"]    end
        var f = args.find("f", "")
        if (f == "cases")    return [200, json.dump(memoPage.cases()), memoPage.JSON]    end
        if (f == "etat")    return [200, json.dump(memoPage.etat(now)), memoPage.JSON]    end
        return [200, nil, "page"]
    end
    var action = args.find("action")
    var champs = memoPage.CHAMPS.find(action)
    if (champs == nil)    return [400, json.dump({"erreur": "action inconnue"}), memoPage.JSON]    end
    var a = {}
    for k: args.keys()
        if (k == "action")    continue    end
        if (champs.find(k) == nil)    return [400, json.dump({"erreur": "champ inattendu : " + str(k)}), memoPage.JSON]    end
        a[k] = args[k]
    end
    if (action == "rapide")                   # mesure rapide de l'acquisition (A6b) : relais HTTP, rien d'ecrit dans le memo
        import ecranDebitsAcquisition
        var v = a.find("v")
        if (v != "on" && v != "off")    return [400, json.dump({"erreur": "v : on ou off attendu"}), memoPage.JSON]    end
        import ecranDebitsFonctions
        # en simulation : « on » refuse (debits fictifs), « off » accepte (arreter une mesure lancee avant la simulation)
        if (v == "on" && ecranDebitsFonctions.etats(now)["simulation"])    return [400, json.dump({"erreur": "simulation : débits fictifs, mesure rapide inutile"}), memoPage.JSON]    end
        if (!ecranDebitsAcquisition.equilibre(v))    return [400, json.dump({"erreur": "acquisition inconnue : mesure rapide non demandée"}), memoPage.JSON]    end
        return [200, "{\"ok\":true}", memoPage.JSON]
    end
    var refus = memoEquilibrage.agit(action, a, now)
    return refus == nil ? [200, "{\"ok\":true}", memoPage.JSON] : [400, json.dump({"erreur": refus}), memoPage.JSON]
end
memoPage.traite = memoPage_traite

# Envoie memo.html puis memo.js par lignes (jamais le fichier entier dans une chaine Berry)
def memoPage_envoiePage()
    import webserver
    import path
    import gestionFileFolder
    import memoPage
    import ecranDebitsFonctions
    if (!path.exists(memoPage.PAGE) || !path.exists(memoPage.CODE))
        webserver.content_open(404, "text/plain")
        webserver.content_send("Page absente : " + memoPage.PAGE + " ou " + memoPage.CODE + " (FS de la carte a renvoyer)")
        webserver.content_close()
        ecranDebitsFonctions.log("MEMO_EQUILIBRAGE_ERREUR: " + memoPage.PAGE + " ou " + memoPage.CODE + " absent !", LOG_LEVEL_ERREUR)
        return
    end
    webserver.content_open(200, "text/html")
    try
        webserver.content_send("<!doctype html><html lang='fr'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width, initial-scale=1'>")
        gestionFileFolder.readFileByLineAndContentSend(memoPage.PAGE)
        webserver.content_send("<script>")
        gestionFileFolder.readFileByLineAndContentSend(memoPage.CODE)
        webserver.content_send("</script></body></html>")
    except .. as e, m
        ecranDebitsFonctions.log("MEMO_EQUILIBRAGE_ERREUR: envoi de la page : " + str(e) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
    end
    webserver.content_close()
end
memoPage.envoiePage = memoPage_envoiePage

# Route GET et POST /equilibrage (controleEcranDebits.web_add_handler)
def memoPage_route(methode)
    import webserver
    import memoPage
    import ecranDebitsFonctions
    var referer = webserver.header("Referer")
    if ((methode == "POST" || referer != nil) && !webserver.check_privileged_access())    return    end
    var args = {}
    for i: 0 .. webserver.arg_size() - 1    args[webserver.arg_name(i)] = webserver.arg(i)    end
    var r = nil
    try
        r = memoPage.traite(methode, args, referer, tasmota.rtc()["local"])
    except .. as e, m
        ecranDebitsFonctions.log("MEMO_EQUILIBRAGE_ERREUR: " + methode + " /equilibrage : " + str(e) + " " + str(m) + " !", LOG_LEVEL_ERREUR)
        r = [500, "{\"erreur\":\"erreur de la carte\"}", memoPage.JSON]
    end
    if (r[2] == "page")    return memoPage.envoiePage()    end
    webserver.content_open(r[0], r[2])
    webserver.content_send(r[1])
    webserver.content_close()
end
memoPage.route = memoPage_route

# Retourne le module lors de l'importation
return memoPage
