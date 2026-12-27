// Modul produktion: Fenster mit der gesamten Produktion der gezeigten Siedlung. Je Rohstoff: was die Gebäude von sich aus
// fördern, was jeder Bonus dazu bringt, der Verbrauch und was übrig bleibt, auch wenn das Lager voll ist.
// Die Summen kommen vom Server (stand.bilanz). Die Aufteilung auf die Boni rechnet der Browser mit denselben Faktoren nach wie
// _mod_welt, _mod_netz, _mod_forschung, _mod_umwelt und _mod_siedlungen in der Datenbank. Kennt er einen Bonus noch nicht,
// erscheint die Differenz als „Sonstiges“, die Summe stimmt also immer.
'use strict';

const produktionOffen = new Set();   // aufgeklappte Rohstoffe
// Boni in der Reihenfolge, in der sie aufeinander aufbauen. faktor(gebäude, rohstoff): 1 = keine Wirkung
const PRODUKTION_BONI = [
  { id: 'kachel', name: 'Kachel', hinweis: 'Rohstoffgehalt der Kachel, auf der das Gebäude steht',
    faktor: (g, r) => { const k = foerdert(g.werte, g.braucht_vorkommen) && (stand.gehalt_rohstoffe || []).includes(r) && gehaltAuf(g.q, g.r); return k && k[r] !== undefined ? k[r] : 1; } },
  { id: 'weg', name: 'Weg', hinweis: 'Verbundener Weg direkt neben dem Gebäude', faktor: (g) => 1 + ((nz().bonus || {})[g.q + ',' + g.r] || 0) },
  { id: 'forschung', name: 'Forschung', hinweis: 'Erforschte Verbesserungen',
    faktor: (g, r) => {
      const st = (id) => (fo().liste.find((x) => x.id === id) || { stufe: 0 }).stufe * (regel('forschung_bonus') || 0);
      return ((regel('vorkommen_rohstoffe') || []).includes(r) ? 1 + st('W1') : 1) * (g.typ === 'treibhaus' && r === 'Nahrung' ? 1 + st('K3') : 1);
    } },
  { id: 'umwelt', name: 'Umwelt', hinweis: 'Saubere Umwelt hilft, starke Verschmutzung schadet',
    faktor: (g) => { const s = (stand.bilanz.umwelt || {}).stufe || {}; return (1 + (s.bonus || 0)) * ((regel('umwelt_ertrag_gebaeude') || []).includes(g.typ) ? 1 - (s.ertrag || 0) : 1); } },
  { id: 'lage', name: 'Siedlung', hinweis: 'Schwerpunkt der Siedlung und reiche Lage auf dem Kontinent',
    faktor: (g, r) => { const s = stand.schwerpunkt || {}; return (((s.arten || {})[s.aktiv] || []).includes(g.typ) ? 1 + s.bonus : 1) * (s.reich === r ? 1 + s.reich_bonus : 1); } },
  { id: 'betrieb', name: 'Auslastung', hinweis: 'Gedrosselt, kein Strom oder zu wenig Arbeitskräfte, Energie oder Rohstoffe',
    faktor: (g) => produktionLauf(g) * (stand.bilanz.leistung[g.id] ?? 1) }
];
// Manuell eingestellte Leistung, 0 ohne Strom
const produktionLauf = (g) => ((stand.bilanz.ohne_strom || []).includes(g.id) ? 0 : (g.leistung ?? 100) / 100);

// { rohstoff: { grund, boni: { id: menge }, erzeugt, verbraucht, netto, teile: [je Gebäude], abnehmer: [{ name, menge }] } }, alles je Stunde
function produktionRechnen() {
  const b = stand.bilanz, aus = {}, fertig = stand.gebaeude.filter((g) => g.stufe > 0);
  rohstoffe().filter(rohstoffSichtbar).forEach((r) => {
    const teile = fertig.filter((g) => (g.werte.erzeugt || {})[r]).map((g) => {
      const boni = {}, grund = g.werte.erzeugt[r];
      let summe = grund;
      PRODUKTION_BONI.forEach((x) => { const neu = summe * x.faktor(g, r); boni[x.id] = neu - summe; summe = neu; });
      return { g, grund, boni, erzeugt: summe };
    });
    const summe = (f) => teile.reduce((s, t) => s + f(t), 0), erzeugt = (b.erzeugt || {})[r] || 0, verbraucht = (b.verbraucht || {})[r] || 0;
    const boni = Object.fromEntries(PRODUKTION_BONI.map((x) => [x.id, summe((t) => t.boni[x.id])]));
    boni.sonstiges = erzeugt - summe((t) => t.erzeugt);
    // Verbrauch je Abnehmer; bei Mangel lässt er sich nicht eindeutig aufteilen, dann nur die Summe
    const k3 = 1 - (fo().liste.find((x) => x.id === 'K3') || { stufe: 0 }).stufe * (regel('forschung_bonus') || 0);
    const abnehmer = fertig.filter((g) => (g.werte.verbraucht || {})[r]).map((g) => ({ g, name: g.name,
      menge: g.werte.verbraucht[r] * produktionLauf(g) * (b.leistung[g.id] ?? 1) * (g.typ === 'treibhaus' && r === 'Wasser' ? Math.max(0, k3) : 1) }));
    const essen = (stand.verbrauch_pro_bewohner || {})[r];
    if (essen) abnehmer.push({ name: 'Bewohner', menge: b.bewohner * essen });
    const genau = Math.abs(abnehmer.reduce((s, x) => s + x.menge, 0) - verbraucht) <= 0.01 * verbraucht + 0.05;
    aus[r] = { grund: summe((t) => t.grund), boni, erzeugt, verbraucht, netto: (b.raten || {})[r] || 0, teile, abnehmer: genau ? abnehmer : null };
  });
  return aus;
}

function zeichneProduktion() {
  const el = $('produktion');
  if (el.hidden || !stand) return;
  const alles = produktionRechnen(), namen = Object.keys(alles);
  // Nur Spalten, in denen irgendwo etwas steht
  const spalten = [...PRODUKTION_BONI, { id: 'sonstiges', name: 'Sonstiges', hinweis: 'Weitere Boni oder Einbußen' }]
    .filter((x) => namen.some((r) => Math.abs(alles[r].boni[x.id]) >= 0.05));
  const plus = (x) => (Math.abs(x) < 0.05 ? '<td class="leise">–</td>' : `<td class="${x > 0 ? 'plus' : 'minus'}">${x > 0 ? '+' : '−'}${zahl1(Math.abs(x))}</td>`);
  const menge = (x) => (Math.abs(x) < 0.05 ? '<td class="leise">–</td>' : `<td>${zahl1(x)}</td>`);
  const leer = '<td></td>';
  const zeilen = namen.map((r) => {
    const z = alles[r], auf = produktionOffen.has(r), v = vorratJetzt(r), platz = platzFuer(r), voll = z.netto > 0 && v >= platz - 0.5;
    const teile = !auf ? '' : z.teile.map((t) => `<tr class="p-teil"><th scope="row">${esc(t.g.name)} <small class="leise">Stufe ${t.g.stufe}${(stand.bilanz.ohne_strom || []).includes(t.g.id) ? ' · kein Strom' : ''}</small></th>` +
        menge(t.grund) + spalten.map((x) => plus(t.boni[x.id] || 0)).join('') + menge(t.erzeugt) + leer.repeat(3) + '</tr>').join('') +
      (z.abnehmer || (z.verbraucht ? [{ name: 'Verbrauch bei Mangel', menge: z.verbraucht }] : [])).map((a) =>
        `<tr class="p-teil"><th scope="row">${esc(a.name)}${a.g ? ` <small class="leise">Stufe ${a.g.stufe}</small>` : ''}</th>` + leer.repeat(spalten.length + 2) + plus(-a.menge) + leer.repeat(2) + '</tr>').join('') ||
      `<tr class="p-teil"><th scope="row" class="leise">Kein Gebäude erzeugt oder verbraucht das</th>${leer.repeat(spalten.length + 5)}</tr>`;
    return `<tr><th scope="row"><button class="p-auf" data-produktion-zeile="${esc(r)}" aria-expanded="${auf}">${auf ? '▾' : '▸'} ${esc(r)}</button></th>` +
      menge(z.grund) + spalten.map((x) => plus(z.boni[x.id])).join('') + `<td><b>${zahl1(z.erzeugt)}</b></td>` + plus(-z.verbraucht) +
      `<td class="${z.netto > 0.05 ? 'plus' : z.netto < -0.05 ? 'minus' : ''}"><b>${z.netto > 0.05 ? '+' : z.netto < -0.05 ? '−' : ''}${zahl1(Math.abs(z.netto))}</b></td>` +
      `<td class="${voll ? 'warnung' : 'leise'}">${zahl(v)} / ${zahl(platz)}${voll ? ' voll' : ''}</td></tr>` + teile;
  }).join('');
  const rahmen = el.querySelector('.p-rahmen'), links = rahmen ? rahmen.scrollLeft : 0;
  const fokus = el.contains(document.activeElement) && document.activeElement.dataset.produktionZeile;
  el.innerHTML = '<div class="fenster"><div class="kopfzeile"><h2>Produktion</h2><button class="zweit klein" data-produktion-zu="1">Schließen</button></div>' +
    `<p class="leise">${esc(siedlungsName())} · alle Werte pro Stunde Spielzeit. Tippe auf einen Rohstoff, um die einzelnen Gebäude zu sehen.</p>` +
    '<div class="p-rahmen"><table class="p-tabelle"><thead><tr><th scope="col">Rohstoff</th><th scope="col" data-hinweis="Was die Gebäude ohne Boni fördern">Gebäude</th>' +
    spalten.map((x) => `<th scope="col" data-hinweis="${esc(x.hinweis)}">${esc(x.name)}</th>`).join('') +
    '<th scope="col">Erzeugt</th><th scope="col">Verbrauch</th><th scope="col" data-hinweis="Erzeugt minus Verbrauch. Bei vollem Lager geht der Überschuss verloren.">Übrig</th><th scope="col">Lager</th></tr></thead>' +
    `<tbody>${zeilen}</tbody></table></div>` +
    '<p class="leise">Boni bauen aufeinander auf, von links nach rechts. Transporte zwischen Siedlungen sind nicht enthalten.</p></div>';
  el.querySelector('.p-rahmen').scrollLeft = links;
  if (fokus) el.querySelector(`[data-produktion-zeile="${CSS.escape(fokus)}"]`)?.focus({ preventScroll: true });
}
$('btn-produktion').addEventListener('click', () => { $('forschung').hidden = $('transporte').hidden = true; $('produktion').hidden = !$('produktion').hidden; zeichneProduktion(); });
$('produktion').addEventListener('click', (e) => { if (e.target.id === 'produktion') $('produktion').hidden = true; else aktion(e); });

modul({
  name: 'produktion',
  knoepfe: {
    produktionZu: () => { $('produktion').hidden = true; },
    produktionZeile: (b) => { const r = b.dataset.produktionZeile; if (!produktionOffen.delete(r)) produktionOffen.add(r); zeichneProduktion(); }
  },
  zeichnen: zeichneProduktion
});
