"""Barre de navigation construite d'apres les pages, dans la page de l'atelier des ecrans (plan atelier-ecrans A17) : CSS et JS.

`boutonsNav` refait le calcul de atelier_ecrans_navigation.py::boutons (meme largeur, memes ids 200 + n), compare par la sonde
Chrome ; les boutons sont dessines sur toutes les pages, en pointilles et non selectionnables (ils se reglent dans le panneau
« Barre de navigation » de la page 0 ; une page n >= 1 en sort par sa case « Dans la barre de navigation »).
`dessineSysteme` dessine les objets d'une page construite (modele "systeme", A19) tels que le serveur les a deroules
(cle `systeme` de /apercu, atelier_ecrans_systeme.py) : aucun recalcul en JS, non selectionnables.
Mode menu (plan menu-sandwich-ecrans A3) : `dessineMenu` dessine les objets du menu tels que le serveur les a construits (cle
`menu` de /apercu, atelier_ecrans_navigation.menu), SOUS les objets de la page 0 comme sur la carte ; caches (menu ferme) sauf
si la case « Menu ouvert dans l'aperçu » du panneau est cochee ; une page du menu recoit son icone (code MDI) et son nom court.
"""

CSS = """
.ecran .o.nav{pointer-events:none;outline:1px dashed #ffffff80;outline-offset:2px}
.ecran .o.systeme{pointer-events:none;outline:1px dotted #ffffff40}
.ecran .o.menu{pointer-events:none;outline:1px dashed #3FA7FF80}
"""

JS = r"""
var NAV_DEFAUT = { x: 24, y: 0, h: 46, ecart: 12,
  attributs: { radius: 23, border_width: 0, text_font: 24, bg_color: '#1F2B38', text_color: '#E8EDF2' },
  actif: { bg_color: '#3FA7FF', text_color: '#06121F' } };
function tailleNav(v) { if (typeof v === 'number') return v; var m = /-(\d+)$/.exec(String(v || '')); return m ? +m[1] : 14; }
function boutonsNav() {
  var n = E.desc && E.desc.navigation; if (!n || n.mode) return [];      // mode menu : objets du serveur (dessineMenu)
  var a = n.attributs || {}, x = n.x, res = [];
  E.desc.pages.forEach(function (p) {
    if (typeof p.n !== 'number' || p.n < 1 || p.menu === false) return;
    var t = p.titre || 'Page ' + p.n, l = Math.floor(Array.from(t).length * tailleNav(a.text_font) * 0.55 + 0.5) + n.h;
    var o = { id: 200 + p.n, page: 0, type: 'btn', x: x, y: n.y, l: l, h: n.h, attributs: Object.assign({}, a, { text: t }), toucher: { page: p.n } };
    if (n.actif) o.actif = Object.assign({}, n.actif);
    res.push(o); x += l + n.ecart;
  });
  return res;
}
function dessineNav(ec) {
  boutonsNav().forEach(function (o) { var d = dessineObjet(o, E.page !== 0); d.classList.add('nav'); ec.appendChild(d); });
}
// Page construite (modele "systeme", A19) : objets deroules par le serveur (reponse de /apercu), dessines sans recalcul
function dessineSysteme(ec) {
  (E.systeme || []).forEach(function (o) { if (o.page !== E.page) return; var d = dessineObjet(o, false); d.classList.add('systeme'); ec.appendChild(d); });
}
// Menu sandwich : objets construits par le serveur (reponse de /apercu), sous les objets de la page 0 ; caches sauf menu ouvert
function dessineMenu(ec) {
  (E.menu || []).forEach(function (o) {
    if (o.attributs.hidden && !E.menuOuvert) return;
    var d = dessineObjet(o, E.page !== 0); d.classList.add('menu'); ec.appendChild(d);
    var c = o.id > 209 && o.id < 220 && String(o.attributs.text || '').codePointAt(0);
    // symbole : police du menu (U+E000 + code & 0xFFF), affiche au code MDI meme hors catalogue du firmware
    if (c) { d.textContent = ''; d.appendChild(el('span', { class: 'mdi' }, String.fromCodePoint(0xF0000 + (c & 0xFFF)))); }
  });
}
function panneauMenu(pn) {
  var c = el('input', { type: 'checkbox', 'aria-label': "Menu ouvert dans l'aperçu" }); c.checked = !!E.menuOuvert;
  c.onchange = function () { E.menuOuvert = c.checked; dessineEcran(); };
  champ(pn, 'Menu ouvert', c);
  pn.appendChild(el('p', { class: 'doux petit' }, (E.menu || []).filter(function (o) { return o.id > 200 && o.id < 210; }).length
    + ' tuile(s), ids 201 à 254 réservés sur la page 0. Sandwich, panneau, tuiles et police des symboles : clé navigation de ecran.json ; '
    + 'une page sort du menu par sa case, son icône (code MDI) se saisit dans son panneau.'));
}
function panneauNav(pn) {
  var n = E.desc.navigation;
  pn.appendChild(el('h3', null, n && n.mode ? 'Menu sandwich' : 'Barre de navigation'));
  var c = el('input', { type: 'checkbox', 'aria-label': 'Barre de navigation construite' }); c.checked = !!n;
  c.onchange = function () {
    modifie(function () {
      if (!c.checked) { delete E.desc.navigation; return; }
      var b = JSON.parse(JSON.stringify(NAV_DEFAUT)); b.y = Math.max(0, dims().h - b.h - 14); E.desc.navigation = b;
    });
  };
  champ(pn, 'Construite', c);
  if (!n) { pn.appendChild(el('p', { class: 'doux petit' }, 'Un bouton par page, titre et changement de page tirés des pages ; les boutons de page posés à la main restent tels quels.')); return; }
  if (n.mode) { panneauMenu(pn); couleursNav(pn, n); return; }
  var l = el('div', { class: 'ligne' }); l.appendChild(el('span', { class: 'etiq' }, 'x, y, h, écart'));
  ['x', 'y', 'h', 'ecart'].forEach(function (k) {
    l.appendChild(saisie(n[k], 'number', function (v, i) {
      var e = entier(v); if (e === null || e < 0 || (k === 'h' && e === 0)) { i.value = n[k]; return; }
      modifie(function () { E.desc.navigation[k] = e; });
    }));
  });
  pn.appendChild(l);
  couleursNav(pn, n);
  pn.appendChild(el('p', { class: 'doux petit' }, boutonsNav().length + ' bouton(s), ids 201 à 254 réservés sur la page 0. Une page en sort par sa case « Dans la barre de navigation ».'));
}
function couleursNav(pn, n) {
  [['Fond', 'attributs', 'bg_color'], ['Texte', 'attributs', 'text_color'], ['Fond actif', 'actif', 'bg_color'], ['Texte actif', 'actif', 'text_color']].forEach(function (x) {
    champCouleur(pn, x[0], (n[x[1]] || {})[x[2]], function (v) {
      modifie(function () { var b = E.desc.navigation; b[x[1]] = b[x[1]] || {}; b[x[1]][x[2]] = v; });
    });
  });
}
function casePageNav(pn, p) {
  if (!E.desc.navigation || p.n < 1) return;
  var menu = !!E.desc.navigation.mode;
  var c = el('input', { type: 'checkbox', 'aria-label': menu ? 'Dans le menu' : 'Dans la barre de navigation' }); c.checked = p.menu !== false;
  c.onchange = function () { modifie(function () { var q = pageDesc(p.n); if (c.checked) delete q.menu; else q.menu = false; }); };
  champ(pn, menu ? 'Dans le menu' : 'Dans la barre', c);
  if (!menu || p.menu === false) return;
  var i = saisie(p.icone || '', 'text', function (v, e) {              // code MDI F0000 a F0FFF (police dediee du menu)
    v = v.trim().toUpperCase(); if (!/^F0[0-9A-F]{3}$/.test(v)) { e.value = p.icone || ''; return; }
    modifie(function () { pageDesc(p.n).icone = v; });
  });
  i.setAttribute('aria-label', 'Icône de la page (code MDI)'); champ(pn, 'Icône (MDI)', i);
  var k = saisie(p.court || '', 'text', function (v) { modifie(function () { var q = pageDesc(p.n); if (v.trim()) q.court = v.trim(); else delete q.court; }); });
  k.setAttribute('aria-label', 'Nom court de la tuile'); champ(pn, 'Nom court', k);
}
"""
