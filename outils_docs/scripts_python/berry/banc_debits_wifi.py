r"""Banc du retour de l'acquisition sur le point d'acces du 7B (carte Serveur Debits de PAC, plan debits-pac-deux-cartes A4) :
banc_debits_wifi.be, puis temoins sur des copies de debitsWifi.be (chaque mutant doit rendre le banc rouge).

    python outils_docs/scripts_python/berry/banc_debits_wifi.py

Code de sortie 0 si tout est vert. Ne teste ni la vraie carte, ni le vrai Wi-Fi, ni le vrai 7B.
"""
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import subprocess
import sys
import tempfile
from pathlib import Path

RACINE = Path(__file__).resolve().parents[3]
BERRY = RACINE / "lib/libesp32/berry/berry.exe"
BANC = "outils_docs/scripts_python/berry/banc_debits_wifi.be"
MODULE = RACINE / "data/bureau/tasmota32s3-serveur-debits-pac/debitsWifi.be"

MUTANTS = [
    ("rappel sans questionner le 7B", "debitsWifi.ap() != 2 || !debitsWifi.ecranPret()", "debitsWifi.ap() != 2"),
    ("rappel deja sur l'AP du 7B", "if (debitsWifi.ap() != 2 || ", "if (false || "),
    ("code autre que 200 accepte", "pret = code == 200 && ", "pret = "),
    ("RgxState OFF accepte", "string.find(w.get_string(), '\"RgxState\":\"ON\"') >= 0", "true"),
    ("exception du webclient non rattrapee",
     "    except .. as e, m\n        debitsFonctions.log(\"DEBITS_WIFI_ERREUR: 7B (",
     "    except \"aucune\" as e, m\n        debitsFonctions.log(\"DEBITS_WIFI_ERREUR: 7B ("),
    ("webclient jamais ferme", "    try    w.close()    except .. end\n", ""),
    # 7B protege par mot de passe web (plan acces-web-cartes, A4)
    ("7B protege : identifiants jamais envoyes", '    w.set_auth("admin", mdp)    end', "    end"),
    ("7B protege : marqueur envoye", ' && string.find(mdp, "@secret") != 0)', ")"),
    ("7B protege : mdp vide envoye", ' && mdp != "" &&', " &&"),
    ("delais du webclient absents", "        w.set_timeouts(2000, 1500)", "        "),
    ("delai Berry non rearme avant le GET", "        tasmota.yield()                    #", "        #"),
    ("7B questionne a chaque tour", "    debitsWifi.tours = 0\n", ""),
    ("repli avant 10 min", "if (debitsWifi.sansWifi < debitsWifi.REPLI_TOURS)", "if (debitsWifi.sansWifi < 1)"),
    ("coupure non remise a zero au retour", "    debitsWifi.sansWifi = 0\n    debitsWifi.tours += 1\n", "    debitsWifi.tours += 1\n"),
    ("repli toujours vers MAISON", "tasmota.cmd(\"Ap \" + str(3 - a), boolMute)", "tasmota.cmd(\"Ap 2\", boolMute)"),
    ("chaine non rearmee", "    tasmota.set_timer(debitsWifi.PAS_MS, debitsWifi.tour, \"debitsWifi\")\n    try\n", "    try\n"),
    ("exception d'un tour non rattrapee", "    try\n        debitsWifi.verifie()\n    except .. as e, m\n", "    if true\n        debitsWifi.verifie()\n    else\n"),
]


def lance_berry(dossier, module=None):
    args = [str(BERRY), BANC, str(dossier)] + ([str(module)] if module else [])
    r = subprocess.run(args, cwd=RACINE, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
    return r.stdout + r.stderr


def main():
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        (tmp / "banc").mkdir()
        sortie = lance_berry(tmp / "banc")
        print("\n".join(l for l in sortie.splitlines() if not l.startswith("  OK")))
        print(f"  ({sum(l.startswith('  OK') for l in sortie.splitlines())} verifications OK)")
        ok = "BANC_DEBITS_WIFI: OK" in sortie
        texte = MODULE.read_text(encoding="utf-8")
        print("--- Temoins (chaque mutant doit etre rouge)")
        for i, (nom, avant, apres) in enumerate(MUTANTS):
            if texte.count(avant) != 1:
                print(f"  ECHEC temoin « {nom} » : texte absent ou ambigu dans le module")
                ok = False
                continue
            d = tmp / f"mutant{i}"
            d.mkdir()
            copie = d / "mutant.be"
            copie.write_text(texte.replace(avant, apres), encoding="utf-8")
            rouge = "BANC_DEBITS_WIFI: OK" not in lance_berry(d, copie)
            print(f"  {'OK   ' if rouge else 'ECHEC'} {nom}")
            ok = ok and rouge
    print("BANC_DEBITS_WIFI (enveloppe):", "VERT" if ok else "ROUGE")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
