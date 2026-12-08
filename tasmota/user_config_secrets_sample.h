/*
  user_config_secrets_sample.h - gabarit du fichier local des mots de passe des cartes (fork, plan secrets-hors-depot)

  Mode d'emploi :
  1. Copier ce fichier en tasmota/user_config_secrets.h (ignore par git : il ne part JAMAIS sur GitHub).
  2. Y saisir les mots de passe entre les guillemets.
  3. user_config_override.h l'inclut (#if __has_include) et n'utilise que ces noms de macro, jamais un litteral.
     Les _persist.json de data/ portent "@secret:<macro>", remplace par la valeur dans l'image littlefs au build
     (outils_docs/scripts_python/build/image_secrets.py) ; les outils PC lisent ce fichier par
     outils_docs/scripts_python/build/secrets_locaux.py.

  Fichier absent ou macro vide : le .h compile (macros vides, #warning), mais le pre-script du fork refuse de
  construire un firmware. Une macro par USAGE, meme si deux usages partagent aujourd'hui la meme valeur.
  Lecture : python .claude/hooks/garde_lecture.py --lire tasmota/user_config_secrets.h (valeurs masquees).
*/

#define PASS_WIFI_MAISON  ""    // Wi-Fi de la maison (STA_PASS des cartes qui s'y connectent)
#define PASS_WIFI_CAVE_GATEWAY ""    // Wi-Fi CAVE-GATEWAY (reseau 1 des cartes serveur-rly de la cave, ESP32 et S3)
#define PASS_MQTT         ""    // compte MQTT des cartes sur le broker (MQTT_PASS)
#define PASS_FTP          ""    // serveur FTP des cartes (PW_FTP)
#define PASS_RGX          ""    // point d'acces Range Extender des maitres (WIFI_RGX_PASSWORD), donc Wi-Fi des esclaves
#define PASS_IPHONE       ""    // partage de connexion de l'iPhone (reseau 2 des cartes du garage) : persist seul, hors .h
#define PASS_WEB          ""    // mot de passe web des cartes Berry (utilisateur admin) : serveur.web.mdp = @secret:PASS_WEB, pose par configGlobal.be ; hors .h, n'entre pas dans CFG_HOLDER
