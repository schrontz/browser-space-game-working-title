// Modul sonnensystem: Sonne, Umlaufbahnen und Planeten ansehen (docs/sonnensystem.md). Sichtbar, sobald der eigene
// Satellit in der Umlaufbahn ist. Der Server rechnet das System aus dem Seed aus; wo ein Planet gerade steht,
// folgt aus der Spielzeit (start + umlauf). Gezeichnet wird in src/sonnensystem.js. Hinfliegen kann man noch nicht.
'use strict';

let sonnen = null, sBild = null;            // geladenes Sonnensystem und die 3D-Ansicht
let sPlanet = null;                         // Nummer des gewählten Planeten
let sVorschau = null;                       // Zeitraffer: { ab: Echtzeit in ms, von: Spielzeit } oder null
const VORSCHAU_TEMPO = 2 * 86400;           // Zeitraffer: so viele Sekunden Spielzeit je echter Sekunde

const systemZeit = () => (sVorschau ? sVorschau.von + (Date.now() - sVorschau.ab) / 1000 * VORSCHAU_TEMPO : spielzeitJetzt());
// Namen für Planeten sind noch nicht festgelegt: Bis dahin zählen wir von der Sonne aus
const planetName = (p) => (p.heimat ? 'Dein Planet' : 'Planet ' + p.nr);
const heimatPlanet = () => sonnen.planeten.find((p) => p.heimat);
const systemWinkel = (p, zeit) => p.start + 360 * ((zeit / p.umlauf) % 1);
// Entfernung zweier Planeten in Heimatabständen
function systemEntfernung(a, b, zeit) {
  const w = (systemWinkel(a, zeit) - systemWinkel(b, zeit)) * Math.PI / 180;
  return Math.sqrt(a.abstand ** 2 + b.abstand ** 2 - 2 * a.abstand * b.abstand * Math.cos(w));
}
// Sekunden Spielzeit, bis beide Planeten wieder auf derselben Seite der Sonne stehen
function systemNaehe(a, b, zeit) {
  const [schnell, langsam] = a.umlauf < b.umlauf ? [a, b] : [b, a];
  const rest = (((systemWinkel(langsam, zeit) - systemWinkel(schnell, zeit)) % 360) + 360) % 360;
  return rest / 360 / (1 / schnell.umlauf - 1 / langsam.umlauf);
}

async function ladeSystem() {
  const spieler = stand.siedlungen[0].id, zeit = stand.spielzeit;
  const { data, error } = await db.rpc('spiel_sonnensystem');
  if (error) { fehler('Das Sonnensystem konnte nicht geladen werden: ' + error.message); return; }
  sonnen = Object.assign(data, { spieler, zeit });
  if (ansicht === 'sonnensystem') { zeichneSystem(); zeichnePanel(); }
}
function oeffneSystem() {
  if (ansicht === 'kontinent') schliesseKontinent();
  verstecktPlanet();
  ansicht = 'sonnensystem'; netzModus = null; sPlanet = null; sVorschau = null;
  $('sonnensystem').hidden = false; $('karte').hidden = true; $('auftraege').hidden = true;
  $('btn-sonnensystem').textContent = 'Siedlung';
  zeichneSystem(); zeichnePanel();
  if (!sonnen) ladeSystem();
}
// Nur ausblenden; welche Ansicht danach kommt, entscheidet der Aufrufer
function verstecktSystem() {
  sVorschau = null;
  $('sonnensystem').hidden = true;
  $('btn-sonnensystem').textContent = 'Sonnensystem';
}
function schliesseSystem() {
  ansicht = 'siedlung';
  verstecktSystem();
  $('karte').hidden = false; $('auftraege').hidden = false;
  zeichneAlles();
}
function zeichneSystem() {
  if (!sonnen) return;
  if (!sBild) sBild = window.Sonnensystem.erstelle($('sonnensystem'), waehlePlanet);
  const leben = regel('zonen', 'sonnensystem'), i = leben.findIndex((z) => z.name === 'Lebenszone');
  sBild.zeichne({
    sonne: sonnen.sonne, gewaehlt: sPlanet, zeit: systemZeit,
    lebenszone: [1 / Math.sqrt(leben[i - 1].ab), 1 / Math.sqrt(leben[i].ab)],
    planeten: sonnen.planeten.map((p) => ({ ...p, name: planetName(p) }))
  });
}
function waehlePlanet(nr) { sPlanet = nr; zeichneSystem(); zeichnePanel(); }

const zahl2 = (x) => x.toLocaleString('de-DE', { maximumFractionDigits: x < 10 ? 2 : 1 });
function umlaufText(sek) {
  const tage = sek / 86400;
  return (tage < 1 ? zahl1(sek / 3600) + ' Stunden' : zahl1(tage) + ' Tage') + (stand.zeitfaktor > 1 ? ` (bei ${stand.zeitfaktor}×: ${dauer(sek / stand.zeitfaktor)})` : '');
}
// Was sich mit der Zeit ändert: Entfernung zur Heimat und nächste Annäherung
function systemLageText(p) {
  const zeit = systemZeit(), h = heimatPlanet();
  return `Entfernung zu deinem Planeten: <b>${zahl2(systemEntfernung(p, h, zeit))}</b>` +
    (sVorschau ? '' : `<br>Am nächsten wieder in: <b>${dauer(systemNaehe(p, h, zeit) / stand.zeitfaktor)}</b>`);
}
function vorschauHtml() {
  return `<p><button class="zweit" data-system-vorschau="1" aria-pressed="${!!sVorschau}">${sVorschau ? 'Zurück zu jetzt' : 'Zeitraffer ansehen'}</button></p>` +
    `<p class="leise" data-system-tage="1">${vorschauText()}</p>`;
}
const vorschauText = () => (sVorschau ? `Vorschau: in ${zahl(Math.floor((systemZeit() - sVorschau.von) / 86400))} Tagen Spielzeit` : 'Zeigt, wie die Planeten weiterziehen. Dein Spiel läuft dabei normal weiter.');
function systemPanel() {
  if (!sonnen) return '<h2>Sonnensystem</h2><p class="leise">Wird geladen …</p>';
  const p = sonnen.planeten.find((x) => x.nr === sPlanet), so = sonnen.sonne;
  if (p) {
    return `<p><button class="zweit klein" data-system-planet="">← Alle Planeten</button></p><h2>${planetName(p)}</h2>` +
      `<p class="leise">${esc(p.steckbrief.typ)} · ${esc(p.zone)} · ${p.nr}. Planet von der Sonne aus</p>` +
      (p.heimat ? '<p><button data-system-heimat="1">Planet ansehen</button></p>' : '') +
      '<h3>Umlaufbahn</h3><ul class="werte">' +
      `<li>Abstand zur Sonne: <b>${zahl2(p.abstand)}</b> (dein Planet = 1)</li><li>Ein Umlauf: <b>${umlaufText(p.umlauf)}</b></li></ul>` +
      (p.heimat ? '' : `<p data-system-lage="${p.nr}">${systemLageText(p)}</p>`) +
      vorschauHtml() + '<h3>Steckbrief</h3>' + steckbriefHtml(p.steckbrief) +
      (p.heimat ? '' : '<p class="leise">Hinfliegen kann man noch nicht. Raumfahrt kommt später.</p>');
  }
  return `<h2>Sonnensystem</h2><p class="leise">${esc(so.name)}, Leuchtkraft ${zahl2(so.leuchtkraft)} (unsere Sonne = 1). ${sonnen.planeten.length} Planeten.</p>` +
    '<p class="leise">Ziehen dreht die Ansicht, Mausrad oder zwei Finger zoomen. Tippe auf einen Planeten. Grün ist die Lebenszone. Abstände und Größen sind nicht maßstäblich.</p>' +
    vorschauHtml() + '<div class="system-liste">' + sonnen.planeten.map((x) =>
    `<button class="zweit" data-system-planet="${x.nr}"><b>${planetName(x)}</b><span class="leise">${esc(x.steckbrief.typ)} · ${x.umlauf < 86400 ? zahl1(x.umlauf / 3600) + ' Std.' : zahl1(x.umlauf / 86400) + ' Tage'}</span></button>`).join('') +
    '</div><p class="leise">Die Zeit ist die Dauer eines Umlaufs um die Sonne.</p>';
}

$('btn-sonnensystem').addEventListener('click', () => (ansicht === 'sonnensystem' ? schliesseSystem() : oeffneSystem()));

modul({
  name: 'sonnensystem',
  knoepfe: {
    systemPlanet: (b) => waehlePlanet(b.dataset.systemPlanet ? +b.dataset.systemPlanet : null),
    systemHeimat: () => oeffnePlanet(),
    systemVorschau: () => { sVorschau = sVorschau ? null : { ab: Date.now(), von: spielzeitJetzt() }; zeichneSystem(); zeichnePanel(); }
  },
  zeichnen: () => {
    // Nach einem Neustart (Zeit springt zurück) oder mit einem anderen Konto gilt ein anderes System
    if (sonnen && (stand.spielzeit < sonnen.zeit || sonnen.spieler !== stand.siedlungen[0].id)) {
      sonnen = null; sPlanet = null; sVorschau = null;
      if (ansicht === 'sonnensystem' && ansichtOffen('sonnensystem')) ladeSystem();
    }
  },
  ticken: () => {
    if (ansicht !== 'sonnensystem' || !sonnen) return;
    document.querySelectorAll('[data-system-lage]').forEach((el) => (el.innerHTML = systemLageText(sonnen.planeten.find((p) => p.nr === +el.dataset.systemLage))));
    document.querySelectorAll('[data-system-tage]').forEach((el) => (el.textContent = vorschauText()));
  }
});
