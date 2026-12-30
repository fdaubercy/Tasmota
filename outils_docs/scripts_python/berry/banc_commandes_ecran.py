r"""Enveloppe du banc Berry de la touches de l ecran de la cave (banc_commandes_ecran.be).

    python outils_docs/scripts_python/berry/banc_commandes_ecran.py

Lance berry.exe depuis la racine du depot et traduit la derniere ligne `BANC_COMMANDES_ECRAN: OK|ECHEC` en code de
sortie (0 = vert). Limites : voir l'en-tete de banc_commandes_ecran.be (pas de firmware reel).
"""
import os
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import subprocess
import sys
from pathlib import Path


def main() -> int:
    p = Path(__file__).resolve().parent
    while p != p.parent and not (p / ".git").exists():
        p = p.parent
    berry = next((c for c in (p / ("lib/libesp32/berry/berry.exe" if os.name == "nt" else "lib/libesp32/berry/berry"), p / "lib/libesp32/berry/berry") if c.exists()), None)
    if berry is None:
        sys.exit("ERREUR : berry.exe introuvable sous lib/libesp32/berry/.")
    banc = Path(__file__).with_suffix(".be")
    r = subprocess.run([str(berry), str(banc)], cwd=str(p), capture_output=True, text=True)
    sortie = (r.stdout or "") + (r.stderr or "")
    print(sortie, end="" if sortie.endswith("\n") else "\n")
    return 0 if r.returncode == 0 and "BANC_COMMANDES_ECRAN: OK" in sortie else 1


if __name__ == "__main__":
    sys.exit(main())
