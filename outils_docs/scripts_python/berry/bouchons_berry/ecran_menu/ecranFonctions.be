# Bouchon du module ecranFonctions (banc_ecran_menu) : inactivite pilotee par le banc (global.INACTIF, ms)
var e = module("ecranFonctions")
e.inactivite = def () import global return global.INACTIF end
return e
