r"""Enveloppe du banc de test Berry de la logique metier de la cuve (banc_cuve.be).

UTILISATION
-----------
    python outils_docs/scripts_python/berry/banc_cuve.py [dossier_sources]

dossier_sources (defaut data/garage/tasmota32s3-capteurs-cuve-modbus, relatif a la racine) : COPIE ENTIERE
du dossier de la carte, pour eprouver un correctif ou une mutation sans toucher a data/. Depuis n'importe quel dossier : la racine du depot et
l'interpreteur berry natif sont deduits. Code de sortie 0 si le banc est vert, 1 sinon (echec
inattendu, ou banc introuvable) -> utilisable comme garde avant un flash.

CE QU'IL FAIT
-------------
Lance `lib/libesp32/berry/berry.exe banc_cuve.be` DEPUIS LA RACINE (le
banc lit le dossier de la cuve et ses bouchons par chemin relatif), relaie sa sortie,
et traduit la derniere ligne `BANC_CUVE: OK|ECHEC` en code de sortie.

POURQUOI UNE ENVELOPPE PYTHON
-----------------------------
Le banc est du Berry, mais il vit avec les autres outils Python du depot et se
lance comme eux. L'enveloppe rend le lancement independant du dossier courant
et fournit un code de sortie exploitable (le Berry n'en pose pas de lui-meme).

CE QU'IL NE TESTE PAS
---------------------
Voir l'en-tete de banc_cuve.be : la logique seulement, pas le vrai scale_int du
firmware (bouchon porte du C), pas le rendu reel de la page, pas le ruban ni l'ADS1115 physiques. Un
banc vert ne remplace pas l'observation sur la carte apres flash.
"""
import os
import sys as _sys, pathlib as _pl  # suivi de l'avancement sur la page Sondes en cours
_sys.path.append(str(_pl.Path(__file__).resolve().parent.parent / "outils_pc"))
import suivi_sondes as _suivi; _suivi.suit_si_script_test()
import subprocess
import sys
from pathlib import Path


def trouve_racine() -> Path:
    """Racine du depot, deduite de l'emplacement de ce script."""
    p = Path(__file__).resolve().parent
    while p != p.parent:
        if (p / ".git").exists():
            return p
        p = p.parent
    sys.exit("ERREUR : racine du depot introuvable.")


def trouve_berry(racine: Path) -> Path:
    """L'interpreteur Berry natif livre avec le depot."""
    for c in (racine / "lib" / "libesp32" / "berry" / ("berry.exe" if os.name == "nt" else "berry"),
              racine / "lib" / "libesp32" / "berry" / "berry"):
        if c.exists():
            return c
    sys.exit("ERREUR : berry.exe introuvable sous lib/libesp32/berry/. "
             "Un build a-t-il deja ete fait une fois ?")


def main() -> int:
    racine = trouve_racine()
    berry = trouve_berry(racine)
    banc = Path(__file__).with_suffix(".be")
    if not banc.is_file():
        sys.exit(f"ERREUR : {banc.name} introuvable a cote de ce script.")

    # cwd = racine : le banc lit le dossier de la cuve et ses bouchons par chemin relatif.
    # Argument optionnel transmis tel quel : dossier de la carte (defaut data/garage/...-cuve-modbus).
    r = subprocess.run([str(berry), str(banc)] + sys.argv[1:], cwd=str(racine),
                       capture_output=True, text=True)
    sortie = (r.stdout or "") + (r.stderr or "")
    print(sortie, end="" if sortie.endswith("\n") else "\n")

    if r.returncode != 0:
        print(f"\n>>> berry a quitte en erreur (rc={r.returncode}).")
        return 1
    if "BANC_CUVE: OK" in sortie:
        return 0
    if "BANC_CUVE: ECHEC" in sortie:
        print("\n>>> Le banc signale un echec INATTENDU (pas un defaut connu).")
        return 1
    print("\n>>> Verdict du banc introuvable dans la sortie -> anormal.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
