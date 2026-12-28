// Höhle selbst erkunden: kleines 2D-Spiel von oben, im Stil alter Handheld-Spiele (160 × 144 Bildpunkte, vier Farben).
// Kennt das übrige Spiel nicht. Was es braucht und meldet, steht unten bei window.Hoehle; eingebunden in src/module/hoehlen.js.
'use strict';
(() => {
// ---------- Spielgefühl: alles, woran man drehen kann ----------
const W = {
  breite: 38, hoehe: 32,          // Größe der Höhle in Kacheln
  tempo: 5.2,                     // Schritte je Sekunde
  licht: 3.4,                     // Sichtweite der Lampe
  trupp: 3,                       // so viele Treffer, bis der Trupp verloren ist
  funde: 12,                      // Fundstellen; Rohstoff und Menge kommen vom Server
  schlaege: 3,                    // Schläge je Fundstelle
  bruchSchlag: 1.6, bruchBeben: 2, bruchSekunde: 0.2, // so schnell wird die Decke brüchig (100 = Einsturz)
  warnung: 1.3,                   // Sekunden zwischen Rissen und Steinschlag
  flucht: 30,                     // Sekunden nach dem Einsturz
};
const PALETTEN = {
  'Klassisch': ['#dbe8a4', '#92b04c', '#416c3a', '#12281e'],
  'Eis': ['#eefcff', '#8cc6dd', '#3f6f9c', '#111c3c'],
  'Lava': ['#ffe3a3', '#ee8a43', '#97343a', '#2b0f22'],
  'Sand': ['#fff0c4', '#d6ac62', '#855a35', '#2c1b17'],
};
let cv, cx;                                  // sichtbares Bild, solange eine Höhle offen ist
const buf = document.createElement('canvas'); buf.width = 160; buf.height = 144;
const g = buf.getContext('2d', { willReadFrequently: true });
const GRAU = ['#000000', '#555555', '#aaaaaa', '#ffffff'];   // Farbnummer 0 (hell) bis 3 (dunkel)
const f = (i) => { g.fillStyle = GRAU[i]; };
const R = (i, x, y, w, h) => { f(i); g.fillRect(x, y, w, h); };

// ---------- Figuren: 0 hell … 3 dunkel, Punkt = durchsichtig ----------
const KOPF = {
  runter: ['....33333333....', '...3000000003...', '..300333333003..', '..303222222303..', '..303202222303..', '..303222222303..', '..300333333003..', '...3000000003...'],
  hoch:   ['....33333333....', '...3000000003...', '..300000000003..', '..300000000003..', '..300011110003..', '..300000000003..', '..301000000103..', '...3111111113...'],
  rechts: ['....33333333....', '...3000000003...', '..300003333333..', '..300032222223..', '..300032022223..', '..300032222223..', '..300003333333..', '...3000000003...'],
};
const RUMPF = {
  runter: ['..333111111333..', '.30031122113003.', '.30031111113003.', '..333111111333..'],
  hoch:   ['..333333333333..', '.30032222223003.', '.30032112223003.', '..333222222333..'],
  rechts: ['..3333111113....', '.32223100113....', '.32223100113....', '..3333111113....'],
};
const BEINE = [['...3003..3003...', '...3333..3333...'], ['...3003..3333...', '...3333.........'], ['...3333..3003...', '.........3333...']];
function figur(zeilen, spiegel) {
  const c = document.createElement('canvas'); c.width = 16; c.height = zeilen.length; const k = c.getContext('2d');
  zeilen.forEach((z, y) => [...z].forEach((p, x) => { if (p !== '.') { k.fillStyle = GRAU[+p]; k.fillRect(spiegel ? 15 - x : x, y, 1, 1); } }));
  return c;
}
const FIG = {};
for (const r of ['runter', 'hoch', 'rechts', 'links']) {
  const q = r === 'links' ? 'rechts' : r;
  FIG[r] = BEINE.map((b) => figur([...KOPF[q], ...RUMPF[q], ...b], r === 'links'));
}
const MINI = figur(['..333...', '.30003..', '.32223..', '.30003..', '..333...', '.31113..', '.3.3.3..'], false);

// ---------- Höhle erzeugen (gleicher Seed = gleiche Höhle) ----------
const RICHT = { hoch: [0, -1], runter: [0, 1], links: [-1, 0], rechts: [1, 0] };
const VIER = Object.values(RICHT);
const mische = (seed) => () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const FELS = 1, BODEN = 0, FUND = 2, AUSGANG = 3, TOR = 4, GEROELL = 5;
const I = (x, y) => y * W.breite + x;
const drin = (x, y) => x >= 0 && y >= 0 && x < W.breite && y < W.hoehe;

function erzeuge(seed, roh, menge) {
  const z = mische(seed), B = W.breite, H = W.hoehe;
  for (let versuch = 0; ; versuch++) {
    let k = Array.from({ length: B * H }, (_, i) => { const x = i % B, y = (i / B) | 0; return x < 2 || y < 2 || x > B - 3 || y > H - 3 || z() < 0.45 ? FELS : BODEN; });
    for (let n = 0; n < 4; n++) k = k.map((_, i) => {
      const x = i % B, y = (i / B) | 0; if (x < 2 || y < 2 || x > B - 3 || y > H - 3) return FELS;
      let s = 0; for (let dy = -1; dy < 2; dy++) for (let dx = -1; dx < 2; dx++) s += k[I(x + dx, y + dy)] === FELS; return s >= 5 ? FELS : BODEN;
    });
    // Eingang: oberste freie Stelle; alles, was von dort nicht erreichbar ist, wird Fels
    const start = k.indexOf(BODEN); if (start < 0) continue;
    const sx = start % B, sy = (start / B) | 0;
    const weit = new Int16Array(B * H).fill(-1), q = [start]; weit[start] = 0;
    for (let i = 0; i < q.length; i++) { const x = q[i] % B, y = (q[i] / B) | 0; for (const [dx, dy] of VIER) { const j = I(x + dx, y + dy); if (k[j] === BODEN && weit[j] < 0) { weit[j] = weit[q[i]] + 1; q.push(j); } } }
    const tief = weit[q[q.length - 1]];
    if ((q.length < 330 || q.length > 620 || tief < 38) && versuch < 400) continue;
    k = k.map((v, i) => (weit[i] < 0 ? FELS : v));
    k[I(sx, sy - 1)] = AUSGANG;
    // Fundstellen sitzen in der Wand, damit sie nie einen Weg versperren
    const wand = [];
    for (let y = 1; y < H - 1; y++) for (let x = 1; x < B - 1; x++) {
      if (k[I(x, y)] !== FELS) continue;
      const nah = VIER.map(([dx, dy]) => weit[I(x + dx, y + dy)]).filter((d) => d >= 0);
      if (nah.length && Math.min(...nah) > 5) wand.push({ x, y, d: Math.min(...nah), vorn: weit[I(x, y + 1)] >= 0 });
    }
    const torPlatz = wand.filter((w) => w.vorn).sort((a, b) => b.d - a.d)[0];
    if (torPlatz) k[I(torPlatz.x, torPlatz.y)] = TOR;
    const tor = torPlatz && { x: torPlatz.x, y: torPlatz.y, g: 2, offen: false };   // dahinter liegt der Fund und so viel wie an den besten Stellen
    const funde = new Map(); let gewicht = tor ? tor.g : 0;
    const frei = wand.filter((w) => w !== torPlatz).sort(() => z() - 0.5).sort((a, b) => (b.vorn - a.vorn));
    for (let n = 0; n < W.funde; n++) {
      // über alle Tiefen verteilen, mit Abstand zueinander
      const von = 5 + (tief - 5) * n / W.funde, bis = 5 + (tief - 5) * (n + 1) / W.funde + 2;
      const w = frei.find((o) => o.d >= von && o.d <= bis && k[I(o.x, o.y)] === FELS && [...funde.values()].every((a) => Math.abs(a.x - o.x) + Math.abs(a.y - o.y) > 4));
      if (!w) continue;
      const g0 = 0.5 + 1.5 * w.d / tief; gewicht += g0;
      k[I(w.x, w.y)] = FUND; funde.set(I(w.x, w.y), { x: w.x, y: w.y, g: g0, rest: W.schlaege });
    }
    // Menge auf die Fundstellen verteilen, tiefer liegt mehr. Der Rest vom Runden kommt in die letzte.
    const liste = [...(tor ? [tor] : []), ...funde.values()]; let rest = menge;
    liste.forEach((a, n) => { a.menge = n === liste.length - 1 ? rest : Math.floor(menge * a.g / gewicht / 10) * 10; rest -= a.menge; });
    return { k, weit, tief, funde, tor, sx, sy, roh, deko: k.map(() => z()) };
  }
}

// ---------- Ton ----------
let ton = true, ac = null;
function piep(hz, dauer, art = 'square', laut = 0.04, bis = hz) {
  if (!ton || !ac) return;
  const o = ac.createOscillator(), v = ac.createGain(), t = ac.currentTime;
  o.type = art; o.frequency.setValueAtTime(hz, t); o.frequency.exponentialRampToValueAtTime(bis, t + dauer);
  v.gain.setValueAtTime(laut, t); v.gain.exponentialRampToValueAtTime(0.0001, t + dauer);
  o.connect(v).connect(ac.destination); o.start(t); o.stop(t + dauer);
}
const grollen = (d = 0.5) => { for (let i = 0; i < 5; i++) piep(50 + Math.random() * 40, d * (0.5 + Math.random() / 2), 'sawtooth', 0.045, 30); };
const wecken = () => { try { ac = ac || new AudioContext(); if (ac.state === 'suspended') ac.resume(); } catch { ton = false; } };

// ---------- Zustand ----------
let H, s, palette = 'Klassisch', fertig = null, zu = null;
const ruhig = matchMedia('(prefers-reduced-motion: reduce)').matches;
const gedrueckt = [];                       // gehaltene Richtungen, zuletzt gedrückte zählt
function neu(plan) {
  H = erzeuge(plan.seed, plan.rohstoff, plan.menge);
  s = { art: 'start', wahl: 0, zeit: 0, x: H.sx, y: H.sy, vx: H.sx, vy: H.sy, weg: 1, dir: 'runter', schritte: 0,
    spur: [], trupp: W.trupp, beute: 0, bruch: 0, beben: 9, risse: [], staub: [], wackeln: 0, unverwundbar: 0, flucht: null,
    gesehen: new Uint8Array(W.breite * W.hoehe), text: null, zahl: null, schlag: 0, geroell: new Map() };
  sehen();
}
const sage = (zeilen, danach) => { s.text = { zeilen, danach, t: 0 }; };
const kachel = (x, y) => (drin(x, y) ? H.k[I(x, y)] : FELS);
const tausend = (n) => String(n).replace(/\B(?=(\d{3})+$)/g, '.');
function sehen() {
  const r = Math.ceil(W.licht);
  for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (dx * dx + dy * dy <= W.licht * W.licht && drin(s.x + dx, s.y + dy)) s.gesehen[I(s.x + dx, s.y + dy)] = 1;
}
// Ausgang der Erkundung: gleich melden, damit nichts verloren geht, auch wenn man die Seite danach schließt
function ende(gut, zeilen) {
  s.art = 'ende'; s.gut = gut; s.zeilen = zeilen; s.warte = 0.6; s.text = null; ausAlle();
  fertig({ gut, beute: gut ? s.beute : 0 });
  if (gut) [523, 659, 784, 1047].forEach((h, i) => setTimeout(() => piep(h, 0.16), i * 110)); else [330, 262, 196, 131].forEach((h, i) => setTimeout(() => piep(h, 0.25), i * 170));
}
function treffer() {
  s.trupp--; s.unverwundbar = 2; piep(200, 0.35, 'sawtooth', 0.07, 60);
  if (s.trupp <= 0) return ende(false, ['Verschüttet!', '', 'Der Trupp kehrt', 'nicht zurück.', 'Alle Funde sind', 'verloren.']);
  s.hinweis = { t: 2.2, z: 'Einer verletzt!' };
}
function beben() {
  // Risse um den Trupp herum, einer immer genau unter ihm: stehen bleiben ist gefährlich
  const tiefe = Math.max(0, H.weit[I(s.x, s.y)]) / H.tief, zahl = 3 + Math.round(tiefe * 3) + (s.flucht !== null ? 2 : 0);
  const platz = []; for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) if ((dx || dy) && kachel(s.x + dx, s.y + dy) === BODEN) platz.push([s.x + dx, s.y + dy]);
  platz.sort(() => Math.random() - 0.5);
  for (const [x, y] of [[s.x, s.y], ...platz.slice(0, zahl - 1)]) if (!s.risse.some((r) => r.x === x && r.y === y)) s.risse.push({ x, y, t: W.warnung });
  s.wackeln = 0.35; if (s.flucht === null) s.bruch += W.bruchBeben; grollen(0.4);
}
function aktion() {
  if (s.text) { if (s.text.t > 0.15) { const d = s.text.danach; s.text = null; d && d(); } return; }
  if (s.art === 'karte') { s.art = 'spiel'; return; }
  if (s.art === 'start') {
    if (s.wahl === 1) return zu();
    s.art = 'spiel'; piep(660, 0.1); s.hinweis = { t: 3, z: 'Suche ' + H.roh + '!' }; return;
  }
  if (s.art === 'ende') { if (s.warte <= 0) zu(); return; }
  if (s.art === 'frage') {
    if (s.wahl === 1) s.art = 'spiel';
    else ende(true, s.beute ? ['Zurück!', '', 'Der Trupp bringt', tausend(s.beute) + ' ' + H.roh, ...(H.tor && H.tor.offen ? ['und etwas Altes', 'mit.'] : ['mit.'])] : ['Zurück!', '', 'Der Trupp kommt', 'ohne Fund heraus.', 'Die Höhle bleibt', 'offen.']);
    return;
  }
  if (s.weg < 1 || s.schlag > 0) return;
  const [dx, dy] = RICHT[s.dir], x = s.x + dx, y = s.y + dy, k = kachel(x, y);
  if (k === FUND) {
    const a = H.funde.get(I(x, y)); s.schlag = 0.28; a.rest--; s.bruch += W.bruchSchlag; splitter(x, y); piep(180, 0.08, 'square', 0.05, 90);
    if (a.rest <= 0) { H.k[I(x, y)] = BODEN; H.weit[I(x, y)] = H.weit[I(s.x, s.y)] + 1; H.funde.delete(I(x, y)); s.beute += a.menge; s.zahl = { x, y, t: 1.1, z: '+' + a.menge }; piep(784, 0.08); setTimeout(() => piep(1175, 0.14), 80); }
  } else if (k === GEROELL) {
    const n = s.geroell.get(I(x, y)) - 1; s.schlag = 0.28; splitter(x, y); piep(140, 0.08, 'square', 0.05, 70);
    if (n <= 0) { H.k[I(x, y)] = BODEN; s.geroell.delete(I(x, y)); } else s.geroell.set(I(x, y), n);
  } else if (k === TOR) {
    if (H.tor.offen) sage(['Die Kammer ist', 'jetzt leer.']);
    else { piep(98, 0.6, 'triangle', 0.1); sage(['Ein glattes Tor', 'mit fremden', 'Zeichen.'], () => sage(['Eine Hand passt', 'genau hinein.'], torAuf)); }
  }
  else if (k === AUSGANG) { s.art = 'frage'; s.wahl = 0; }
}
function richtung(r) {                      // einzelner Tastendruck für Menüs
  if ((s.art === 'start' || s.art === 'frage') && (r === 'hoch' || r === 'runter')) { s.wahl = 1 - s.wahl; piep(440, 0.04); }
}
// Das Tor gibt frei, was dahinter liegt. Was der Fund ist, steht erst im Bericht: Der Server schickt ihn, wenn der Trupp heil draußen ist.
function torAuf() {
  H.tor.offen = true; s.beute += H.tor.menge; s.zahl = { x: H.tor.x, y: H.tor.y, t: 1.1, z: '+' + H.tor.menge };
  s.wackeln = 0.35; piep(70, 0.7, 'triangle', 0.1, 140); [392, 523, 659].forEach((h, i) => setTimeout(() => piep(h, 0.2, 'triangle', 0.08), 500 + i * 130));
  sage(['Das Tor geht auf.', 'Dahinter liegt', H.roh + ' …'], () => sage(['… und etwas, das', 'nicht von uns', 'stammt.'], () => sage(['Wir nehmen es', 'mit. Draußen', 'sehen wir nach.'])));
}
const karteUm = () => { if (s.text) return; if (s.art === 'spiel') s.art = 'karte'; else if (s.art === 'karte') s.art = 'spiel'; };
function splitter(x, y) { for (let i = 0; i < 7; i++) s.staub.push({ x: x * 16 + 8, y: y * 16 + 8, dx: (Math.random() - 0.5) * 60, dy: -20 - Math.random() * 40, t: 0.4 }); }

// ---------- Ein Zeitschritt ----------
function schritt(dt) {
  s.zeit += dt;
  if (s.text) { s.text.t += dt; return; }
  if (s.art === 'ende') { s.warte -= dt; return; }
  if (s.art !== 'spiel') return;
  for (const n of ['schlag', 'wackeln', 'unverwundbar']) s[n] = Math.max(0, s[n] - dt);
  for (const n of ['zahl', 'hinweis']) if (s[n] && (s[n].t -= dt) <= 0) s[n] = null;
  s.staub = s.staub.filter((p) => { p.t -= dt; p.x += p.dx * dt; p.y += p.dy * dt; p.dy += 160 * dt; return p.t > 0; });
  // Laufen
  if (s.weg < 1) s.weg = Math.min(1, s.weg + dt * W.tempo);
  if (s.weg >= 1 && gedrueckt.length && s.schlag <= 0) {
    s.dir = gedrueckt[gedrueckt.length - 1];
    const [dx, dy] = RICHT[s.dir], k = kachel(s.x + dx, s.y + dy);
    if (k === BODEN) { s.spur.unshift([s.x, s.y]); s.spur.length = Math.min(s.spur.length, 4); s.vx = s.x; s.vy = s.y; s.x += dx; s.y += dy; s.weg = 0; s.schritte++; sehen(); }
    else if (k === AUSGANG && !s.amAusgang) { s.amAusgang = true; if (s.schritte) { s.art = 'frage'; s.wahl = 0; } }
    if (k !== AUSGANG) s.amAusgang = false;
  } else if (!gedrueckt.length) s.amAusgang = false;
  // Decke
  const d = Math.max(0, H.weit[I(s.x, s.y)]);
  if (d > 4 || s.flucht !== null) {
    if (s.flucht === null) s.bruch += W.bruchSekunde * dt;
    s.beben -= dt;
    if (s.beben <= 0) { beben(); s.beben = s.flucht !== null ? 1.6 : (8.5 - 4 * d / H.tief - 2.5 * s.bruch / 100) * (0.8 + Math.random() * 0.4); }
  }
  for (const r of s.risse) {
    r.t -= dt; if (r.t > 0) continue;
    splitter(r.x, r.y); s.wackeln = 0.2; piep(90, 0.2, 'sawtooth', 0.05, 40);
    if (r.x === s.x && r.y === s.y) { if (s.unverwundbar <= 0) { treffer(); if (s.art === 'ende') return; } }
    else if (kachel(r.x, r.y) === BODEN && Math.random() < 0.6) { H.k[I(r.x, r.y)] = GEROELL; s.geroell.set(I(r.x, r.y), 2); }
  }
  s.risse = s.risse.filter((r) => r.t > 0);
  if (s.bruch >= 100 && s.flucht === null) { s.flucht = W.flucht; s.beben = 1; grollen(1); s.wackeln = 0.8; sage(['Die Höhle stürzt', 'ein! Dem Pfeil', 'nach, raus hier!']); }
  if (s.flucht !== null && (s.flucht -= dt) <= 0) ende(false, ['Verschüttet!', '', 'Die Höhle ist', 'eingestürzt.', 'Trupp und Funde', 'sind verloren.']);
}

// ---------- Zeichnen ----------
const text = (z, x, y, i = 3) => { f(i); g.font = '8px Pixel'; g.textBaseline = 'top'; g.fillText(z, x, y); };
function kasten(x, y, b, h) { R(3, x, y, b, h); R(0, x + 1, y + 1, b - 2, h - 2); R(3, x + 3, y + 3, b - 6, h - 6); R(0, x + 4, y + 4, b - 8, h - 8); }
function felsKachel(x, y, px, py) {
  const z = H.deko[I(x, y)], offen = (a, b) => drin(a, b) && H.k[I(a, b)] !== FELS && H.k[I(a, b)] !== FUND && H.k[I(a, b)] !== TOR;
  if (offen(x, y + 1)) {                    // Wand von vorn
    R(2, px, py, 16, 16); R(1, px, py, 16, 3); R(0, px + (z * 9 | 0), py, 5, 1);
    R(3, px + (z * 10 | 0), py + 5, 1, 6); R(3, px + (z * 10 | 0), py + 11, 5, 1); R(1, px + ((z * 37) % 11 | 0), py + 7, 3, 1); R(3, px, py + 14, 16, 2);
  } else {
    R(3, px, py, 16, 16); if (z < 0.3) R(2, px + 5, py + 6, 3, 1);
    if (offen(x, y - 1)) R(2, px, py, 16, 3);
    if (offen(x - 1, y)) R(2, px, py, 2, 16);
    if (offen(x + 1, y)) R(2, px + 14, py, 2, 16);
  }
}
function brocken(px, py) {
  R(3, px + 3, py + 2, 10, 13); R(3, px + 1, py + 5, 14, 9); R(1, px + 3, py + 5, 10, 8); R(1, px + 4, py + 3, 7, 3); R(0, px + 4, py + 4, 4, 2); R(2, px + 7, py + 8, 6, 5); R(2, px + 3, py + 11, 10, 2); R(3, px + 8, py + 5, 1, 4);
}
function zeichneKachel(x, y, px, py) {
  const k = kachel(x, y), z = drin(x, y) ? H.deko[I(x, y)] : 0;
  if (!drin(x, y)) return R(3, px, py, 16, 16);
  if (k === FELS) return felsKachel(x, y, px, py);
  if (k === FUND) {
    felsKachel(x, y, px, py); const r = H.funde.get(I(x, y)).rest;
    for (const [a, b, h] of [[2, 5, 8], [7, 3, 11], [11, 6, 7]].slice(0, r)) { R(3, px + a - 1, py + b - 1, 5, h + 2); R(0, px + a, py + b, 2, h); R(1, px + a + 2, py + b + 1, 1, h - 1); }
    if ((s.zeit * 1.3 + z * 5) % 2 < 0.2) { R(0, px + 8, py, 1, 5); R(0, px + 6, py + 2, 5, 1); }
    return;
  }
  if (k === AUSGANG) { R(3, px, py, 16, 16); R(0, px + 2, py + 3, 12, 13); R(0, px + 4, py + 1, 8, 2); R(1, px + 2, py + 13, 12, 3); return; }
  if (k === TOR && H.tor.offen) {           // Torflügel zur Seite geschoben, dahinter die leere Kammer
    R(3, px, py, 16, 16); R(1, px, py + 1, 3, 14); R(1, px + 13, py + 1, 3, 14); R(2, px + 4, py + 11, 8, 4); R(1, px + 5, py + 12, 6, 2); return;
  }
  if (k === TOR) { R(3, px, py, 16, 16); R(1, px + 1, py + 1, 14, 14); R(2, px + 7, py + 1, 2, 14); R(3, px + 5, py + 5, 6, 6); R(0, px + 6, py + 6, 4, 4); if (s.zeit % 2 < 1) R(2, px + 7, py + 7, 2, 2); R(3, px + 3, py + 3, 1, 3); R(3, px + 12, py + 10, 1, 3); return; }
  // Boden
  R(1, px, py, 16, 16);
  if (z < 0.25) { R(2, px + 3 + z * 20, py + 4, 2, 1); R(2, px + 11, py + 11, 1, 1); } else if (z < 0.4) { R(0, px + 9, py + 5, 2, 1); R(2, px + 9, py + 6, 3, 1); }
  else if (z > 0.955) { R(2, px + 2, py + 6, 12, 6); R(2, px + 4, py + 5, 8, 8); R(0, px + 5 + ((s.zeit * 2) % 4 | 0), py + 7, 4, 1); }
  else if (z > 0.9) { R(3, px + 5, py + 6, 6, 3); R(0, px + 6, py + 6, 4, 2); R(3, px + 7, py + 9, 2, 3); }
  if (kachel(x, y - 1) === FELS || kachel(x, y - 1) === FUND) R(2, px, py, 16, 2);
  if (k === GEROELL) brocken(px, py);
}
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
const farbe = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
let lx = 80, ly = 64;
function male() {
  const t = s.weg, wx = (s.vx + (s.x - s.vx) * t) * 16, wy = (s.vy + (s.y - s.vy) * t) * 16;
  const ruck = s.wackeln > 0 && !ruhig ? Math.round(Math.sin(s.zeit * 70) * 2) : 0;
  const kx = Math.round(wx) - 72 + ruck, ky = Math.round(wy) - 56;
  const welt = s.art === 'spiel' || s.art === 'frage' || (s.art === 'ende' && !s.gut && s.schritte > 0);
  R(3, 0, 0, 160, 144);
  if (welt) {
    const ax = Math.floor(kx / 16), ay = Math.floor(ky / 16);
    for (let y = ay; y < ay + 9; y++) for (let x = ax; x < ax + 11; x++) zeichneKachel(x, y, x * 16 - kx, y * 16 - ky);
    for (const r of s.risse) { const a = r.x * 16 - kx, b = r.y * 16 - ky, w = 1 - r.t / W.warnung; // Schatten wächst, Staub rieselt
      R(3, a + 3, b + 5, 5, 1); R(3, a + 7, b + 6, 1, 4); R(3, a + 7, b + 9, 6, 1); R(3, a + 4, b + 10, 1, 3); const m = 2 + w * 5 | 0; R(2, a + 8 - m, b + 8 - (m >> 1), m * 2, m);
      R(3, a + 8 - m + 1, b + 8 - (m >> 1) + 1, m * 2 - 2, Math.max(1, m - 2)); for (let i = 0; i < 4; i++) R(0, a + 3 + i * 3, b + ((s.zeit * 40 + i * 9) % 16 | 0), 1, 2); }
    // Trupp: vorne die Leitung, dahinter der Rest
    const bild = s.weg < 1 ? 1 + (s.schritte % 2) : 0;
    for (let i = s.trupp - 1; i > 0; i--) { const jetzt = s.spur[i - 1], vor = s.spur[i]; if (!jetzt) continue; const v = vor || jetzt;
      const fx = (v[0] + (jetzt[0] - v[0]) * t) * 16, fy = (v[1] + (jetzt[1] - v[1]) * t) * 16, ziel = i === 1 ? [s.x, s.y] : s.spur[i - 2], ex = ziel[0] - jetzt[0], ey = ziel[1] - jetzt[1];
      g.drawImage(FIG[ex > 0 ? 'rechts' : ex < 0 ? 'links' : ey < 0 ? 'hoch' : 'runter'][bild], Math.round(fx) - kx, Math.round(fy) - ky); }
    lx = Math.round(wx) - kx + 8; ly = Math.round(wy) - ky + 8;
    if (!(s.unverwundbar > 0 && s.zeit * 10 % 2 < 1)) { const [dx, dy] = RICHT[s.dir], st = s.schlag > 0.14 ? 3 : 0; g.drawImage(FIG[s.dir][bild], lx - 8 + dx * st, ly - 8 + dy * st + 1); }
    for (const p of s.staub) R(0, p.x - kx | 0, p.y - ky | 0, 2, 2);
  }
  const bilddaten = g.getImageData(0, 0, 160, 144), p = bilddaten.data, pal = PALETTEN[palette].map(farbe);
  const idx = new Uint8Array(160 * 144);
  for (let i = 0; i < idx.length; i++) idx[i] = (p[i * 4] + 42) / 85 | 0;
  if (welt) {                               // Lampe: nach außen dunkler, bekannte Wege bleiben schwach sichtbar
    const flacker = Math.sin(s.zeit * 9) * 0.6, r = W.licht * 16 + flacker;
    for (let y = 0; y < 128; y++) for (let x = 0; x < 160; x++) {
      const i = y * 160 + x, d = Math.hypot(x - lx, y - ly) / r, b = (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16;
      if (d < 0.62) continue;
      const kX = (x + kx) >> 4, kY = (y + ky) >> 4;
      if (d < 1 + b * 0.12) { idx[i] = Math.min(3, idx[i] + ((d - 0.62) / 0.4 > b ? 1 : 0)); continue; }
      const k = kachel(kX, kY); idx[i] = k === AUSGANG && s.gesehen[I(kX, kY)] ? 1 : drin(kX, kY) && s.gesehen[I(kX, kY)] && k === BODEN && b > 0.35 ? 2 : 3;
    }
  }
  for (let i = 0; i < idx.length; i++) { const v = idx[i] * 85; p[i * 4] = p[i * 4 + 1] = p[i * 4 + 2] = v; }
  g.putImageData(bilddaten, 0, 0);
  oben(welt);
  const e = g.getImageData(0, 0, 160, 144), q = e.data;
  for (let i = 0; i < q.length; i += 4) { const c = pal[Math.min(3, (q[i] + 42) / 85 | 0)]; q[i] = c[0]; q[i + 1] = c[1]; q[i + 2] = c[2]; q[i + 3] = 255; }
  cx.putImageData(e, 0, 0);
}
function pfeil(x, y, r) { const [dx, dy] = RICHT[r]; for (let i = 0; i < 6; i++) { const b = 6 - i; dx ? R(0, x + dx * i, y - b, 1, b * 2) : R(0, x - b, y + dy * i, b * 2, 1); } }
function oben(welt) {
  if (welt) {
    R(0, 0, 128, 160, 16); R(3, 0, 128, 160, 1);
    for (let i = 0; i < s.trupp; i++) g.drawImage(MINI, 2 + i * 8, 133);
    text(tausend(s.beute), 34, 133);
    if (s.flucht !== null) { if (s.zeit % 0.6 < 0.4) text('RAUS ' + Math.ceil(s.flucht), 98, 133); }
    else { text('Decke', 76, 133); R(3, 118, 133, 40, 8); R(0, 119, 134, 38, 6); const b = Math.max(0, 1 - s.bruch / 100) * 36 | 0; if (b > 11 || s.zeit % 0.5 < 0.3) R(b > 11 ? 2 : 3, 120, 135, b, 4); }
    if (s.zahl) text(s.zahl.z, lx - 14, ly - 22 - (1.1 - s.zahl.t) * 10 | 0, 0);
    if (s.hinweis) { const b = s.hinweis.z.length * 8 + 6; R(3, 0, 0, b, 13); text(s.hinweis.z, 3, 3, 0); }
    if (s.flucht !== null && s.art === 'spiel') {
      const hier = H.weit[I(s.x, s.y)], r = Object.keys(RICHT).find((n) => { const j = I(s.x + RICHT[n][0], s.y + RICHT[n][1]); return hier === 0 ? H.k[j] === AUSGANG : H.weit[j] >= 0 && H.weit[j] < hier; });
      if (r && s.zeit % 0.5 < 0.35) pfeil(lx + RICHT[r][0] * 14, ly + RICHT[r][1] * 14, r);
    }
  }
  if (s.art === 'start') {
    // Höhleneingang im Fels, davor der Trupp
    R(2, 0, 0, 160, 80); for (let i = 0; i < 22; i++) { R(1, (i * 53) % 156, (i * 29) % 52, 5, 1); R(3, (i * 71) % 156, (i * 37) % 60, 1, 5); }
    for (const [a, b, i] of [[34, 56, 1], [30, 51, 3]]) for (let y = 0; y < b; y++) { const w = Math.round(a * Math.sqrt(1 - ((b - y) / b) ** 2)); R(i, 80 - w, 76 - b + y, w * 2, 1); }
    R(1, 0, 74, 160, 70); R(0, 0, 74, 160, 1); for (let i = 0; i < 9; i++) R(2, (i * 47) % 150, 77 + (i * 5) % 9, 4, 1);
    g.drawImage(FIG.hoch[0], 72, 64); g.drawImage(FIG.hoch[0], 54, 69); g.drawImage(FIG.hoch[0], 90, 69);
    kasten(0, 88, 160, 56); text('Höhle erkunden?', 10, 96); text('Hineingehen', 20, 112); text('Später', 20, 126); text('>', 10, s.wahl ? 126 : 112);
  }
  if (s.art === 'frage') { kasten(0, 76, 160, 52); text('Höhle verlassen?', 10, 84); text('Ja, zurück', 20, 98); text('Weiter suchen', 20, 111); text('>', 10, s.wahl ? 111 : 98); }
  if (s.art === 'karte') {
    R(3, 0, 0, 160, 144);
    for (let y = 0; y < W.hoehe; y++) for (let x = 0; x < W.breite; x++) { if (!s.gesehen[I(x, y)]) continue; const k = H.k[I(x, y)]; if (k === FELS) continue; R(k === BODEN ? 2 : k === GEROELL ? 3 : k === FUND ? 1 : 0, 4 + x * 4, 2 + y * 4, 4, 4); }
    if (s.zeit % 0.6 < 0.4) R(0, 4 + s.x * 4, 2 + s.y * 4, 4, 4);
    R(0, 0, 132, 160, 12); R(0, 4 + H.sx * 4 + 1, 2 + (H.sy - 1) * 4, 2, 4); text('Weiter: Aktion', 24, 134);
  }
  if (s.art === 'ende') { const z = s.zeilen; kasten(4, 14, 152, 108); z.forEach((a, i) => text(a, 12, 24 + i * 13)); if (s.zeit % 1 < 0.6 && s.warte <= 0) text('Weiter >', 84, 108); }
  if (s.text) { kasten(0, 80, 160, 48); s.text.zeilen.forEach((a, i) => text(a.slice(0, s.text.t * 40 + 1 | 0), 10, 87 + i * 12)); }
}

// ---------- Eingaben ----------
const TASTEN = { ArrowUp: 'hoch', KeyW: 'hoch', ArrowDown: 'runter', KeyS: 'runter', ArrowLeft: 'links', KeyA: 'links', ArrowRight: 'rechts', KeyD: 'rechts', Space: 'a', Enter: 'a', KeyM: 'karte' };
let halten = false;
function an(t) { wecken(); if (t === 'a') { halten = true; aktion(); } else if (t === 'karte') karteUm(); else { if (!gedrueckt.includes(t)) gedrueckt.push(t); richtung(t); } }
function aus(t) { if (t === 'a') halten = false; const i = gedrueckt.indexOf(t); if (i >= 0) gedrueckt.splice(i, 1); }
const ausAlle = () => { gedrueckt.length = 0; halten = false; };

// ---------- Fenster ----------
const FENSTER = `
  <div class="hoehle-geraet">
    <div class="hoehle-kreuz"><button data-t="hoch" aria-label="Hoch">▲</button><button data-t="links" aria-label="Links">◀</button><i></i><button data-t="rechts" aria-label="Rechts">▶</button><button data-t="runter" aria-label="Runter">▼</button></div>
    <div class="hoehle-rahmen"><canvas width="160" height="144" tabindex="0" role="img" aria-label="Spielbild der Höhle"></canvas></div>
    <div class="hoehle-knoepfe"><button class="rund" data-t="a">Aktion</button><button data-t="karte">Karte</button></div>
  </div>
  <div class="hoehle-fuss">
    <p><b>Pfeiltasten</b> laufen, <b>Leertaste</b> abbauen und bestätigen, <b>M</b> Karte. Bei Rissen und Staub am Boden schnell weg. Ist die Decke am Ende, bleiben 30 Sekunden bis zum Ausgang.</p>
    <p class="hoehle-meldung" role="status"></p>
    <button class="zweit klein" data-w="ton"></button> <button class="zweit klein" data-w="abbrechen">Abbrechen</button>
  </div>`;

// plan: { seed, rohstoff, menge } vom Server, farben: Name aus PALETTEN.
// melden({ gut, beute }) schickt das Ergebnis ab und gibt ein Promise zurück; es darf scheitern, dann gibt es „Nochmal senden“.
function oeffne({ plan, farben, melden }) {
  if (cv) return;
  const huelle = document.createElement('div');
  huelle.className = 'hoehle-ebene'; huelle.setAttribute('role', 'dialog'); huelle.setAttribute('aria-modal', 'true'); huelle.setAttribute('aria-label', 'Höhle erkunden');
  huelle.innerHTML = FENSTER;
  const spiel = document.getElementById('spiel'), knopf = (w) => huelle.querySelector(`[data-w="${w}"]`), meldung = huelle.querySelector('.hoehle-meldung');
  document.body.append(huelle); if (spiel) spiel.inert = true;
  cv = huelle.querySelector('canvas'); cx = cv.getContext('2d');
  palette = PALETTEN[farben] ? farben : 'Klassisch';
  let laeuft = true, zuletzt = 0, rest = 0, offen = null;   // offen: Ergebnis, das noch nicht beim Server ist

  zu = () => {
    if (offen) return;                      // erst schließen, wenn der Server das Ergebnis hat
    laeuft = false; ausAlle(); cv = cx = null;
    removeEventListener('keydown', runter, true); removeEventListener('keyup', hoch, true);
    removeEventListener('blur', ausAlle); removeEventListener('resize', groesse); removeEventListener('beforeunload', warnen);
    if (spiel) spiel.inert = false;
    huelle.remove();
  };
  async function senden() {
    meldung.textContent = 'Ergebnis wird gespeichert …';
    try { await melden(offen); offen = null; meldung.textContent = ''; }
    catch (e) {
      meldung.textContent = 'Das Ergebnis konnte nicht gespeichert werden: ' + (e.message || e) + ' ';
      const nochmal = Object.assign(document.createElement('button'), { className: 'klein', textContent: 'Nochmal senden', onclick: senden });
      const lassen = Object.assign(document.createElement('button'), { className: 'zweit klein', textContent: 'Ohne Speichern schließen', onclick: () => { offen = null; zu(); } });
      meldung.append(nochmal, ' ', lassen);
    }
  }
  fertig = (ergebnis) => { offen = ergebnis; knopf('abbrechen').hidden = true; senden(); };

  // Solange die Höhle offen ist, gehören alle Tasten ihr
  function runter(e) {
    e.stopPropagation();
    const t = TASTEN[e.code]; if (!t || e.ctrlKey || e.metaKey || e.altKey) return;
    if (t === 'a' && e.target.closest && e.target.closest('button')) return;
    e.preventDefault(); if (!e.repeat) an(t);
  }
  function hoch(e) { e.stopPropagation(); const t = TASTEN[e.code]; if (t) aus(t); }
  const warnen = (e) => { if (s.art === 'spiel' || offen) e.preventDefault(); };
  for (const b of huelle.querySelectorAll('[data-t]')) {
    b.addEventListener('pointerdown', (e) => { e.preventDefault(); b.setPointerCapture(e.pointerId); an(b.dataset.t); });
    for (const n of ['pointerup', 'pointercancel']) b.addEventListener(n, () => aus(b.dataset.t));
    b.addEventListener('click', (e) => { if (e.detail === 0 && cv) { an(b.dataset.t); aus(b.dataset.t); } });
    b.addEventListener('contextmenu', (e) => e.preventDefault());
  }
  const tonText = () => (knopf('ton').textContent = ton ? 'Ton aus' : 'Ton an');
  knopf('ton').onclick = () => { ton = !ton; localStorage.setItem('hoehleTon', ton ? '1' : '0'); wecken(); tonText(); cv.focus(); };
  // Abbrechen heißt: ohne Funde heraus, die Höhle bleibt offen. Während des Einsturzes geht das nicht mehr.
  knopf('abbrechen').onclick = () => {
    if (s.flucht !== null) { meldung.textContent = 'Die Höhle stürzt ein, jetzt hilft nur noch der Ausgang.'; cv.focus(); return; }
    if (s.beute && meldung.dataset.sicher !== '1') { meldung.dataset.sicher = '1'; meldung.textContent = 'Beim Abbrechen bleiben alle Funde zurück. Zum Bestätigen noch einmal drücken.'; cv.focus(); return; }
    zu();
  };
  function groesse() {                      // ganze Bildpunkte, damit die Pixel gleich groß bleiben
    const dpr = devicePixelRatio || 1, eng = innerWidth <= 820;
    const platz = Math.min(eng ? innerWidth - 80 : innerWidth - 420, (innerHeight - (eng ? 390 : 210)) * 160 / 144);
    const n = Math.max(1, Math.floor(Math.max(160, platz) * dpr / 160)) / dpr; cv.style.width = 160 * n + 'px'; cv.style.height = 144 * n + 'px';
  }
  function takt(jetzt) {
    if (!laeuft) return;
    rest = Math.min(0.1, rest + (jetzt - zuletzt) / 1000); zuletzt = jetzt;
    while (rest >= 1 / 60) {
      schritt(1 / 60); rest -= 1 / 60;
      // Aktion gedrückt halten schlägt weiter
      if (halten && s.art === 'spiel' && !s.text && s.schlag <= 0 && [FUND, GEROELL].includes(kachel(s.x + RICHT[s.dir][0], s.y + RICHT[s.dir][1]))) aktion();
    }
    male(); requestAnimationFrame(takt);
  }
  addEventListener('keydown', runter, true); addEventListener('keyup', hoch, true);
  addEventListener('blur', ausAlle); addEventListener('resize', groesse); addEventListener('beforeunload', warnen);
  ton = localStorage.getItem('hoehleTon') !== '0'; tonText();
  neu(plan); groesse(); cv.focus();
  document.fonts.load('8px Pixel').catch(() => {}).then(() => requestAnimationFrame((t) => { zuletzt = t; takt(t); }));
}

window.Hoehle = { oeffne, probe: { stand: () => s, hoehle: () => H, schritt, an, aus } };   // probe: nur zum Testen
})();
