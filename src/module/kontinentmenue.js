// Modul kontinentmenue: das Menü an einem Feld der Kontinentkarte. Es nutzt dasselbe Ringmenü wie die Siedlung, statt
// Gebäuden stehen darin die Möglichkeiten des Feldes (feldTeile in kontinent.js), z. B. ein Trupp mit Dauer und Kosten.
// Der erste Eintrag ist gleich gewählt. Gibt es nichts zu tun, steht nur ein Kärtchen mit dem Bekannten neben dem Feld.
'use strict';

let kMenueAuf = false, kMenueFuer = '';   // offen? und wofür (Feld und Einträge), damit nach einer Änderung neu gewählt wird
const kFeldDaten = () => (kFeld && kontinent && kontinent.felder.find((x) => x.x === kFeld.x && x.y === kFeld.y)) || null;
const kMenueTeile = () => { const f = kFeldDaten(); return f ? feldTeile(f) : { titel: '', info: '', eintraege: [] }; };

const kontinentRing = window.Ringmenue.erstelle($('kontinent'), {
  eintraege: () => kMenueTeile().eintraege,
  geaendert: () => { if (!kontinentRing.offen()) kMenueAuf = false; zeichnePanel(); }
});
const kFeldKaertchen = window.Kaertchen.erstelle($('kontinent'));
$('kontinent').addEventListener('click', aktion);

const kFeldOrt = () => (kFeld && kKarte && kKarte.ort(kFeld.x, kFeld.y)) || null;
function kFeldNeben() { const o = kFeldOrt(); return o && { x: o[0], y: o[1], halb: 40, ziel: [o[0] + 1, o[1]] }; }

function oeffneFeldmenue() {
  if (!kFeld) return;
  kMenueAuf = true; kMenueFuer = '';
  zeichnePanel();   // öffnet über kontinentmenueAbgleich
}
// Bei jedem Zeichnen der Seitenleiste: Menü öffnen, nachführen oder schließen
function kontinentmenueAbgleich() {
  const f = ansicht === 'kontinent' && kMenueAuf ? kFeldDaten() : null;
  if (!f) { kMenueAuf = kMenueAuf && !!kFeld && ansicht === 'kontinent'; kMenueFuer = ''; kontinentRing.schliesse(); kFeldKaertchen.zeige('', null); return; }
  const t = feldTeile(f), fuer = [kNr, f.x, f.y, ...t.eintraege.map((e) => e.id)].join();
  if (!t.eintraege.length) {
    kontinentRing.schliesse();
    kFeldKaertchen.zeige(`<div class="ring-karte">${ringTitel(t.titel)}${t.info}</div>`, kFeldNeben());
  } else {
    kFeldKaertchen.zeige('', null);
    if (fuer === kMenueFuer) kontinentRing.zeichne();
    else {
      const von = kFeldOrt() || [$('kontinent').clientWidth / 2, $('kontinent').clientHeight / 2], nach = kontinentRing.oeffne(von, t.eintraege[0].id);
      if (kKarte) schiebeKarte(kKarte, kontinentRing, nach[0] - von[0], nach[1] - von[1]);
    }
  }
  kMenueFuer = fuer;
}
// Steht das Feld schon mit Knöpfen auf der Karte, wiederholt die Seitenleiste nichts
const feldAufKarte = () => kontinentRing.karteSichtbar() || kFeldKaertchen.sichtbar();
// Einmal, sobald es die Karte gibt
function kontinentmenueAnbinden() {
  kKarte.horche('klick', (k) => {
    if (k) queueMicrotask(oeffneFeldmenue);   // erst wählt kontinentKlick das Feld
    else if (kontinentRing.offen()) { kMenueAuf = false; zeichnePanel(); }
    else if (kFeld) { kFeld = null; zeichneKontinent(); zeichnePanel(); }
  });
  kKarte.horche('bild', () => { if (kontinentRing.offen()) kontinentRing.stelle(kFeldOrt()); kFeldKaertchen.stelle(kFeldNeben()); });
}

modul({ name: 'kontinentmenue', knoepfe: { feldmenueAuf: oeffneFeldmenue } });
