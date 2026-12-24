// Modul erkundung: einzelne Kacheln der Siedlung erkunden.
'use strict';

// Erkunden einer Kachel (eigene Liste, braucht die Forschung Erkundung)
function erkundenText(q, r) {
  const e = stand.erkundung;
  if (!e) return '';
  const auftrag = e.auftraege.find((a) => a.q === q && a.r === r);
  if (auftrag) {
    return '<h3>Erkundung</h3>' + (auftrag.ende != null && pausiert('erkundung', auftrag.id)
      ? '<p class="minus">pausiert: zu wenig Arbeiter oder Energie frei</p>'
      : auftrag.ende != null
      ? `<p class="leise" data-erest="${auftrag.id}">wird erkundet · noch ${dauer((auftrag.ende - spielzeitJetzt()) / stand.zeitfaktor)}</p>`
      : '<p class="leise">wartet in der Erkundungsliste</p>') +
      `<button class="zweit" data-eabbrechen="${auftrag.id}" data-hinweis="Abbrechen: Kosten kommen zurück.">Erkundung abbrechen</button>`;
  }
  const fehlt = [];
  // Kosten: Ring 5 wie vom Server, je weiterem Ring um den Kostenfaktor teurer (gerundet wie auf dem Server)
  const ring = (Math.abs(q) + Math.abs(r) + Math.abs(q + r)) / 2;
  const x = Math.pow(e.kosten_faktor || 1, Math.max(0, ring - e.bekannt_bis - 1));
  const punkte = Math.round(e.punkte * x), kosten = {};
  Object.entries(e.kosten).forEach(([rr, m]) => (kosten[rr] = Math.round(m * x)));
  if (!e.stufe) fehlt.push('Erst die Forschung Erkundung (Kolonielabor) erforschen.');
  if (punkteJetzt() < punkte) fehlt.push(`Es fehlen ${zahl(Math.ceil(punkte - punkteJetzt()))} Forschungspunkte.`);
  Object.entries(kosten).forEach(([rr, m]) => { const v = vorratJetzt(rr); if (v < m) fehlt.push(`Es fehlen ${zahl(Math.ceil(m - v))} ${rr}.`); });
  const wartend = e.auftraege.filter((a) => a.ende == null).length, laufend = e.auftraege.length - wartend;
  if (e.stufe && laufend >= e.gleichzeitig && wartend >= e.warteplaetze) fehlt.push('Die Erkundungsliste ist voll.');
  const d = (regel('erkundung_dauer_start') + regel('erkundung_dauer_ring') * Math.max(0, ring - e.bekannt_bis - 1)) * Math.pow(0.9, Math.max(e.stufe, 1) - 1);
  return `<h3>Erkunden</h3><p class="leise">${zahl(punkte)} Forschungspunkte, ${esc(kostenText(kosten))} · ${dauer(d / stand.zeitfaktor)}</p>` +
    (e.bedarf ? `<p class="leise">${esc(bedarfText(e.bedarf))}</p>` : '') +
    `<button data-erkunden="1"${knopfAttr({ fehlt, warnung: bedarfWarnung(e.bedarf) })}>Kachel erkunden</button>`;
}

function eZeile(a) {
  if (a.ende != null && pausiert('erkundung', a.id)) return `<div class="balken pause"><i style="width:${eFortschritt(a)}%"></i></div><small class="minus">pausiert: zu wenig Arbeiter oder Energie frei</small>`;
  if (a.ende != null) return `<div class="balken"><i data-ebalken="${a.id}" style="width:${eFortschritt(a)}%"></i></div><small class="leise" data-erest="${a.id}">noch ${dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)}</small>`;
  return `<small class="leise">wartet${bedarfWarnung(stand.erkundung.bedarf).length ? ' · zu wenig Arbeiter oder Energie frei' : ''}</small>`;
}
const eFortschritt = (a) => Math.min(100, Math.max(0, (spielzeitJetzt() - a.start) / (a.ende - a.start) * 100)).toFixed(1);

const eLaufend = () => ((stand.erkundung || {}).auftraege || []).filter((a) => a.ende != null && !pausiert('erkundung', a.id));
modul({
  name: 'erkundung',
  knoepfe: {
    erkunden: () => rufe('spiel_erkunden', { p_q: gewaehlt.q, p_r: gewaehlt.r }),
    eabbrechen: (b) => rufe('spiel_erkundung_abbrechen', { p_auftrag: +b.dataset.eabbrechen })
  },
  auftraege: () => {
    if (!stand.erkundung) return null;
    const ek = stand.erkundung.auftraege || [];
    return {
      name: 'Kacheln', anzahl: ek.length,
      html: () => {
        let html = '';
        const el = ek.filter((a) => a.ende != null).length;
        html += `<div class="kopfzeile teil"><b>Kacheln</b><span class="leise">${el}/${stand.erkundung.gleichzeitig} laufen · ${ek.length - el}/${stand.erkundung.warteplaetze} warten</span></div>`;
        if (!ek.length) html += '<p class="leise">Keine Kachel wird erkundet.</p>';
        else html += '<ol>' + ek.map((a) => `<li class="${a.ende != null ? 'laeuft' : 'wartet'}"><div class="zeile1"><span>Kachel ${a.q}/${a.r}</span>` +
          `<button class="zweit mini" data-eabbrechen="${a.id}" data-hinweis="Abbrechen: Kosten kommen zurück.">✕</button></div>` +
          eZeile(a) +
          '</li>').join('') + '</ol>';
        return html;
      }
    };
  },
  faellig: () => eLaufend().some((a) => a.ende <= spielzeitJetzt()),
  ticken: () => eLaufend().forEach((a) => {
    document.querySelectorAll(`[data-erest="${a.id}"]`).forEach((el) => {
      el.textContent = el.textContent.replace(/noch .*/, 'noch ' + dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor));
    });
    document.querySelectorAll(`[data-ebalken="${a.id}"]`).forEach((bl) => (bl.style.width = eFortschritt(a) + '%'));
  })
});
