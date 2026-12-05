"""Sonde Chrome de la vue interieure du garage (voletsInterieur.js du P4, plan garage-interieur-plateformes A1).

UTILISATION (a la main ; aucun pio, aucune carte ; Chrome tourne ~20 s)
    %USERPROFILE%\\.platformio\\penv\\Scripts\\python.exe outils_docs/scripts_python/outils_pc/test_volets_interieur_chrome.py
        [--js-interieur FICHIER] [--capture DOSSIER]
Code de sortie 0 = vert. --js-interieur : eprouve FICHIER au lieu de data/garage/tasmota32p4-serveur-modbus/voletsInterieur.js
(temoin : copie sans le garde de interieur.activation -> scenario « OFF » rouge). Reprend le client DevTools, le serveur et le
montage de test_volets_chrome.py (meme dossier) ; Chrome tue en fin de sonde, meme en echec (profil sonde_interieur_*).

Montage : la page imite l'accueil du P4 : curseur s271 du VR1 (porte du garage, inverse 1), puis l'ajout de
data/fs/vrPages.be::accueil tel quel (div vf, window.VOLETS avec la cle interieur, volets.js puis voletsInterieur.js, chacun dans
son script). Page « p4off » : interieur.activation OFF mais le script envoye quand meme, pour eprouver le garde du JS.
Scenarios : exterieur par defaut ; bascule vers l'interieur, mesuree (coupe dans le cadre de la facade, meme largeur a 2 px) ;
choix garde au rechargement ; plateformes grisees « non raccordée » sans « plateformes » ; fin de course lue ; clic porte
confirme -> POST action=volet ; clic camera -> action=camera ; plateforme lue -> clic -> action=plateforme, id 1 ; LED absente
de la reponse : grisee, aucun POST ; lecture en echec (500) : « lecture impossible », clic = arret sans confirmation ; interieur
OFF avec le choix « interieur » garde : facade affichee, aucune coupe ; aucune erreur dans la console (hors le 500 voulu).
"""

import argparse
import json
import sys
import time
from pathlib import Path

ICI = Path(__file__).resolve().parent
RACINE = ICI.parents[2]
sys.path.insert(0, str(ICI))
import test_volets_chrome as tvc   # noqa: E402  (meme dossier : serveur, montage, verifie)
from test_volets_chrome import Carte, Montage, attend, attend_post, clique, status7, verifie, vrai   # noqa: E402

FINS = {"module": "garage", "ouverture": "Capteur Ouverture Rideau Garage", "fermeture": "Capteur Fermeture Rideau Garage"}
INTERIEUR = {"activation": "ON", "longueur": 10, "hauteur": 2.30, "porte": {"hauteur": 2.0, "finRail": 2.2},
             "poutres": [[2.30, 2.50], [5.00, 5.20]], "plateformes": [{"x0": 2.60, "x1": 4.90, "bas": 0.10}, {"x0": 5.30, "x1": 7.60, "bas": 0.10}]}
FACADE = {"toit": "unPan", "rafraichissement": 300, "decor": ["chevrefeuille", "porte", "pergola", "finition"],
          "camera": {"nom": "Caméra de garage", "id": 4}, "lampe": {"nom": "Projecteur de Garage", "id": 5}, "ouvertures": [
              {"id": 1, "nom": "Volet Roulant Garage", "type": "garage", "place": 1, "inverse": 1, "tempsMontee": 3, "tempsDescente": 3,
               "inclinaison": None, "finsDeCourse": FINS}]}


def page(nom):
    """Accueil du P4 imite (vrPages.be::accueil) ; p4off : interieur OFF, script envoye quand meme."""
    facade = dict(FACADE, interieur=dict(INTERIEUR, activation="OFF" if nom == "p4off" else "ON"))
    curseur = ("<table style='width:100%'><tr><td style='width:15%'><button>&#9660;</button></td><td style='width:70%'><div>"
               "<span>Shutter 1</span><input id='s271' type='range' min='0' max='100' value='100'></div></td>"
               "<td style='width:15%'><button>&#9650;</button></td></tr></table>")
    return (tvc.TETE + curseur + "<div id='vf'></div><script>window.VOLETS=" + json.dumps(facade).replace("<", "\\u003c")
            + ";</script><script>" + (RACINE / "data/sd/js/volets.js").read_text(encoding="utf-8") + "</script><script>"
            + CarteInterieur.js_interieur.read_text(encoding="utf-8") + "</script>" + tvc.PIED)


class CarteInterieur(Carte):
    js_interieur: Path | None = None

    def do_GET(self):
        nom = self.path.strip("/")
        if nom not in ("p4", "p4off"):
            return super().do_GET()
        corps = page(nom).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(corps)))
        self.end_headers()
        self.wfile.write(corps)


def visibles(m):
    """[facade affichee, coupe affichee] (null si la coupe n'existe pas)."""
    return m.cdp.js("(() => { const f = document.querySelector('#vf svg:not([data-interieur])'), i = document.querySelector('#vf svg[data-interieur]');"
                    " return [!!f && getComputedStyle(f).display !== 'none', i ? getComputedStyle(i).display !== 'none' : null]; })()")


def sonde_interieur(m, capture):
    Carte.capteurs, Carte.posts = {"1": {"ouverture": "OFF", "fermeture": "ON"}, "camera": "OFF", "lampe": "OFF"}, []
    Carte.statut7 = status7("2026-12-05T12:00:00")
    verifie(bool(m.ouvre("p4")), True, "p4 : page chargée")
    verifie(vrai(attend(m.cdp, "!!document.querySelector('#vf svg[data-interieur]') && !!document.querySelector('#vf text[data-vue=interieur]')", 5)), True,
            "p4 : coupe créée dans #vf, bouton « Intérieur » sur la façade")
    verifie(visibles(m), [True, False], "p4 : extérieur par défaut (façade affichée, coupe cachée)")
    largeur_facade = m.cdp.js("document.querySelector('#vf svg:not([data-interieur])').getBoundingClientRect().width")
    clique(m, "#vf text[data-vue=interieur]")
    verifie(vrai(attend(m.cdp, "getComputedStyle(document.querySelector('#vf svg[data-interieur]')).display !== 'none'", 3)), True, "bascule : coupe affichée")
    verifie(visibles(m), [False, True], "bascule : façade cachée")
    mesure = m.cdp.js("(() => { const i = document.querySelector('#vf svg[data-interieur]').getBoundingClientRect(), v = document.getElementById('vf').getBoundingClientRect();"
                      " return [i.width, i.left >= v.left - 0.5 && i.right <= v.right + 0.5]; })()")
    verifie([abs(mesure[0] - largeur_facade) <= 2, mesure[1]], [True, True], f"mesure : coupe dans le cadre, largeur {mesure[0]:.1f} px contre {largeur_facade:.1f} px pour la façade")
    verifie(m.cdp.js("[...document.querySelectorAll('#vf svg[data-interieur] text')].filter(t => t.textContent.indexOf('%') >= 0).length"), 0,
            "coupe : aucun pourcentage affiché")
    verifie(vrai(attend(m.cdp, "(() => { const g = document.querySelector('#vf [data-cible=pf0]'); return !!g && g.style.opacity === '0.45'"
                        " && g.querySelector('title').textContent === 'Plateforme 1 : non raccordée'; })()", 4)), True,
            "sans « plateformes » : plateforme 1 grisée, « non raccordée »")
    verifie(vrai(attend(m.cdp, "getComputedStyle(document.querySelector('#vf svg[data-interieur] [data-capteur=fermeture]')).fill === 'rgb(34, 197, 94)'", 4)), True,
            "fin de course de fermeture ON lue : pastille verte")
    if capture:
        m.cdp.capture(str(Path(capture) / "interieur_garage.png"))
    verifie(bool(m.ouvre("p4")), True, "rechargement : page chargée")
    verifie(vrai(attend(m.cdp, "!!document.querySelector('#vf svg[data-interieur]') && getComputedStyle(document.querySelector('#vf svg[data-interieur]')).display !== 'none'", 5)),
            True, "rechargement : la vue reste « Intérieur »")
    verifie(visibles(m), [False, True], "rechargement : façade toujours cachée")
    verifie(vrai(attend(m.cdp, "window.Volets.facade.volets[0].lue === 0", 4)), True, "porte fermée lue (curseur 100, inverse 1)")
    m.cdp.js("window.confirm = q => (window.question = q, true); window.alert = a => (window.alerte = a); 1")   # alert bloquerait Chrome
    clique(m, "#vf [data-cible=porte]")
    verifie(attend_post(1, 5), 1, "clic porte confirmé : un POST")
    verifie([Carte.posts[0] if Carte.posts else None, str(m.cdp.js("window.question")).startswith("Ouvrir : Volet Roulant Garage ?")],
            [{"action": "volet", "id": "1", "ordre": "ouvre"}, True], "porte fermée -> action=volet, id 1, « ouvre »")
    clique(m, "#vf [data-cible=camera]")
    verifie(attend_post(2, 5), 2, "clic caméra confirmé : un POST")
    verifie([Carte.posts[1] if len(Carte.posts) > 1 else None, m.cdp.js("window.question")], [{"action": "camera", "etat": "ON"}, "Allumer : Caméra de garage ?"],
            "caméra éteinte -> action=camera, etat=ON, « Allumer »")
    Carte.capteurs = dict(Carte.capteurs, plateformes=[{"p": 100, "sens": 0, "etat": "valide"}])
    verifie(vrai(attend(m.cdp, "document.querySelector('#vf [data-cible=pf0]').style.opacity === '' && document.querySelector('#vf [data-cible=pf1]').style.opacity === '0.45'", 4)),
            True, "plateforme 1 lue : normale ; plateforme 2, absente de la liste : grisée")
    clique(m, "#vf [data-cible=pf0]")
    verifie(attend_post(3, 5), 3, "clic plateforme 1 confirmé : un POST")
    verifie([Carte.posts[2] if len(Carte.posts) > 2 else None, "personne n'est sous la plateforme" in str(m.cdp.js("window.question"))],
            [{"action": "plateforme", "id": "1", "ordre": "descend"}, True], "plateforme rangée -> action=plateforme, id 1, « descend », rappel de sécurité")
    m.cdp.js("window.confirm = () => false; 1")
    clique(m, "#vf [data-cible=pf1]")
    verifie([attend_post(4, 1.5), m.cdp.js("window.alerte")], [3, "Plateforme 2 : non raccordée"], "plateforme non raccordée : aucun POST, message « non raccordée »")
    clique(m, "#vf [data-cible=led]")
    verifie([attend_post(4, 1.5), m.cdp.js("window.alerte"), m.cdp.js("document.querySelector('#vf [data-cible=led]').style.opacity")],
            [3, "Carré LED : non raccordé", "0.45"], "LED absente de la réponse : grisée, aucun POST, « non raccordé »")
    Carte.capteurs = None                                 # lecture en echec (500)
    verifie(vrai(attend(m.cdp, "document.querySelector('#vf [data-cible=pf0] title').textContent.indexOf('lecture impossible') > 0", 6)), True,
            "lecture en échec : plateformes « lecture impossible »")
    m.cdp.js("window.demande = false; window.confirm = () => (window.demande = true, false); 1")
    clique(m, "#vf [data-cible=pf0]")
    verifie([attend_post(4, 5), Carte.posts[3] if len(Carte.posts) > 3 else None, m.cdp.js("window.demande")],
            [4, {"action": "plateforme", "id": "1", "ordre": "arret"}, False], "lecture en échec : le clic envoie l'arrêt, sans confirmation")


def sonde_off(m):
    verifie(bool(m.ouvre("p4off")), True, "p4off : page chargée (choix « interieur » gardé dans ce navigateur)")
    time.sleep(0.8)
    verifie(visibles(m), [True, None], "interieur OFF : façade affichée, aucune coupe")


def principal():
    options = argparse.ArgumentParser(description="Sonde Chrome de la vue intérieure du garage.")
    options.add_argument("--js-interieur", default=str(RACINE / "data/garage/tasmota32p4-serveur-modbus/voletsInterieur.js"), help="voletsInterieur.js à éprouver")
    options.add_argument("--capture", metavar="DOSSIER", help="dossier de la capture de la coupe")
    args = options.parse_args()
    CarteInterieur.js_interieur = Path(args.js_interieur)
    print(f"voletsInterieur.js éprouvé : {CarteInterieur.js_interieur}", flush=True)
    if args.capture:
        Path(args.capture).mkdir(parents=True, exist_ok=True)
    m = None
    try:
        m = Montage(CarteInterieur, "sonde_interieur_")
        sonde_interieur(m, args.capture)
        sonde_off(m)
        verifie([x for x in m.cdp.erreurs() if "favicon.ico" not in x and not ("volets?f=capteurs" in x and "500" in x)], [],
                "aucune erreur dans la console (hors le 500 voulu de la lecture en échec)")
    except FileNotFoundError as erreur:
        print(f"BLOQUE : {erreur}")
        return 3
    except Exception as erreur:
        verifie(repr(erreur), "pas d'exception de la sonde", "sonde : déroulement")
    finally:
        if m:
            m.ferme()
    print("\n" + ("VERT" if not tvc.ECHECS else f"ROUGE : {len(tvc.ECHECS)} echec(s) : {tvc.ECHECS}"))
    return 1 if tvc.ECHECS else 0


if __name__ == "__main__":
    sys.exit(principal())
