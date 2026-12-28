// Modul hoehlen: Höhlen auf dem Kontinent selbst erkunden oder würfeln lassen.
// Das 2D-Spiel steht in src/hoehle.js. Rohstoff und Höchstmenge bestimmt der Server (supabase/module/kontinent),
// er begrenzt auch, was am Ende gutgeschrieben wird.
'use strict';

// Farben des 2D-Spiels nach Klimazone, sonst die klassischen
const HOEHLEN_FARBEN = { arktisch: 'Eis', trocken: 'Sand' };
const hoehlenZiel = (text) => { const [nr, x, y] = text.split(',').map(Number); return { p_x: x, p_y: y, p_nr: nr }; };

// Erkundetes Feld mit offener Höhle: Knöpfe zum Hineingehen, auch Tage später noch
function offeneHoehleHtml(f) {
  if (!f.hoehle) return '';
  const jetzt = spielzeitJetzt(), ex = stand.expedition || {};
  const bereit = aufKontinent(ex.trupps, kNr).some((t) => !t.unterwegs && !t.flug_ende && t.fertig <= jetzt);
  const [mi, ma] = ex.hoehle_menge || [500, 1500], ort = `${kNr},${f.x},${f.y}`;
  return '<div class="k-hoehle"><b>🕳️ Offene Höhle</b><br>Ein bereiter Trupp kann sie jederzeit erkunden. ' + hoehlenSelbstText() +
    ` Beim Würfeln gibt es ${zahl(mi)} bis ${zahl(ma)}, mit ${zahl1((ex.hoehle_verlust || 0) * 100)} % Risiko, den Trupp zu verlieren.<br>` +
    `<button data-hoehle-selbst="${ort}" ${bereit ? '' : 'disabled'}>Selbst erkunden</button> ` +
    `<button class="zweit" data-hoehle-wuerfeln="${ort}" ${bereit ? '' : 'disabled'}>Würfeln</button>` +
    (bereit ? '' : '<p class="leise">Auf diesem Kontinent ist kein Trupp bereit.</p>') + '</div>';
}
const hoehlenSelbstText = () => `Selbst erkundet liegen ${zahl(regel('hoehle_selbst_min', 'kontinent') || 0)} bis ${zahl(regel('hoehle_selbst_max', 'kontinent') || 0)} eines Rohstoffs darin, wenn du alles findest und heil herauskommst.`;

// Wie rufe(), meldet Fehler aber an den Aufrufer, damit das Höhlenspiel das Ergebnis noch einmal schicken kann
async function hoehlenRuf(funktion, args) {
  for (let i = 0; i < 200 && beschaeftigt; i++) await new Promise((r) => setTimeout(r, 50));
  if (beschaeftigt) throw new Error('Der Server ist noch beschäftigt.');
  beschaeftigt = true;
  try {
    const { data, error } = await db.rpc(funktion, args);
    if (error) throw error;
    return data;
  } finally { beschaeftigt = false; }
}
async function hoehlenStand(funktion, args) {
  const data = await hoehlenRuf(funktion, args);
  stand = data; geladenUm = Date.now();
  zeichneAlles();
  if (ansicht === 'kontinent') ladeKontinent();   // Markierung auf der Karte nachführen
  return data;
}
let hoehleStartet = false;
async function hoehleSelbst(text) {
  if (hoehleStartet) return;
  hoehleStartet = true;
  const ort = hoehlenZiel(text);
  try {
    const plan = await hoehlenRuf('spiel_hoehle_betreten', ort);
    window.Hoehle.oeffne({
      plan, farben: HOEHLEN_FARBEN[kontinentZone(ort.p_nr)],
      // Ohne Funde heraus: nichts zu speichern, die Höhle bleibt offen
      melden: async ({ gut, beute }) => {
        if (gut && !beute) return;
        await hoehlenStand('spiel_hoehle_ende', { ...ort, p_gut: gut, p_beute: beute });
        hoehlenBericht = gut && fundAusHoehle(text) ? { ort: text, text: 'Der Trupp hat noch etwas mitgebracht.' } : null;
        zeichnePanel();
      }
    });
  } catch (e) { fehler(e.message || String(e)); } finally { hoehleStartet = false; }
}
let hoehlenBericht = null;                  // Ergebnis der letzten Höhle, steht am gewählten Feld
async function hoehleWuerfeln(text) {
  const ort = hoehlenZiel(text);
  try {
    const e = (await hoehlenStand('spiel_hoehle_wuerfeln', ort)).hoehle_ergebnis;
    hoehlenBericht = { ort: text, text: e.gut ? `Höhle untersucht: ${zahl(e.menge)} ${e.rohstoff} geborgen.` : 'Der Trupp ist in der Höhle verschüttet worden. Sie bleibt offen.' };
    zeichnePanel();
  } catch (e) { fehler(e.message || String(e)); }
}
const hoehlenBerichtHtml = (f) => (hoehlenBericht && hoehlenBericht.ort === `${kNr},${f.x},${f.y}` ? `<p>${esc(hoehlenBericht.text)}</p>` + fundAusHoehle(hoehlenBericht.ort) : '');

modul({
  name: 'hoehlen',
  knoepfe: {
    hoehleSelbst: (b) => hoehleSelbst(b.dataset.hoehleSelbst),
    hoehleWuerfeln: (b) => hoehleWuerfeln(b.dataset.hoehleWuerfeln)
  }
});
