// Modul boden: sagt der Karte, wie der Boden aussieht (Planet, Klimazone) und welche Kacheln noch im Schatten liegen.
// Gezeichnet wird in src/kachelboden.js, die Farben und Muster stehen in src/oberflaeche.js.
'use strict';

// Steckbrief des Planeten. Solange der Planet noch nicht geladen ist, gilt der feste Heimatplanet aus den Spielwerten.
const planetSteckbrief = () => (planet && planet.steckbrief) || regel('heimat', 'planet');
// Klimazone eines Kontinents (der Startkontinent steht in den Spielwerten)
const kontinentZone = (nr) => (((stand.raumfahrt || {}).kontinente || []).find((k) => k.nr === nr) || {}).zone || regel('start_zone', 'planet');
// Zufallszahl nur fürs Aussehen: je Spieler, Kontinent und Siedlung anders. Der Welt-Seed bleibt auf dem Server.
const bodenSaat = (ort) => window.Oberflaeche.saat((((stand.siedlungen || [])[0] || {}).id || '') + '|' + ort);
const bodenVon = (nr, zone, ort) => ({ steckbrief: planetSteckbrief(), zone: zone || kontinentZone(nr), saat: bodenSaat(ort) });

modul({
  name: 'boden',
  zeichnen: () => {
    if (!planetSteckbrief()) return;
    karte.setzeBoden({
      ...bodenVon(ortNr(stand.siedlung), null, stand.siedlung),
      unbekannt: (stand.gehalt || []).filter((k) => k.voll === false).map((k) => k.q + ',' + k.r)
    });
  }
});
