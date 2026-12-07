"""Banc de l'authentification basique de build_ota_http (plan acces-web-cartes, A3), sur la carte simulee.

    python outils_docs/scripts_python/outils_pc/test_build_ota_http.py      (code 0 = VERT)

Le fichier local des mots de passe est FACTICE (dossier temporaire pointe par build_ota_http.RACINE) : le vrai
tasmota/user_config_secrets.h n'est jamais lu. Temoin : sans PASS_WEB, une carte a WebPassword repond 401.
Chaque mutant de build_ota_http doit faire echouer au moins un cas.
"""
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import importlib.util
import sys
import tempfile
import urllib.request
from pathlib import Path

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
from build_ota_carte_simulee import Carte  # noqa: E402

SOURCE = (ICI / "build_ota_http.py").read_text(encoding="utf-8")
MUTANTS = {
    "Authorization jamais ajoute": ('        entetes["Authorization"] = ', '        entetes["X-Rien"] = '),
    "_poste sans Authorization": ("for nom_entete, valeur in _entetes(ip).items():",
                                  "for nom_entete, valeur in list(_entetes(ip).items())[:1]:"),
    "utilisateur autre que admin": ('f"admin:{mdp}"', 'f"root:{mdp}"'),
    "mot de passe vers tout hote": ("return ipaddress.ip_address(hote).is_private", "return True"),
    "port non retire avant le test": ('_local(ip.rpartition(":")[0] if ip.count(":") == 1 else ip)', "_local(ip)"),
    "mot de passe suivi sur une redirection": ('r.add_unredirected_header("Authorization", auth)', 'r.add_header("Authorization", auth)'),
}


class Redirection:
    """Deux serveurs locaux : `source` repond 302 vers `cible`, qui note l'en-tete Authorization recu."""

    def __init__(self):
        import http.server
        import threading
        self.recu = []
        moi = self

        class Cible(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                moi.recu.append(self.headers.get("Authorization"))
                self.send_response(200)
                self.send_header("Content-Length", "2")
                self.end_headers()
                self.wfile.write(b"ok")

            def log_message(self, *_):
                pass

        class Source(Cible):
            def do_GET(self):
                self.send_response(302)
                self.send_header("Location", f"http://127.0.0.1:{moi.cible.server_address[1]}/ailleurs")
                self.send_header("Content-Length", "0")
                self.end_headers()

        self.cible = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Cible)
        self.source = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Source)
        for s in (self.cible, self.source):
            threading.Thread(target=s.serve_forever, daemon=True).start()
        self.ip = f"127.0.0.1:{self.source.server_address[1]}"

    def ferme(self):
        for s in (self.cible, self.source):
            s.shutdown()
            s.server_close()


def charge(source):
    spec = importlib.util.spec_from_loader("build_ota_http_banc", loader=None)
    module = importlib.util.module_from_spec(spec)
    module.__file__ = str(ICI / "build_ota_http.py")
    exec(compile(source, module.__file__, "exec"), module.__dict__)
    return module


def local(dossier, mdp):
    """Fichier local factice : PASS_WEB = mdp (None = pas de ligne)."""
    (dossier / "tasmota").mkdir(exist_ok=True)
    (dossier / "tasmota" / "user_config_secrets.h").write_text(
        '#define PASS_RGX "rgx-factice"\n' + (f'#define PASS_WEB "{mdp}"\n' if mdp is not None else ""), encoding="utf-8")


def status(h, ip):
    try:
        return "200 " + h._commande(ip, "Status 2", 3.0)[:12]
    except OSError as e:
        return f"echec {getattr(e, 'code', '')}".strip()


def accueil(h, ip):
    try:
        return len(h._get(ip, "/", 3.0)) > 0
    except OSError:
        return False


def cas(h):
    """Liste de (nom, ok)."""
    res = []
    carte_mdp, carte_libre = Carte(), Carte()
    carte_mdp.mdp_web = "web-factice-1"
    try:
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            h.RACINE = str(d)
            local(d, None)
            res.append(("temoin : sans PASS_WEB, carte a mot de passe -> 401", status(h, carte_mdp.ip) == "echec 401"))
            res.append(("sans PASS_WEB, carte sans mot de passe -> 200", status(h, carte_libre.ip).startswith("200")))
            local(d, "web-factice-1")
            res.append(("PASS_WEB juste -> 200 sur /cm", status(h, carte_mdp.ip).startswith("200")))
            res.append(("PASS_WEB juste -> page d'accueil (GET /) lue", accueil(h, carte_mdp.ip)))
            statut, _ = h._poste(carte_mdp.ip, "/ufsu?fsz=3", "ufsu", "a.txt", b"abc", 3.0)
            res.append(("PASS_WEB juste -> POST /ufsu accepte (200)", statut == 200))
            res.append(("PASS_WEB present, carte sans mot de passe -> 200 (en-tete ignore)",
                        status(h, carte_libre.ip).startswith("200")))
            local(d, "web-faux-2")
            res.append(("PASS_WEB faux -> 401", status(h, carte_mdp.ip) == "echec 401"))
            statut, _ = h._poste(carte_mdp.ip, "/ufsu?fsz=3", "ufsu", "b.txt", b"abc", 3.0)
            res.append(("PASS_WEB faux -> POST refuse (401)", statut == 401))
            res.append(("valeur absente des messages d'erreur", "web-faux-2" not in status(h, carte_mdp.ip)))
            res.append(("IP publique : jamais de mot de passe", "Authorization" not in h._entetes("8.8.8.8")))
            res.append(("IP:port publique : jamais de mot de passe", "Authorization" not in h._entetes("8.8.8.8:8081")))
            res.append(("IP privee : mot de passe", "Authorization" in h._entetes("192.168.0.43")))
            res.append(("IP privee:port (esclave par le maitre) : mot de passe", "Authorization" in h._entetes("192.168.0.43:8082")))
            res.append(("nom .local : mot de passe", "Authorization" in h._entetes("tasmota-p4.local")))
            res.append(("nom public : jamais de mot de passe", "Authorization" not in h._entetes("exemple.com")))
            res.append(("entetes_url : hote et port de l'URL", h.entetes_url("http://192.168.0.43:8081/cm?cmnd=x")
                        == h._entetes("192.168.0.43:8081")))
            local(d, "web-factice-1")
            redir = Redirection()
            try:
                h._get(redir.ip, "/cm?cmnd=x", 3.0)
                with urllib.request.urlopen(h.requete(f"http://{redir.ip}/y"), timeout=3) as r:
                    r.read()
                res.append(("redirection : la cible a bien ete jointe deux fois (temoin)", len(redir.recu) == 2))
                res.append(("redirection : jamais le mot de passe vers l'adresse redirigee", redir.recu == [None, None]))
            finally:
                redir.ferme()
    finally:
        carte_mdp.ferme()
        carte_libre.ferme()
    return res


def main():
    vert = True
    for nom, ok in cas(charge(SOURCE)):
        print(("OK " if ok else "KO ") + nom)
        vert = vert and ok
    for nom, (avant, apres) in MUTANTS.items():
        if SOURCE.count(avant) != 1:
            print(f"KO mutant « {nom} » : texte introuvable ou repete")
            vert = False
            continue
        tues = [n for n, ok in cas(charge(SOURCE.replace(avant, apres))) if not ok]
        print(("OK " if tues else "KO ") + f"mutant « {nom} » " + (f"tue par : {tues[0]}" if tues else "SURVIT"))
        vert = vert and bool(tues)
    print("VERT" if vert else "ROUGE")
    return 0 if vert else 1


if __name__ == "__main__":
    sys.exit(main())
