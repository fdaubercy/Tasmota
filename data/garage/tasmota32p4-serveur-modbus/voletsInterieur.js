// Vue interieure du garage en coupe, sur l'accueil du P4 (plan garage-interieur-plateformes A1 ; conception
// docs/superpowers/specs/2026-11-29-garage-interieur-plateformes-design.md § 5).
// Insere tel quel dans un element script de la page d'accueil, APRES volets.js (vrPages.be::accueil, seulement si
// facade.interieur.activation = ON) : IIFE, seule globale window.VoletsInterieur, aucun chevron ouvrant suivi de « / » ou de « ! ».
// Dessin repris de la maquette validee outils_docs/volets_visuels/maquette_garage_interieur.html (1 m = 100 u, rue a gauche,
// etabli au fond), cotes lues dans window.VOLETS.interieur (persist du P4). Bascule Exterieur / Interieur dans le cadre de la
// facade, du style du bouton Auto / Jour / Nuit, retenue par ce navigateur (localStorage volets_vue, exterieur par defaut).
// Etats lus sur la facade deja animee (window.Volets.facade), sans requete de plus : porte = dessin du volet 'garage',
// fins de course, camera, projecteur, LED et plateformes = derniere reponse de /volets?f=capteurs (facade.lecture.j).
// Plateformes : position lue rejointe a la vitesse de la plateforme ; absentes de la reponse = grisees « non raccordée ».
// Clics : porte comme sur la facade (action volet), camera, lampe, led ; plateforme (id = numero, ordre monte|descend|arret) :
// arret jamais refuse ni confirme, muet = aucun mouvement, position inconnue = montee de recalage seule.
// Aucun pourcentage sur l'image, pas de voile de nuit. Banc : test_volets_interieur.mjs ; sonde : test_volets_interieur_chrome.py.
(function () {
  var NS = 'http://www.w3.org/2000/svg', numero = 0;
  var SOUS = " Vérifiez que rien ni personne n'est sous la plateforme.";
  var BOUTON = 'fill:#fff;stroke:#1d3a52;stroke-width:2.6px;paint-order:stroke;cursor:pointer';   // bouton Auto / Jour / Nuit de volets.js
  function el(p, n, a) { var e = document.createElementNS(NS, n), k; for (k in a) e.setAttribute(k, a[k]); if (p) p.appendChild(e); return e; }
  function txt(p, x, y, s, a) {
    var t = el(p, 'text', {x: x, y: y, 'font-size': 11, fill: '#444', 'font-family': 'verdana,sans-serif'}), k;
    for (k in (a || {})) t.setAttribute(k, a[k]);
    t.textContent = s; return t;
  }
  function titre(p, s) { el(p, 'title', {}).textContent = s; }
  function nombre(v, defaut) { var n = Number(v); return v != null && isFinite(n) ? n : defaut; }

  // Cotes du persist (m) -> unites du dessin. Plafond a y = C, sol a y = F ; abscisse 0 = face interieure du mur de facade.
  function geometrie(I) {
    var L = nombre(I.longueur, 10), H = nombre(I.hauteur, 2.30), P = I.porte || {}, C = 45, F = C + H * 100;
    var X = function (m) { return m * 100; }, Y = function (h) { return F - h * 100; };
    var g = {C: C, F: F, X: X, Y: Y, L: L, railX: 5, railY: C + 12, r: 18, finRail: X(nombre(P.finRail, 2.2)), haut: C + 20,
      lin: Y(nombre(P.hauteur, 2.0)), poutres: Array.isArray(I.poutres) ? I.poutres : [], retombee: nombre(I.poutreRetombee, 0.25), nl: 8};
    g.LV = F - (g.railY + g.r); g.LA = Math.PI * g.r / 2; g.HP = F - g.lin;
    g.pf = (Array.isArray(I.plateformes) ? I.plateformes : []).map(function (p, n) {
      return {nom: 'Plateforme ' + (n + 1), x0: X(nombre(p.x0, 0)), x1: X(nombre(p.x1, 0)), bas: Y(nombre(p.bas, 0.10)) - 9,
        tm: nombre(p.tempsMontee, 40), td: nombre(p.tempsDescente, 40), led: n == 0};      // carre LED sous la plateforme 1
    });
    return g;
  }

  // Point du rail a l'abscisse curviligne s (0 au sol) : montant vertical, quart de cercle, rail horizontal sous le plafond
  function surRail(s, g) {
    if (s <= g.LV) return [g.railX, g.F - s];
    if (s <= g.LV + g.LA) { var t = (s - g.LV) / g.r; return [g.railX + g.r - g.r * Math.cos(t), g.railY + g.r - g.r * Math.sin(t)]; }
    return [g.railX + g.r + (s - g.LV - g.LA), g.railY];
  }

  // Position dessinee d'une plateforme (0 en bas, 100 rangee) : meme regle que la facade (volets.js::poursuit)
  function poursuitPf(dessinee, cible, dt, tempsMontee, tempsDescente) {
    return window.Volets.poursuit(dessinee, cible, dt, {tempsMontee: tempsMontee, tempsDescente: tempsDescente});
  }

  // Ordre d'un clic sur une plateforme : pf = entree de /volets?f=capteurs ({p, sens, etat}), null si la reponse lue n'en a
  // pas (non raccordee), undefined si la lecture a echoue (seul l'arret part : il n'est jamais refuse) ; bouge = le dessin
  // bouge encore. null = aucun ordre possible.
  function ordrePlateforme(pf, bouge, nom) {
    if (pf === null) return null;
    if (!pf || bouge || pf.sens == 1 || pf.sens == 2) return {ordre: 'arret', confirme: false, texte: 'Arrêter : ' + nom};
    if (pf.etat == 'inconnue') return {ordre: 'monte', confirme: true,
      texte: 'Monter : ' + nom + " ? Position inconnue : la montée jusqu'en haut la recale (descente refusée d'ici là)." + SOUS};
    if (pf.etat != 'valide' || pf.p == null || isNaN(Number(pf.p))) return null;      // muet ou reponse illisible : aucun mouvement
    var monte = Number(pf.p) <= 50;
    return {ordre: monte ? 'monte' : 'descend', confirme: true, texte: (monte ? 'Monter : ' : 'Descendre : ') + nom + ' ?' + SOUS};
  }
  function ordreLed(etat) { return {etat: etat == 'ON' ? 'OFF' : 'ON', texte: (etat == 'ON' ? 'Éteindre' : 'Allumer') + ' : Carré LED ?'}; }

  function defs(svg) {
    var n = ++numero, d = el(svg, 'defs', {}), id = function (s) { return 'vi_' + s + n; };
    var ciel = el(d, 'linearGradient', {id: id('ciel'), x1: 0, y1: 0, x2: 0, y2: 1});
    el(ciel, 'stop', {offset: 0, 'stop-color': '#9fc2de'}); el(ciel, 'stop', {offset: 1, 'stop-color': '#eef3f7'});
    var p = el(d, 'pattern', {id: id('parpaing'), width: 50, height: 50, patternUnits: 'userSpaceOnUse'});
    el(p, 'rect', {width: 50, height: 50, fill: '#dccda6'});
    el(p, 'path', {d: 'M0,25 H50 M0,50 H50 M0,0 V25 M25,25 V50', stroke: '#c7b48c', 'stroke-width': 1.2, fill: 'none'});
    var ombre = el(d, 'linearGradient', {id: id('ombre'), x1: 0, y1: 0, x2: 0, y2: 1});
    el(ombre, 'stop', {offset: 0, 'stop-color': '#000', 'stop-opacity': 0.18}); el(ombre, 'stop', {offset: 0.3, 'stop-color': '#000', 'stop-opacity': 0});
    el(ombre, 'stop', {offset: 1, 'stop-color': '#5a4a30', 'stop-opacity': 0.25});
    var h = el(d, 'pattern', {id: id('hach'), width: 10, height: 10, patternUnits: 'userSpaceOnUse', patternTransform: 'rotate(45)'});
    el(h, 'rect', {width: 4, height: 10, fill: '#f59e0b'});
    var tube = el(d, 'linearGradient', {id: id('tube'), x1: 0, y1: 0, x2: 0, y2: 1});
    el(tube, 'stop', {offset: 0, 'stop-color': '#e2e5e8'}); el(tube, 'stop', {offset: 1, 'stop-color': '#7b8088'});
    [['led', '#fff6b8', 0.75], ['cam', '#38bdf8', 0.5], ['lamp', '#fde047', 0.55]].forEach(function (q) {     // cones : LED, camera et projecteur
      var lg = el(d, 'linearGradient', {id: id(q[0]), x1: 0, y1: 0, x2: 0, y2: 1});
      el(lg, 'stop', {offset: 0, 'stop-color': q[1], 'stop-opacity': q[2]}); el(lg, 'stop', {offset: 1, 'stop-color': q[1], 'stop-opacity': 0});
    });
    return id;
  }

  // Kawasaki Z900 de profil, roue avant cote porte. Cotes Kawasaki : longueur 2,065 m, empattement 1,45 m, pneus 120/70 et 180/55 ZR17.
  function z900(svg, G) {
    var g = el(svg, 'g', {'data-decor': 'z900'}), x0 = G.X(0.75);
    var A = function (x, h) { return [x0 + x * 100, G.F - h * 100]; };
    var pts = function (l) { return l.map(function (q) { var p = A(q[0], q[1]); return p[0].toFixed(1) + ',' + p[1].toFixed(1); }).join(' '); };
    var poly = function (l, fill) { return el(g, 'polygon', {points: pts(l), fill: fill}); };
    var trait = function (l, stroke, w) { return el(g, 'polyline', {points: pts(l), fill: 'none', stroke: stroke, 'stroke-width': w, 'stroke-linejoin': 'round', 'stroke-linecap': 'round'}); };
    var roue = function (x, h, r, disque) {                  // pneu, jante noire a 5 branches, disque de frein
      var c = A(x, h), i, t;
      el(g, 'circle', {cx: c[0], cy: c[1], r: (r + 0.215) * 50, fill: 'none', stroke: '#151515', 'stroke-width': (r - 0.215) * 100});
      el(g, 'circle', {cx: c[0], cy: c[1], r: 20.5, fill: 'none', stroke: '#1f2123', 'stroke-width': 2});
      if (disque) el(g, 'circle', {cx: c[0], cy: c[1], r: disque, fill: 'none', stroke: '#b9bec4', 'stroke-width': 3.2, 'stroke-dasharray': '5 1.5'});
      for (i = 0; i < 5; i++) { t = i * 2 * Math.PI / 5 - 0.3; el(g, 'line', {x1: c[0] + 4 * Math.cos(t), y1: c[1] + 4 * Math.sin(t), x2: c[0] + 20 * Math.cos(t + 0.25), y2: c[1] + 20 * Math.sin(t + 0.25), stroke: '#1a1a1a', 'stroke-width': 2.6}); }
      el(g, 'circle', {cx: c[0], cy: c[1], r: 3.5, fill: '#8a8f94'});
    };
    roue(1.45, 0.315, 0.315, 10.5);
    roue(0, 0.30, 0.30, 15);
    poly([[0.92, 0.48], [0.96, 0.40], [1.47, 0.29], [1.47, 0.34]], '#2a2c2e');                                     // bras oscillant
    trait([[0.86, 0.43], [1.45, 0.41]], '#555', 1.2); trait([[0.86, 0.37], [1.45, 0.22]], '#555', 1.2);             // chaine
    poly([[0.82, 0.20], [1.10, 0.25], [1.13, 0.34], [0.86, 0.30]], '#4a4d50');                                     // silencieux
    poly([[1.08, 0.25], [1.13, 0.26], [1.15, 0.33], [1.11, 0.33]], '#9aa0a6');
    poly([[0.36, 0.30], [0.41, 0.22], [0.80, 0.22], [0.92, 0.32], [0.92, 0.55], [0.78, 0.68], [0.56, 0.74], [0.43, 0.66], [0.36, 0.50]], '#3a3d40');   // moteur
    for (var i = 0; i < 5; i++) trait([[0.44 + i * 0.035, 0.60], [0.48 + i * 0.035, 0.72]], '#6b7076', 1.2);        // ailettes
    el(g, 'circle', {cx: A(0.70, 0.40)[0], cy: A(0.70, 0.40)[1], r: 8, fill: '#55595e'});                            // carter d'embrayage
    trait([[0.40, 0.56], [0.38, 0.40], [0.45, 0.24], [0.82, 0.22]], '#8a8f94', 2.6);                                 // collecteurs
    poly([[0.30, 0.46], [0.36, 0.46], [0.40, 0.80], [0.33, 0.80]], '#202224');                                     // radiateur
    trait([[0.34, 0.88], [0.50, 0.62], [0.62, 0.85], [0.76, 0.60], [0.88, 0.80], [0.95, 0.47]], '#62b52b', 2.4);     // cadre treillis vert
    trait([[0.34, 0.89], [0.88, 0.81]], '#62b52b', 2.4);
    poly([[0.86, 0.80], [1.20, 0.82], [1.18, 0.72], [0.96, 0.60], [0.89, 0.66]], '#2a2c2e');                       // flanc sous la selle
    poly([[1.12, 0.80], [1.40, 0.92], [1.66, 0.99], [1.62, 0.93], [1.40, 0.82], [1.22, 0.76]], '#5d6267');        // coque arriere
    poly([[1.62, 0.93], [1.66, 0.99], [1.68, 0.97], [1.64, 0.92]], '#d32f2f');                                     // feu arriere
    trait([[1.48, 0.80], [1.70, 0.62]], '#1a1a1a', 2.4);                                                            // support de plaque
    poly([[1.67, 0.50], [1.75, 0.51], [1.74, 0.64], [1.66, 0.63]], '#f5f5f5');
    poly([[0.84, 0.86], [0.88, 0.89], [1.18, 0.89], [1.22, 0.86], [1.18, 0.84], [0.88, 0.82]], '#1a1a1a');        // selle pilote
    poly([[1.22, 0.90], [1.38, 0.94], [1.41, 0.91], [1.24, 0.86]], '#1a1a1a');                                     // selle passager
    poly([[0.40, 0.86], [0.48, 1.00], [0.70, 1.02], [0.86, 0.90], [0.84, 0.80], [0.55, 0.80]], '#5d6267');        // reservoir
    poly([[0.48, 1.00], [0.70, 1.02], [0.78, 0.97], [0.52, 0.95]], '#1d1f21');
    poly([[0.30, 0.80], [0.40, 0.91], [0.58, 0.85], [0.62, 0.70], [0.46, 0.62], [0.34, 0.66]], '#1d1f21');        // ecope laterale
    poly([[0.40, 0.84], [0.56, 0.80], [0.59, 0.73], [0.44, 0.76]], '#62b52b');
    trait([[0.0, 0.30], [0.10, 0.55]], '#c9a227', 3.2);                                                             // fourche inversee
    trait([[0.10, 0.55], [0.31, 0.94]], '#2b2b2b', 5);
    trait([[-0.12, 0.55], [0.0, 0.62], [0.15, 0.59]], '#1a1a1a', 2.4);                                              // garde-boue avant
    poly([[0.18, 0.82], [0.30, 0.78], [0.37, 0.92], [0.31, 1.00], [0.21, 0.96]], '#1d1f21');                       // optique
    trait([[0.21, 0.88], [0.29, 0.85]], '#e8f6ff', 1.6);
    trait([[0.38, 0.99], [0.47, 1.05]], '#111', 3);                                                                 // guidon et retroviseur
    trait([[0.42, 1.02], [0.38, 1.12]], '#111', 1.4);
    el(g, 'ellipse', {cx: A(0.37, 1.13)[0], cy: A(0.37, 1.13)[1], rx: 4.5, ry: 2.2, fill: '#111'});
    trait([[0.98, 0.40], [1.04, 0.40]], '#111', 2.2); trait([[1.16, 0.50], [1.22, 0.50]], '#111', 2);               // repose-pieds
  }

  // Lapierre Sensium 500 accroche au mur, roue avant vers le fond : carbone noir, touches orange, jantes de 38 mm, pneus de 28 mm
  function velo(svg, G) {
    var g = el(svg, 'g', {'data-decor': 'velo'}), rx = G.X(0.85), ry = G.Y(1.45);
    var B = function (q) { return [rx + q[0] * 100, ry - q[1] * 100]; };
    var tube = function (l, stroke, w) { return el(g, 'polyline', {points: l.map(function (q) { var p = B(q); return p[0].toFixed(1) + ',' + p[1].toFixed(1); }).join(' '),
      fill: 'none', stroke: stroke, 'stroke-width': w, 'stroke-linecap': 'round', 'stroke-linejoin': 'round'}); };
    var R = [0, 0], AV = [1.0, 0], PED = [0.40, -0.07], SC = [0.25, 0.43], HH = [0.83, 0.51], HB = [0.875, 0.38], CR = [0.886, 0.35];
    el(g, 'rect', {x: B([0.52, 0.74])[0], y: B([0.52, 0.74])[1], width: 6, height: 4, fill: '#9ca3af'});            // crochet et sangle
    tube([[0.55, 0.72], [0.55, 0.47]], '#333', 1.4);
    [R, AV].forEach(function (q) {
      var c = B(q), i, t;
      for (i = 0; i < 20; i++) { t = i * Math.PI / 10; el(g, 'line', {x1: c[0], y1: c[1], x2: c[0] + 27.3 * Math.cos(t), y2: c[1] + 27.3 * Math.sin(t), stroke: '#9ca3af', 'stroke-width': 0.5}); }
      el(g, 'circle', {cx: c[0], cy: c[1], r: 29.2, fill: 'none', stroke: '#202020', 'stroke-width': 3.8});
      el(g, 'circle', {cx: c[0], cy: c[1], r: 32.5, fill: 'none', stroke: '#111', 'stroke-width': 2.8});
      el(g, 'circle', {cx: c[0], cy: c[1], r: 2.4, fill: '#555'});
    });
    tube([[0.40, 0.03], [0, 0.035]], '#666', 0.9); tube([[0.40, -0.17], [0, -0.035]], '#666', 0.9);                 // chaine
    tube([R, PED], '#1c1c1c', 2.6); tube([R, SC], '#1c1c1c', 2.2);                                                  // bases et haubans
    tube([[0.10, 0.172], [0.20, 0.344]], '#f07c00', 2.2);
    tube([PED, SC], '#1c1c1c', 3.2); tube([[0.27, 0.37], [0.255, 0.415]], '#f07c00', 3.2);                         // tube de selle
    tube([SC, HH], '#1c1c1c', 3.2); tube([HB, PED], '#1c1c1c', 4.2); tube([HH, HB], '#1c1c1c', 4.4);              // horizontal, diagonal, direction
    tube([[0.712, 0.267], [0.594, 0.154]], '#111', 3.4); tube([[0.39, 0.065], [0.355, 0.19]], '#111', 3.4);        // porte-bidons
    tube([CR, [0.95, 0.15], AV], '#1c1c1c', 2.6);                                                                   // fourche
    tube([SC, [0.19, 0.62]], '#2b2b2b', 2); tube([[0.08, 0.632], [0.31, 0.64]], '#111', 3);                        // tige et selle
    tube([HH, [0.83, 0.54], [0.93, 0.56]], '#1c1c1c', 2.4);                                                         // potence
    tube([[0.93, 0.56], [0.99, 0.565], [1.03, 0.52], [1.02, 0.46], [0.97, 0.43]], '#222', 2.4);                    // cintre
    tube([[0.99, 0.565], [1.035, 0.60]], '#111', 3);
    el(g, 'circle', {cx: B(PED)[0], cy: B(PED)[1], r: 10, fill: 'none', stroke: '#6b7280', 'stroke-width': 2});     // plateau et manivelle
    tube([PED, [0.47, -0.22]], '#333', 2.4);
    var m = B([0.6375, 0.155]), f = B([0.918, 0.25]);
    txt(g, m[0], m[1], 'lapierre', {fill: '#fff', 'font-size': 6, 'font-weight': 'bold', 'text-anchor': 'middle', 'dominant-baseline': 'central', transform: 'rotate(-43.5 ' + m[0] + ' ' + m[1] + ')'});
    txt(g, f[0], f[1], 'SENSIUM', {fill: '#f07c00', 'font-size': 3.6, 'text-anchor': 'middle', 'dominant-baseline': 'central', transform: 'rotate(72 ' + f[0] + ' ' + f[1] + ')'});
  }

  // Decor fixe : dehors, mur de parpaings, dalle, poutres, mobilier d'apres les photos (moto, velo, armoires vitrees, etabli)
  function decor(svg, G, id) {
    var i, X = G.X, Y = G.Y, C = G.C, F = G.F, LX = X(G.L);
    el(svg, 'rect', {x: -130, y: 0, width: LX + 150, height: F + 25, fill: 'url(#' + id('ciel') + ')'});
    el(svg, 'ellipse', {cx: -108, cy: F - 30, rx: 22, ry: 32, fill: '#6f8f4e'});
    el(svg, 'rect', {x: 0, y: C, width: LX, height: F - C, fill: 'url(#' + id('parpaing') + ')'});
    el(svg, 'rect', {x: 0, y: C, width: LX, height: F - C, fill: 'url(#' + id('ombre') + ')'});
    el(svg, 'rect', {x: -20, y: C - 25, width: LX + 40, height: 25, fill: '#cfc8b8', stroke: '#a89f8c'});    // dalle du plafond
    el(svg, 'rect', {x: -65, y: C - 28, width: 85, height: 10, fill: '#5f6368'});                            // debord du toit sur la rue
    el(svg, 'rect', {x: -20, y: C - 25, width: 20, height: G.lin - C + 25, fill: '#b9ae96'});                // linteau, mur de facade coupe
    el(svg, 'rect', {x: LX, y: C - 25, width: 20, height: F - C + 25, fill: '#b9ae96'});                     // mur du fond coupe
    el(svg, 'rect', {x: LX, y: Y(1.9), width: 20, height: 80, fill: '#d6e9f5', stroke: '#fff'});              // fenetre du fond
    el(svg, 'rect', {x: -130, y: F, width: LX + 150, height: 25, fill: '#8c8c8a'});
    G.poutres.forEach(function (b) {                                                                          // poutres beton
      el(svg, 'rect', {x: X(nombre(b[0], 0)), y: C, width: X(nombre(b[1], 0) - nombre(b[0], 0)), height: X(G.retombee), fill: '#d6cfbf', stroke: '#a89f8c'});
    });
    var f = el(svg, 'g', {opacity: 0.8});
    for (i = 0; i < 6; i++) el(f, 'rect', {x: X(0.18), y: Y(1.5) + i * 25, width: 27, height: 23, rx: 2, fill: i < 3 ? '#dfe7ea' : '#cfe8c9', stroke: i < 3 ? '#555' : '#5f9e5f'});
    velo(svg, G);
    [[3.0, 1.0], [5.0, 1.0]].forEach(function (c) {                                                           // armoires vitrees
      var g = el(f, 'g', {opacity: 0.35}), x = X(c[0]), w = X(c[1]);
      el(g, 'rect', {x: x, y: Y(2.0), width: w, height: X(2.0), fill: '#b7742f'});
      [Y(1.92), Y(0.95)].forEach(function (y) { [0, 1].forEach(function (k) { el(g, 'rect', {x: x + 6 + k * (w / 2 - 3), y: y, width: w / 2 - 9, height: 88, fill: '#a9bfcb'}); }); });
    });
    el(f, 'rect', {x: X(6.3), y: Y(0.5), width: 30, height: 50, fill: '#b98c55', stroke: '#8a6a42'});
    el(f, 'path', {d: 'M' + X(7.55) + ',' + F + ' H' + X(7.95) + ' M' + X(7.65) + ',' + F + ' V' + Y(1.4) + ' L' + X(7.95) + ',' + Y(1.55) + ' V' + Y(1.2),
      fill: 'none', stroke: '#c62828', 'stroke-width': 5});                                                   // grue d'atelier
    el(f, 'rect', {x: X(8.0), y: Y(1.3), width: 40, height: 130, fill: '#c9a26a', stroke: '#8a6a42'});
    for (i = 1; i < 5; i++) el(f, 'line', {x1: X(8.0), y1: Y(1.3) + i * 26, x2: X(8.4), y2: Y(1.3) + i * 26, stroke: '#8a6a42'});
    el(f, 'rect', {x: X(8.5), y: Y(1.85), width: 145, height: 85, fill: '#c9a26a', stroke: '#8a6a42'});     // panneau d'outils
    for (i = 0; i < 9; i++) el(f, 'line', {x1: X(8.6) + i * 15, y1: Y(1.75), x2: X(8.6) + i * 15, y2: Y(1.45) + (i % 3) * 8, stroke: '#333', 'stroke-width': 2.5});
    el(f, 'rect', {x: X(8.5), y: Y(1.95), width: 145, height: 4, fill: '#8a6a42'});
    for (i = 0; i < 12; i++) el(f, 'rect', {x: X(8.53) + i * 12, y: Y(1.95) - 18 + (i % 2) * 4, width: 7, height: 18 - (i % 2) * 4, fill: ['#2b6cb0', '#c62828', '#e5e5e5', '#2f855a'][i % 4]});
    el(f, 'rect', {x: X(8.45), y: Y(0.9), width: 153, height: 8, fill: '#d8b98a', stroke: '#8a6a42'});     // etabli
    el(f, 'rect', {x: X(8.5), y: Y(0.9) + 8, width: 6, height: X(0.9) - 8, fill: '#8a6a42'}); el(f, 'rect', {x: X(9.9), y: Y(0.9) + 8, width: 6, height: X(0.9) - 8, fill: '#8a6a42'});
    el(f, 'rect', {x: X(8.65), y: Y(0.6), width: 40, height: 18, fill: '#2b6cb0'}); el(f, 'rect', {x: X(9.15), y: Y(0.6), width: 40, height: 18, fill: '#c62828'});
    z900(svg, G);
    txt(svg, -126, F + 17, 'Rue', {fill: '#eee'}); txt(svg, LX - 32, F + 17, 'Fond', {fill: '#eee'});
    el(svg, 'path', {d: 'M440,' + (F + 9) + ' V' + (F + 15) + ' H540 V' + (F + 9), fill: 'none', stroke: '#eee', 'stroke-width': 1.5}); txt(svg, 548, F + 17, '1 m', {fill: '#eee'});
  }

  // Couleur d'une pastille de fin de course : contact ferme vert, ouvert rouge, inconnu gris
  function couleur(e) { return e == 'ON' ? '#22c55e' : (e == 'OFF' ? '#ef4444' : '#9ca3af'); }
  function libelle(e) { return e == 'ON' ? 'allumé' : (e == 'OFF' ? 'éteint' : 'état inconnu'); }

  // Organes : camera et projecteur de facade, porte (lames sur rails, deux fins de course), plateformes, carre LED. E : voir pose().
  function organes(g, G, id, E) {
    var F = G.F, C = G.C, fins = E.fins || {}, clig = E.clig || [];
    if (E.camera == 'ON') el(g, 'polygon', {points: '-44,53 -130,' + F + ' -25,' + F, fill: 'url(#' + id('cam') + ')', 'pointer-events': 'none'});
    if (E.lampe == 'ON') el(g, 'polygon', {points: '-55,68 -130,' + F + ' -2,' + F, fill: 'url(#' + id('lamp') + ')', 'pointer-events': 'none'});
    var gc = el(g, 'g', {'data-cible': 'camera', style: 'cursor:pointer'});
    titre(gc, 'Caméra : ' + libelle(E.camera).replace('allumé', 'allumée').replace('éteint', 'éteinte'));
    el(gc, 'rect', {x: -25, y: 46, width: 5, height: 9, fill: '#d1d5db'});
    el(gc, 'rect', {x: -49, y: 45, width: 25, height: 14, rx: 3, fill: '#f5f5f5', stroke: '#9ca3af'});
    el(gc, 'circle', {cx: -44, cy: 52, r: 4.5, fill: '#111'});
    el(gc, 'circle', {cx: -30, cy: 49, r: 2.2, fill: E.camera == 'ON' ? '#22c55e' : '#9ca3af'});
    var gl = el(g, 'g', {'data-cible': 'lampe', style: 'cursor:pointer'});
    titre(gl, 'Projecteur : ' + libelle(E.lampe));
    el(gl, 'line', {x1: -55, y1: C - 18, x2: -55, y2: 46, stroke: '#333', 'stroke-width': 2});
    if (E.lampe == 'ON') el(gl, 'circle', {cx: -55, cy: 59, r: 17, fill: '#fde047', opacity: 0.35});
    el(gl, 'path', {d: 'M-66,46 H-44 L-48,52 H-62 Z', fill: '#333'});
    el(gl, 'rect', {x: -62, y: 52, width: 14, height: 14, fill: E.lampe == 'ON' ? '#ffd54a' : '#9ca3af', stroke: '#333'});
    el(gl, 'rect', {x: -64, y: 66, width: 18, height: 3, fill: '#333'});

    el(g, 'path', {d: 'M' + G.railX + ',' + F + ' V' + (G.railY + G.r) + ' A' + G.r + ',' + G.r + ' 0 0 1 ' + (G.railX + G.r) + ',' + G.railY + ' H' + G.finRail,
      fill: 'none', stroke: '#4b5563', 'stroke-width': 2.5});
    var porte = el(g, 'g', {'data-cible': 'porte', style: 'cursor:pointer'}), s0 = E.porte * (G.LV - 10), h = G.HP / G.nl, i, k;
    titre(porte, 'Porte du garage (clic pour ouvrir, fermer ou arrêter)');
    for (i = 0; i < G.nl; i++) {
      var a = s0 + i * h + 1, b = s0 + (i + 1) * h - 1, pts = [];
      for (k = 0; k <= 4; k++) pts.push(surRail(a + (b - a) * k / 4, G).map(function (v) { return v.toFixed(1); }).join(','));
      el(porte, 'polyline', {points: pts.join(' '), fill: 'none', stroke: i ? '#374151' : '#111827', 'stroke-width': 9});
      el(porte, 'polyline', {points: pts.join(' '), fill: 'none', stroke: i ? '#f3f4f6' : '#4b5563', 'stroke-width': 5.5});
    }
    [[G.railX + 12, F - 10, 'fermeture', clig[1]], [G.finRail - 6, G.railY + 11, 'ouverture', clig[0]]].forEach(function (c) {   // clignote comme sur la facade
      var p = el(g, 'circle', {cx: c[0], cy: c[1], r: 4.5, fill: couleur(fins[c[2]]), stroke: '#222', 'stroke-width': 1.2, 'data-capteur': c[2]});
      if (c[3]) p.style.opacity = c[3];
      titre(p, 'Fin de course ' + c[2] + ' : contact ' + (fins[c[2]] == 'ON' ? 'fermé' : (fins[c[2]] == 'OFF' ? 'ouvert' : 'inconnu')));
    });
    G.pf.forEach(function (pf, n) {
      var e = Array.isArray(E.plateformes) ? E.plateformes[n] : null, q = E.pf[n] == null ? 1 : E.pf[n];
      var y = pf.bas + (G.haut - pf.bas) * q, w = pf.x1 - pf.x0, cx = (pf.x0 + pf.x1) / 2, sens = e ? Number(e.sens) : 0, bouge = !!e && (!!E.bouge[n] || sens == 1 || sens == 2);
      var gp = el(g, 'g', {'data-cible': 'pf' + n, style: 'cursor:pointer'});
      gp.style.opacity = e && e.etat == 'valide' ? '' : '0.45';
      titre(gp, pf.nom + ' : ' + (E.lu === false ? "lecture impossible, seul l'arrêt est permis" : (!e ? 'non raccordée' : (e.etat == 'muet' ? "carte des plateformes muette, seul l'arrêt est permis"
        : (e.etat == 'inconnue' ? 'position inconnue, la montée la recale' : (bouge ? 'en mouvement (clic pour arrêter)' : (q >= 0.99 ? 'rangée en haut' : (q <= 0.01 ? 'en bas' : 'arrêtée entre les deux'))))))));
      if (bouge) el(gp, 'rect', {x: pf.x0, y: y + 12, width: w, height: Math.max(0, F - y - 12), fill: 'url(#' + id('hach') + ')', opacity: 0.5});
      if (pf.led && E.led == 'ON') el(g, 'polygon', {points: (cx - 30) + ',' + (y + 12) + ' ' + (cx + 30) + ',' + (y + 12) + ' ' + (cx + 80) + ',' + F + ' ' + (cx - 80) + ',' + F,
        fill: 'url(#' + id('led') + ')', 'pointer-events': 'none'});
      el(gp, 'rect', {x: pf.x0 + 4, y: C + 2, width: w - 8, height: 6, rx: 3, fill: 'url(#' + id('tube') + ')', stroke: '#6b7076'});   // axe
      el(gp, 'rect', {x: pf.x1 - 24, y: C + 1, width: 18, height: 8, rx: 2, fill: '#3b3f45'});                                       // moteur tubulaire
      [pf.x0 + 12, pf.x1 - 12].forEach(function (x) {
        el(gp, 'ellipse', {cx: x, cy: C + 5, rx: 3.5, ry: 2.5 + 2.5 * q, fill: '#2b2b2b'});
        el(gp, 'line', {x1: x, y1: C + 8, x2: x, y2: y, stroke: '#222', 'stroke-width': 2.2});
      });
      el(gp, 'rect', {x: pf.x0 + 20, y: y - 8, width: 34, height: 8, fill: '#b98c55', stroke: '#8a6a42'});                      // cartons
      el(gp, 'rect', {x: pf.x0 + 60, y: y - 6, width: 30, height: 6, fill: '#c9a06a', stroke: '#8a6a42'});
      el(gp, 'rect', {x: pf.x0, y: y, width: w, height: 5, fill: '#c99a5b', stroke: '#8a6a42'});                                // plateau OSB
      el(gp, 'rect', {x: pf.x0 + 3, y: y + 5, width: w - 6, height: 4, fill: '#8a6a42'});
      [pf.x0 + 6, pf.x1 - 12].forEach(function (x) { el(gp, 'rect', {x: x, y: y + 9, width: 6, height: 3, rx: 1, fill: '#111'}); });
      if (pf.led) {
        var gd = el(g, 'g', {'data-cible': 'led', style: 'cursor:pointer'}), absente = E.lu !== false && E.led == null;   // reponse lue sans « led »
        gd.style.opacity = absente ? '0.45' : '';
        titre(gd, 'Carré LED : ' + (absente ? 'non raccordé' : libelle(E.led)));
        el(gd, 'rect', {x: cx - 30, y: y + 9, width: 60, height: 3, fill: E.led == 'ON' ? '#fffbe6' : '#d4d4d4', stroke: E.led == 'ON' ? '#facc15' : '#888'});
      }
      if (sens == 1 || sens == 2) txt(gp, cx - 6, y + 30, sens == 1 ? '▲' : '▼', {fill: '#d97706', 'font-size': 16});
    });
  }

  // Dessine la coupe dans 'conteneur' (svg a la largeur du cadre, comme la facade) ; les organes sont poses par pose()
  function dessine(conteneur, I) {
    var G = geometrie(I), svg = el(conteneur, 'svg', {viewBox: '-130 0 ' + (G.X(G.L) + 150) + ' ' + (G.F + 25), width: '100%', style: 'display:block;margin:8px 0', 'data-interieur': ''});
    var id = defs(svg);
    decor(svg, G, id);
    svg.vi = {G: G, id: id, dyn: el(svg, 'g', {}), cle: null};      // un seul champ : svg.id est l'attribut id du DOM
    return svg;
  }

  // Pose l'etat E = {porte (0..1), fins ({ouverture, fermeture} ou null), clig ([opacite ouverture, fermeture] de la facade),
  // lu (false : lecture de /volets?f=capteurs en echec), camera, lampe, led ('ON'|'OFF'|absent), plateformes (liste lue ou absente),
  // pf (positions dessinees 0..1), bouge (dessin en mouvement)}.
  // Etat inchange : DOM inchange (accueil ouvert des jours sur une tablette).
  function pose(svg, E) {
    var cle = JSON.stringify(E, function (k, v) { return typeof v == 'number' ? Math.round(v * 1000) / 1000 : v; });
    var vi = svg.vi;
    if (cle === vi.cle) return;
    vi.cle = cle;
    while (vi.dyn.firstChild) vi.dyn.removeChild(vi.dyn.firstChild);
    organes(vi.dyn, vi.G, vi.id, E);
  }

  function envoie(params, nom) {
    fetch('/volets', {method: 'POST', body: new URLSearchParams(params)}).then(function (r) { return r.json(); })
      .then(function (j) { if (j && !j.ok && window.alert) window.alert(j.message); },
        function () { if (window.alert) window.alert(nom + ' : pas de réponse de la carte, commande non vérifiée'); });
  }

  // Branche la vue sur la facade dessinee par volets.js (window.Volets.facade) ; rien si la facade ou interieur.activation manque
  function demarre() {
    var V = window.Volets, FA = V && V.facade, I = window.VOLETS && window.VOLETS.interieur;
    if (!FA || !FA.parentNode || !I || I.activation != 'ON') return null;
    var svg = dessine(FA.parentNode, I), G = svg.vi.G, lecture = FA.lecture || {j: null}, avant = null;
    var porte = FA.volets.filter(function (v) { return v.o.type == 'garage'; })[0] || null;
    var etat = {pf: G.pf.map(function () { return null; }), bouge: G.pf.map(function () { return false; })};
    var k = (G.X(G.L) + 150) / (Number(String(FA.getAttribute('viewBox')).split(' ')[2]) || 420);    // unites de la coupe par unite de la facade
    function vue(v) {
      FA.style.display = v == 'interieur' ? 'none' : 'block';
      svg.style.display = v == 'interieur' ? 'block' : 'none';
      try { window.localStorage.setItem('volets_vue', v); } catch (e) { }
    }
    function bouton(s, x, y, taille, texte, v) { var b = el(s, 'text', {x: x, y: y, 'font-size': taille, style: BOUTON, 'data-vue': v}); b.textContent = texte; b.onclick = function () { vue(v); }; }
    bouton(FA, 6, 11, 9, 'Intérieur', 'interieur');
    bouton(svg, -130 + 6 * k, 11 * k, 9 * k, 'Extérieur', 'exterieur');
    var v0 = 'exterieur';
    try { if (window.localStorage.getItem('volets_vue') == 'interieur') v0 = 'interieur'; } catch (e) { }
    vue(v0);
    if (!window.VOLETS.lectureSeule) svg.onclick = function (ev) {
      var c = ev.target && ev.target.closest ? ev.target.closest('[data-cible]') : null, j = lecture.j || {}, o, nom;
      if (!c) return;
      var cible = c.getAttribute('data-cible');
      if (cible == 'porte') {
        if (!porte) return;
        nom = String(porte.o.nom || 'Porte');
        o = V.ordreClic(porte.o.type, porte.lue, V.enMouvement(porte.t, porte.mvt), nom);
        if (!o) { window.alert(nom + ' : position inconnue, commande impossible pour le moment'); return; }
        if (o.confirme && !window.confirm(o.texte)) return;
        envoie({action: 'volet', id: String(porte.o.id), ordre: o.ordre}, nom);
      } else if (cible == 'led') {
        if (lecture.j && j.led == null) { window.alert('Carré LED : non raccordé'); return; }
        o = ordreLed(j.led);
        if (window.confirm(o.texte)) envoie({action: 'led', etat: o.etat}, 'Carré LED');
      } else if (cible == 'camera' || cible == 'lampe') {
        nom = String((window.VOLETS[cible] || {}).nom || (cible == 'lampe' ? 'Projecteur' : 'Caméra'));
        var allumer = j[cible] != 'ON';
        if (window.confirm((allumer ? 'Allumer' : 'Éteindre') + ' : ' + nom + ' ?')) envoie({action: cible, etat: allumer ? 'ON' : 'OFF'}, nom);
      } else {
        var n = Number(cible.slice(2)), pf = !lecture.j ? undefined : ((Array.isArray(j.plateformes) && j.plateformes[n]) || null);
        nom = G.pf[n].nom;
        o = ordrePlateforme(pf, etat.bouge[n], nom);
        if (!o) { window.alert(nom + (pf ? " : carte des plateformes muette, seul l'arrêt est permis" : ' : non raccordée')); return; }
        if (o.confirme && !window.confirm(o.texte)) return;
        envoie({action: 'plateforme', id: String(n + 1), ordre: o.ordre}, nom);
        if (pf === undefined) window.alert(nom + " : lecture impossible, seul l'arrêt est permis (arrêt envoyé)");
      }
    };
    function image() {
      requestAnimationFrame(image);                       // en tete : une exception ne coupe pas l'animation
      var t = performance.now(), dt = avant == null ? 0 : t - avant, j = lecture.j || {}, l = Array.isArray(j.plateformes) ? j.plateformes : [];
      avant = t;
      G.pf.forEach(function (p, n) {                      // positions suivies meme vue cachee : pas de saut a la bascule
        var e = l[n], prec = etat.pf[n];
        if (e && e.etat == 'valide' && e.p != null && !isNaN(Number(e.p))) etat.pf[n] = poursuitPf(prec, Number(e.p), dt, p.tm, p.td);
        etat.bouge[n] = prec != null && etat.pf[n] !== prec;
      });
      if (svg.style.display == 'none') return;
      var cap = porte && porte.capteurs;
      pose(svg, {porte: porte && porte.dessinee != null ? porte.dessinee / 100 : 0, fins: cap ? V.etatsCapteurs(porte, lecture) : null,
        clig: cap ? [cap.ouverture.g.style.opacity, cap.fermeture.g.style.opacity] : null, lu: !!lecture.j, camera: j.camera, lampe: j.lampe, led: j.led,
        plateformes: j.plateformes, pf: etat.pf.map(function (q) { return q == null ? null : q / 100; }), bouge: etat.bouge});
    }
    image();
    return svg;
  }

  window.VoletsInterieur = {geometrie: geometrie, surRail: surRail, poursuitPf: poursuitPf, ordrePlateforme: ordrePlateforme, ordreLed: ordreLed,
    dessine: dessine, pose: pose, demarre: demarre};
  if (typeof document !== 'undefined' && window.Volets && window.Volets.facade) {
    try { demarre(); } catch (e) { if (window.console) console.error('voletsInterieur.js : ' + e.message); }
  }
})();
