# Vue A des debits (lignes a barre) : lignes du tableau des capteurs de la page d'accueil Tasmota, choisie par
# l'utilisateur le 2026-11-29 (maquette outils_docs/debits_page_web/maquettes_page_web.html, modeleA et pied ;
# conception docs/superpowers/specs/2026-11-29-debits-vue-a-design.md).
# COPIE IDENTIQUE dans data/bureau/tasmota32s3-serveur-debits-pac/ et data/bureau/tasmota32s3-ecran-debits-pac/ :
# modifier l'une, recopier l'autre ; banc_debits_vue.py compare les deux octet pour octet.
# Module pur (ni log, ni persist), compile par l'autoexec de chaque carte, appele par la lignesWeb de la carte.
# Styles en ligne seulement et aucune accolade dans la sortie : la page remplace {s} {m} {e} {t} dans le texte recu.

var debitsVue = module("debitsVue")

# Palette de l'ecran 7B (ecranDebitsFonctions.COULEURS) : la page et la dalle disent la meme chose
debitsVue.COULEURS = {"normal": "#E8EDF2", "imprecis": "#FFA53F", "muet": "#FF5A5A", "inconnu": "#5B6B7C", "arret": "#9FB3C8",
                      "bleu": "#3FA7FF", "gris": "#999", "fond": "#3a3a3a"}
debitsVue.NOTES = {"muet": "capteur muet ?", "arret": "arrêt", "inconnu": "pas de mesure"}
# Bandeau de la simulation (plan A2b) : icone « test-tube » de Material Design Icons (Pictogrammers, licence Apache 2.0,
# @mdi/svg 7.4.47), la meme que dans l'en-tete de la dalle du 7B
debitsVue.BANDEAU = '<tr><td colspan=2 style="padding:4px 0 6px"><div style="display:flex;align-items:center;gap:6px;background:#FFA53F;'
    'color:#10161E;border-radius:6px;padding:5px 8px;font-weight:bold"><svg viewBox="0 0 24 24" width="20" height="20" style="flex:none">'
    '<path fill="currentColor" d="M7,2V4H8V18A4,4 0 0,0 12,22A4,4 0 0,0 16,18V4H17V2H7M11,16C10.4,16 10,15.6 10,15C10,14.4 10.4,14 11,14C11.6,14 12,'
    '14.4 12,15C12,15.6 11.6,16 11,16M13,12C12.4,12 12,11.6 12,11C12,10.4 12.4,10 13,10C13.6,10 14,10.4 14,11C14,11.6 13.6,12 13,12M14,7H10V4H14V7Z"/>'
    '</svg>SIMULATION : débits fictifs</div></td></tr>'

# Etat d'une voie v = {"nom", "q" (L/min, nil = sans mesure), "muet", "imprecis"} : meme regle que les etatVoie des cartes
def debitsVue_etat(v)
    var q = v["q"]
    if (q == nil)    return "inconnu"    end
    if (v["muet"])    return "muet"    end
    if (q <= 0)    return "arret"    end
    return v["imprecis"] ? "imprecis" : "normal"
end
debitsVue.etat = debitsVue_etat

# Nombre a virgule, deux decimales : 4.2 -> "4,20"
def debitsVue_virgule(q)
    import string
    return string.tr(string.format("%.2f", q), ".", ",")
end
debitsVue.virgule = debitsVue_virgule

# Nom saisi par l'utilisateur : un '<' casserait le tableau, un '{m}' serait remplace par la page
def debitsVue_echappe(nom)
    import string
    return string.replace(string.replace(string.replace(str(nom), "&", "&amp;"), "<", "&lt;"), "{", "&#123;")
end
debitsVue.echappe = debitsVue_echappe

# Lignes <tr> de la vue A : une par voie (pastille, nom, debit, barre relative a la plus forte voie, part ou note),
# puis le pied (total, releve il y a `age` s (nil : aucun) sur `fenetre` s). `reglages` (facultatif, ecran 7B) : une ligne par
# [titre, cle, texte, cible du -, cible du +] (cible nil : bouton desactive, a la borne), le bouton renvoie dbReg=<cle>:<cible>.
# `simulation` (facultatif) : nil = ni bandeau ni bouton ; true = BANDEAU en tete et bouton « Arrêter la simulation » ; false =
# bouton « Simuler les débits ». Il renvoie dbSimu=off|rampe. Cibles portees par le bouton (un double appui ne s'annule pas), lues par web_sensor
def debitsVue_lignes(voies, fenetre, age, simulation, reglages)
    import string
    import debitsVue
    var c = debitsVue.COULEURS
    var tot = nil
    var connues = 0
    var max = 0
    for v: voies
        var q = v["q"]
        if (q != nil)
            tot = (tot == nil ? 0.0 : tot) + q
            connues += 1
            if (q > max)    max = q    end
        end
    end
    var lignes = simulation ? [debitsVue.BANDEAU] : []
    for v: voies
        var e = debitsVue.etat(v)
        var q = v["q"]
        var part = ((e == "normal" || e == "imprecis") && tot > 0) ? string.format("%d %%", int(q * 100 / tot + 0.5)) : ""
        var note = e == "normal" ? part : (e == "imprecis" ? part + " · imprécis" : debitsVue.NOTES[e])
        var barre = (max > 0 && q != nil && q > 0) ? int(q * 100 / max + 0.5) : 0
        lignes.push(string.format('<tr><td colspan=2 style="padding:5px 0 3px"><div style="display:flex;align-items:baseline;gap:6px">'
            '<span style="width:9px;height:9px;border-radius:50%%;background:%s;flex:none;align-self:center"></span>'
            '<span style="flex:1">%s</span><b style="font-size:1.2em;color:%s">%s</b><span style="color:%s;font-size:.8em">L/min</span></div>'
            '<div style="display:flex;align-items:center;gap:6px;margin-left:15px"><div style="flex:1;height:5px;background:%s;border-radius:3px">'
            '<div style="height:5px;width:%d%%;background:%s;border-radius:3px"></div></div>'
            '<span style="font-size:.72em;color:%s;min-width:6.5em;text-align:right">%s</span></div></td></tr>',
            e == "normal" ? c["bleu"] : c[e], debitsVue.echappe(v["nom"]), e == "normal" ? c["normal"] : c[e],
            q == nil ? "-,--" : debitsVue.virgule(q), c["gris"], c["fond"], barre, e == "imprecis" ? c["imprecis"] : c["bleu"],
            e == "normal" ? c["gris"] : c[e], note))
    end
    var quand = "aucun relevé"
    if (age != nil)
        quand = "relevé il y a " + (age < 120 ? string.format("%d s", age) : string.format("%d min", age / 60)) + " sur " + str(fenetre) + " s"
    end
    lignes.push(string.format('<tr><td colspan=2 style="padding-top:6px;border-top:1px solid #4f4f4f"><div style="display:flex;align-items:baseline">'
        '<b style="flex:1">Total</b><b style="font-size:1.3em">%s</b>&nbsp;<span style="color:%s;font-size:.8em">%s</span></div>'
        '<div style="font-size:.72em;color:%s;text-align:right">%s</div></td></tr>',
        tot == nil ? "-,--" : debitsVue.virgule(tot), c["gris"], (connues > 0 && connues < size(voies)) ? "L/min (partiel)" : "L/min",
        c["gris"], quand))
    for r: (reglages == nil ? [] : reglages)
        lignes.push(string.format('<tr><td colspan=2 style="padding-top:6px"><div style="display:flex;align-items:center;gap:6px">'
            '<span style="flex:1">%s</span>%s<b style="min-width:4.5em;text-align:center">%s</b>%s</div></td></tr>',
            debitsVue.echappe(r[0]), debitsVue.bouton(r[1], r[3], "-"), debitsVue.echappe(r[2]), debitsVue.bouton(r[1], r[4], "+")))
    end
    if (simulation != nil)
        lignes.push(string.format("<tr><td colspan=2 style='padding-top:8px'><button onclick='la(\"&dbSimu=%s\");'%s>%s</button></td></tr>",
            simulation ? "off" : "rampe", simulation ? " style='background:#FFA53F;color:#10161E'" : "", simulation ? "Arrêter la simulation" : "Simuler les débits"))
    end
    return lignes
end
debitsVue.lignes = debitsVue_lignes

# Bouton - ou + d'un reglage : renvoie la page avec dbReg=<cle>:<cible> ; cible nil (borne atteinte) : desactive, sans cible
def debitsVue_bouton(cle, cible, signe)
    var style = "width:2.4em;flex:none" + (cible == nil ? ";opacity:.35" : "")
    if (cible == nil)    return "<button disabled style='" + style + "'>" + signe + "</button>"    end
    return "<button onclick='la(\"&dbReg=" + cle + ":" + str(cible) + "\");' style='" + style + "'>" + signe + "</button>"
end
debitsVue.bouton = debitsVue_bouton

# Retourne le module lors de l'importation
return debitsVue
