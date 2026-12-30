r"""Banc de la carte d'AFFICHAGE des debits (carte tasmota32s3-bureau-ecran-debits-pac) : banc_ecran_debits.be, puis temoins
sur des copies du module des debits, du generique d'ecran, du driver et de l'interface HASPmota.

    python outils_docs/scripts_python/berry/banc_ecran_debits.py

Code de sortie 0 si tout est vert. Ne teste pas la vraie carte : ni le releve ModBus, ni le push, ni HASPmota/LVGL reels
(objets de pages.jsonl simules), ni l'expandeur I2C 0x24 reel (sens du PWM), ni le rendu sur l'ecran (essais sur cartes du
plan debits-deux-cartes, A6 et A8). Les entrees analogiques sont posees a la main comme les range modBus_TasmotaSlaveModBus
(banc_test_modbus.py couvre le releve groupe et la repartition du push).
"""
import os
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

RACINE = Path(__file__).resolve().parents[3]
BERRY = RACINE / ("lib/libesp32/berry/berry.exe" if os.name == "nt" else "lib/libesp32/berry/berry")
BANC = "outils_docs/scripts_python/berry/banc_ecran_debits.be"
CARTE = RACINE / "data/bureau/tasmota32s3-ecran-debits-pac"
MODULE = CARTE / "ecranDebitsFonctions.be"
DRIVER = CARTE / "controleEcranDebits.be"
INTERFACE = CARTE / "ecranHaspmota.be"
GENERIQUE = RACINE / "data" / "fs" / "ecranFonctions.be"
SIMULATION = CARTE / "ecranDebitsSimulation.be"
ACQUISITION = CARTE / "ecranDebitsAcquisition.be"
COURBES = CARTE / "ecranCourbes.be"
COURBE_DEBITS = CARTE / "courbeDebits.be"
AIDE = CARTE / "ecranDebitsAide.be"
VERT = "BANC_ECRAN_DEBITS: OK"
PAGES = CARTE / "pages.jsonl"
ECRAN_JSON = RACINE / "outils_docs/atelier_ecrans/cartes/tasmota32s3-bureau-ecran-debits-pac/ecran.json"
CONF_LV = RACINE / "tasmota/lvgl_berry/tasmota_lv_conf.h"

# Chaque mutant doit rendre le banc rouge : (nom, texte du module, remplacement). Module des debits ecranDebitsFonctions.be :
MUTANTS = [
    ("courbe absente de la liste de l'aide", '["courbe", "courbe <min>",', '["courbe_", "courbe <min>",'),
    ("liste resumee de l'aide demandee a ecranDebitsAide.be", "    if (sujet == nil)\n        return [", "    if (false)\n        return ["),
    ("courbe de la PAC jamais echantillonnee (A9f)", "        eauPac.echantillonne(tasmota.millis())\n", ""),
    ("pression non suivie chaque seconde", "        pressionCircuit.suit(tasmota.millis())\n", ""),
    ("echec de la pression jamais oublie apres un succes", "    if (vu.contains(ou))    vu.remove(ou)    end\n", ""),
    ("echec journalise a chaque appel", "if (vu.find(ou) == msg)", "if (vu.find(\"\") == msg)"),
    ("page d'accueil jamais retablie", '        ecranDebitsFonctions.retabliPression("page d\'accueil")\n', ""),
    ("T° eau PAC jamais retablies", '            ecranDebitsFonctions.retabliPression("T° eau PAC")\n', ""),
    ("courbe de la PAC jamais retablie", '        ecranDebitsFonctions.retabliPression("courbe de la PAC")\n', ""),
    ("T° eau PAC absentes de la page d'accueil (A9f)", "            lp += eauPac.ligneWeb(tasmota.millis())\n", ""),
    ("bit 13 ignore", '"simulation": w != nil && (w & 8192) != 0', '"simulation": false'),
    ("page sans etat de simulation", 'ecranDebitsAcquisition.ageMesure(now), w["simulation"], regl)', "ecranDebitsAcquisition.ageMesure(now), nil, regl)"),
    # Age reel de la mesure (A6j) ; le calcul est teste par MUTANTS_ACQUISITION
    ("dalle : age du releve au lieu de celui de la mesure", "var am = ecranDebitsAcquisition.ageMesure(now)", "var am = age"),
    ("page : age du releve au lieu de celui de la mesure", "ecranDebitsAcquisition.ageMesure(now), w[\"simulation\"]", "ecranDebitsFonctions.age(now), w[\"simulation\"]"),
    ("pastille jugee sur l'age de la mesure", "liaison = age <= 2 * f", "liaison = am <= 2 * f"),
    ("pression avant le Total en simulation", 'ecranDebitsFonctions.NB_VOIES + (w["simulation"] ? 2 : 1)', 'ecranDebitsFonctions.NB_VOIES + 1'),
    ("sous-commande simulation non routee", 'elif (cle == "simulation")', 'elif (cle == "simulation_")'),
    # mesure rapide (A6b) : bit 14, modele, page d'accueil, commande
    ("bit 14 ignore", '"equilibrage": w != nil && (w & 16384) != 0', '"equilibrage": false'),
    ("bit 14 lu sur le bit 13", "(w & 16384) != 0", "(w & 8192) != 0"),
    ("page sans ligne de mesure rapide", 'l.push(ecranDebitsAcquisition.ligneEquilibrage(w["equilibrage"]))', "0"),
    ("ligne de mesure rapide en tete de page", "l.push(ecranDebitsAcquisition.ligneEquilibrage(", "l.insert(0, ecranDebitsAcquisition.ligneEquilibrage("),
    ("ligne de mesure rapide sans l'etat", 'ligneEquilibrage(w["equilibrage"])', "ligneEquilibrage(false)"),
    ("modele sans l'etat de la mesure rapide", 'boutonEquilibrage(w["equilibrage"])', "boutonEquilibrage(false)"),
    ("sous-commande equilibrage non routee", 'elif (cle == "equilibrage")', 'elif (cle == "equilibrage_")'),
    ("centiemes pris pour des L/min", "v == nil ? nil : v / 100.0", "v == nil ? nil : v / 1.0"),
    ("etatConstate ignore", 'e.find("etatConstate") != "valide"', "false"),
    ("fraicheur d'une seule fenetre", 'now - t > 2 * ecranDebitsAcquisition.fenetre()', 'now - t > ecranDebitsAcquisition.fenetre()'),
    ("fraicheur jamais controlee", 'now - t > 2 * ecranDebitsAcquisition.fenetre()', "false"),
    ("fraicheur trop lache (3 fenetres)", 'now - t > 2 * ecranDebitsAcquisition.fenetre()', 'now - t > 3 * ecranDebitsAcquisition.fenetre()'),
    ("fraicheur sur le reglage du 7B, pas sur la duree annoncee", 'now - t > 2 * ecranDebitsAcquisition.fenetre()', 'now - t > 2 * ecranDebitsFonctions.reglage("fenetre")'),
    ("sentinelle affichee comme un debit", "v != modbusFonctions.SENTINELLE_UINT32", "true"),
    ("fenetre sans ses bornes", "    var b = ecranDebitsFonctions.BORNES.find(cle)\n", "    var b = nil\n"),
    ("bit muet decale", "muets.push(w != nil && (w & (1 << i)) != 0)", "muets.push(w != nil && (w & (1 << (i + 1))) != 0)"),
    ("bit imprecis decale", "imprecis.push(w != nil && (w & (1 << (6 + i))) != 0)", "imprecis.push(w != nil && (w & (1 << (7 + i))) != 0)"),
    ("mot d'etats perime cru", 'return {"frais": w != nil,', 'return {"frais": true,'),
    ("voie muette non signalee", 'if (muet)    return {"debit": "muet", "unite": "", "part": "", "barre": 0, "etat": "muet"}    end', ""),
    ("voie inconnue affichee 0", 'if (q == nil)    return {"debit": "-,--", "unite": "L/min", "part": "", "barre": 0, "etat": "inconnu"}    end',
     "if (q == nil)    q = 0.0    end"),
    ("voie a l'arret affichee normale", 'if (q <= 0)    return {"debit": "0,00", "unite": "L/min", "part": "arrêt", "barre": 0, "etat": "arret"}    end', ""),
    ("imprecis non colore", 'imprecis ? "imprecis" : "normal"', '"normal"'),
    ("point decimal au lieu de la virgule", 'string.tr(string.format(fmt, q), ".", ",")', "string.format(fmt, q)"),
    ("total partiel non marque", '(tt[1] < ecranDebitsFonctions.NB_VOIES ? " (partiel)" : "")', '""'),
    ("total sans voie connue", 'var total = "Total inconnu"', 'var total = "Total 0,0 L/min"'),
    ("barre en valeur absolue", "int(q * 100 / max + 0.5)", "int(q * 100 / 5 + 0.5)"),
    ("nom du persist ignore", 'str(ent.find("nom", "Débit " + str(n)))', '"Débit " + str(n)'),
    ("prefixe garde sur la dalle", 'v["nom"] = ecranDebitsFonctions.nomDalle(i + 1)', 'v["nom"] = ecranDebitsFonctions.nomVoie(i + 1)'),
    ("prefixe retire sur la page web", '{"nom": ecranDebitsFonctions.nomVoie(i + 1)', '{"nom": ecranDebitsFonctions.nomDalle(i + 1)'),
    ("numero seul affiche sur la dalle", "str(int(reste)) != reste", "true"),
    ("libelle vide pour « Débit » seul", "size(reste) > 0 &&", ""),
    ("age du premier releve, pas du plus recent", "(t == nil || c > t)", "t == nil"),
    ("releve date du futur compte", "c <= now &&", ""),
    ("pastille toujours verte", '? "vert" : "muet"', '? "vert" : "vert"'),
    ("releve jamais en minutes", "am < 120 ?", "true ?"),
    ("message fenetre a chaque seconde", "if (toutes && !ecranDebitsFonctions.toutesInconnues)", "if (toutes)"),
    ("message fenetre des le demarrage", "ecranDebitsFonctions.toutesInconnues = true   #", "ecranDebitsFonctions.toutesInconnues = false   #"),
    ("message fenetre en erreur", 'acquisition muette ?", LOG_LEVEL_DEBUG)', 'acquisition muette ?", LOG_LEVEL_ERREUR)'),
    ("message fenetre jamais re-arme", "    ecranDebitsFonctions.toutesInconnues = toutes\n",
     "    ecranDebitsFonctions.toutesInconnues = ecranDebitsFonctions.toutesInconnues || toutes\n"),
    ("modele seulement avec un ecran",
     '    var m = ecranDebitsFonctions.modele(tasmota.rtc()["local"])   #',
     '    var m = ecranFonctions.interface == nil ? nil : ecranDebitsFonctions.modele(tasmota.rtc()["local"])   #'),
    ("historique : inconnu trace a 0", "cent.push(q == nil ? nil :", "cent.push(q == nil ? 0 :"),
    ("axe sans minimum de 10 L/min", "hm < 1000 ? 1000 : hm", "hm"),
    ("axe non arrondi", "((courbeDebits.plusGrand() + 199) / 200) * 200", "courbeDebits.plusGrand()"),
    ("fenetre 1 acceptee", '"fenetre": [2, 60, 10, "s"]', '"fenetre": [1, 60, 10, "s"]'),
    ("bouton sans retour dans les bornes", "n + pas < b[0] ? b[0] : (n + pas > b[1] ? b[1] : n + pas)", "n + pas"),
    ("pwmInverse invalide accepte", 'if (arg != "ON" && arg != "OFF")', "if (false)"),
    ("pwmInverse non reapplique", "            persist.save(true)\n            ecranFonctions.etatVeille = nil\n", "            persist.save(true)\n"),
    ("objets neufs non remplis au demarrage", "    ecranDebitsFonctions.ecran()\n    return true", "    return true"),
    # duree de releve et reglages de la page (A6i)
    ("en-tete sans la duree du releve", '+ " sur " + str(f) + " s"', ""),
    ("pastille sur le reglage du 7B", "liaison = age <= 2 * f ?", 'liaison = age <= 2 * ecranDebitsFonctions.reglage("fenetre") ?'),
    ("dalle sur le persist, pas sur l'acquisition", 'return cle == "fenetre" ? ecranDebitsAcquisition.affichee() : ecranDebitsFonctions.reglage(cle)',
     "return ecranDebitsFonctions.reglage(cle)"),
    ("bouton depuis le persist", "ecranDebitsFonctions.cible(cle, ecranDebitsFonctions.courant(cle), pas)",
     "ecranDebitsFonctions.cible(cle, ecranDebitsFonctions.reglage(cle), pas)"),
    ("appui a la borne relaye a l'acquisition", "return c == n ? nil : c", "return c"),
    ("duree jamais demandee a l'acquisition", '    if (cle == "fenetre")    ecranDebitsAcquisition.demandeFenetre(', '    if (false)    ecranDebitsAcquisition.demandeFenetre('),
    ("appuis non regroupes", "differe ? ecranDebitsAcquisition.DELAI_APPUI : 0", "0"),
    ("commande fenetre non relayee", "!ecranDebitsFonctions.fixe(cle, ecranDebitsFonctions.entier(arg), false)",
     "!ecranFonctions.regle(cle, ecranDebitsFonctions.entier(arg), b)"),
    ("commande en differe", "ecranDebitsFonctions.entier(arg), false))", "ecranDebitsFonctions.entier(arg), true))"),
    ("page sans reglages", 'w["simulation"], regl)', 'w["simulation"])'),
    ("bouton + de la page sans la cible bornee", "ecranDebitsFonctions.cible(r[1], n, r[2])])", "n + r[2]])"),
    # duree de la courbe des debits (A9f, maquette B) ; le calcul est teste par MUTANTS_COURBE_DEBITS
    ("fixe accepte une duree de courbe hors liste", '(cle == "courbe" && courbeDebits.DUREES.find(n) == nil) || ', ""),
    ("bouton de la courbe au pas entier", '    if (cle == "courbe")    return courbeDebits.voisine(n, pas)    end\n', ""),
    ("duree affichee lue telle quelle dans le persist", '    if (cle == "courbe")    return courbeDebits.duree()    end', ""),
    ("modele sans etiquettes du temps", ' "axe": courbeDebits.axe(),', ""),
    ("page sans la duree de la courbe", '["Courbe des débits", "courbe", 1], ', ""),
    ("courbe des debits sur l'historique fixe de 30 s", "courbeDebits.echantillonne(cent, tasmota.millis())", "ecranFonctions.echantillonne(cent)"),
    ("reponse de la commande sans la courbe", ', "courbe": courbeDebits.duree()}', "}"),
]
# Temoins du generique d'ecran ecranFonctions.be
MUTANTS_GENERIQUE = [
    ("polices jamais rangees au demarrage", "    ecranFonctions.rangePolices()                # avant l'interface", "    # avant l'interface"),
    ("polices rangees hors de /sd/polices", 'ecranFonctions.POLICES = "/sd/polices/"', 'ecranFonctions.POLICES = "/polices/"'),
    ("dossier des polices jamais cree", "            path.mkdir(ecranFonctions.POLICES[0 .. -2])\n", ""),
    ("/sd jamais cree (carte sans SD)", '            path.mkdir("/sd")\n', ""),
    ("tous les fichiers de la racine pris pour des polices", 'string.endswith(n, ".ttf", true)', "true"),
    ("reglage illisible accepte", 'return (type(v) == "int" && v >= b[0] && v <= b[1]) ? v : b[2]', "return v"),
    ("reglage hors bornes accepte", "v >= b[0] && v <= b[1]", "true"),
    ("bloc du persist ignore", "return (b != nil && modules.contains(b)) ? modules[b] : {}", "return {}"),
    ("borne basse d'un reglage oubliee", "n < b[0] || n > b[1]", "n > b[1]"),
    ("veille sans borne haute", '"veille": [0, 120, 5, "min"]', '"veille": [0, 100000, 5, "min"]'),
    ("reglage non sauve", "    persist.save(true)   # true : modif imbriquee, save() seul n'ecrit rien\n", ""),
    ("reglage non reapplique", "    ecranFonctions.etatVeille = nil\n    return true", "    return true"),
    ("pwmInverse absent = OFF", 'find("pwmInverse", "ON") != "OFF"', 'find("pwmInverse", "OFF") == "ON"'),
    ("extinction coupe aussi l'alimentation de la dalle (EXIO6)", "ecranFonctions.ETEINT = 0xDB", "ecranFonctions.ETEINT = 0x9B"),
    ("tactile laisse en reset (EXIO1)", "ecranFonctions.ALLUME = 0xDF", "ecranFonctions.ALLUME = 0xDD"),
    ("extinction par le PWM", "ok = w.write(x, 0x03, ecranFonctions.ETEINT, 1)", "ok = w.write(x, 0x05, 255, 1)"),
    ("PWM non plafonne a 97 % (ecran noir)", "        r = r > 97 ? 97 : r\n", ""),
    ("PWM ecrit avant les sorties (0x03 l'annule sur le CH32)",
     "        ok = w.write(x, 0x03, ecranFonctions.ALLUME, 1)\n        if (ok)    tasmota.delay(p)    ok = w.write(x, 0x05, r * 255 / 100, 1)    end\n",
     "        ok = w.write(x, 0x05, r * 255 / 100, 1)\n        if (ok)    tasmota.delay(p)    ok = w.write(x, 0x03, ecranFonctions.ALLUME, 1)    end\n"),
    ("trames collees vers le CH32 (pause a 0)", "ecranFonctions.PAUSE_I2C = 10", "ecranFonctions.PAUSE_I2C = 0"),
    ("pas de pause apres la sonde de wire_scan", "    if (ok)    tasmota.delay(p)    end\n", ""),
    ("PWM colle a l'ecriture des sorties", "        if (ok)    tasmota.delay(p)    ok = w.write(x, 0x05,", "        if (ok)    ok = w.write(x, 0x05,"),
    ("100 % borne a 5 % (jamais le plein eclairage)", "        r = r > 97 ? 97 : r\n", "        r = r < 5 ? 5 : (r > 97 ? 97 : r)\n"),
    ("sens du PWM ignore", "ecranFonctions.pwmInverse() ? 100 - pct : pct", "pct"),
    ("gradation a 25 %", "ecranFonctions.GRADATION = 10", "ecranFonctions.GRADATION = 25"),
    ("veille 0 assombrit quand meme", "if (v > 0 && ms >= v)", "if (ms >= v)"),
    ("extinction 0 eteint quand meme", "(x > 0 && ms >= v + x)", "(ms >= v + x)"),
    ("I2C ecrit a chaque appel", "    if (cible == ecranFonctions.etatVeille)    return    end\n", ""),
    ("erreur I2C repetee a chaque essai", "        if (!ecranFonctions.panne)\n            ecranFonctions.panne = true\n", "        if (true)\n            ecranFonctions.panne = true\n"),
    ("echec I2C jamais reessaye (etat memorise quand meme)", "    if (ecranFonctions.lumiere(pct))\n", "    ecranFonctions.etatVeille = cible\n    if (ecranFonctions.lumiere(pct))\n"),
    ("reessai a chaque tic de 250 ms", "    if (a != nil && t >= a && t - a < ecranFonctions.REESSAI)    return    end\n", ""),
    ("reessai jamais temporise (delai 0)", "ecranFonctions.REESSAI = 10000", "ecranFonctions.REESSAI = 0"),
    ("retablissement I2C en erreur", 'luminosite " + str(pct) + " % appliquee !", LOG_LEVEL_DEBUG)', 'luminosite " + str(pct) + " % appliquee !", LOG_LEVEL_ERREUR)'),
    ("retablissement I2C en info", 'luminosite " + str(pct) + " % appliquee !", LOG_LEVEL_DEBUG)', 'luminosite " + str(pct) + " % appliquee !", LOG_LEVEL_INFO)'),
    ("panne jamais effacee", "            ecranFonctions.panne = false\n", ""),
    ("echec I2C sans erreur", 'nouvel essai toutes les 10 s !", LOG_LEVEL_ERREUR)', 'nouvel essai toutes les 10 s !", LOG_LEVEL_DEBUG)'),
    ("persist ecrit a chaque appui", "        tasmota.remove_timer(ecranFonctions.ID_SAUVE)\n        tasmota.set_timer(ecranFonctions.DELAI_SAUVE, ecranFonctions.sauve, ecranFonctions.ID_SAUVE)\n    else\n        persist.save(true)\n    end",
     "        persist.save(true)\n    else\n        persist.save(true)\n    end"),
    ("timer empile a chaque appui (sans remove_timer)", "        tasmota.remove_timer(ecranFonctions.ID_SAUVE)\n", ""),
    ("delai du persist trop court (1 s)", "ecranFonctions.DELAI_SAUVE = 3000", "ecranFonctions.DELAI_SAUVE = 1000"),
    ("timer sans identifiant fixe", "ecranFonctions.sauve, ecranFonctions.ID_SAUVE)", "ecranFonctions.sauve, str(tasmota.millis()))"),
    ("commande differee (ecriture jamais faite)", "    else\n        persist.save(true)\n    end", "    else\n        0\n    end"),
    ("rappel du timer sans ecriture", "    import persist\n    persist.save(true)   # true : modif imbriquee, save() seul n'ecrit rien\nend", "    import persist\nend"),
    ("nom d'etat inconnu ignore en silence", 'raise "attribute_error", "ecranFonctions n\'a pas de " + str(nom)', "return false"),
    ("voile jamais pose", "ecranFonctions.poseVoile(cible < 100)", "ecranFonctions.poseVoile(false)"),
    ("voile hors de layer_sys", "lv.obj(lv.layer_sys())", "lv.obj(nil)"),
    ("voile non cliquable", "            p.set_clickable(true)\n", ""),
    ("veille sans ecran demarre", "    if (ecranFonctions.interface == nil)    return 0    end\n", ""),
    ("interface retenue malgre un echec", "if (itf == nil || !itf.demarre())    return false    end", "if (itf == nil)    return false    end\n    itf.demarre()"),
    ("interface compilee (.bec) ignoree", 'path.exists("/" + n + ".bec") || ', ""),
    ("interface en .be ignoree", ' || path.exists("/" + n + ".be")', ""),
    ("derniere interface retenue au lieu de la premiere", "return demarrage.importeUn(presents[0])", "return demarrage.importeUn(presents[-1])"),
    ("aucune interface sans erreur", 'ecran noir !", LOG_LEVEL_ERREUR)', 'ecran noir !", LOG_LEVEL_DEBUG)'),
    ("deux interfaces sans ligne info", 'retenue (custom_interface_ecran du cenv) !", LOG_LEVEL_INFO)', 'retenue (custom_interface_ecran du cenv) !", LOG_LEVEL_DEBUG)'),
    ("historique : pas de 1 s", "t - a < ecranFonctions.HISTO_PAS", "t - a < 1000"),
    ("historique sans limite", "        l.remove(0)\n", ""),
    ("points de l'historique non comptes", "    ecranFonctions.points = ecranFonctions.points + 1\n", ""),
]
# Temoins de l'interface ecranHaspmota.be
# Temoins de la courbe des debits courbeDebits.be (A9f : duree reglable, moyenne par point)
MUTANTS_COURBE_DEBITS = [
    ("point = derniere valeur, pas la moyenne", "l.push(s[i][1] > 0 ? (s[i][0] + s[i][1] / 2) / s[i][1] : nil)", "l.push(valeurs[i])"),
    ("moyenne sans arrondi", "(s[i][0] + s[i][1] / 2) / s[i][1]", "s[i][0] / s[i][1]"),
    ("lecture de la milliseconde du point comptee dans le suivant", "    if (ms == courbeDebits.debut)    return false    end", ""),
    ("sommes gardees d'un point a l'autre", "        s[i] = [0, 0]\n", ""),
    ("valeur inconnue comptee a 0", "if (valeurs[i] != nil)    s[i][0] += valeurs[i]    s[i][1] += 1    end",
     "s[i][0] += valeurs[i] == nil ? 0 : valeurs[i]    s[i][1] += 1"),
    ("pas fixe de 30 s", "ms - a < d * 60000 / courbeDebits.POINTS", "ms - a < 30000"),
    ("changement de duree sans vidage", "if (d != courbeDebits.dureeVue || ", "if ("),
    ("vidage sans repousser la courbe", "    if (courbeDebits.histo != nil)    courbeDebits.points += courbeDebits.POINTS    end", ""),
    ("pas de point tout de suite apres un vidage", "    courbeDebits.debut = nil\nend", "end"),
    ("duree hors liste acceptee", "return courbeDebits.DUREES.find(d) != nil ? d : courbeDebits.DEFAUT", "return d"),
    ("duree voisine sans borne", "return (i < 0 || i >= size(courbeDebits.DUREES)) ? nil : courbeDebits.DUREES[i]",
     "return courbeDebits.DUREES[i % size(courbeDebits.DUREES)]"),
    ("etiquette du milieu fausse", "courbeDebits.texte(d * 2 / 3)", "courbeDebits.texte(d / 2)"),
    ("heures entieres en « h 00 »", 'd % 60 == 0 ? str(d / 60) + " h" :', "false ? nil :"),
]
# Temoins de l'aide de ReglageEcranDebits (ecranDebitsAide.be)
MUTANTS_AIDE = [
    ("detail de l'aide equilibrage absent", 'if (sujet == "EQUILIBRAGE")', 'if (sujet == "EQUILIBRAGE_")'),
    ("detail de l'aide courbe absent", 'if (sujet == "COURBE")', 'if (sujet == "COURBE_")'),
]
MUTANTS_INTERFACE = [
    ("dalle : bouton bleu selon le libelle (bleu perdu pendant une demande)", 'var rap = m["equilibrage"].find("actif", false)', 'var rap = m["equilibrage"]["bouton"] == "Arrêter la mesure rapide"'),
    ("chemin de pages.jsonl hors de /json/", 'ecranHaspmota.PAGES = "/json/pages.jsonl"', 'ecranHaspmota.PAGES = "/pages.jsonl"'),
    ("7e ligne de la page 1 jamais ecrite (pression, A9e)", "    pressionCircuit.ecrit(e, tasmota.millis())\n", ""),
    # Limite Berry de Tasmota (USE_BERRY_TIMEOUT, 4 s par appel) : haspmota.start(PAGES) la depassait (6,8 s, plantage, A9d)
    ("HASPmota demarre sur tout pages.jsonl d'un coup", "haspmota.start(ecranHaspmota.AMORCE)", "haspmota.start(ecranHaspmota.PAGES)"),
    ("analyse sans tasmota.yield", "if (nb % 20 == 0)    tasmota.yield()    tasmota.delay(0)    end    ", ""),
    ("yield sans delay dans l'analyse (chien de garde non nourri)", "tasmota.yield()    tasmota.delay(0)    end", "tasmota.yield()    end"),
    ("yield sans delay avant HASPmota.start", "tasmota.yield()    tasmota.delay(0)    haspmota.start(", "tasmota.yield()    haspmota.start("),
    ("tasmota.yield toutes les 40 lignes", "nb % 20 == 0", "nb % 40 == 0"),
    ("ecran absent : pas de test d'affichage", "if (!display.started())", "if (false)"),
    ("tout reecrit chaque seconde", "    if (ecranHaspmota.cache.find(cle) == val)    return    end\n", ""),
    ("cache garde sur des objets neufs", "        ecranHaspmota.cache = {}    # objets neufs : tout reecrire\n", ""),
    ("bouton sur l'appui (down)", '    import ecranDebitsFonctions\n    if (valeur != "up")    return    end\n', '    import ecranDebitsFonctions\n'),
    ("navigation sur l'appui (down)", '    if (valeur != "up")    return    end\n    var id = string.tolower(string.split(declencheur, "#")[1])\n    var a = ',
     '    var id = string.tolower(string.split(declencheur, "#")[1])\n    var a = '),
    ("navigation animee (glissement HASPmota)", "haspmota.page_show(a, 0, 0)", "haspmota.page_show(a)"),
    # Menu sandwich (plan menu-sandwich-ecrans A7) : relever, colorer et fermer, c'est ecranMenu.be (banc_ecran_menu.py)
    ("menu non demarre", "ecranMenu.demarre({})", "0"),
    ("menu jamais affiche (tuile active, fermeture a 6 s)", "ecranMenu.affiche()", "0"),
    ("menu affiche apres la premiere ecriture (une exception de l'interface empecherait la fermeture a 6 s)",
     "    ecranMenu.affiche()                # en premier : une exception plus bas n'empeche pas la fermeture a 6 s (le menu garde les siennes)\n"
     "    var e = ecranHaspmota.ecris\n    var c = ecranDebitsFonctions.COULEURS\n    e(\"p0b2\", \"bg_color\", c[m[\"liaison\"]])\n",
     "    var e = ecranHaspmota.ecris\n    var c = ecranDebitsFonctions.COULEURS\n    e(\"p0b2\", \"bg_color\", c[m[\"liaison\"]])\n"
     "    ecranMenu.affiche()\n"),
    ("navigue cherche encore dans les tuiles du menu", "var a = ecranHaspmota.SAUTS.find(id)",
     'import ecranMenu    var a = ecranHaspmota.SAUTS.find(id, ecranMenu.etat()["tuiles"].find(id))'),
    ("bouton + qui diminue", '"p3b24": ["fenetre", 1]', '"p3b24": ["fenetre", -1]'),
    ("regles des boutons non declarees", '            tasmota.add_rule("hasp#" + id + "#event", ecranHaspmota.bouton, "ecranHaspmota")\n', ""),
    ("barre imprecise en bleu", 'v["etat"] == "imprecis" ? c["imprecis"] : c["bleu"]', 'c["bleu"]'),
    ("nom jamais colore", 'var nom = (v["etat"] == "normal" || v["etat"] == "arret") ? c["normal"] : col', 'var nom = c["normal"]'),
    ("page Reglages sans luminosite", '    e("p3b43", "text", r["luminosite"])\n', ""),
    ("bandeau de simulation jamais opaque", 'e("p0b6", "bg_opa", s["opa"])', 'e("p0b6", "bg_opa", 0)'),
    ("bouton de simulation sans libelle", '    e("p3b52", "text", s["bouton"])\n', ""),
    ("bouton de simulation jamais orange", 'sim ? c["imprecis"] : "#1F2B38"', '"#1F2B38"'),
    ("regle du bouton a commande absente", 'tasmota.add_rule("hasp#" + id + "#event", ecranHaspmota.commande, "ecranHaspmota")', "0"),
    ("commande lancee a l'appui (down)", '    if (valeur != "up")    return    end\n    var c = ecranHaspmota.COMMANDES', '    var c = ecranHaspmota.COMMANDES'),
    ("commande du bouton sans boolMute", "tasmota.cmd(c, boolMute)", "tasmota.cmd(c)"),
    ("contour des barres jamais ecrit", '"border_color", v["etat"] == "normal"', '"border_color_", v["etat"] == "normal"'),
    ("contour bleu a l'arret", '(v["etat"] == "arret" ? c["inconnu"] : col)', "col"),
    # bouton de la mesure rapide (A6b)
    ("bouton de mesure rapide sans libelle", '    e("p3b62", "text", m["equilibrage"]["bouton"])\n', ""),
    ("bouton de mesure rapide jamais bleu", 'rap ? c["bleu"] : "#1F2B38"', '"#1F2B38"'),
    ("texte du bouton de mesure rapide jamais sombre", 'rap ? "#10161E" : c["normal"]', 'c["normal"]'),
    ("commande de la mesure rapide non declaree", ', "p3b62": "ReglageEcranDebits equilibrage"', ""),
    ("commande de la mesure rapide vers la simulation", '"p3b62": "ReglageEcranDebits equilibrage"', '"p3b62": "ReglageEcranDebits simulation"'),
    # voiles de veille orphelins et glissement entre pages (relecture du 2026-12-12)
    ("purge des voiles arretee avant le premier enfant", "range(sys.get_child_count() - 1, 0, -1)", "range(sys.get_child_count() - 1, 1, -1)"),
    ("voile suivi efface aussi", "if (o._p != vp && o.has_flag(", "if (o.has_flag("),
    ("curseur non cliquable efface aussi", "o._p != vp && o.has_flag(lv.OBJ_FLAG_CLICKABLE)", "o._p != vp"),
    ("purge des voiles sans try propre (un echec arrete le demarrage)", 'except .. as er, msg    ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: voiles',
     'except .. as er, msg    raise er, msg    ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: voiles'),
    ("pose des gestes sans try propre (un echec arrete le demarrage)", 'except .. as er, msg    ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: glissement',
     'except .. as er, msg    raise er, msg    ecranDebitsFonctions.log("ECRAN_HASPMOTA_ERREUR: glissement'),
    ("glissement sans wait_release (le bouton touche recoit son up)", "    ind.wait_release()\n", ""),
    ("geste pose aussi sur la page 0", "if (p.id() != 0)    p._lv_scr", "if (true)    p._lv_scr"),
    ("glissement menu ouvert", ' || e["etat"] != 0)    return    end', ")    return    end"),
    ("echec de la purge des voiles en debug (charte : un echec se logue en erreur)",
     'non retires : " + str(er) + " " + str(msg) + " !", LOG_LEVEL_ERREUR)', 'non retires : " + str(er) + " " + str(msg) + " !", LOG_LEVEL_DEBUG)'),
    ("echec de la pose des gestes en debug (charte : un echec se logue en erreur)",
     'non pose : " + str(er) + " " + str(msg) + " !", LOG_LEVEL_ERREUR)', 'non pose : " + str(er) + " " + str(msg) + " !", LOG_LEVEL_DEBUG)'),
]
# Temoins de la page Courbes (ecranCourbes.be, A9f : liste, cases, 9 series)
MUTANTS_COURBES = [
    ("series des debits sur l'axe secondaire", "lv.CHART_AXIS_PRIMARY_Y))    end", "lv.CHART_AXIS_SECONDARY_Y))    end"),
    ("pression sur l'axe principal", "i == 2 ? lv.CHART_AXIS_SECONDARY_Y : lv.CHART_AXIS_PRIMARY_Y", "lv.CHART_AXIS_PRIMARY_Y"),
    ("pastilles des points gardees", "    o.set_style_size(0, 0, lv.PART_INDICATOR)\n", ""),
    ("historique entier repousse a chaque seconde", 'var n = m["points"] - ecranCourbes.points', 'var n = m["points"]'),
    ("points de la PAC repousses a chaque seconde", "n = eauPac.points - ecranCourbes.pointsPac", "n = eauPac.points"),
    ("trou de la courbe trace a 0", "v == nil ? lv.CHART_POINT_NONE : v", "v == nil ? 0 : v"),
    ("axe des debits fige", '        if (ecranCourbes.liste == 0)    o.set_axis_range(lv.CHART_AXIS_PRIMARY_Y, 0, m["courbeMax"])    end\n', ""),
    ("axe des debits applique en liste PAC", "if (ecranCourbes.liste == 0)    o.set_axis_range", "if (true)    o.set_axis_range"),
    ("axe principal non change a la liste PAC", "var haut = l == 1 ? ecranCourbes.MAX_C : ecranCourbes.courbeMax", "var haut = ecranCourbes.courbeMax"),
    ("serie de l'autre liste visible", "(i < 6 ? 0 : 1) != l || !ecranCourbes.cases[l][k]", "!ecranCourbes.cases[l][k]"),
    ("case decochee sans effet sur la serie", "(i < 6 ? 0 : 1) != l || !ecranCourbes.cases[l][k]", "(i < 6 ? 0 : 1) != l"),
    ("case basculee a l'appui (down)", '    if (valeur != "up")    return    end\n    var id', "    var id"),
    ("case d'une ligne cachee acceptee", "if (k < 0 || k >= size(c))    return    end", "if (k < 0 || k >= 6)    return    end"),
    ("liste sur un autre evenement que changed", 'valeur.find("event") == "changed" ? valeur.find("val")', 'true ? valeur.find("val")'),
    ("cases gardees d'un demarrage a l'autre", "    ecranCourbes.cases = [[true, true, true, true, true, true], [true, true, true]]\n    ecranCourbes.series = nil", "    ecranCourbes.series = nil"),
    ("case decochee encore pleine", "coche ? coul : ecranCourbes.FOND", "coul"),
    ("nom d'une serie masquee non eteint", "coche ? couleurNom : ecranCourbes.ETEINT", "couleurNom"),
    ("lignes 4 a 6 visibles en liste PAC", '    for k: 1 .. 4    e(b + str(k), "hidden", nom == nil)    end\n', ""),
    ("axe des bar toujours cache", 'e("p2b" + str(k), "hidden", l == 0)', 'e("p2b" + str(k), "hidden", true)'),
    ("liste jamais relevee (regle absente)", 'tasmota.add_rule("hasp#p2b5", ecranCourbes.choisit, "ecranHaspmota")', "0"),
    ("page Courbes sans debit", "v[\"debit\"], c[v[\"etat\"]], v[\"unite\"]", "\"\", c[v[\"etat\"]], v[\"unite\"]"),
]
# Temoins du driver controleEcranDebits.be
MUTANTS_DRIVER = [
    ("SENSOR : entrees fictives de l'acquisition publiees en simulation", "        global.modbusEsclaveFictif = def (nom)", "        var _ignore = def (nom)"),
    ("dbEq, dbSimu, dbReg sans controle du Referer", "|| self.memeSite()", "|| true"),
    ("Referer a faux prefixe accepte (hote sans /)", 'string.find(r, "http://" + h + "/") == 0', 'string.find(r, "http://" + h) == 0'),
    ("commande non declaree", 'tasmota.add_cmd("ReglageEcranDebits", ecranDebitsFonctions.reglageEcranDebits)', ""),
    ("pression du circuit non abonnee (A9e)", "            pressionCircuit.abonne()\n", ""),
    ("bloc du persist non pose", '        ecranFonctions.bloc = "ecranDebits"    # reglages de l\'ecran : modules.ecranDebits du persist\n', ""),
    ("interface non chargee", '            ecranDebitsFonctions.demarreEcran(ecranFonctions.charge(["ecranHaspmota", "ecranLvgl"]))\n', ""),
    ("LVGL prioritaire quand les deux sont la", '["ecranHaspmota", "ecranLvgl"]', '["ecranLvgl", "ecranHaspmota"]'),
    ("ecran non rafraichi chaque seconde", "            ecranDebitsFonctions.ecran()\n            self.retabli", "            0\n            self.retabli"),
    ("log info dans every_second", "            ecranDebitsFonctions.ecran()\n            self.retabli",
     "            ecranDebitsFonctions.ecran()\n            ecranDebitsFonctions.log('ECRAN_DEBITS: tic !', LOG_LEVEL_INFO)\n            self.retabli"),
    ("every_250ms sans try", "        try\n            ecranFonctions.suitVeille()", "        if true\n            ecranFonctions.suitVeille()"),
    ("erreur du driver a chaque tic", "        if (self.echecs.find(cle) == msg)    return    end\n", ""),
    ("message change ignore (erreur memorisee une fois)", "        self.echecs[cle] = msg\n", ""),
    # pas « 0 && f(...) » en instruction : le berry.exe des bancs boucle dessus (constate le 2026-11-11)
    ("retablissement jamais signale", 'ecranDebitsFonctions.log("CONTROLE_ECRAN_DEBITS: " + texte + " retabli !", LOG_LEVEL_DEBUG)', "0"),
    ("retablissement en erreur", 'texte + " retabli !", LOG_LEVEL_DEBUG)', 'texte + " retabli !", LOG_LEVEL_ERREUR)'),
    ("retablissement repete a chaque tic", "        self.echecs.remove(cle)\n", ""),
    ("veille non suivie", "        ecranFonctions.suitVeille()\n", ""),
    ("bouton de simulation de la page ignore", "                ecranDebitsSimulation.commande(s)\n", ""),
    ("dbSimu quelconque relaye", 'if (ok && (s == "rampe" || s == "off"))', "if (ok && s != nil)"),
    ("bouton de mesure rapide de la page ignore", "                ecranDebitsAcquisition.equilibre(q)\n", ""),
    ("dbEq quelconque relaye", 'if (ok && (q == "on" || q == "off"))', "if (ok && q != nil)"),
    ("boutons de reglage de la page ignores", "                ecranDebitsFonctions.fixe(r[0], ecranDebitsFonctions.entier(r[1]), true)\n", ""),
    ("dbReg : duree de la courbe ignoree", 'r[0] == "courbe" || ', ""),
    ("dbReg : cle hors de la dalle acceptee", '(r[0] == "fenetre" || r[0] == "courbe" || r[0] == "veille" || r[0] == "luminosite")', "true"),
    ("dbReg : persist ecrit a chaque clic", "ecranDebitsFonctions.entier(r[1]), true)", "ecranDebitsFonctions.entier(r[1]), false)"),
]
# Temoins de la simulation vue du 7B ecranDebitsSimulation.be
MUTANTS_SIMULATION = [
    ("bandeau au repos recree a chaque appel", "    if (!sim)    return ecranDebitsSimulation.REPOS    end", '    if (!sim)    return {"opa": 0, "icone": "", "texte": "", "bouton": "Simuler les débits"}    end'),
    ("cible inversee", '["simulation"] ? "off" : "rampe"', '["simulation"] ? "rampe" : "off"'),
    ("cible quelconque acceptee", 'if (cible != "rampe" && cible != "off")', "if (false)"),
    ("simulation jamais relayee", 'ecranDebitsAcquisition.relaie("simulation tous " + cible, 0, "ecranDebitsSimulation")', "0"),
    ("bandeau sans icone", '"icone": ecranDebitsSimulation.ICONE', '"icone": ""'),
    ("bandeau sans releve", '"SIMULATION · " + releve', '"SIMULATION"'),
]
# Temoins du relais HTTP et de la duree de releve ecranDebitsAcquisition.be (A2b, A6i)
MUTANTS_ACQUISITION = [
    ("mesure rapide : ordre refuse par l'acquisition, « demandée » gardee 30 s", 'if (!ok && string.find(commande, "equilibrage") == 0)', "if (false)"),
    ("mesure rapide : demande jamais close par le bit 14", "if (q != nil && (q[0] == actif || ", "if (q != nil && (false || "),
    ("mesure rapide : demande jamais abandonnee", "tasmota.millis() - q[1] > ecranDebitsAcquisition.ATTENTE_MS))", "false))"),
    ("mesure rapide : demande posee meme si le relais echoue", 'demandeEq = ok ? [cible == "on", tasmota.millis()] : nil', 'demandeEq = [cible == "on", tasmota.millis()]'),
    ("A6j : changement de numero jamais date", "ecranDebitsAcquisition.numeroVu)    ecranDebitsAcquisition.mesureA = c", "ecranDebitsAcquisition.numeroVu)    ecranDebitsAcquisition.mesureA = nil"),
    ("A6j : mesure datee a la lecture, pas a la reception", "ecranDebitsAcquisition.mesureA = c    end", "ecranDebitsAcquisition.mesureA = now    end"),
    ("A6j : heure de mesure future acceptee", "(t == nil || t > now ||", "(t == nil ||"),
    ("A6j : heure de mesure d'avant le NTP acceptee", " || now - t > 86400)", ")"),
    ("A6j : premiere lecture datee comme un changement", "if (ecranDebitsAcquisition.numeroVu != nil && n != ", "if (n != "),
    ("A6j : numero lu sur les bits de la duree", "var n = (v >> 22) & 0x3F", "var n = (v >> 16) & 0x3F"),
    ("envoi immediat (dans le toucher)", "tasmota.set_timer(delai, def () ecranDebitsAcquisition.envoie(ip[0], commande) end, id)",
     "ecranDebitsAcquisition.envoie(ip[0], commande)"),
    ("IP inconnue non signalee", "    if (ip == nil)\n", "    if (false)\n"),
    ("esclave du persist ignore", "modbusFonctions.ipDe(esclave)", "modbusFonctions.ipDe(2)"),
    ("code HTTP ignore", "ok = code == 200", "ok = true"),
    ("double appui empile deux envois", "    tasmota.remove_timer(id)\n", ""),
    ("webclient non ferme", "    try    w.close()    except .. end\n", ""),
    ("delais au-dela des 4 s d'un appel Berry", "w.set_timeouts(2000, 1500)", "w.set_timeouts(2000, 2000)"),
    ("espaces non encodes dans l'URL", 'string.replace(commande, " ", "%20")', "commande"),
    ("duree annoncee ignoree", '    return a != nil ? a : ecranDebitsFonctions.reglage("fenetre")', '    return ecranDebitsFonctions.reglage("fenetre")'),
    ("bits de la duree decales", "var f = (v >> 16) & 0x3F", "var f = (v >> 17) & 0x3F"),
    ("duree hors 2 a 60 s acceptee", "return (f >= 2 && f <= 60) ? f : nil", "return f > 0 ? f : nil"),
    ("demande jamais close", "        ecranDebitsAcquisition.demande = nil\n        d = nil\n", ""),
    ("demande close sans confirmation", "d[0] == ecranDebitsAcquisition.annoncee() ||", "true ||"),
    ("demande sans delai d'abandon", " || tasmota.millis() - d[1] > ecranDebitsAcquisition.ATTENTE_MS", ""),
    ("demande gardee sur echec du relais", "    ecranDebitsAcquisition.demande = nil\n    return false\nend", "    return false\nend"),
    # mesure rapide (A6b)
    ("mesure rapide : cible inversee", '["equilibrage"] ? "off" : "on"', '["equilibrage"] ? "on" : "off"'),
    ("mesure rapide : cible quelconque acceptee", 'if (cible != "on" && cible != "off")', "if (false)"),
    ("mesure rapide : cible en majuscules refusee", "var cible = string.tolower(str(arg))", "var cible = str(arg)"),
    ("mesure rapide : bascule envoyee sans cible", 'relaie("equilibrage " + cible, 0, "ecranDebitsEquilibrage")', 'relaie("equilibrage", 0, "ecranDebitsEquilibrage")'),
    ("mesure rapide : jamais relayee", 'var ok = ecranDebitsAcquisition.relaie("equilibrage " + cible, 0, "ecranDebitsEquilibrage")', "var ok = true"),
    ("mesure rapide : echec du relais cache", "    return ok\nend\necranDebitsAcquisition.equilibre", "    return true\nend\necranDebitsAcquisition.equilibre"),
    ("mesure rapide : cible refusee sans erreur", "attendu !\", LOG_LEVEL_ERREUR)\n        return false", "attendu !\", LOG_LEVEL_DEBUG)\n        return false"),
    ("mesure rapide : libelle du bouton inverse", 'actif ? "Arrêter la mesure rapide" : "Lancer la mesure rapide"', 'actif ? "Lancer la mesure rapide" : "Arrêter la mesure rapide"'),
    ("mesure rapide : ligne toujours vers dbEq=on", 'actif ? "off" : "on", actif ?', '"on", actif ?'),
    ("mesure rapide : ligne jamais bleue", 'actif ? " style=\'background:#3FA7FF;color:#10161E\'" : ""', '""'),
]


def lance_berry(dossier, module="-", driver="-", interface="-", generique="-", simulation="-", acquisition="-", courbes="-",
                courbe="-", aide="-"):
    args = [str(BERRY), BANC, str(dossier), str(module), str(driver), str(interface), str(generique), str(simulation), str(acquisition),
            "-", str(courbes), str(courbe), str(aide)]
    try:
        r = subprocess.run(args, cwd=RACINE, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120,
                           stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        return "BLOQUE : berry.exe arrete apres 120 s"    # jamais le mot du vert : un mutant qui boucle compte rouge
    return r.stdout + r.stderr


def fautes_polices(pages, conf, carte):
    """Fautes de police de pages.jsonl : chaque text_font est soit une taille de robotocondensed COMPILEE
    (`#define ROBOTOCONDENSED_REGULAR_<n>_LATIN1 1` de tasmota_lv_conf.h, sinon parse_font de HASPmota cherche roboto.ttf a la
    racine et garde la police du theme), soit "A:sd/polices/<nom>.ttf-<n>" dont la TTF est dans le dossier de la carte (rangee
    au demarrage par ecranFonctions.rangePolices ; sans / apres A: : lvbe_fopen l'ajoute)."""
    compilees = {int(n) for n in re.findall(r"^#define ROBOTOCONDENSED_REGULAR_(\d+)_LATIN1\s+1\b", conf, re.M)}
    fautes = []
    for i, l in enumerate(pages.splitlines(), 1):
        f = json.loads(l).get("text_font") if l.strip() else None
        if isinstance(f, int) and f not in compilees:
            fautes.append(f"ligne {i} : taille {f} non compilee")
        elif isinstance(f, str):
            m = re.fullmatch(r"A:sd/polices/([^/]+\.ttf)-(\d+)", f)
            if not (m and (carte / m.group(1)).is_file()):
                fautes.append(f"ligne {i} : {f} (forme ou TTF absente du dossier de la carte)")
    return fautes


def controle_polices(tmp):
    pages = PAGES.read_text(encoding="utf-8")
    conf = CONF_LV.read_text(encoding="utf-8", errors="replace")
    fautes = fautes_polices(pages, conf, CARTE)
    ttf = sum('"text_font":"A:sd/polices/' in l for l in pages.splitlines())
    print(f"--- polices de pages.jsonl : {ttf} objets en TTF, fautes : {fautes or 'aucune'}")
    ok = not fautes and ttf > 0
    (tmp / "sans_ttf").mkdir()
    for nom, args in [
        ("taille 36 pretendue compilee", (pages.replace('"A:sd/polices/RobotoCondensed-Regular.ttf-36"', "36"), conf, CARTE)),
        ("chemin A:/sd/ (double / dans lv_zip_ufsp)", (pages.replace('"A:sd/polices/', '"A:/sd/polices/'), conf, CARTE)),
        ("TTF absente du dossier de la carte", (pages, conf, tmp / "sans_ttf")),
        # 16 : seule taille entiere encore servie par pages.jsonl (axe de la courbe) depuis les noms en TTF 20 du 2026-11-29
        ("taille 16 non compilee (tasmota_lv_conf.h relu)", (pages, conf.replace("ROBOTOCONDENSED_REGULAR_16_LATIN1  1",
                                                                                  "ROBOTOCONDENSED_REGULAR_16_LATIN1  0"), CARTE)),
    ]:
        rouge = bool(fautes_polices(*args))
        print(f"  {'OK   ' if rouge else 'ECHEC'} polices : {nom}")
        ok = ok and rouge
    return ok


def ecarts_modele(lues, section):
    """Cles rendues par ecranDebitsFonctions.modele() (ligne MODELE_CLES du .be) contre la section `modele` de ecran.json."""
    return [f"manque dans ecran.json : {c}" for c in sorted(lues - section)] + [f"en trop dans ecran.json : {c}" for c in sorted(section - lues)]


def longueurs_decrites(modele):
    """{liste: longueur} d'une section modele : `voies[].debit` -> `voies[]`, une liste feuille -> sa cle."""
    return {(x["cle"].split("[]")[0] + "[]" if "[]" in x["cle"] else x["cle"]): x["longueur"] for x in modele if "longueur" in x}


def chevauchements(pages, page):
    """Couples d'objets de `page` (id != 0) qui se recouvrent, et objets qui sortent de la dalle 1024 x 600 par le bas."""
    objs = [j for j in (json.loads(l) for l in pages.splitlines() if l.strip()) if j.get("page") == page and j.get("id") and "x" in j]
    ecarts = [f"{o['id']} sort de la dalle" for o in objs if o["y"] + o["h"] > 600 or o["x"] + o["w"] > 1024]
    for i, a in enumerate(objs):
        for b in objs[i + 1:]:
            if a["x"] < b["x"] + b["w"] and b["x"] < a["x"] + a["w"] and a["y"] < b["y"] + b["h"] and b["y"] < a["y"] + a["h"]:
                ecarts.append(f"{a['id']} recouvre {b['id']}")
    return ecarts


def controle_page3():
    """Page 3 (Reglages) : 6 lignes au pas de 86 px (releve, courbe, veille, luminosite, simulation, mesure rapide ; maquette B du
    2026-12-08), rien ne se recouvre."""
    pages = PAGES.read_text(encoding="utf-8")
    objs = {j["id"]: j for j in (json.loads(l) for l in pages.splitlines() if l.strip()) if j.get("page") == 3 and j.get("id")}
    ys = [objs[i]["y"] for i in (22, 72, 32, 42, 52, 62) if i in objs]
    pas = [b - a for a, b in zip(ys, ys[1:])]
    ecarts = chevauchements(pages, 3)
    ok = len(ys) == 6 and pas == [86] * 5 and not ecarts and objs[62]["text"] == "Lancer la mesure rapide"
    print(f"--- page 3 de pages.jsonl : boutons de lignes a y={ys}, pas {pas}, chevauchements : {ecarts or 'aucun'}")
    # temoins : la derniere ligne reculee sur la precedente, ou poussee hors de la dalle
    haut = pages.replace('"id":62,"obj":"btn","x":520,"y":502', '"id":62,"obj":"btn","x":520,"y":450')
    bas = pages.replace('"id":62,"obj":"btn","x":520,"y":502', '"id":62,"obj":"btn","x":520,"y":560')
    for nom, texte in [("ligne 6 sur la simulation", haut), ("ligne 6 hors de la dalle", bas)]:
        rouge = texte != pages and bool(chevauchements(texte, 3))
        print(f"  {'OK   ' if rouge else 'ECHEC'} page 3 : {nom}")
        ok = ok and rouge
    return ok


def controle_modele(sortie):
    m = re.search(r"^MODELE_CLES: (.+)$", sortie, re.M)
    lues = set(m.group(1).split(",")) if m else set()
    n = re.search(r"^MODELE_LONGUEURS: (.+)$", sortie, re.M)
    rendues = {k: int(v) for k, v in (e.split("=") for e in n.group(1).split(","))} if n else None
    modele = json.loads(ECRAN_JSON.read_text(encoding="utf-8"))["modele"]
    section = [x["cle"] for x in modele]
    ecarts = ecarts_modele(lues, set(section))
    if rendues != longueurs_decrites(modele):
        ecarts.append(f"longueurs : rendues {rendues}, decrites {longueurs_decrites(modele)}")
    print(f"--- section modele de ecran.json : {len(lues)} cles rendues, {len(section)} decrites, ecarts : {ecarts or 'aucun'}")
    ok = bool(lues) and not ecarts and len(section) == len(set(section))
    faux = longueurs_decrites([{**x, "longueur": 5} if "longueur" in x else x for x in modele])
    rouge = rendues != faux
    print(f"  {'OK   ' if rouge else 'ECHEC'} modele : longueur de liste fausse dans la section")
    ok = ok and rouge
    for nom, section_t in [("cle retiree de la section", set(section) - {"voies[].debit"}),
                           ("cle inventee dans la section", set(section) | {"voies[].couleur"}),
                           ("modele non rendu (ligne MODELE_CLES absente)", set(section))]:
        rouge = bool(ecarts_modele(set() if "non rendu" in nom else lues, section_t))
        print(f"  {'OK   ' if rouge else 'ECHEC'} modele : {nom}")
        ok = ok and rouge
    return ok


def temoins(tmp, source, mutants, genre, lance):
    texte = source.read_text(encoding="utf-8").replace("\r\n", "\n")
    ok = True
    for i, (nom, avant, apres) in enumerate(mutants):
        if texte.count(avant) != 1:
            print(f"  ECHEC temoin « {nom} » : texte absent ou ambigu ({genre})")
            ok = False
            continue
        d = tmp / f"{genre}{i}"
        d.mkdir()
        copie = d / "mutant.be"
        copie.write_text(texte.replace(avant, apres), encoding="utf-8")
        rouge = VERT not in lance(d, copie)
        print(f"  {'OK   ' if rouge else 'ECHEC'} {genre} : {nom}")
        ok = ok and rouge
    return ok


def main():
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        (tmp / "banc").mkdir()
        sortie = lance_berry(tmp / "banc")
        print("\n".join(l for l in sortie.splitlines() if not l.startswith(("  OK", "MODELE_"))))
        print(f"  ({sum(l.startswith('  OK') for l in sortie.splitlines())} verifications OK)")
        ok = VERT in sortie
        ok = controle_polices(tmp) and ok
        ok = controle_page3() and ok
        ok = controle_modele(sortie) and ok
        print("--- Temoins (chaque mutant doit etre rouge)")
        ok = temoins(tmp, MODULE, MUTANTS, "module", lambda d, c: lance_berry(d, c)) and ok
        ok = temoins(tmp, DRIVER, MUTANTS_DRIVER, "driver", lambda d, c: lance_berry(d, "-", c)) and ok
        ok = temoins(tmp, INTERFACE, MUTANTS_INTERFACE, "interface", lambda d, c: lance_berry(d, "-", "-", c)) and ok
        ok = temoins(tmp, GENERIQUE, MUTANTS_GENERIQUE, "generique", lambda d, c: lance_berry(d, "-", "-", "-", c)) and ok
        ok = temoins(tmp, SIMULATION, MUTANTS_SIMULATION, "simulation", lambda d, c: lance_berry(d, "-", "-", "-", "-", c)) and ok
        ok = temoins(tmp, ACQUISITION, MUTANTS_ACQUISITION, "acquisition", lambda d, c: lance_berry(d, "-", "-", "-", "-", "-", c)) and ok
        ok = temoins(tmp, COURBES, MUTANTS_COURBES, "courbes", lambda d, c: lance_berry(d, "-", "-", "-", "-", "-", "-", c)) and ok
        ok = temoins(tmp, COURBE_DEBITS, MUTANTS_COURBE_DEBITS, "courbeDebits",
                     lambda d, c: lance_berry(d, "-", "-", "-", "-", "-", "-", "-", c)) and ok
        ok = temoins(tmp, AIDE, MUTANTS_AIDE, "aide", lambda d, c: lance_berry(d, "-", "-", "-", "-", "-", "-", "-", "-", c)) and ok
    print("BANC_ECRAN_DEBITS (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
