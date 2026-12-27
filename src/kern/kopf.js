// Kern: Kopfzeile, Auftragsbox, Klicks und der Sekundentakt.
'use strict';

// ---------- Kopfzeile und Status ----------
function zeichneRohstoffe() {
  const cap = stand.bilanz.lagerplatz, b = stand.bilanz;
  const versorgt = b.versorgung === undefined ? 1 : b.versorgung;
  const energieFrei = b.energie_erzeugt - b.energie_bedarf, bewFrei = b.bewohner * versorgt - b.arbeiter_bedarf;
  const extra =
    `<div class="roh trenner ${energieFrei < -0.5 ? 'mangel' : ''}" data-hinweis="Energie: ${zahl(b.energie_erzeugt)} erzeugt, ${zahl(b.energie_bedarf)} gebraucht.${b.energie_anteil < 1 ? ' Verbraucher laufen nur mit ' + Math.round(b.energie_anteil * 100) + ' %.' : ''}">` +
      `Energie<b>${zahl(b.energie_erzeugt)} / ${zahl(b.energie_bedarf)}</b><span class="rate ${energieFrei < -0.5 ? 'minus' : 'plus'}">${energieFrei < -0.5 ? 'nur ' + Math.round(b.energie_anteil * 100) + ' %' : zahl(energieFrei) + ' frei'}</span></div>` +
    `<div class="roh ${bewFrei < 0 || versorgt < 1 ? 'mangel' : ''}" data-hinweis="Bewohner: ${zahl(b.bewohner)}, Arbeitsplätze: ${zahl(b.arbeiter_bedarf)}.${b.arbeiter_anteil < 1 ? ' Gebäude sind nur zu ' + Math.round(b.arbeiter_anteil * 100) + ' % besetzt.' : ''}${versorgt < 1 ? ' Es fehlt Nahrung oder Wasser: nur ' + Math.round(versorgt * 100) + ' % der Bewohner können arbeiten.' : ''}">` +
      `Bewohner<b>${zahl(b.bewohner)}</b><span class="rate ${bewFrei < 0 || versorgt < 1 ? 'minus' : 'plus'}">${versorgt < 1 ? 'hungern/dursten' : bewFrei < 0 ? zahl(-bewFrei) + ' Arbeiter fehlen' : zahl(bewFrei) + ' frei'}</span></div>` +
    beiModulen('kopf').join('') +
    `<div class="roh" data-hinweis="Lagerplatz gilt für jeden Rohstoff einzeln. Gas, Öl und Treibstoff lagern nur im Gastank (je ${zahl(b.gasplatz || 0)} Platz).">Lager<b>${zahl(cap)}</b><span class="rate">je Rohstoff</span></div>`;
  $('rohstoffe').innerHTML = rohstoffe().filter(rohstoffSichtbar).map((r) => {
    const v = vorratJetzt(r), rate = stand.bilanz.raten[r] || 0;
    const platz = platzFuer(r);
    const voll = rate > 0 && v >= platz - 0.5;
    const rt = voll ? (imTank(r) ? (platz ? 'Tank voll' : 'kein Tank') : 'Lager voll') : (rate >= 0 ? '+' : '−') + zahl1(Math.abs(rate)) + '/Std.';
    return `<div class="roh ${voll ? 'voll' : ''}">${r}<b>${zahl(v)}</b><span class="rate ${rate > 0 ? 'plus' : rate < 0 ? 'minus' : ''}">${rt}</span></div>`;
  }).join('') + extra;
}
function zeichneStatus() {
  document.querySelectorAll('#zeitfaktor button').forEach((btn) => btn.classList.toggle('an', +btn.dataset.f === stand.zeitfaktor));
}
function zeichneAufholen() {
  const el = $('aufholen');
  el.hidden = !stand.aufholen;
  if (stand.aufholen) el.textContent = `Deine Siedlungen holen die Zeit seit deinem letzten Besuch nach. Noch ${dauer(stand.aufholen)} Spielzeit …`;
}
// Nach jedem Laden alles neu zeichnen: erst der Kern, dann jedes Modul (Andockstelle zeichnen)
function zeichneAlles() {
  zeichneRohstoffe(); zeichneKarte(); zeichnePanel(); zeichneAuftraege(); zeichneStatus(); zeichneAufholen();
  MODULE.forEach((m) => m.zeichnen && m.zeichnen());
}

$('zeitfaktor').addEventListener('click', (e) => {
  const f = e.target.dataset.f;
  if (f && stand && +f !== stand.zeitfaktor) rufe('spiel_zeitfaktor', { p_faktor: +f });
});

// Alle Aufträge in einem aufklappbaren Reiter über der Karte. Die Abschnitte liefern die Module
// (Andockstelle auftraege), z. B. Bau, Forschung und Erkundung.
let auftraegeOffen = localStorage.getItem('auftraegeOffen') === '1';
function zeichneAuftraege() {
  const listen = beiModulen('auftraege').filter((x) => x);
  const zaehler = (n, wort) => n ? `<span class="zaehler">${wort} ${n}</span>` : '';
  let html = `<button class="auftraege-kopf" data-auftraege-auf="1" aria-expanded="${auftraegeOffen}">` +
    `<b>${auftraegeOffen ? '▾' : '▸'} Aufträge</b><span class="leise">` +
    (listen.map((x) => zaehler(x.anzahl, x.name)).join('') || 'keine') +
    '</span></button>';
  if (auftraegeOffen) html += listen.map((x) => x.html()).join('');
  $('auftraege').innerHTML = html;
}
KNOEPFE.auftraegeAuf = () => { auftraegeOffen = !auftraegeOffen; localStorage.setItem('auftraegeOffen', auftraegeOffen ? '1' : '0'); zeichneAuftraege(); };

// Klicks auf Knöpfe: Jeder Knopf trägt data-…, das zugehörige Modul hat sich dafür angemeldet (knoepfe).
function aktion(e) {
  const b = e.target.closest('button');
  if (!b || b.disabled) return;
  if (b.dataset.gesperrt) { zeigeHinweis(b, e.clientX, e.clientY, true); return; }
  Object.keys(b.dataset).forEach((k) => { if (KNOEPFE[k]) KNOEPFE[k](b, e); });
}
$('panel').addEventListener('click', aktion);
$('auftraege').addEventListener('click', aktion);

// Jede Sekunde: Zahlen hochzählen. Wenn bei einem Modul etwas fertig wird oder 20 Sekunden vorbei sind: neu laden.
// Nach langer Abwesenheit rechnet der Server in Etappen (stand.aufholen = fehlende Spielsekunden): gleich weiterladen.
setInterval(() => {
  if (!stand || $('spiel').hidden) return;
  zeichneAufholen();
  if (stand.aufholen) { laden(); return; }
  if (MODULE.some((m) => m.faellig && m.faellig()) || Date.now() - geladenUm > 20000) { laden(); return; }
  MODULE.forEach((m) => m.ticken && m.ticken());
  zeichneRohstoffe(); zeichneStatus();
}, 1000);
