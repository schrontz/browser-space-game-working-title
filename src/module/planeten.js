// Modul planeten: der ganze Planet als Globus und sein Steckbrief.
// Der Server schickt nur entdeckte Kontinente, der Rest liegt unter Wolken. Die Kugel zeichnet src/globus.js.
'use strict';

let planet = null, globus = null;   // geladener Planet und die 3D-Ansicht
// Farbe unerkundeter Felder je Klimazone, nur fürs Aussehen
const ZONEN_FARBE = { tropisch: '#3f8a45', trocken: '#c9a25c', 'gemäßigt': '#7d9a62', arktisch: '#dfe7ee' };
const PLANET_FARBEN = { meer: '#24508a', kueste: '#3f7fb0', eis: '#e6eef5', gelaende: GELAENDE_FARBE };

// Ändert sich das, hat sich auf dem Planeten etwas getan (Trupp zurück, neue Siedlung)
const planetKennung = () => ((stand.expedition || {}).berichte || []).map((x) => x.id).join(',') + '|' + (stand.siedlungen || []).length;
async function ladePlanet() {
  const kennung = planetKennung(), zeit = stand.spielzeit;
  const { data, error } = await db.rpc('spiel_planet');
  if (error) { fehler('Der Planet konnte nicht geladen werden: ' + error.message); return; }
  planet = Object.assign(data, { kennung, zeit });
  if (ansicht === 'planet') { zeichnePlanet(); zeichnePanel(); }
}
function oeffnePlanet() {
  if (ansicht === 'kontinent') schliesseKontinent();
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
const kontinentName = (k) => (k.start ? 'Dein Kontinent' : 'Kontinent ' + (k.nr + 1));
function zeichnePlanet() {
  if (!planet) return;
  if (!globus) globus = window.Globus.erstelle($('planet'), oeffneVomGlobus);
  globus.zeichne({
    bild: planet.bild, farben: PLANET_FARBEN,
    kontinente: planet.kontinente.map((k) => ({
      nr: k.nr, start: k.start, name: kontinentName(k), farbe: ZONEN_FARBE[k.zone] || '#7d9a62',
      breite: k.breite, laenge: k.laenge, radius: k.radius, felder: k.felder, siedlungen: k.siedlungen
    }))
  });
}
// Bisher hat nur der Startkontinent eine eigene Karte
function oeffneVomGlobus(nr) {
  const k = planet.kontinente.find((x) => x.nr === nr);
  if (k && k.start) oeffneKontinent();
}
function planetPanel() {
  if (!planet) return '<h2>Planet</h2><p class="leise">Wird geladen …</p>';
  const s = planet.steckbrief, offen = planet.anzahl - planet.kontinente.length;
  return `<h2>Planet</h2><p class="leise">${planet.kontinente.length} von ${planet.anzahl} Kontinenten bekannt.` +
    (offen > 0 ? ` ${offen === 1 ? 'Einer liegt' : offen + ' liegen'} noch unter Wolken.` : '') + '</p>' +
    '<p class="leise">Ziehen dreht den Planeten, Mausrad oder zwei Finger zoomen. Tippe auf einen Kontinent, um seine Karte zu öffnen.</p>' +
    planet.kontinente.map((k) => `<h3>${kontinentName(k)}</h3><p class="leise">Zone: ${esc(k.zone)} · ${k.felder.filter((f) => f.gelaende).length} von ${k.felder.length} Feldern bekannt</p>` +
      (k.start ? '<button data-planet-kontinent="1">Karte öffnen</button>' : '')).join('') +
    '<h3>Steckbrief</h3><ul class="werte">' + [
      ['Typ', esc(s.typ)], ['Temperatur', `${zahl1(s.temperatur)} °C im Mittel`], ['Luft', `${esc(s.luft)}, ${zahl1(s.druck)} bar`],
      ['Wasser', `${zahl1(s.wasser)} % der Oberfläche`], ['Schwerkraft', `${zahl1(s.schwerkraft)} (Erde = 1)`],
      ['Größe', `${zahl1(s.groesse)} (Erde = 1)`], ['Sonnenlicht', `${zahl1(s.einstrahlung)} (Erde = 1)`]
    ].map(([n, w]) => `<li>${n}: <b>${w}</b></li>`).join('') + '</ul>';
}
// Nach jedem Laden: Hat sich etwas getan oder wurde neu gestartet (Zeit springt zurück), Planet neu holen
function planetAktualisieren() {
  if (ansicht === 'planet' && planet && (planet.kennung !== planetKennung() || stand.spielzeit < planet.zeit)) ladePlanet();
}

$('btn-planet').addEventListener('click', () => (ansicht === 'planet' ? schliessePlanet() : oeffnePlanet()));

modul({
  name: 'planeten',
  knoepfe: { planetKontinent: () => oeffneKontinent() },
  zeichnen: planetAktualisieren
});
