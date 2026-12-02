# Bouchon du module haspmota du firmware (envs LVGL) : start() retient la page, ne cree aucun objet
var haspmota = module("haspmota")
haspmota.page = nil
haspmota.start = def (f) haspmota.page = f end
haspmota.parse = def (l) end      # ecranHaspmota ajoute pages.jsonl ligne a ligne apres start (amorce)
return haspmota
