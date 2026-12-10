'use strict';
// Mémo d'équilibrage du 7B (plan debits-pac-deux-cartes A9b) : cases de ?f=cases (une fois), modèle de ?f=etat (toutes les
// 2 s), actions par POST /equilibrage. Les textes venus de la carte (noms, conseil, message) arrivent échappés : innerHTML ;
// tout le reste par textContent.
const $ = id => document.getElementById(id);
let C = null, E = null, recu = 0, premier = true;
const fr = (x, d) => x == null ? '?' : x.toFixed(d).replace('.', ',');
const kw = n => n == null ? '?' : Math.round(n).toLocaleString('fr-FR');
const FR8 = ['', '1/8', '1/4', '3/8', '1/2', '5/8', '3/4', '7/8'];
const tours = n => { const t = Math.floor(n / 8), f = FR8[n % 8]; return t ? t + ' tour' + (t > 1 ? 's' : '') + (f ? ' ' + f : '') : (f ? f + ' de tour' : 'fermée'); };
const COUL = { max: 'var(--org)', idx: 'var(--bleu)', ok: 'var(--vert)', hi: 'color-mix(in srgb,var(--org) 72%,var(--fond))',
  lo: 'color-mix(in srgb,var(--bleu) 72%,var(--fond))', exclu: 'var(--inc)' };
const jauge = l => Math.max(0, Math.min(100, (l - 0.6) / 1.2 * 100));
const el = (tag, cls, txt) => { const e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; };

function montre(t) { const e = $('err'); e.textContent = t; e.hidden = false; clearTimeout(montre.t); montre.t = setTimeout(() => { e.hidden = true; }, 6000); }

async function post(champs) {
  try {
    const r = await fetch('/equilibrage', { method: 'POST', body: new URLSearchParams(champs) });
    let j = {};
    try { j = await r.json(); } catch (e) { /* corps vide */ }
    if (!r.ok) montre(j.erreur || 'Refusé par la carte (' + r.status + ')');
  } catch (e) { montre('Carte injoignable : action non faite'); }
  lit();
}

function construit() {
  C.avant.forEach(t => {
    const li = el('li', '', t);
    if (/^Pression/.test(t)) { li.id = 'avPres'; const g = el('span', 'tag'); g.style.marginLeft = '6px'; g.hidden = true; li.appendChild(g); }
    $('avant').appendChild(li);
  });
  C.phases.forEach((titre, i) => {
    const d = el('details', 'ph'); d.id = 'ph' + (i + 1);
    const s = el('summary');
    s.append(el('span', 'pn', String(i + 1)), el('span', '', titre));
    const pg = el('span', 'pg'); pg.appendChild(el('i')); s.append(pg, el('em'));
    const ul = el('ul', 'cs');
    C.cases.filter(c => c.phase === i + 1).forEach(c => {
      const li = el('li', 'c'); li.id = 'c' + c.n;
      const lab = el('label'), box = el('input'), txt = el('span', '', c.cmd ? c.court : c.long);
      box.type = 'checkbox';
      if (c.cmd) txt.appendChild(el('span', 'hint', c.long));
      if (c.n === '1.3') { const h = el('span', 'hint pr'); h.hidden = true; txt.appendChild(h); }   // bulle de la pression (A9e)
      lab.append(box, el('b', '', c.n), txt);
      li.appendChild(lab);
      if (c.cmd) li.appendChild(el('span', 'bolt', '⚡'));
      box.addEventListener('change', () => { box.checked = !box.checked; post({ action: 'cocher', n: c.n }); });
      ul.appendChild(li);
    });
    d.append(s, ul);
    $('phases').appendChild(d);
  });
  for (let i = 1; i <= 6; i++) {
    const r = el('div', 'dep'); r.id = 'd' + i;
    r.innerHTML = '<div class="l1"><div class="nm"><span class="n"></span><small></small></div><div class="jg"><b></b><i class="bd"></i><i class="u1"></i></div>' +
      '<div class="lv"></div></div><div class="cv"><span class="tag" hidden></span><span class="mot"></span><small class="pho"></small>' +
      '<span class="pos"><button type="button">−</button><small class="pv"></small><button type="button">+</button></span></div>';
    const [moins, plus] = r.querySelectorAll('.pos button');
    moins.title = 'Fermer d\'1/8 de tour (corrige la position notée)'; plus.title = 'Ouvrir d\'1/8 de tour (corrige la position notée)';
    moins.addEventListener('click', () => post({ action: 'position', d: i, v: E.departs[i - 1].position - 1 }));
    plus.addEventListener('click', () => post({ action: 'position', d: i, v: E.departs[i - 1].position + 1 }));
    $('departs').appendChild(r);
    $('eDep').appendChild(el('option', '', String(i))).value = i;
  }
  Object.keys(C.types).forEach(k => { const o = el('option', '', C.types[k][2]); o.value = k; $('eType').appendChild(o); });
  for (let v = 8; v <= 48; v += 4) { const o = el('option', '', tours(v)); o.value = v; $('eGo').appendChild(o); }
  $('eDep').addEventListener('change', () => remplitRad(true));
  $('eRad').addEventListener('change', () => remplitRad(true));
  $('eType').addEventListener('change', () => champRad('type', $('eType').value));
  [['eH', 'h'], ['eL', 'l'], ['eE', 'e'], ['eP', 'p'], ['eDt', 'dt']].forEach(([id, ch]) => $(id).addEventListener('change', () => champRad(ch, $(id).value)));
  ['tD', 'tR', 'tP'].forEach(id => $(id).addEventListener('input', reelle));
  $('eGo').addEventListener('change', () => post({ action: 'parametre', nom: 'grandeOuverte', v: $('eGo').value }));
  $('eMf').addEventListener('change', () => post({ action: 'parametre', nom: 'minFlow', v: $('eMf').value === '' ? 0 : $('eMf').value }));
  $('eCh').addEventListener('change', () => post({ action: 'chaud', v: $('eCh').value }));
  $('fait').addEventListener('click', () => post({ action: 'fait' }));
  $('rapide').addEventListener('click', () => { if (E) post({ action: 'rapide', v: E.rapide ? 'off' : 'on' }); });   // ordre explicite, jamais une bascule
  $('nouvelle').addEventListener('click', () => {
    if (confirm('Nouvelle séance : décocher toutes les cases, effacer conseil et photos ? Puissances, positions et paramètres sont gardés.')) post({ action: 'nouvelle' });
  });
  $('loi').innerHTML = loi();
}

function champRad(champ, v) { post({ action: 'radiateur', d: $('eDep').value, k: $('eRad').value, champ: champ, v: v }); }

// Radiateur choisi : champs selon le mode du type ; `force` : valeurs remises même si un champ a le focus
function remplitRad(force) {
  const d = E.departs[$('eDep').value - 1], rads = d.rads || [];
  const kAvant = $('eRad').value || '1', nb = Math.min(rads.length + 1, 4);
  if ($('eRad').options.length !== nb) {
    $('eRad').innerHTML = '';
    for (let k = 1; k <= nb; k++) { const o = el('option', '', k > rads.length ? k + ' (ajouter)' : String(k)); o.value = k; $('eRad').appendChild(o); }
    $('eRad').value = Math.min(kAvant, nb);
  }
  const k = $('eRad').value, r = rads[k - 1] || { type: 'a22', h: 600, l: 1000, e: 10, p: 1000, dt: 50 };
  const aucun = $('eType').querySelector('option[value="aucun"]');
  if (k > 1 && k <= rads.length && !aucun) { const o = el('option', '', 'Aucun (retirer ce radiateur)'); o.value = 'aucun'; $('eType').appendChild(o); }
  if (!(k > 1 && k <= rads.length) && aucun) aucun.remove();
  const mode = (C.types[r.type] || C.types.a22)[0];
  $('lH').hidden = mode === 'connu'; $('lL').hidden = mode !== 'longueur'; $('lE').hidden = mode !== 'elements';
  $('lP').hidden = $('lDt').hidden = mode !== 'connu';
  [['eType', r.type], ['eH', r.h], ['eL', r.l], ['eE', r.e], ['eP', r.p], ['eDt', r.dt]].forEach(([id, v]) => {
    if (force || document.activeElement !== $(id)) $(id).value = v == null ? '' : v;
  });
  $('pDep').textContent = kw(d.puissance);
  $('pNote').textContent = E.puissancesDefaut ? 'Puissances par défaut tant que la case 1.6 n\'est pas cochée.' : '';
  reelle();
}

// Puissance avec les températures de la PAC, à titre indicatif (rien n'est envoyé à la carte)
function reelle() {
  const v = id => parseFloat($(id).value), dt = (v('tD') + v('tR')) / 2 - v('tP'), d = E && E.departs[$('eDep').value - 1];
  const ok = isFinite(dt) && dt > 0 && d && d.puissance != null;
  $('pDt').textContent = isFinite(dt) ? fr(dt, 1) : '?';
  $('pReel').textContent = ok ? kw(d.puissance * Math.pow(dt / 50, 1.3)) : '?';
}

function rend() {
  const now = E;
  $('simu').hidden = !now.simulation;
  const muette = now.age == null || now.age > 2 * now.fenetre;   // comme memoRegles.suit : débits périmés
  $('dot').className = muette ? 'dot ko' : 'dot';
  $('liaison').textContent = now.age == null ? 'aucun relevé reçu' : (muette ? 'acquisition muette · ' : 'liaison OK · ') + 'relevé il y a ' + now.age + ' s';
  $('seance').textContent = (now.seance.ouverte ? 'séance ouverte' : 'séance fermée') + ', relevé ' + now.fenetre + ' s';
  const qs = now.departs.map(d => d.q).filter(q => q != null);
  $('total').textContent = qs.length ? 'Total ' + fr(qs.reduce((a, b) => a + b, 0), 1) + ' L/min' : 'Total ?';
  pression(now.pression || {});
  $('rapide').textContent = now.rapideBouton || (now.rapide ? 'Arrêter la mesure rapide' : 'Lancer la mesure rapide');
  $('rapide').disabled = !!now.simulation && !now.rapide;   // en simulation : arrêter seulement
  $('rapide').classList.toggle('on', !!now.rapide);
  C.phases.forEach((t, i) => {
    const p = i + 1, cs = C.cases.filter(c => c.phase === p), nd = cs.filter(c => now.cochees.includes(c.n)).length;
    const d = $('ph' + p);
    d.classList.toggle('fin', nd === cs.length); d.classList.toggle('cur', nd > 0 && nd < cs.length);
    d.querySelector('.pg i').style.width = (nd / cs.length * 100) + '%';
    d.querySelector('em').textContent = nd + '/' + cs.length;
    if (premier && p === now.phase) d.open = true;
  });
  C.cases.forEach(c => {
    const li = $('c' + c.n), fait = now.cochees.includes(c.n);
    li.querySelector('input').checked = fait;
    li.classList.toggle('d', fait); li.classList.toggle('u', c.n === now.etape);
  });
  const go = now.params.grandeOuverte;
  now.departs.forEach((d, i) => {
    const r = $('d' + (i + 1)), l = d.lambda;
    r.style.setProperty('--k', COUL[d.couleur] || COUL.exclu);
    r.querySelector('.n').innerHTML = d.nom;
    r.querySelector('.nm small').textContent = kw(d.puissance) + ' W · ' + fr(d.q, 1) + ' L/min';
    r.querySelector('.jg b').style.width = (l == null ? 0 : jauge(l)) + '%';
    r.querySelector('.lv').textContent = fr(l, 2);
    const tag = r.querySelector('.tag');
    tag.textContent = d.horsPlage ? 'hors plage du capteur' : d.couleur === 'max' ? 'la plus favorisée' : d.couleur === 'idx' ? 'branche index' : '';
    tag.hidden = !tag.textContent;
    r.querySelector('.mot').textContent = d.mot + (l == null ? '' : ' (' + (d.ecart >= 0 ? '+' : '−') + Math.abs(Math.round(d.ecart * 100)) + ' %)');
    const ph = now.photos || {}, lp = p => p && p.l && p.l[i] != null ? fr(p.l[i], 2) : null;
    const pd = lp(ph.depart), pr = lp(ph.derniere);
    r.querySelector('.pho').textContent = pd || pr ? 'photos : ' + [pd ? 'départ ' + pd : '', pr ? 'dernière ' + pr : ''].filter(Boolean).join(' · ') : '';
    r.querySelector('.pv').textContent = tours(d.position) + (d.position === go ? ' (grande ouverte)' : '');
    const [moins, plus] = r.querySelectorAll('.pos button');
    moins.disabled = d.position <= 0 || now.simulation; plus.disabled = d.position >= go || now.simulation;
    const o = $('eDep').options[i]; if (o.innerHTML !== (i + 1) + ' · ' + d.nom) o.innerHTML = (i + 1) + ' · ' + d.nom;
  });
  const c = now.conseil;
  $('tm').classList.toggle('g', !!c.grise);
  $('conseil').innerHTML = c.texte || 'Pas de conseil pour l\'instant';
  $('message').innerHTML = now.message || '';
  $('fait').disabled = !c.depart || c.grise || now.simulation;
  remplitRad(false);
  if (document.activeElement !== $('eGo')) $('eGo').value = go;
  if (document.activeElement !== $('eMf')) $('eMf').value = now.params.minFlow == null ? '' : now.params.minFlow;
  $('eCh').value = now.chaud ? '1' : '0';
  premier = false;
  tic();
}

// Pression du circuit (A9e, message du Pi de la cave relu par le 7B) : pastille du haut, étiquette du prérequis, bulle sous la
// case 1.3. Valeurs de la carte posées en textContent ; carte sans la clé pression : rien.
function pression(p) {
  if (!p.etat) { $('pres').hidden = true; return; }
  const de = (o, k) => Object.hasOwn(o, k) ? o[k] : undefined;
  const col = de({ normal: 'var(--bleu)', basse: 'var(--org)', haute: 'var(--org)', erreur: 'var(--rouge)' }, p.etat) || 'var(--inc)';
  const mot = de({ basse: 'basse', haute: 'haute', erreur: 'erreur capteur' }, p.etat) || '', connue = col !== 'var(--inc)';
  const val = () => { const b = el('b', '', (p.texte || '-,--') + ' bar'); b.style.color = col; b.style.fontWeight = 400; return b; };
  const dot = el('span', 'dot'); dot.style.background = col;
  $('pres').replaceChildren(dot, 'Pression ', val(), connue ? (mot ? ' · ' + mot : '') : ' · aucune mesure');
  $('pres').hidden = false;
  const g = $('avPres') && $('avPres').querySelector('.tag');
  if (g) { g.hidden = !connue; g.style.setProperty('--k', col); g.textContent = p.texte === '-,--' ? 'capteur muet ou en panne' : 'mesuré ' + p.texte + ' bar' + (mot ? ' : ' + mot : ''); }
  const h = $('c1.3') && $('c1.3').querySelector('.hint.pr');
  if (!h) return;
  h.hidden = !connue; h.style.borderColor = col; h.style.background = 'color-mix(in srgb,' + col + ' 14%,var(--fond))';
  if (!connue) return;
  const quand = p.age ? 'il y a ' + p.age + ' min' : 'à l\'instant';
  if (p.etat === 'erreur') {
    if (p.texte === '-,--') h.replaceChildren('Le Pi de la cave signale le capteur de pression muet ou en panne : aucune mesure récente.');
    else h.replaceChildren('Le Pi de la cave signale une panne du capteur de pression (dernière valeur ', val(), ').');
    return;
  }
  const suite = { basse: ', sous ' + p.min + ' bar : compléter le remplissage avant de cocher',
    haute: ', au-dessus de la plage conseillée à froid (' + p.plage + ' bar)' };
  h.replaceChildren('Pression mesurée par le Pi de la cave : ', val(), (de(suite, p.etat) || ', dans la plage conseillée (' + p.plage + ' bar)') +
    ' (relevé ' + quand + ').');
}

// Compte à rebours entre deux lectures du modèle
function tic() {
  if (!E) return;
  const reste = Math.max(0, E.attente - Math.floor((Date.now() - recu) / 1000)), total = Math.max(E.chaud ? 300 : 60, 120);
  $('attente').textContent = reste > 0 ? 'Attendre ' + (reste >= 60 ? Math.floor(reste / 60) + ' min ' : '') + (reste % 60) + ' s avant le conseil suivant (' +
    (E.chaud ? '5 min à chaud' : '60 s à froid') + ', et 2 min de débits stables).' : (E.phase === 3 ? 'Mesure libre : le conseil suit les débits.' : '');
  $('barre').style.width = (reste > 0 ? 100 * (1 - reste / total) : 100) + '%';
}

async function lit() {
  try {
    const r = await fetch('/equilibrage?f=etat', { cache: 'no-store' });
    if (!r.ok) throw new Error(r.status);
    E = await r.json(); recu = Date.now(); rend();
  } catch (e) { $('dot').className = 'dot ko'; $('liaison').textContent = 'liaison perdue avec la carte'; }
}

// Courbe de la loi d'eau aux réglages d'usine (lecture seule, recherche §7) : [3-00] −10 °C : 70 °C, [3-01] 15 °C : 45 °C
function loi() {
  const X = t => 46 + (t + 20) * 7.4, Y = v => 16 + (80 - v) * 3.35, P = [[-20, 70], [-10, 70], [15, 45], [20, 45]], j = a => a.map(p => X(p[0]) + ',' + Y(p[1])).join(' ');
  const band = P.map(p => X(p[0]) + ',' + Y(p[1] - 5)).join(' ') + ' ' + P.slice().reverse().map(p => X(p[0]) + ',' + Y(p[1] + 5)).join(' ');
  const g = [30, 40, 50, 60, 70, 80].map(v => `<line x1="46" x2="342" y1="${Y(v)}" y2="${Y(v)}" stroke="#33465a" stroke-width=".7"/><text x="40" y="${Y(v) + 4}" text-anchor="end" fill="#9FB3C8" font-size="13">${v}</text>`).join('') +
    [-20, -10, 0, 10, 20].map(t => `<line y1="16" y2="200" x1="${X(t)}" x2="${X(t)}" stroke="#33465a" stroke-width=".7"/><text x="${X(t)}" y="214" text-anchor="middle" fill="#9FB3C8" font-size="13">${t}</text>`).join('');
  return `<svg viewBox="0 0 360 244" font-family="Roboto Condensed,sans-serif"><polygon points="${band}" fill="#3FA7FF" fill-opacity=".14"/>${g}<polyline points="${j(P)}" fill="none" stroke="#3FA7FF" stroke-width="2.5"/>` +
    `<text x="${X(-10)}" y="${Y(70) - 8}" text-anchor="middle" fill="#E8EDF2" font-size="13">70 °C</text><text x="${X(15)}" y="${Y(45) - 8}" text-anchor="middle" fill="#E8EDF2" font-size="13">45 °C</text>` +
    `<text x="194" y="236" text-anchor="middle" fill="#9FB3C8" font-size="13">température extérieure (°C)</text><text transform="translate(11 108) rotate(-90)" text-anchor="middle" fill="#9FB3C8" font-size="13">départ (°C)</text></svg>`;
}

(async () => {
  try {
    const r = await fetch('/equilibrage?f=cases');
    C = await r.json();
  } catch (e) { montre('Cases du mémo illisibles : recharger la page'); return; }
  construit();
  await lit();
  setInterval(lit, 2000);
  setInterval(tic, 1000);
})();
