// Modul forschung: Forschungsbaum, Labore und Forschungspunkte.
'use strict';

// Labore: alle Gebäude, die Forschung beherbergen (kommt vom Server, aus der Tabelle forschung_typen)
const istLabor = (typ) => ((stand.forschung || {}).labore || []).some((l) => l.typ === typ);
// Labor auf Stufe n: Punkte/Std., Punktevorrat, Tempo. Diese Formeln stehen auch in der Datenbank
// (_bilanz, _forschung_vorrat_max, _forschung_dauer) und müssen dort gleich bleiben.
const laborWerte = (n) => ({ punkte: 10 * Math.pow(1.32, n - 1), vorrat: 300 * Math.pow(1.5, n - 1), schneller: Math.round((1 - Math.pow(0.9, n - 1)) * 100) });

$('auftraege').addEventListener('click', aktion);

const fo = () => stand.forschung;
// Stufe im Baum je Forschung (Spalte im Skilltree), einmal aus der Tabelle forschung_typen gelesen
let baumstufen = {}, baumstufenGeladen = false;
async function ladeBaumstufen() {
  if (baumstufenGeladen) return;
  baumstufenGeladen = true;
  const { data, error } = await db.from('forschung_typen').select('id, baumstufe');
  if (error) { baumstufenGeladen = false; return; }
  data.forEach((t) => (baumstufen[t.id] = t.baumstufe));
  zeichneForschung();
}
function punkteJetzt() {
  const f = fo(), rate = stand.bilanz.forschung_rate || 0;
  if (f.punkte >= f.vorrat_max) return f.punkte;
  return Math.min(f.vorrat_max, f.punkte + rate / 3600 * (spielzeitJetzt() - stand.spielzeit));
}
const fLaufende = () => fo().auftraege.filter((a) => a.ende != null && !pausiert('forschung', a.id));
const fFortschritt = (a) => Math.min(100, Math.max(0, (spielzeitJetzt() - a.start) / (a.ende - a.start) * 100)).toFixed(1);
function pruefeForschung(x) {
  const fehlt = [];
  if (x.sperre) fehlt.push(x.sperre);
  if (!x.naechste) return { fehlt, warnung: [] };
  const da = punkteJetzt();
  if (da < x.naechste.punkte) fehlt.push(`Es fehlen ${zahl(Math.ceil(x.naechste.punkte - da))} Forschungspunkte.`);
  Object.entries(x.naechste.kosten).forEach(([r, m]) => { const v = vorratJetzt(r); if (v < m) fehlt.push(`Es fehlen ${zahl(Math.ceil(m - v))} ${r}.`); });
  const wartend = fo().auftraege.filter((a) => a.ende == null).length;
  const laborFrei = !fo().auftraege.some((a) => a.labor === x.labor && a.ende != null);
  if (!x.sperre && !laborFrei && wartend >= fo().warteplaetze) fehlt.push(`Die Warteliste ist voll (${fo().warteplaetze} Plätze).`);
  return { fehlt, warnung: bedarfWarnung(x.naechste.bedarf) };
}
function zeichneForschung() {
  const el = $('forschung');
  if (el.hidden || !stand || !fo()) return;
  const f = fo(), rate = stand.bilanz.forschung_rate || 0;
  const wartend = f.auftraege.filter((a) => a.ende == null).length;
  let html = '<div class="fenster"><div class="kopfzeile"><h2>Forschung</h2><button class="zweit klein" data-forschung-zu="1">Schließen</button></div>' +
    `<p class="leise">Forschungspunkte: <b data-fpunkte>${zahl(punkteJetzt())}</b> / ${zahl(f.vorrat_max)} · +${zahl1(rate)} pro Std. · Warteliste ${wartend}/${f.warteplaetze}</p>`;
  if (f.auftraege.length) {
    html += '<ol class="f-auftraege">' + f.auftraege.map((a) =>
      `<li><div class="zeile1"><span><b>${esc(a.name)}</b>${a.ziel_stufe > 1 ? ' Stufe ' + a.ziel_stufe : ''}</span>` +
      (a.abbrechbar ? `<button class="zweit mini" data-fabbrechen="${a.id}" data-hinweis="Abbrechen: Punkte und Rohstoffe kommen zurück.">✕</button>` : '') + '</div>' +
      fZeile(a) + '</li>').join('') + '</ol>';
  }
  // Skilltree: Spalten = Stufe im Baum, Bänder = Labore, Linien = Voraussetzungen (auch über Labore hinweg)
  const arche = (stand.gebaeude.find((g) => g.typ === 'arche') || { stufe: 0 }).stufe;
  const spalteVon = (x) => (x.hoechststufe > 1 ? 0 : (x.baumstufe || baumstufen[x.id] || 1));
  const kopf = ['Mit Stufen', 'Stufe 1', 'Stufe 2', 'Stufe 3', 'Stufe 4'];
  const laborStufen = ['Stufe n: Labor n', 'Labor ab 1', 'Labor ab 3', 'Labor ab 6', 'Labor ab 10'];
  html += '<div class="f-baum-rahmen"><div class="f-baum">' +
    '<div class="f-spalten">' + kopf.map((k, i) => `<div><b>${k}</b><small class="leise">${laborStufen[i]}</small></div>`).join('') + '</div>' +
    f.labore.map((l) => {
      const liste = f.liste.filter((x) => x.labor === l.typ);
      const ab = l.freischaltung && arche < l.freischaltung.stufe ? ` (ab Arche Stufe ${l.freischaltung.stufe})` : '';
      // Zeilen: eine Forschung möglichst auf Höhe ihrer Voraussetzung im selben Labor
      const belegt = [new Set(), new Set(), new Set(), new Set(), new Set()], zeileVon = {};
      [...liste].sort((a, b) => spalteVon(a) - spalteVon(b)).forEach((x) => {
        const sp = spalteVon(x);
        const vor = x.voraussetzungen.map((v) => zeileVon[v.id]).filter((z) => z);
        let z = vor.length ? Math.min(...vor) : 1;
        while (belegt[sp].has(z)) z++;
        belegt[sp].add(z); zeileVon[x.id] = z;
      });
      const karten = liste.map((x) => {
        const sp = spalteVon(x), zeile = zeileVon[x.id];
        const stufen = x.hoechststufe > 1;
        const zustand = x.stufe >= x.hoechststufe ? 'fertig' : x.stufe > 0 ? 'teil' : !x.sperre ? 'offen' : 'zu';
        const stand_ = stufen ? `${x.stufe}/${x.hoechststufe}` : (x.stufe ? '✓' : '');
        const imAuftrag = f.auftraege.filter((a) => a.forschung === x.id);
        // Kompakt: Name, Stand und Knopf. Alles Weitere steht im Hinweis (Maus drüber oder antippen).
        const status = imAuftrag.length ? (imAuftrag.some((a) => a.ende != null) ? 'wird gerade erforscht' : 'wartet in der Warteliste') : '';
        const details = [x.beschreibung + (x.wirkung_aktiv ? '' : ' (Wirkung kommt später)')];
        if (x.voraussetzungen.length) details.push('Braucht: ' + x.voraussetzungen.map((v) => v.name + (v.fertig ? ' ✓' : ' ✗')).join(', '));
        if (x.naechste) {
          const n = x.naechste;
          details.push(`${stufen ? 'Stufe ' + n.stufe + ': ' : 'Kosten: '}${zahl(n.punkte)} Punkte, ${kostenText(n.kosten)}`);
          if (n.rabatt) details.push(`Ein Fund aus einer Höhle hilft: ${Math.round(n.rabatt * 100)} % billiger, gilt einmal.`);
          details.push('Dauer: ' + dauer(n.dauer / stand.zeitfaktor));
          if (n.bedarf) details.push(bedarfText(n.bedarf));
        } else if (x.stufe >= x.hoechststufe) details.push('Fertig erforscht.');
        if (x.sperre && x.stufe < x.hoechststufe) details.push(x.sperre);
        if (status) details.push(status.charAt(0).toUpperCase() + status.slice(1) + '.');
        let k = `<div class="f-knoten ${zustand}" data-knoten="${esc(x.id)}" data-hinweis="${esc(details.join('\n'))}" style="grid-column:${sp + 1};grid-row:${zeile}">` +
          `<div class="zeile1"><b>${esc(x.name)}</b><small class="leise">${esc(stand_)}</small></div>`;
        if (x.naechste && x.naechste.rabatt) k += `<small class="plus">Fund: ${Math.round(x.naechste.rabatt * 100)} % billiger</small>`;
        if (status) k += `<small class="plus">${status}</small>`;
        if (x.naechste) {
          k += `<button class="mini-knopf" data-forschen="${esc(x.id)}"${knopfAttr(pruefeForschung(x))}>${imAuftrag.length ? 'Nächste Stufe' : 'Erforschen'}</button>`;
        }
        return k + '</div>';
      }).join('');
      return `<section class="f-band"><h3>${esc(l.name)} <small class="leise">${esc(l.stufe ? 'Stufe ' + l.stufe : 'noch nicht gebaut' + ab)}</small></h3>` +
        `<div class="f-raster">${karten}</div></section>`;
    }).join('') + '<svg class="f-linien" aria-hidden="true"></svg></div></div></div>';
  // Beim Neuzeichnen (alle 20 Sekunden und nach jedem Klick) bleibt man an derselben Stelle im Baum
  const scrollbar = ['.f-baum-rahmen', '.f-auftraege'];
  const stellen = scrollbar.map((k) => { const x = el.querySelector(k); return x && [x.scrollLeft, x.scrollTop]; });
  el.innerHTML = html;
  scrollbar.forEach((k, i) => { const x = el.querySelector(k); if (x && stellen[i]) [x.scrollLeft, x.scrollTop] = stellen[i]; });
  requestAnimationFrame(zeichneLinien);
}

// Linien von jeder Voraussetzung zur Forschung, die sie braucht
function zeichneLinien() {
  const baum = document.querySelector('#forschung .f-baum'), svg = baum && baum.querySelector('.f-linien');
  if (!svg || !fo()) return;
  const box = baum.getBoundingClientRect();
  svg.setAttribute('width', baum.scrollWidth); svg.setAttribute('height', baum.scrollHeight);
  const pos = (id) => { const k = baum.querySelector(`[data-knoten="${id}"]`); return k && k.getBoundingClientRect(); };
  let pfade = '';
  fo().liste.forEach((x) => x.voraussetzungen.forEach((v) => {
    const a = pos(v.id), b = pos(x.id);
    if (!a || !b) return;
    let d;
    if (Math.abs(a.left - b.left) < 5) {   // gleiche Spalte: von unten nach oben
      const x = a.left + a.width / 2 - box.left, y1 = a.bottom - box.top, y2 = b.top - box.top;
      d = `M${x},${y1} L${x},${y2}`;
    } else {
      // Steht die Forschung links von ihrer Voraussetzung (Spalte „Mit Stufen“), läuft die Linie von rechts nach links
      const zurueck = b.left < a.left;
      const x1 = (zurueck ? a.left : a.right) - box.left, y1 = a.top + a.height / 2 - box.top;
      const x2 = (zurueck ? b.right : b.left) - box.left, y2 = b.top + b.height / 2 - box.top, mx = (x1 + x2) / 2;
      d = `M${x1},${y1} C${mx},${y1} ${mx},${y2} ${x2},${y2}`;
    }
    pfade += `<path class="${v.fertig ? 'fertig' : ''}" d="${d}"/>`;
  }));
  svg.innerHTML = pfade;
}
window.addEventListener('resize', () => { if (!$('forschung').hidden) zeichneLinien(); });

// Zeile für laufende, pausierte oder wartende Forschung/Erkundung
function fZeile(a) {
  if (a.ende != null && pausiert('forschung', a.id)) return `<div class="balken pause"><i style="width:${fFortschritt(a)}%"></i></div><small class="minus">pausiert: zu wenig Arbeiter oder Energie frei</small>`;
  if (a.ende != null) return `<div class="balken"><i data-fbalken="${a.id}" style="width:${fFortschritt(a)}%"></i></div><small class="leise" data-frest="${a.id}">noch ${dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)}</small>`;
  const zuWenig = bedarfWarnung(a.bedarf).length ? ' · zu wenig Arbeiter oder Energie frei' : '';
  return `<small class="leise">wartet · dauert ${dauer(a.dauer / stand.zeitfaktor)}${zuWenig}</small>`;
}

modul({
  name: 'forschung',
  knoepfe: {
    forschen: (b) => rufe('spiel_forschen', { p_forschung: b.dataset.forschen }),
    fabbrechen: (b) => rufe('spiel_forschung_abbrechen', { p_auftrag: +b.dataset.fabbrechen }),
    forschungAuf: () => { $('forschung').hidden = false; ladeBaumstufen(); zeichneForschung(); },
    forschungZu: () => { $('forschung').hidden = true; }
  },
  zeichnen: zeichneForschung,
  kopf: () => !ansichtOffen('forschung') ? '' : `<div class="roh" data-hinweis="Forschungspunkte aus den Laboren. Vorrat höchstens ${zahl(stand.forschung.vorrat_max)}.">Forschung<b>${zahl(punkteJetzt())}</b><span class="rate">${stand.bilanz.forschung_rate ? '+' + zahl1(stand.bilanz.forschung_rate) + '/Std.' : 'kein Labor'}</span></div>`,
  auftraege: () => {
    if (!fo() || !ansichtOffen('forschung')) return null;
    const fa = fo().auftraege;
    return {
      name: 'Forschung', anzahl: fa.length,
      html: () => {
        let html = '';
        const fl = fa.filter((a) => a.ende != null).length;
        html += `<div class="kopfzeile teil"><b>Forschung</b><span class="leise">${fl} laufen · ${fa.length - fl}/${fo().warteplaetze} warten</span></div>`;
        if (!fa.length) html += '<p class="leise">Keine Forschung.</p>';
        else html += '<ol>' + fa.map((a) =>
          `<li class="${a.ende != null ? 'laeuft' : 'wartet'}"><div class="zeile1"><span><b>${esc(a.name)}</b>${a.ziel_stufe > 1 ? ' → ' + a.ziel_stufe : ''}</span>` +
          (a.abbrechbar ? `<button class="zweit mini" data-fabbrechen="${a.id}" data-hinweis="Abbrechen: Punkte und Rohstoffe kommen zurück.">✕</button>` : '') + '</div>' +
          fZeile(a) + '</li>').join('') + '</ol>';
        return html;
      }
    };
  },
  faellig: () => fLaufende().some((a) => a.ende <= spielzeitJetzt()),
  ticken: () => {
    fLaufende().forEach((a) => {
      document.querySelectorAll(`[data-frest="${a.id}"]`).forEach((el) => (el.textContent = 'noch ' + dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)));
      document.querySelectorAll(`[data-fbalken="${a.id}"]`).forEach((bl) => (bl.style.width = fFortschritt(a) + '%'));
    });
    const fp = document.querySelector('[data-fpunkte]');
    if (fp) fp.textContent = zahl(punkteJetzt());
  }
});
$('forschung').addEventListener('click', (e) => { if (e.target.id === 'forschung') $('forschung').hidden = true; else aktion(e); });
$('btn-forschung').addEventListener('click', () => { $('forschung').hidden = !$('forschung').hidden; if (stand) { ladeBaumstufen(); zeichneForschung(); } });
