// Modul logistik: Transporte und feste Routen zwischen Siedlungen (eigener Menüpunkt).
'use strict';

const ortName = (id) => ((stand.siedlungen || []).find((x) => x.id === id) || {}).name || 'Siedlung';
function zeichneTransporte() {
  const el = $('transporte');
  if (el.hidden || !stand) return;
  // Nicht neu zeichnen, während jemand im Formular tippt
  if (el.contains(document.activeElement) && document.activeElement.matches('input, select')) return;
  const lo = stand.logistik || { stufe: 0, unterwegs: [], routen: [] }, jetzt = spielzeitJetzt();
  const ziele = (stand.siedlungen || []).filter((x) => x.id !== stand.siedlung && ortNr(x.id) === ortNr(stand.siedlung));
  const raus = lo.unterwegs.filter((t) => t.von === stand.siedlung), rein = lo.unterwegs.filter((t) => t.nach === stand.siedlung && t.von !== stand.siedlung);
  const ladung = (l) => Object.entries(l).map(([k, v]) => `${zahl(v)} ${esc(k)}`).join(', ');
  const zielAuswahl = (name) => `<select name="${name}">${ziele.map((z) => `<option value="${z.id}">${esc(z.name)}</option>`).join('')}</select>`;
  const rohAuswahl = (name) => `<select name="${name}">${rohstoffe().map((x) => `<option>${esc(x)}</option>`).join('')}</select>`;
  let html = '<div class="fenster"><div class="kopfzeile"><h2>Transporte</h2><button class="zweit klein" data-transporte-zu="1">Schließen</button></div>' +
    `<p class="leise">${esc(siedlungsName())} · Fahrzeit ${dauer(lo.fahrt_feld / stand.zeitfaktor)} pro Feld · unterwegs bindet ein Transporter ${lo.arbeiter} Arbeiter und ${lo.energie} Energie. Er fährt danach leer zurück.</p>`;
  if (!ziele.length) html += '<p>Transporte gibt es erst ab der zweiten Siedlung auf demselben Kontinent. Übers Meer fahren Transporter nicht.</p>';
  else if (lo.stufe < 1) html += '<p>Diese Siedlung braucht ein Logistikzentrum (Forschung Siedlerkapsel), um Rohstoffe zu verschicken.</p>';
  else {
    const belegt = raus.length;
    html += `<p>Transporter: ${lo.stufe - belegt} von ${lo.stufe} frei · Ladung bis ${zahl(lo.ladung_max)}</p>` +
      '<h3>Einzelne Lieferung</h3><form class="t-form" data-form="liefern">' + zielAuswahl('nach') + rohAuswahl('rohstoff') +
      `<input name="menge" type="number" min="1" max="${Math.floor(lo.ladung_max)}" value="${Math.min(1000, Math.floor(lo.ladung_max))}"><button>Losschicken</button></form>` +
      '<h3>Feste Route</h3><form class="t-form" data-form="route">' + zielAuswahl('nach') + rohAuswahl('rohstoff') +
      `<input name="menge" type="number" min="1" max="${Math.floor(lo.ladung_max)}" value="${Math.min(1000, Math.floor(lo.ladung_max))}">` +
      '<label>alle <input name="stunden" type="number" min="1" value="4" style="width:4em"> Std.</label><button>Route anlegen</button></form>';
  }
  if (lo.routen.length) {
    html += '<h3>Feste Routen</h3><ul class="k-liste">' + lo.routen.map((ro) =>
      `<li>${zahl(ro.menge)} ${esc(ro.rohstoff)} nach ${esc(ortName(ro.nach))}, alle ${zahl1(ro.intervall / 3600)} Std. · nächste in ${dauer(Math.max(0, ro.naechste - jetzt) / stand.zeitfaktor)}` +
      (ro.meldung ? `<br><span class="warnung">${esc(ro.meldung)}</span>` : '') +
      ` <button class="zweit mini" data-route-weg="${ro.id}">Löschen</button></li>`).join('') + '</ul>';
  }
  if (raus.length || rein.length) {
    html += '<h3>Unterwegs</h3><ul class="k-liste">' +
      raus.map((t) => `<li>${ladung(t.ladung)} nach ${esc(ortName(t.nach))} · ${t.geliefert ? `abgeliefert, zurück in ${dauer((t.zurueck - jetzt) / stand.zeitfaktor)}` : `Ankunft in ${dauer((t.ankunft - jetzt) / stand.zeitfaktor)}`}</li>`).join('') +
      rein.map((t) => `<li>${ladung(t.ladung)} von ${esc(ortName(t.von))} · Ankunft in ${dauer((t.ankunft - jetzt) / stand.zeitfaktor)}</li>`).join('') + '</ul>';
  }
  el.innerHTML = html + '</div>';
}
$('btn-transporte').addEventListener('click', () => { $('transporte').hidden = !$('transporte').hidden; zeichneTransporte(); });
$('transporte').addEventListener('click', (e) => {
  if (e.target.id === 'transporte' || e.target.dataset.transporteZu) { $('transporte').hidden = true; return; }
  if (e.target.dataset.routeWeg) rufe('spiel_route_loeschen', { p_route: +e.target.dataset.routeWeg });
});
$('transporte').addEventListener('submit', (e) => {
  e.preventDefault();
  const f = new FormData(e.target), art = e.target.dataset.form;
  if (art === 'liefern') rufe('spiel_liefern', { p_nach: f.get('nach'), p_rohstoff: f.get('rohstoff'), p_menge: +f.get('menge') });
  if (art === 'route') rufe('spiel_route', { p_nach: f.get('nach'), p_rohstoff: f.get('rohstoff'), p_menge: +f.get('menge'), p_stunden: +f.get('stunden') });
});

modul({
  name: 'logistik',
  zeichnen: zeichneTransporte,
  faellig: () => {
    const lo = stand.logistik || {}, jetzt = spielzeitJetzt(), vorher = stand.spielzeit;
    return (lo.unterwegs || []).some((t) => [t.ankunft, t.zurueck].some((z) => z > vorher && z <= jetzt)) ||
      (lo.routen || []).some((ro) => ro.naechste > vorher && ro.naechste <= jetzt);
  }
});
