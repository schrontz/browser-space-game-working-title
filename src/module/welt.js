// Modul welt: Vorkommen und Rohstoffgehalt der Kacheln.
'use strict';

let gehaltAnsicht = null; // Rohstoff, dessen Gehalt auf der Karte steht (null = aus)

// ---------- Rohstoffgehalt der Kacheln ----------
const GEHALT_FARBE = { kaum: '#8a3434', wenig: '#8a6d2a', normal: '#3d6b45', reich: '#1f9a72' };
const GEHALT_KURZ = { Ferrit: 'Fe', Quarzit: 'Qu', Gestein: 'Ge', Kohle: 'Ko', Wasser: 'Wa' };
let gehaltFuer = null, gehaltIndex = {};
function gehaltEintrag(q, r) {
  if (gehaltFuer !== stand) {
    gehaltFuer = stand; gehaltIndex = {};
    (stand.gehalt || []).forEach((k) => (gehaltIndex[k.q + ',' + k.r] = k));
  }
  return gehaltIndex[q + ',' + r] || null;
}
const gehaltAuf = (q, r) => { const k = gehaltEintrag(q, r); return k ? k.g : null; };
// Ganz bekannt? (erste Ringe oder erkundet). Ältere Stände ohne "voll" gelten als bekannt.
const kachelBekannt = (q, r) => { const k = gehaltEintrag(q, r); return !k || k.voll !== false; };
const gehaltName = (f) => ((stand.gehalt_stufen || []).find((st) => Math.abs(st.faktor - f) < 1e-9) || { name: '?' }).name;
const prozent = (f) => Math.round(f * 100) + ' %';
// Welchen Grundrohstoff fördert dieses Gebäude aus seiner Kachel? (Gas, Öl, SE nicht: die brauchen ihr eigenes Feld)
const foerdert = (werte, braucht) => (braucht ? null : (stand.gehalt_rohstoffe || []).find((r) => werte && werte.erzeugt && werte.erzeugt[r]) || null);
// Werte mit dem Gehalt der Kachel verrechnet
function mitGehalt(werte, braucht, q, r) {
  const roh = foerdert(werte, braucht), g = gehaltAuf(q, r);
  if (!roh || !g || g[roh] === undefined) return werte;
  return Object.assign({}, werte, { erzeugt: Object.assign({}, werte.erzeugt, { [roh]: werte.erzeugt[roh] * g[roh] }) });
}
function gehaltMarke(f) {
  if (f === undefined || f === null) return '<span class="gehalt-k" style="background:#4a5070">unbekannt</span>';
  const n = gehaltName(f);
  return `<span class="gehalt-k" style="background:${GEHALT_FARBE[n] || '#555'}">${esc(n)} ${prozent(f)}</span>`;
}
function gehaltText(q, r) {
  const g = gehaltAuf(q, r);
  if (!g) return '';
  const bekannt = kachelBekannt(q, r);
  return `<p class="leise">${bekannt ? 'Rohstoffgehalt dieser Kachel:' : 'Unerkundete Kachel. Rohstoffgehalt und Sonderfelder sind noch unbekannt.'}</p>` +
    '<ul class="gehalt-liste">' +
    (stand.gehalt_rohstoffe || []).map((roh) => `<li><span>${esc(roh)}</span>${gehaltMarke(g[roh])}</li>`).join('') + '</ul>' +
    (bekannt || baumenueZeigt('erkunden') ? '' : erkundenText(q, r));
}
function gehaltLeiste() {
  const auto = umzugRohstoff();
  const an = auto || gehaltAnsicht;
  return '<div class="gehalt-leiste"><span class="leise">Gehalt auf der Karte (in %):</span><div class="umschalter">' +
    `<button data-gehalt="" class="${an ? '' : 'an'}">aus</button>` +
    (stand.gehalt_rohstoffe || []).map((roh) =>
      `<button data-gehalt="${esc(roh)}" class="${an === roh ? 'an' : ''}" data-hinweis="${esc(roh)}: Gehalt jeder freien Kachel anzeigen">${esc(GEHALT_KURZ[roh] || roh)}</button>`).join('') +
    '</div></div>';
}
// Beim Umziehen einer Mine automatisch den passenden Gehalt zeigen
function umzugRohstoff() {
  if (!umzug) return null;
  const g = stand.gebaeude.find((x) => x.id === umzug.id);
  return g ? foerdert(g.werte, g.braucht_vorkommen) : null;
}
function beschriftung() {
  const roh = umzugRohstoff() || gehaltAnsicht;
  const b = {};
  const inErkundung = new Set(((stand.erkundung || {}).auftraege || []).map((e) => e.q + ',' + e.r));
  (stand.gehalt || []).forEach((k) => {
    const schl = k.q + ',' + k.r;
    const f = roh ? k.g[roh] : undefined;
    if (roh && f !== undefined) b[schl] = { text: String(Math.round(f * 100)), farbe: GEHALT_FARBE[gehaltName(f)] || '#555' };
    else if (k.voll === false) b[schl] = { text: inErkundung.has(schl) ? '…' : '?', farbe: '#4a5070' };
  });
  return b;
}

function vorkommenText(vk) {
  if (!vk || (stand.gehalt_rohstoffe || []).includes(vk)) return '';
  return `<p class="vk-hinweis"><span class="punkt" style="background:${ROH_FARBE[vk]}"></span>${esc(vk)}-Feld: Nur hier kann ${esc(vk)} gefördert werden.</p>`;
}

modul({
  name: 'welt',
  knoepfe: {
    gehalt: (b) => { gehaltAnsicht = b.dataset.gehalt || null; zeichneKarte(); zeichnePanel(); }
  }
});
