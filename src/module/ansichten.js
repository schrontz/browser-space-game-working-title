// Modul ansichten: Neue Spieler sehen am Anfang nur ihre Siedlung. Forschung, Umwelt, Kontinent, Planet, Sonnensystem,
// Transporte und Funde erscheinen erst, wenn man etwas damit anfangen kann, jeweils mit einem Hinweis „Neu: …“.
// Das ist reine Anzeige: Was man bauen und tun darf, prüft weiterhin die Datenbank.
'use strict';

// Lässt sich dieses Gebäude bauen (oder steht es schon)? Die Bauliste gilt für die gezeigte Siedlung. Hängt das
// Gebäude an der Arche, zählen auch die anderen Siedlungen, damit beim Wechseln keine Ansicht verschwindet.
function gebaeudeErreicht(typ) {
  const b = stand.bauliste.find((x) => x.typ === typ);
  if (!b) return false;
  if (b.frei || b.einmalig_gebaut) return true;
  const labor = (fo().labore || []).find((l) => l.typ === typ), ab = labor && labor.freischaltung;
  if (!ab || ab.typ !== 'arche') return false;
  // Ringe = Arche-Stufe + 2 + Landvermessung (K1). Die Stufe selbst schickt der Server nur für die gezeigte Siedlung.
  const k1 = (fo().liste.find((x) => x.id === 'K1') || { stufe: 0 }).stufe;
  return stand.siedlungen.some((s) => s.ringe - 2 - k1 >= ab.stufe);
}
// Eine zweite Siedlung geht nur mit Forschung und Expeditionszentrum: Dann ist das alles schon bekannt
const mehrereSiedlungen = () => (stand.siedlungen || []).length > 1;

// Reihenfolge = Reihenfolge der Hinweise. knopf: Knopf in der Kopfzeile (Umwelt hat keinen, nur ein Kästchen).
const ANSICHTEN = {
  umwelt: {
    name: 'Umwelt', text: 'Ein Gebäude belastet jetzt die Umwelt. Den Wert siehst du oben in der Leiste.',
    offen: () => mehrereSiedlungen() || ansichtOffen('forschung') || stand.gebaeude.some((g) => g.stufe > 0 && g.werte.umwelt > 0)
  },
  forschung: {
    name: 'Forschung', knopf: 'btn-forschung', text: 'Du kannst jetzt dein erstes Labor bauen und neue Technik erforschen.',
    offen: () => mehrereSiedlungen() || fo().labore.some((l) => gebaeudeErreicht(l.typ)),
    zeigen: () => KNOEPFE.forschungAuf()
  },
  kontinent: {
    name: 'Kontinent', knopf: 'btn-kontinent', text: 'Du kannst jetzt ein Expeditionszentrum bauen und mit Trupps deinen Kontinent erkunden.',
    offen: () => mehrereSiedlungen() || gebaeudeErreicht('expeditionszentrum'),
    zeigen: () => oeffneKontinent(ortNr(stand.siedlung)), schliessen: () => schliesseKontinent()
  },
  planet: {
    name: 'Planet', knopf: 'btn-planet', text: 'Du kannst jetzt ein Raumfahrtlabor bauen. Schau dir deinen Planeten an.',
    offen: () => gebaeudeErreicht('raumfahrtlabor'),
    zeigen: () => oeffnePlanet(), schliessen: () => schliessePlanet()
  },
  sonnensystem: {
    name: 'Sonnensystem', knopf: 'btn-sonnensystem', text: 'Dein Satellit ist in der Umlaufbahn. Von dort siehst du die Sonne und die anderen Planeten.',
    offen: () => !!(stand.sonnensystem || {}).sichtbar,
    zeigen: () => oeffneSystem(), schliessen: () => schliesseSystem()
  },
  transporte: {
    name: 'Transporte', knopf: 'btn-transporte', text: 'Du hast zwei Siedlungen auf einem Kontinent und kannst Rohstoffe zwischen ihnen verschicken.',
    offen: () => stand.siedlungen.some((a) => stand.siedlungen.some((b) => a.id !== b.id && ortNr(a.id) === ortNr(b.id))),
    zeigen: () => { $('transporte').hidden = false; zeichneTransporte(); }
  },
  funde: {
    name: 'Funde', knopf: 'btn-funde', text: 'In den Höhlen lag etwas, das nicht von uns stammt. Hier kannst du alles nachlesen.',
    offen: () => !!stand.funde,
    zeigen: () => fundeAuf()
  }
};
const ansichtOffen = (id) => ANSICHTEN[id].offen();

// ---------- Rohstoffe in der Kopfzeile ----------
// Oben steht nur, was in der gezeigten Siedlung schon eine Rolle spielt: Man hat davon etwas, ein fertiges Gebäude
// erzeugt oder verbraucht es (auch wenn es gerade stillsteht), oder die Bewohner brauchen es. Der Rest kommt später dazu.
const rohstoffSichtbar = (r) => vorratJetzt(r) >= 1 || r in (stand.verbrauch_pro_bewohner || {}) ||
  stand.gebaeude.some((g) => g.stufe > 0 && (r in (g.werte.erzeugt || {}) || r in (g.werte.verbraucht || {})));

// ---------- Hinweis „Neu: …“ ----------
// Der Browser merkt sich je Spieler, was schon offen war und welche Hinweise noch nicht weggetippt sind.
// Auf einem neuen Gerät ist nichts gemerkt: Dann gilt alles Offene als bekannt, ohne Hinweis.
const ansichtenSchluessel = () => 'ansichten.' + stand.siedlungen[0].id;
const ansichtenGemerkt = () => JSON.parse(localStorage.getItem(ansichtenSchluessel()) || 'null');
const ansichtenMerken = (offen, neu) => localStorage.setItem(ansichtenSchluessel(), JSON.stringify({ offen, neu }));

function zeichneAnsichten() {
  const offen = Object.keys(ANSICHTEN).filter(ansichtOffen), alt = ansichtenGemerkt() || { offen, neu: [] };
  const neu = offen.filter((id) => alt.neu.includes(id) || !alt.offen.includes(id));
  ansichtenMerken(offen, neu);
  Object.entries(ANSICHTEN).forEach(([id, a]) => {
    if (!a.knopf) return;
    $(a.knopf).hidden = !offen.includes(id);
    $(a.knopf).classList.toggle('neu', neu.includes(id));
  });
  $('neuigkeiten').hidden = !neu.length;
  $('neuigkeiten').innerHTML = neu.map((id) => {
    const a = ANSICHTEN[id];
    return `<div class="neuigkeit"><span><b>Neu: ${esc(a.name)}</b> ${esc(a.text)}</span>` +
      (a.zeigen ? `<button class="klein" data-ansicht-zeigen="${id}">Ansehen</button>` : '') +
      `<button class="zweit klein" data-ansicht-ok="${id}">OK</button></div>`;
  }).join('');
  // Nach einem Neustart kann die gezeigte Ansicht wieder gesperrt sein
  if (!offen.includes('forschung')) $('forschung').hidden = true;
  if (!offen.includes('transporte')) $('transporte').hidden = true;
  if (!offen.includes('funde')) $('funde').hidden = true;
  if (ANSICHTEN[ansicht] && !offen.includes(ansicht)) ANSICHTEN[ansicht].schliessen();
}
function ansichtGesehen(id) {
  const g = ansichtenGemerkt();
  if (!g || !g.neu.includes(id)) return;
  ansichtenMerken(g.offen, g.neu.filter((x) => x !== id));
  zeichneAnsichten();
}

modul({
  name: 'ansichten',
  knoepfe: {
    ansichtZeigen: (b) => {
      const id = b.dataset.ansichtZeigen;
      $('forschung').hidden = true; $('transporte').hidden = true; $('produktion').hidden = true; $('funde').hidden = true;   // sonst läge das Fenster über der Karte
      ansichtGesehen(id); ANSICHTEN[id].zeigen();
    },
    ansichtOk: (b) => ansichtGesehen(b.dataset.ansichtOk)
  },
  zeichnen: zeichneAnsichten
});
$('neuigkeiten').addEventListener('click', aktion);
// Wer die Ansicht selbst über den Knopf öffnet, braucht den Hinweis nicht mehr
Object.entries(ANSICHTEN).forEach(([id, a]) => a.knopf && $(a.knopf).addEventListener('click', () => stand && ansichtGesehen(id)));
