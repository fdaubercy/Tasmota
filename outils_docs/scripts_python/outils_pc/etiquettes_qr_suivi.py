"""Suivi des etiquettes QR code (plan etiquettes-qrcode A7) : etiquette a reimprimer, page a regenerer, carte a jour.

- a_reimprimer : l'etiquette a ete imprimee (outils_docs/etiquettes_qr/impressions.json) et le texte du QR code calcule
  maintenant (reglage + persist + .h) n'a plus la meme empreinte ;
- a_regenerer : la carte a une page /qrcode (qrcode.json dans son dossier) et ce fichier differe de celui que l'outil
  ecrirait maintenant (texte, style, image...) ;
- carte : a_jour | a_mettre_a_jour | inconnu | sans_page. Lecture de /qrcode?f=reglage sur la carte (Referer de la
  carte : la route est a acces privilegie), comparee au qrcode.json du depot ; 404 = page absente de la carte. Adresse
  = celle de la page Build (Env.ip : IP du .h, ou <ipMaitre>:<port> pour un esclave du range extender). Delai 2 s.
"""

import json
import urllib.error
import urllib.request
from pathlib import Path

import build_envs
import build_ota_http
import etiquettes_qr_ecriture as ecriture
import etiquettes_qr_modele as modele
import fichiers_berry_etat as fbe

DELAI = 2
PAGE_OUTIL = "http://127.0.0.1:7970/?env="


def _get(url, entetes, delai):
    """(code HTTP, octets) ; OSError si la carte ne repond pas."""
    try:
        with urllib.request.urlopen(build_ota_http.requete(url, entetes), timeout=delai) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as erreur:
        return erreur.code, b""


def _carte(adresse, depot, get, delai):
    if not adresse:
        return "inconnu"
    try:
        code, octets = get(f"http://{adresse}/qrcode?f=reglage", build_ota_http._entetes(adresse), delai)
        if code != 200:
            return "a_mettre_a_jour"                 # 404 : pas de page /qrcode sur la carte
        return "a_jour" if json.loads(octets) == depot else "a_mettre_a_jour"
    except ValueError:                               # reponse illisible : autre chose qu'un qrcode.json
        return "a_mettre_a_jour"
    except OSError:                                  # muette, eteinte, hors reseau (timeout compris)
        return "inconnu"


def etats(racine, env, *, envs=None, get=None, delai=DELAI, interroger=True):
    """{"a_reimprimer", "a_regenerer", "carte"} d'un env ; LookupError si ce n'est pas une carte du cenv.
    interroger=False : rien sur le reseau, "carte" vaut None si la carte a une page (badges de toute la liste)."""
    racine = Path(racine)
    envs = envs if envs is not None else build_envs.liste_envs(racine)
    e = next((x for x in envs if x.nom == env and x.famille == "cartes"), None)
    if e is None:
        raise LookupError(f"carte inconnue : {env!r}")
    reglage, resolu = _resolu(racine, env, envs)
    note = ecriture.lit_impressions(racine).get(env)
    a_reimprimer = isinstance(note, dict) and note.get("empreinte") != modele.empreinte(resolu["texte"])
    dossier = fbe.dossier_carte(env)
    try:
        depot = json.loads((racine / dossier / ecriture.FICHIER_CARTE).read_text(encoding="utf-8")) if dossier else None
    except (OSError, ValueError):
        depot = None
    if depot is None:
        return {"a_reimprimer": a_reimprimer, "a_regenerer": False, "carte": "sans_page"}
    try:
        a_regenerer = modele.fichier_carte(racine, reglage, resolu) != depot
    except ValueError:                               # image du reglage devenue illisible : a refaire dans l'outil
        a_regenerer = True
    carte = _carte(e.ip, depot, get or _get, delai) if interroger else None
    return {"a_reimprimer": a_reimprimer, "a_regenerer": a_regenerer, "carte": carte}


def _resolu(racine, env, envs):
    reglage = modele.charge_reglage(racine, env)
    return reglage, modele.resout_avec(reglage, modele.champs_standards(racine, env, envs), modele.persist_de(racine, env))


def fichier_attendu(racine, env, envs=None):
    """Contenu que qrcode.json devrait avoir d'apres le reglage, le persist et le .h du moment (regeneration au build)."""
    envs = envs if envs is not None else build_envs.liste_envs(Path(racine))
    return modele.fichier_carte(racine, *_resolu(Path(racine), env, envs))


def texte_si_regle(racine, env):
    """Texte resolu de l'etiquette d'un env qui a un reglage, sinon None (et None si illisible : jamais d'echec chez
    l'appelant). Les autres outils le comparent avant et apres leur ecriture pour proposer « Etiquette QR a refaire »."""
    try:
        if not modele.chemin_surcharge(racine, env).is_file():
            return None
        return _resolu(Path(racine), env, build_envs.liste_envs(Path(racine)))[1]["texte"]
    except (LookupError, ValueError, OSError):
        return None


def lien_si_regle(racine, env):
    """Lien vers la page 7970 de l'env s'il a un reglage d'etiquette, sinon None (message de fin des autres outils)."""
    return PAGE_OUTIL + env if modele.chemin_surcharge(racine, env).is_file() else None
