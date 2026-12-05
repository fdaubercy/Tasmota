// Banc node des fonctions pures de la vue interieure du garage (plan garage-interieur-plateformes A1).
//
// UTILISATION (depuis la racine du depot ; node ou bun)
//     node outils_docs/scripts_python/outils_pc/test_volets_interieur.mjs [--js FICHIER]
// Code de sortie 0 = vert. --js : charge la vue interieure depuis FICHIER (temoin sur une copie), sinon
// data/garage/tasmota32p4-serveur-modbus/voletsInterieur.js. volets.js est charge avant, comme sur la page du P4.
//
// Verifie : rail de la porte (continu aux deux raccords), poursuite d'une plateforme (sans depasser la cible, bornee),
// ordre d'un clic sur une plateforme (arret jamais refuse ni confirme, muet = aucun mouvement, position inconnue = montee
// de recalage seule), ordre du carre LED, dessin sur un DOM minimal (plateformes non raccordees grisees, hachures pendant
// un mouvement, aucun pourcentage sur l'image). La bascule, les clics et la mesure du cadre : sonde test_volets_interieur_chrome.py.
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';

const i = process.argv.indexOf('--js');
const JS = i > 0 ? process.argv[i + 1] : path.join(process.cwd(), 'data/garage/tasmota32p4-serveur-modbus/voletsInterieur.js');
const echecs = [];
let nb = 0;
function verifie(obtenu, attendu, libelle) {
  nb++;
  const ok = typeof attendu === 'number' && typeof obtenu === 'number' ? Math.abs(obtenu - attendu) < 1e-9 : JSON.stringify(obtenu) === JSON.stringify(attendu);
  if (!ok) { echecs.push(libelle); console.log('KO   ' + libelle + '  -> obtenu ' + JSON.stringify(obtenu) + ', attendu ' + JSON.stringify(attendu)); }
}

// DOM minimal (meme modele que test_volets.mjs)
function noeud(nom) {
  return {nom, attrs: {}, enfants: [], style: {}, textContent: '',
    get firstChild() { return this.enfants[0] || null; },
    setAttribute(k, v) { this.attrs[k] = String(v); },
    getAttribute(k) { return k in this.attrs ? this.attrs[k] : null; },
    appendChild(e) { this.enfants.push(e); return e; },
    removeChild(e) { this.enfants.splice(this.enfants.indexOf(e), 1); return e; }};
}
function tous(n, f, r = []) { if (f(n)) r.push(n); n.enfants.forEach(e => tous(e, f, r)); return r; }
const fenetre = {};
const ctx = vm.createContext({window: fenetre, document: {createElementNS: (ns, nom) => noeud(nom)}, Math, Number, String, Array, Object, JSON, isNaN});
for (const f of [path.join(process.cwd(), 'data/sd/js/volets.js'), JS]) {
  try { vm.runInContext(fs.readFileSync(f, 'utf8'), ctx); } catch (e) { console.log('KO   chargement de ' + f + ' : ' + e.message); process.exit(1); }
}
const VI = fenetre.VoletsInterieur;
verifie(!!VI && ['geometrie', 'surRail', 'poursuitPf', 'ordrePlateforme', 'ordreLed', 'dessine', 'pose', 'demarre'].every(f => typeof VI[f] === 'function'), true,
  'window.VoletsInterieur porte geometrie, surRail, poursuitPf, ordrePlateforme, ordreLed, dessine, pose, demarre');
if (echecs.length) process.exit(1);

// Cotes du persist du P4 (conception § 5.2)
const INT = {activation: 'ON', longueur: 10, hauteur: 2.30, porte: {hauteur: 2.0, finRail: 2.2}, poutres: [[2.30, 2.50], [5.00, 5.20]],
  plateformes: [{x0: 2.60, x1: 4.90, bas: 0.10}, {x0: 5.30, x1: 7.60, bas: 0.10}]};
const g = VI.geometrie(INT);
const pres = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);

// Rail de la porte : montant vertical, quart de cercle, rail horizontal sous le plafond
verifie(VI.surRail(0, g), [g.railX, g.F], 'surRail(0) = bas du rail vertical (au sol)');
verifie(pres(VI.surRail(g.LV + g.LA, g), [g.railX + g.r, g.railY]) < 1e-9, true, 'surRail(LV + LA) = debut du rail horizontal');
verifie(pres(VI.surRail(g.LV - 1e-6, g), VI.surRail(g.LV + 1e-6, g)) < 1, true, 'surRail : continu au raccord vertical / quart de cercle');
verifie(pres(VI.surRail(g.LV + g.LA - 1e-6, g), VI.surRail(g.LV + g.LA + 1e-6, g)) < 1, true, 'surRail : continu au raccord quart de cercle / horizontal');
verifie([g.F - g.C, g.X(10)], [230, 1000], 'geometrie : 1 m = 100 u, hauteur 2,30 m sous plafond');

// Poursuite d'une plateforme : la position lue, a la vitesse de la plateforme, jamais au-dela
verifie(VI.poursuitPf(20, 80, 1000, 40, 40), 22.5, 'poursuitPf(20, 80, 1000, 40, 40) = 22,5 (100 en 40 s)');
verifie(VI.poursuitPf(20, 21, 1000, 40, 40), 21, 'poursuitPf : jamais au-dela de la cible');
verifie(VI.poursuitPf(50, 0, 1000, 40, 20), 45, 'poursuitPf : descente a la vitesse de tempsDescente');
verifie([VI.poursuitPf(20, 150, 99999, 40, 40), VI.poursuitPf(20, -5, 99999, 40, 40)], [100, 0], 'poursuitPf : bornee a [0, 100]');
verifie(VI.poursuitPf(null, 64, 16, 40, 40), 64, 'poursuitPf : premiere lecture -> la cible directement');

// Clic sur une plateforme
const OP = (pf, bouge) => { const o = VI.ordrePlateforme(pf, bouge, 'Plateforme 1'); return o && {ordre: o.ordre, confirme: o.confirme}; };
const SOUS = "Vérifiez que rien ni personne n'est sous la plateforme";
verifie(OP({p: 30, sens: 0, etat: 'valide'}, false), {ordre: 'monte', confirme: true}, 'plateforme basse (30) arretee : monter, confirme');
verifie(OP({p: 70, sens: 0, etat: 'valide'}, false), {ordre: 'descend', confirme: true}, 'plateforme haute (70) arretee : descendre, confirme');
verifie(OP({p: 50, sens: 0, etat: 'valide'}, false), {ordre: 'monte', confirme: true}, 'plateforme a 50 : monter (p > 50 descend, comme ordreClic)');
verifie([OP({p: 30, sens: 1, etat: 'valide'}, false), OP({p: 30, sens: 2, etat: 'valide'}, false), OP({p: 30, sens: 0, etat: 'valide'}, true)],
  [{ordre: 'arret', confirme: false}, {ordre: 'arret', confirme: false}, {ordre: 'arret', confirme: false}], 'en mouvement (sens 1, sens 2 ou dessin qui bouge) : arret sans confirmation');
const inc = VI.ordrePlateforme({p: null, sens: 0, etat: 'inconnue'}, false, 'Plateforme 1');
verifie([inc.ordre, inc.confirme, /recal/i.test(inc.texte)], ['monte', true, true], 'position inconnue : montee seule, texte qui dit le recalage');
verifie(VI.ordrePlateforme({p: 30, sens: 0, etat: 'muet'}, false, 'Plateforme 1'), null, 'esclave muet, plateforme arretee : aucun ordre');
verifie([OP({p: 30, sens: 0, etat: 'muet'}, true), OP({p: 30, sens: 1, etat: 'muet'}, false)], [{ordre: 'arret', confirme: false}, {ordre: 'arret', confirme: false}],
  "esclave muet en mouvement : l'arret part quand meme");
verifie([VI.ordrePlateforme(null, false, 'P'), VI.ordrePlateforme(null, true, 'P')], [null, null], 'plateforme non raccordee (reponse lue sans elle) : aucun ordre');
verifie([OP(undefined, false), OP(undefined, true)], [{ordre: 'arret', confirme: false}, {ordre: 'arret', confirme: false}],
  "lecture en echec (undefined) : seul l'arret part, sans confirmation (jamais refuse)");
verifie(['monte', 'descend'].map(o => VI.ordrePlateforme({p: o === 'monte' ? 10 : 90, sens: 0, etat: 'valide'}, false, 'Plateforme 1').texte.indexOf(SOUS) > 0), [true, true],
  'confirmation de mouvement : « ' + SOUS + ' »');

// Carre LED
verifie([VI.ordreLed('ON'), VI.ordreLed('OFF'), VI.ordreLed(undefined)],
  [{etat: 'OFF', texte: 'Éteindre : Carré LED ?'}, {etat: 'ON', texte: 'Allumer : Carré LED ?'}, {etat: 'ON', texte: 'Allumer : Carré LED ?'}], 'ordreLed : bascule ON/OFF, inconnu = allumer');

// Dessin
const E = (m) => Object.assign({porte: 0, fins: null, camera: null, lampe: null, led: null, plateformes: undefined, pf: [1, 1], bouge: [false, false]}, m);
const c = noeud('div'), svg = VI.dessine(c, INT);
const groupe = (n) => tous(svg, x => x.attrs['data-cible'] === 'pf' + n)[0];
const titre = (gr) => { const t = gr && gr.enfants.find(x => x.nom === 'title'); return t ? t.textContent : ''; };
VI.pose(svg, E({}));
verifie([groupe(0).style.opacity, groupe(1).style.opacity], ['0.45', '0.45'], 'sans « plateformes » dans la reponse : les deux plateformes grisees');
verifie([titre(groupe(0)), titre(groupe(1))], ['Plateforme 1 : non raccordée', 'Plateforme 2 : non raccordée'], 'sans « plateformes » : titre « non raccordée »');
const led = () => tous(svg, x => x.attrs['data-cible'] === 'led')[0];
verifie([led().style.opacity, titre(led())], ['0.45', 'Carré LED : non raccordé'], 'reponse lue sans « led » : carre LED grise, « non raccordé »');
VI.pose(svg, E({led: 'OFF'}));
verifie([led().style.opacity, titre(led())], ['', 'Carré LED : éteint'], 'led OFF lue : normale, « éteint »');
VI.pose(svg, E({lu: false}));
verifie([groupe(0).style.opacity, /lecture impossible/.test(titre(groupe(0))), led().style.opacity, titre(led())], ['0.45', true, '', 'Carré LED : état inconnu'],
  'lecture en echec : plateformes « lecture impossible », LED « état inconnu » (pas « non raccordé »)');
VI.pose(svg, E({plateformes: [{p: 100, sens: 0, etat: 'valide'}]}));
verifie([groupe(0).style.opacity, titre(groupe(1))], ['', 'Plateforme 2 : non raccordée'], 'plateforme 1 raccordee : normale ; la 2, absente de la liste, reste non raccordee');
VI.pose(svg, E({plateformes: [{p: null, sens: 0, etat: 'muet'}, {p: null, sens: 0, etat: 'inconnue'}]}));
verifie([groupe(0).style.opacity, /muette/.test(titre(groupe(0))), /inconnue/.test(titre(groupe(1)))], ['0.45', true, true], 'muet : grisee, titre « muette » ; inconnue : titre « inconnue »');
const hach = () => tous(groupe(1), x => /hach/.test(x.attrs.fill || '')).length;
VI.pose(svg, E({plateformes: [{p: 100, sens: 0, etat: 'valide'}, {p: 40, sens: 2, etat: 'valide'}], pf: [1, 0.5]}));
const enDescente = hach();
VI.pose(svg, E({plateformes: [{p: 100, sens: 0, etat: 'valide'}, {p: 40, sens: 0, etat: 'valide'}], pf: [1, 0.4]}));
verifie([enDescente > 0, hach()], [true, 0], 'hachures sous la plateforme pendant un mouvement seulement');
const etats = [E({}), E({porte: 0.5, fins: {ouverture: 'OFF', fermeture: 'OFF'}, camera: 'ON', lampe: 'ON', led: 'ON', plateformes: [{p: 40, sens: 1, etat: 'valide'}, {p: 60, sens: 2, etat: 'valide'}], pf: [0.4, 0.6], bouge: [true, true]})];
verifie(etats.map(e => { VI.pose(svg, e); return tous(svg, x => /%/.test(x.textContent)).length; }), [0, 0], "aucun texte en % sur l'image (regle du 2026-11-15)");

verifie(/<[\/!]/.test(fs.readFileSync(JS, 'utf8')), false, "aucun « </ » ni « <! » dans le texte (insere tel quel dans un script de la page)");

console.log(echecs.length ? echecs.length + ' echec(s) sur ' + nb + ' verification(s)' : '0 echec(s) sur ' + nb + ' verifications');
process.exit(echecs.length ? 1 : 0);
