// Modul planeten: der ganze Planet als Globus und sein Steckbrief.
// Der Server schickt nur entdeckte Kontinente, der Rest liegt unter Wolken. Die Kugel zeichnet src/globus.js.
'use strict';

let planet = null, globus = null;   // geladener Planet und die 3D-Ansicht

// Ändert sich das, hat sich auf dem Planeten etwas getan (Trupp zurück, neue Siedlung)
// oder der Satellit ist ein Stück weiter (Schritte von 2 %, damit die Kugel nicht ständig neu gemalt wird)
const planetKennung = () => kontinentKennung() + '|' + (sat() ? sat().gestartet + ':' + Math.floor(sat().fortschritt * 50) : '');
const rf = () => stand.raumfahrt || {};
const sat = () => rf().satellit;
// Fortschritt jetzt, aus dem letzten Stand hochgerechnet
const satFortschritt = () => (sat() && sat().gestartet ? Math.min(1, sat().fortschritt + (spielzeitJetzt() - stand.spielzeit) / rf().satellit_dauer) : 0);
async function ladePlanet() {
  const kennung = planetKennung(), zeit = stand.spielzeit;
  const { data, error } = await db.rpc('spiel_planet');
  if (error) { fehler('Der Planet konnte nicht geladen werden: ' + error.message); return; }
  planet = Object.assign(data, { kennung, zeit });
  if (ansicht === 'planet') { zeichnePlanet(); zeichnePanel(); }
}
function oeffnePlanet() {
  if (ansicht === 'kontinent') schliesseKontinent();
  verstecktSystem();
  ansicht = 'planet'; netzModus = null;
  $('planet').hidden = false; $('karte').hidden = true; $('auftraege').hidden = true;
  $('btn-planet').textContent = 'Siedlung';
  zeichnePlanet(); zeichnePanel();
  ladePlanet();
}
// Nur ausblenden; welche Ansicht danach kommt, entscheidet der Aufrufer
function verstecktPlanet() {
  $('planet').hidden = true;
  $('btn-planet').textContent = 'Planet';
}
function schliessePlanet() {
  ansicht = 'siedlung';
  verstecktPlanet();
  $('karte').hidden = false; $('auftraege').hidden = false;
  zeichneAlles();
}
function zeichnePlanet() {
  if (!planet) return;
  if (!globus) globus = window.Globus.erstelle($('planet'), oeffneVomGlobus);
  globus.zeichne({
    bild: planet.bild, steckbrief: planet.steckbrief,
    wolkenfreiBis: planet.wolkenfrei_bis == null ? -90 : planet.wolkenfrei_bis, satellit: planet.satellit_breite,
    kontinente: planet.kontinente.map((k) => ({
      nr: k.nr, start: k.start, name: kontinentName(k.nr), zone: k.zone,
      breite: k.breite, laenge: k.laenge, radius: k.radius, felder: k.felder, siedlungen: k.siedlungen
    }))
  });
}
function oeffneVomGlobus(nr) { oeffneKontinent(nr); }
// Landefähre für einen Trupp: Knopf und Kosten, oder was noch fehlt
function faehreHtml(nr) {
  const r = rf(), jetzt = spielzeitJetzt(), trupps = (stand.expedition || {}).trupps || [];
  const unterwegs = trupps.filter((t) => t.nr === nr && t.flug_ende);
  const bereit = trupps.some((t) => !t.nr && !t.unterwegs && !t.flug_ende && t.fertig <= jetzt);
  const grund = !r.faehre_frei ? 'Braucht die Forschung Landefähre (Raumfahrtlabor).' : !r.rampe ? 'Braucht eine Startrampe.'
    : !bereit ? 'Auf deinem Startkontinent ist kein Trupp bereit.' : '';
  return unterwegs.map((t) => `<p class="leise" data-kflug="${t.id}">Eine Landefähre ist unterwegs · Landung in ${dauer((t.flug_ende - jetzt) / stand.zeitfaktor)}</p>`).join('') +
    `<button data-faehre="${nr}" ${grund ? 'disabled' : ''}>Trupp mit Landefähre schicken</button>` +
    `<p class="leise">${grund || `${kostenText(r.faehre_kosten)} · ${dauer(r.faehre_dauer / stand.zeitfaktor)} bis zur Landung. Der Trupp bleibt dort.`}</p>`;
}
function satellitHtml() {
  const r = rf(), s = sat();
  if (r.rampe === undefined) return '';
  if (s && !s.gestartet) return `<h3>Satellit</h3><p class="leise">Im Bau · startet in <span data-satbau="1">${dauer((s.fertig - spielzeitJetzt()) / stand.zeitfaktor)}</span></p>`;
  if (s && satFortschritt() < 1) {
    return `<h3>Satellit</h3><p class="leise">Tastet den Planeten von Süd nach Nord ab: <span data-satrest="1">${satText()}</span></p>` +
      `<div class="balken"><i data-satbalken="1" style="width:${(satFortschritt() * 100).toFixed(1)}%"></i></div>`;
  }
  if (s) return '<h3>Satellit</h3><p class="leise">Der ganze Planet ist aufgedeckt.</p>';
  const grund = !r.satellit_frei ? 'Braucht die Forschung Satellitentechnik (Raumfahrtlabor).' : !r.rampe ? 'Braucht eine Startrampe.' : '';
  return `<h3>Satellit</h3><p class="leise">Deckt den Planeten in ${dauer(r.satellit_dauer / stand.zeitfaktor)} auf. Einer genügt.</p>` +
    `<button data-satellit="1" ${grund ? 'disabled' : ''}>Satellit bauen und starten</button>` +
    `<p class="leise">${kostenText(r.satellit_kosten)} · Bauzeit ${dauer(r.satellit_bauzeit / stand.zeitfaktor)}${grund ? '<br>' + grund : ''}</p>`;
}
const satText = () => `${Math.floor(satFortschritt() * 100)} % · noch ${dauer((1 - satFortschritt()) * rf().satellit_dauer / stand.zeitfaktor)}`;
function planetPanel() {
  if (!planet) return '<h2>Planet</h2><p class="leise">Wird geladen …</p>';
  const s = planet.steckbrief, offen = planet.anzahl - planet.kontinente.length;
  return `<h2>Planet</h2><p class="leise">${planet.kontinente.length} von ${planet.anzahl} Kontinenten bekannt.` +
    (offen > 0 ? ` ${offen === 1 ? 'Einer liegt' : offen + ' liegen'} noch unter Wolken.` : '') + '</p>' +
    '<p class="leise">Ziehen dreht den Planeten, Mausrad oder zwei Finger zoomen. Tippe auf einen Kontinent, um seine Karte zu öffnen.</p>' +
    satellitHtml() + planet.kontinente.map((k) => `<h3>${kontinentName(k.nr)}</h3><p class="leise">Zone: ${esc(k.zone)} · ${k.felder.filter((f) => f.gelaende).length} von ${k.felder.length} Feldern bekannt` +
      (k.siedlungen && k.siedlungen.length ? ` · ${k.siedlungen.length === 1 ? '1 Siedlung' : k.siedlungen.length + ' Siedlungen'}` : '') + '</p>' +
      `<button data-planet-kontinent="${k.nr}">Karte öffnen</button>`).join('') +
    '<h3>Steckbrief</h3>' + steckbriefHtml(s);
}
// Steckbrief als Liste, auch für die anderen Planeten im Sonnensystem
function steckbriefHtml(s) {
  // Kleine Werte (dünne Luft, wenig Licht) genauer zeigen, sonst stünde dort 0
  const genau = (x) => (x > 0 && x < 0.1 ? (+x.toPrecision(1)).toLocaleString('de-DE', { maximumFractionDigits: 4 }) : zahl1(x));
  const gas = s.material === 'Gas';
  return '<ul class="werte">' + [
    ['Typ', esc(s.typ)], ['Temperatur', `${zahl1(s.temperatur)} °C im Mittel`], ['Luft', gas ? 'nur Gas, kein fester Boden' : s.druck > 0 ? `${esc(s.luft)}, ${genau(s.druck)} bar` : esc(s.luft)],
    ...(gas ? [] : [['Wasser', `${zahl1(s.wasser)} % der Oberfläche`]]), ['Schwerkraft', `${genau(s.schwerkraft)} (Erde = 1)`],
    ['Größe', `${genau(s.groesse)} (Erde = 1)`], ['Sonnenlicht', `${genau(s.einstrahlung)} (Erde = 1)`]
  ].map(([n, w]) => `<li>${n}: <b>${w}</b></li>`).join('') + '</ul>';
}
// Nach jedem Laden: Hat sich etwas getan oder wurde neu gestartet (Zeit springt zurück), Planet neu holen
function planetAktualisieren() {
  if (ansicht === 'planet' && planet && (planet.kennung !== planetKennung() || stand.spielzeit < planet.zeit)) ladePlanet();
}

$('btn-planet').addEventListener('click', () => (ansicht === 'planet' ? schliessePlanet() : oeffnePlanet()));

modul({
  name: 'planeten',
  knoepfe: {
    planetKontinent: (b) => oeffneKontinent(+b.dataset.planetKontinent),
    satellit: () => rufe('spiel_satellit'),
    faehre: (b) => rufe('spiel_faehre', { p_nr: +b.dataset.faehre })
  },
  zeichnen: planetAktualisieren,
  faellig: () => !!sat() && !sat().gestartet && sat().fertig <= spielzeitJetzt(),
  ticken: () => {
    if (!sat() || ansicht !== 'planet') return;
    document.querySelectorAll('[data-satbau]').forEach((el) => (el.textContent = dauer((sat().fertig - spielzeitJetzt()) / stand.zeitfaktor)));
    document.querySelectorAll('[data-satrest]').forEach((el) => (el.textContent = satText()));
    document.querySelectorAll('[data-satbalken]').forEach((el) => (el.style.width = (satFortschritt() * 100).toFixed(1) + '%'));
  }
});
