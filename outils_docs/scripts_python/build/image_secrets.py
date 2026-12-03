"""Mots de passe dans l'image littlefs (plan secrets-hors-depot, A3) : post-action de littlefs.bin.

Les `_persist.json` et `autoexec.bat` de data/ (suivis par git) portent des marqueurs `@secret:<macro>` ; la vraie
valeur, lue dans le fichier local tasmota/user_config_secrets.h (secrets_locaux), n'entre que dans l'IMAGE, apres
DataToBin, sur le modele de interface_ecran.retire_de_image. Rien n'est jamais ecrit dans data/ : un build interrompu
ne laisse aucune valeur dans un fichier suivi. Un marqueur sans valeur arrete le build et SUPPRIME l'image (noms
seuls dans le message) : une carte qui la recevrait prendrait le marqueur pour son mot de passe Wi-Fi.
La page Build et l'envoi MQTT envoient le contenu de cette image extraite (build_ota_fs.extrait_image).

Deux producteurs d'image, deux branchements :
  - substitue_secrets : post-action de littlefs.bin (buildfs, uploadfs : DataToBin), pre_utilitaires_platformio.py ;
  - apres_factory : post-action de firmware.bin, enregistree par post_secrets.py (charge APRES pio-tools/post_esp32.py,
    dont esp32_create_combined_bin reconstruit littlefs.bin depuis custom_files_upload, qui contient le dossier de la
    carte, puis le fusionne dans le factory.bin ; le televersement serie relit littlefs.bin). Elle substitue littlefs.bin
    puis reporte la nouvelle image dans le factory.bin ; si l'ancienne n'y est pas trouvee mais qu'un marqueur y reste,
    le factory.bin est supprime. pio-tools/name-firmware.py (charge AVANT post_secrets.py) a deja copie le factory.bin
    NON substitue dans build_output/firmware/ (celui de `factory_flash`) : la copie recoit le factory substitue, ou est
    supprimee s'il n'a pas pu l'etre.
Ecritures atomiques (fichier .tmp puis os.replace) ; toute exception supprime les images avant d'arreter le build.
Montage avec name_max 255 : les images de post_esp32 (reglages par defaut de littlefs-python) refusent 64.
Banc : test_image_secrets.py (Python de PlatformIO : littlefs-python).
"""
import os

import secrets_locaux
from interface_ecran import REGLAGES

FICHIERS = ("_persist.json", "autoexec.bat")          # a la racine de l'image


def _ecrit(chemin, donnees):
    tmp = chemin + ".tmp"
    with open(tmp, "wb") as f:
        f.write(donnees)
    os.replace(tmp, chemin)


def _supprime(*chemins):
    for f in chemins:
        if f and os.path.isfile(f):
            os.remove(f)


def _copie_build_output(env):
    """build_output/firmware/<variante>.factory.bin, ecrit par pio-tools/name-firmware.py::bin_map_copy."""
    import tasmotapiolib                                # charge par name-firmware.py, avant post_secrets.py
    return str(tasmotapiolib.get_final_bin_path(env).with_suffix(".factory.bin"))


def substitue_image(chemin, vals):
    """(fichiers reecrits, {fichier: [macros sans valeur]}) ; l'image n'est reecrite que si tout se resout."""
    from littlefs import LittleFS, UserContext
    with open(chemin, "rb") as f:
        donnees = bytearray(f.read())

    def monte(version):
        fs = LittleFS(context=UserContext(buffer=donnees), block_count=len(donnees) // REGLAGES["block_size"],
                      mount=False, disk_version=version, **dict(REGLAGES, name_max=255))
        fs.mount()
        return fs

    fs = monte(0)
    version = fs.fs_stat().disk_version
    fs.unmount()
    fs = monte(version)                                 # monte en 0, une ecriture passerait l'image de 2.0 a 2.1
    presents = set(fs.listdir("/"))
    nouveaux, manques = {}, {}
    for nom in FICHIERS:
        if nom not in presents:
            continue
        with fs.open(nom, "rb") as f:
            texte = f.read().decode("utf-8")
        if not secrets_locaux.marqueurs(texte):
            continue
        texte, manque = secrets_locaux.substitue(texte, vals, json_=nom.endswith(".json"))
        if manque:
            manques[nom] = sorted(set(manque))
        else:
            nouveaux[nom] = texte
    if manques or not nouveaux:
        fs.unmount()
        return [], manques
    for nom, texte in nouveaux.items():
        with fs.open(nom, "wb") as f:
            f.write(texte.encode("utf-8"))
    fs.unmount()
    _ecrit(chemin, donnees)
    return sorted(nouveaux), {}


def substitue_secrets(target, source, env):
    """Post-action de littlefs.bin (pre_utilitaires_platformio.py, apres interface_ecran.retire_exclus)."""
    image = str(target[0])
    try:
        faits, manques = substitue_image(image, secrets_locaux.valeurs(env.subst("$PROJECT_DIR")))
    except Exception as e:                              # image illisible, FS plein : jamais une image a marqueurs
        _supprime(image)
        print(f"✗ Mots de passe des cartes : substitution impossible ({type(e).__name__}) : image du FS supprimee, build arrete.")
        env.Exit(1)
        return None
    if manques:
        os.remove(image)                                # jamais une image a marqueurs prete a partir
        print("✗ Mots de passe des cartes : " + "; ".join(f"{f} : {', '.join(m)}" for f, m in manques.items())
              + " sans valeur dans tasmota/user_config_secrets.h : image du FS supprimee, build arrete.")
        env.Exit(1)
    elif faits:
        print(f"✔ Mots de passe des cartes substitues dans l'image du FS : {', '.join(faits)}")
    return None


def remplace_dans_factory(factory, avant, apres):
    """Reporte l'image substituee dans le factory.bin : "remplace" (ancienne image trouvee une fois), "sans image"
    (absente, et aucun marqueur dans le fichier), "supprime" (marqueur present mais image introuvable)."""
    donnees = bytearray(open(factory, "rb").read())
    pos = donnees.find(avant)
    if pos >= 0 and donnees.find(avant, pos + 1) < 0:
        donnees[pos:pos + len(avant)] = apres
        _ecrit(factory, donnees)
        return "remplace"
    if b"@secret:" in donnees:
        os.remove(factory)
        return "supprime"
    return "sans image"


def apres_factory(target, source, env):
    """Post-action de firmware.bin, apres esp32_create_combined_bin (post_esp32.py) : littlefs.bin puis factory.bin."""
    build = env.subst("$BUILD_DIR")
    image = os.path.join(build, "littlefs.bin")
    factory = os.path.join(build, env.subst("${PROGNAME}") + ".factory.bin")
    if not os.path.isfile(image):
        return None
    copie = None
    try:
        copie = _copie_build_output(env)
        avant = open(image, "rb").read()
        faits, manques = substitue_image(image, secrets_locaux.valeurs(env.subst("$PROJECT_DIR")))
        if manques:
            _supprime(image, factory, copie)
            print("✗ Mots de passe des cartes : " + "; ".join(f"{f} : {', '.join(m)}" for f, m in manques.items())
                  + " sans valeur dans tasmota/user_config_secrets.h : littlefs.bin et factory.bin supprimes, build arrete.")
            env.Exit(1)
            return None
        if not faits:
            return None
        etat = remplace_dans_factory(factory, avant, open(image, "rb").read()) if os.path.isfile(factory) else "absent"
        suite = ""
        if os.path.isfile(copie):                       # copie de name-firmware.py, faite AVANT la substitution
            if etat == "remplace":
                _ecrit(copie, open(factory, "rb").read())
                suite = " ; copie build_output : mise a jour"
            elif etat != "sans image":                  # « sans image » : factory sans FS ni marqueur, copie identique
                _supprime(copie)
                suite = " ; copie build_output : supprimee"
    except Exception as e:                              # jamais une image ou un factory a marqueurs laisse sur disque
        _supprime(image, factory, copie)
        print(f"✗ Mots de passe des cartes : substitution impossible ({type(e).__name__}) : littlefs.bin et factory.bin "
              "supprimes, build arrete.")
        env.Exit(1)
        return None
    print(f"✔ Mots de passe des cartes substitues dans littlefs.bin ({', '.join(faits)}) ; factory.bin : {etat}{suite}")
    if etat == "supprime":
        print("✗ factory.bin supprime : l'image du FS n'y a pas ete retrouvee, des marqueurs y restaient.")
    return None
