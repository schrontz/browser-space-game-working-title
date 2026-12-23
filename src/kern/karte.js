// Kern: die Siedlungskarte. Die isometrische 3D-Darstellung steckt in src/karte.js.
'use strict';

// Kurzname und Farbe pro Gebäude auf der Karte (nur für die Testversion)
const AUSSEHEN = {
  arche: ['Arche', '#4fc1c6'], ferritmine: ['Ferrit', '#b0603f'], quarzitbohrer: ['Quarzit', '#b9a3e3'],
  steinbruch: ['Stein', '#8a8f9c'], wasserpumpe: ['Wasser', '#3b82c4'], kohlemine: ['Kohle', '#55555f'],
  treibhaus: ['Treibh.', '#4f9a55'], kohlekraftwerk: ['Kraftw.', '#c46a2f'], windrad: ['Wind', '#d9d36a'],
  wohngebaeude: ['Wohnen', '#d78fb0'], lager: ['Lager', '#7a6a4f'],
  wirtschaftslabor: ['W-Labor', '#e2c15a'], kolonielabor: ['K-Labor', '#8fd18a'], energielabor: ['E-Labor', '#f08a4b'], umweltlabor: ['U-Labor', '#5ec98f'], raumfahrtlabor: ['R-Labor', '#8f9cf0'],
  expeditionszentrum: ['Exped.', '#c9a86a'], umspannwerk: ['Umspann.', '#f5c542'],
  stahlwerk: ['Stahl', '#7d8ea3'], betonmischwerk: ['Beton', '#a39e93'], glashuette: ['Glas', '#8fd3e8'],
  gasfoerderung: ['Gas', '#9bc47a'], gaskraftwerk: ['Gaskraftw.', '#e0a24a'], gastank: ['Tank', '#6f9c5a'],
  oelbohrturm: ['Öl', '#3d3a35'], seltene_erden_mine: ['S. Erden', '#c98fd6'], kunststoffwerk: ['Plastik', '#e8e3d0'],
  siliziumschmelze: ['Silizium', '#6c7fa8'], raffinerie: ['Raffin.', '#d98a4a'], startrampe: ['Rampe', '#c7ccd8'], solaranlage: ['Solar', '#2f5fa8'], geothermie: ['Geoth.', '#d0583a']
};

// Farbe der Vorkommen-Markierung
const ROH_FARBE = { Ferrit: '#c0714f', Quarzit: '#b9a3e3', Gestein: '#9aa0ad', Kohle: '#2b2b33', Wasser: '#3b82c4', Gas: '#9bc47a', 'Öl': '#3d3a35', 'Seltene Erden': '#c98fd6' };

// Die isometrische 3D-Karte steckt in src/karte.js. Hier nur: Daten übergeben, Klicks annehmen.
const karte = window.IsoKarte.erstelle($('karte'), (kachel) => {
  if (netzModus) { netzKlick(kachel); return; }
  if (umzug) {
    const id = umzug.id; umzug = null;
    if (kachel) { rufe('spiel_umziehen', { p_gebaeude: id, p_q: kachel.q, p_r: kachel.r }); gewaehlt = kachel; return; }
  }
  gewaehlt = kachel;
  zeichneKarte(); zeichnePanel();
});
function zeichneKarte() {
  karte.zeichne({
    ringe: stand.ringe, gebaeude: stand.gebaeude, auftraege: stand.auftraege, vorkommen: stand.vorkommen,
    gewaehlt: netzModus ? null : gewaehlt, aussehen: AUSSEHEN, rohFarbe: ROH_FARBE, beschriftung: beschriftung(),
    netz: stand.netz, netzAnsicht: !!netzModus, ohneStrom: stand.bilanz.ohne_strom || [],
    pfad: netzModus ? (netzModus.pfad || (netzModus.start ? [netzModus.start] : [])) : []
  });
}
