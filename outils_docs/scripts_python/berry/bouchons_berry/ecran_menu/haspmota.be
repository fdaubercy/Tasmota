# Bouchon du module haspmota (banc_ecran_menu) : page affichee (lvh_page_cur_idx, changee par page_show comme HASPmota) et
# changements de page enregistres
var h = module("haspmota")
h.lvh_page_cur_idx = 1
h.page_show = def (p, a, b) import global global.PAGES.push([p, a, b]) h.lvh_page_cur_idx = int(p[1 ..]) end
return h
