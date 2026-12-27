// Modul kontinent: Kontinentkarte mit Nebel, Erkundungstrupps, Höhlen und Siedlerkapseln.
// Der Server schickt alle Felder, das Gelände aber nur für bekannte. Der Seed bleibt auf dem Server.
'use strict';

let kontinent = null, kFeld = null;   // geladene Kontinentkarte und gewähltes Feld
let kNr = 0;                          // welcher Kontinent gezeigt wird (0 = Startkontinent)
const kontinentName = (nr) => (nr ? 'Kontinent ' + (nr + 1) : 'Dein Kontinent');
// Trupps, Reisen, Kapseln und Berichte gehören zu einem Kontinent
const aufKontinent = (liste, nr) => (liste || []).filter((x) => (x.nr || 0) === nr);
// Ändert sich das, hat sich auf der Karte etwas getan (Trupp zurück, Fähre gelandet, neue Siedlung)
const kontinentKennung = () => ((stand.expedition || {}).berichte || []).map((x) => x.id).join(',') + '|' + (stand.siedlungen || []).length +
  '|' + ((stand.raumfahrt || {}).kontinente || []).map((k) => k.nr + (k.gelandet ? 'g' : '')).join(',');
const holeKontinent = () => db.rpc('spiel_kontinent', kNr ? { p_nr: kNr } : {});
async function ladeKontinent() {
  const nr = kNr, kennung = kontinentKennung();
  const { data, error } = await holeKontinent();
  if (nr !== kNr) return;   // inzwischen einen anderen Kontinent geöffnet
  if (error) { fehler(error.message); return; }
  kontinent = Object.assign(data, { kennung });
  zeichneKontinent(); zeichnePanel();
}
async function oeffneKontinent(nr = 0) {
  if (nr !== kNr) kontinent = null;
  kNr = nr;
  ansicht = 'kontinent'; kFeld = null; netzModus = null;
  verstecktPlanet(); verstecktSystem();
  $('kontinent').hidden = false; $('karte').hidden = true; $('auftraege').hidden = true;
  $('btn-kontinent').textContent = 'Siedlung';
  zeichnePanel();
  await ladeKontinent();
}
function schliesseKontinent() {
  ansicht = 'siedlung';
  $('kontinent').hidden = true; $('karte').hidden = false; $('auftraege').hidden = false;
  $('btn-kontinent').textContent = 'Kontinent';
  zeichneAlles();
}

let kKarte = null;
const GELAENDE_HOEHE = { See: 0.12, Ebene: 0.25, Wald: 0.3, 'Hügel': 0.5, Gebirge: 0.6 };
function zeichneKontinent() {
  if (!kontinent) return;
  if (!kKarte) kKarte = window.IsoKarte.erstelle($('kontinent'), kontinentKlick);
  const reisen = aufKontinent((stand.expedition || {}).reisen, kNr);
  const felder = kontinent.felder.map((f) => {
    const unterwegs = reisen.some((e) => e.x === f.x && e.y === f.y);
    const frage = reisen.some((e) => e.x === f.x && e.y === f.y && e.hoehle && !e.entscheidung);
    const kapselZiel = aufKontinent((stand.expedition || {}).kapseln, kNr).some((k) => k.ende != null && k.x === f.x && k.y === f.y);
    return {
      x: f.x, y: f.y, nebel: !f.bekannt, erreichbar: !!f.reise, gelaende: f.gelaende, vorkommen: f.reich,
      hoehe: f.bekannt ? GELAENDE_HOEHE[f.gelaende] || 0.25 : 0.2,
      symbol: (f.siedlung ? '🏠' : frage ? '❗' : kapselZiel ? '🚀' : kNr && !f.x && !f.y ? '🛬' : f.platz ? '⛺' : unterwegs ? '🧭' : f.bekannt ? '' : '?') + (f.hoehle ? '🕳️' : '')
    };
  });
  kKarte.zeichne({ felder, rohFarbe: ROH_FARBE, boden: bodenVon(kNr, kontinent.zone, 'k' + kNr), gewaehlt: kFeld ? { q: kFeld.x, r: kFeld.y } : null });
}
function kontinentKlick(k) {
  const f = k && kontinent.felder.find((x) => x.x === k.q && x.y === k.r);
  if (!f) return;
  if (kFeld && kFeld.x === f.x && kFeld.y === f.y && f.siedlung) { zurSiedlung(f.ort); return; }
  kFeld = { x: f.x, y: f.y }; zeichneKontinent(); zeichnePanel();
}
function kontinentPanel() {
  if (!kontinent) return `<h2>${kontinentName(kNr)}</h2><p class="leise">Wird geladen …</p>`;
  const alle = stand.expedition || { zentrum: 0, trupps: [], reisen: [], berichte: [] };
  // Nur, was zu diesem Kontinent gehört; Kapseln im Bau und fertige warten auf dem Startkontinent
  const ex = { ...alle, trupps: aufKontinent(alle.trupps, kNr), reisen: aufKontinent(alle.reisen, kNr), berichte: aufKontinent(alle.berichte, kNr) };
  const rf = stand.raumfahrt || {}, platz = kontinent.kapazitaet || {};
  const jetzt = spielzeitJetzt();
  const bereit = ex.trupps.filter((t) => !t.unterwegs && !t.flug_ende && t.fertig <= jetzt);
  const bekannt = kontinent.felder.filter((f) => f.bekannt).length;
  const kach = kontinent.kapazitaet ? { genutzt: kontinent.kacheln, max: platz.kacheln } : stand.kacheln || { genutzt: 0, max: 0 };
  const hier = kontinent.kapazitaet ? kontinent.siedlungen : (stand.siedlungen || []).length;
  let html = `<h2>${kontinentName(kNr)}</h2>` + (kontinent.zone ? `<p class="leise">Zone: ${esc(kontinent.zone)} · Größe: ${esc(kontinent.groesse)}</p>` : '') +
    `<p class="leise">${hier} von höchstens ${platz.siedlungen || ex.siedlungen_max || 4} Siedlungen · ` +
    `Kacheln ${zahl(kach.genutzt)} von ${zahl(kach.max)} vergeben.` +
    (kontinent.kapazitaet ? ` Auf dem ganzen Planeten ${(stand.siedlungen || []).length} von ${ex.siedlungen_max} Siedlungen.` : '') + '</p>' +
    `<p class="leise">${bekannt} von ${kontinent.felder.length} Feldern bekannt. ` +
    'Felder mit hellem Rand kann ein Erkundungstrupp erreichen. Ziehen dreht die Karte, Mausrad oder zwei Finger zoomen.</p>';
  const f = kFeld && kontinent.felder.find((x) => x.x === kFeld.x && x.y === kFeld.y);
  if (f) {
    const reise = ex.reisen.find((e) => e.x === f.x && e.y === f.y);
    html += `<h3>${f.siedlung ? esc(f.siedlung) : f.bekannt ? esc(f.gelaende) : 'Unerkundetes Feld'}</h3>`;
    const kapselHin = aufKontinent(ex.kapseln, kNr).find((k) => k.ende != null && k.x === f.x && k.y === f.y);
    if (f.siedlung) html += `<p class="leise">Gelände: ${esc(f.gelaende)}${f.ort === stand.siedlung ? ' · wird gerade angezeigt' : ''}</p>` +
      `<button data-zur-siedlung="${f.ort}">Zur Siedlung</button>`;
    else if (kapselHin) html += `<p class="leise" data-kkrest="${kapselHin.id}">Eine Siedlerkapsel ist unterwegs · Ankunft in ${dauer((kapselHin.ende - jetzt) / stand.zeitfaktor)}</p>`;
    else if (f.bekannt && f.platz) {
      const bereitK = (ex.kapseln || []).filter((k) => k.ende == null && k.fertig <= jetzt);
      const grund = !bereitK.length ? 'Dafür braucht es eine fertige Siedlerkapsel aus dem Expeditionszentrum.'
        : hier + aufKontinent(ex.kapseln, kNr).filter((k) => k.ende != null).length >= platz.siedlungen ? 'Mehr Siedlungen passen nicht auf diesen Kontinent.'
        : (kach.genutzt + 37 > kach.max) ? 'Der Kachelvorrat des Kontinents reicht nicht für eine neue Siedlung.' : '';
      html += '<p class="leise">Erkundetes Feld · hier ist Platz für eine neue Siedlung.</p>' +
        (kNr ? `<p class="leise">Eine Landefähre bringt die Kapsel: ${kostenText(rf.faehre_kosten)} · ${dauer(rf.faehre_dauer / stand.zeitfaktor)} bis zur Landung. Die Siedlung versorgt sich selbst, Transporter kommen nicht über das Meer.</p>` : '') +
        `<button data-kapsel="${f.x},${f.y}" ${grund ? 'disabled' : ''}>Siedlung gründen (Kapsel schicken)</button>` +
        (grund ? `<p class="leise">${grund}</p>` : '');
    } else if (f.bekannt) html += '<p class="leise">Erkundetes Feld.</p>';
    else if (reise) html += `<p class="leise" data-krest="${reise.id}">Ein Trupp ist unterwegs · zurück in ${dauer((reise.ende - jetzt) / stand.zeitfaktor)}</p>` + hoehleHtml(reise, ex);
    else if (f.reise) {
      const r = f.reise;
      html += `<p class="leise">Entfernung ${r.entfernung} ${r.entfernung === 1 ? 'Feld' : 'Felder'} · Dauer ${dauer(r.dauer / stand.zeitfaktor)} (hin und zurück)</p>` +
        `<p class="leise">Kosten: ${kostenText(r.kosten)} · unterwegs fehlen ${r.arbeiter} Arbeitskräfte</p>` +
        `<p class="leise">Risiko: ${zahl1(r.spaet * 100)} % kommt später zurück, ${zahl1(r.verlust * 100)} % Trupp verloren</p>`;
      const frei = ((stand.bilanz || {}).frei || {}).arbeiter || 0;
      const grund = !ex.zentrum ? 'Erst ein Expeditionszentrum bauen.' : !bereit.length ? (kNr ? 'Auf diesem Kontinent ist kein Trupp bereit.' : 'Kein Trupp bereit.')
        : frei + 1e-9 < r.arbeiter ? `Zu wenig freie Arbeitskräfte (${r.arbeiter} nötig, ${Math.floor(frei)} frei).` : '';
      html += `<button data-expedition="${f.x},${f.y}" ${grund ? 'disabled' : ''}>Trupp losschicken</button>` +
        (grund ? `<p class="leise">${grund}</p>` : '');
    } else html += '<p class="leise">Liegt im Nebel. Trupps erreichen nur Felder, die an erkundetes Gebiet grenzen.</p>';
    html += hoehlenBerichtHtml(f) + offeneHoehleHtml(f);
    if (f.bekannt && f.reich) html += `<p class="leise">Reiche Lage: ${esc(f.reich)}. Eine Siedlung hier fördert davon mehr.</p>`;
  } else html += '<p class="leise">Tippe auf ein Feld. Tippe zweimal auf das Haus, um zur Siedlung zurückzukehren.</p>';
  if (!bekannt) html += '<h3>Noch nicht gelandet</h3>' + faehreHtml(kNr);
  // Expeditionszentrum und Trupps
  html += '<h3>Erkundungstrupps</h3>';
  if (!ex.zentrum) html += '<p class="leise">Noch kein Expeditionszentrum. Es braucht die Forschung „Erkundungstrupps“ im Kolonielabor und wird in der Siedlung gebaut.</p>';
  else {
    html += `<p class="leise">Expeditionszentrum Stufe ${ex.zentrum}: ${alle.trupps.length} von ${ex.trupps_max} Trupps${alle.trupps.length > ex.trupps.length ? `, davon ${ex.trupps.length} auf diesem Kontinent` : ''}.</p><ul class="k-liste">`;
    ex.trupps.forEach((t, i) => {
      const rt = ex.reisen.find((e) => e.trupp_id === t.id);
      html += `<li>Trupp ${i + 1}: ${t.unterwegs ? 'unterwegs' + (rt && !(kFeld && kFeld.x === rt.x && kFeld.y === rt.y) ? hoehleHtml(rt, ex) : '') : t.flug_ende
        ? `<span data-kflug="${t.id}">in der Landefähre · Landung in ${dauer((t.flug_ende - jetzt) / stand.zeitfaktor)}</span>` : t.fertig > jetzt
        ? `<span data-ktrupp="${t.id}">in Ausbildung · noch ${dauer((t.fertig - jetzt) / stand.zeitfaktor)}</span>` : 'bereit'}</li>`;
    });
    html += '</ul>';
    if (!kNr && alle.trupps.length < ex.trupps_max) {
      html += `<button data-trupp-ausbilden="1">Trupp ausbilden (${kostenText(ex.trupp_kosten)}, ${dauer(ex.trupp_ausbildung / stand.zeitfaktor)})</button>`;
    }
  }
  if (kNr && bekannt) html += faehreHtml(kNr);
  if (ex.kapsel_frei || (ex.kapseln || []).length) {
    html += '<h3>Siedlerkapseln</h3><ul class="k-liste">';
    (ex.kapseln || []).forEach((k, i) => {
      html += `<li>Kapsel ${i + 1}: ${k.ende != null ? `<span data-kkrest="${k.id}">unterwegs · Ankunft in ${dauer((k.ende - jetzt) / stand.zeitfaktor)}</span>`
        : k.fertig > jetzt ? `<span data-kkbau="${k.id}">im Bau · noch ${dauer((k.fertig - jetzt) / stand.zeitfaktor)}</span>`
        : 'bereit · tippe auf einen Siedlungsplatz'}</li>`;
    });
    html += '</ul>';
    if (ex.kapsel_frei && ex.zentrum && (stand.siedlungen || []).length + (ex.kapseln || []).length < (ex.siedlungen_max || 4)) {
      html += `<button data-kapsel-bauen="1">Kapsel bauen (${kostenText(ex.kapsel_kosten)}, ${dauer(ex.kapsel_bauzeit / stand.zeitfaktor)})</button>`;
    }
  }
  if (ex.berichte.length) {
    html += '<h3>Berichte</h3><ul class="k-liste">' + ex.berichte.map((b) =>
      `<li class="${b.ergebnis === 'verloren' ? 'warnung' : ''}">${esc(b.bericht)}</li>`).join('') + '</ul>';
  }
  return html;
}
// Höhle entdeckt: Der Trupp fragt, ob er sie untersuchen soll. Ohne Antwort zieht er weiter, die Höhle bleibt offen (Modul hoehlen).
function hoehleHtml(reise, ex) {
  if (!reise.hoehle) return '';
  if (reise.entscheidung) return `<p class="leise">Höhle: ${reise.entscheidung === 'untersuchen' ? 'untersucht' : 'bleibt offen'}</p>`;
  const [mi, ma] = ex.hoehle_menge || [500, 1500];
  return `<div class="k-hoehle"><b>Höhle entdeckt!</b> ${hoehlenSelbstText()} ` +
    `Beim Würfeln gibt es ${zahl(mi)} bis ${zahl(ma)}, mit ${zahl1((ex.hoehle_verlust || 0) * 100)} % Risiko, den Trupp zu verlieren (statt des normalen Risikos der Reise). ` +
    'Ohne Antwort zieht der Trupp weiter, und die Höhle bleibt offen.<br>' +
    `<button data-hoehle-selbst="${reise.nr || 0},${reise.x},${reise.y}">Selbst erkunden</button> ` +
    `<button class="zweit" data-hoehle="${reise.id}" data-untersuchen="1">Würfeln</button> <button class="zweit" data-hoehle="${reise.id}" data-untersuchen="0">Später</button></div>`;
}
// Nach jedem Laden: Ist ein Trupp zurück, Karte neu holen (neues Feld aufgedeckt)
function kontinentAktualisieren() {
  // Offene Höhlen-Entscheidung: Hinweis am Knopf, auch in der Siedlung
  const frage = ((stand.expedition || {}).reisen || []).some((e) => e.hoehle && !e.entscheidung);
  $('btn-kontinent').textContent = (ansicht === 'kontinent' ? 'Siedlung' : 'Kontinent') + (frage ? ' ❗' : '');
  if (ansicht !== 'kontinent' || !kontinent) return;
  if (kontinent.kennung !== kontinentKennung()) { ladeKontinent(); return; }
  zeichneKontinent();
}

// Laufende Expeditionen für die Auftragsbox: Trupps in Ausbildung, auf Reise oder in der Landefähre, Siedlerkapseln
// im Bau oder unterwegs. Jeder Eintrag: { id, titel, wort (vor der Restzeit), start (oder null), ende, reise }
function expeditionsAuftraege() {
  const ex = stand.expedition || {}, jetzt = spielzeitJetzt(), liste = [];
  // Trupps sind wie auf der Kontinentkarte je Kontinent nummeriert
  const truppName = (t) => 'Trupp ' + (aufKontinent(ex.trupps, t.nr || 0).indexOf(t) + 1);
  const ziel = (z) => (z.nr ? kontinentName(z.nr) + ', ' : '') + `Feld ${z.x}/${z.y}`;
  (ex.reisen || []).forEach((e) => {
    const t = (ex.trupps || []).find((x) => x.id === e.trupp_id);
    liste.push({ id: 'r' + e.id, titel: `<b>${t ? truppName(t) : 'Trupp'}</b> → ${ziel(e)}`, wort: 'zurück in', start: e.start, ende: e.ende, reise: e });
  });
  (ex.trupps || []).forEach((t) => {
    if (t.flug_ende) liste.push({ id: 't' + t.id, titel: `<b>Landefähre</b> mit Trupp → ${kontinentName(t.nr)}`, wort: 'Landung in', start: null, ende: t.flug_ende });
    else if (t.fertig > jetzt) liste.push({ id: 't' + t.id, titel: `<b>${truppName(t)}</b> Ausbildung`, wort: 'noch', start: t.fertig - ex.trupp_ausbildung, ende: t.fertig });
  });
  (ex.kapseln || []).forEach((k) => {
    if (k.ende != null) liste.push({ id: 'k' + k.id, titel: `<b>${k.nr ? 'Landefähre</b> mit Siedlerkapsel' : 'Siedlerkapsel</b>'} → ${ziel(k)}`, wort: 'Ankunft in', start: k.start, ende: k.ende });
    else if (k.fertig > jetzt) liste.push({ id: 'k' + k.id, titel: '<b>Siedlerkapsel</b> Bau', wort: 'noch', start: k.fertig - ex.kapsel_bauzeit, ende: k.fertig });
  });
  return liste.sort((a, b) => a.ende - b.ende);
}
const exFortschritt = (a) => Math.min(100, Math.max(0, (spielzeitJetzt() - a.start) / (a.ende - a.start) * 100)).toFixed(1);
// Ausbildung und Kapselbau laufen nacheinander: Was noch nicht begonnen hat, wartet
const exWartet = (a) => a.start != null && a.start > spielzeitJetzt() + 1;
const exRest = (a) => `${exWartet(a) ? 'wartet · fertig in' : a.wort} ${dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)}`;
function expeditionZeile(a) {
  const frage = a.reise && a.reise.hoehle && !a.reise.entscheidung;
  return `<li class="${exWartet(a) ? 'wartet' : 'laeuft'}"><div class="zeile1"><span>${a.titel}</span></div>` +
    (a.start != null ? `<div class="balken"><i data-exbalken="${a.id}" style="width:${exFortschritt(a)}%"></i></div>` : '') +
    `<small class="leise" data-exrest="${a.id}">${exRest(a)}</small>` +
    (frage ? `<div class="zeile1"><span>❗ Höhle entdeckt</span><button class="mini" data-expedition-zeigen="${a.reise.nr || 0},${a.reise.x},${a.reise.y}">Entscheiden</button></div>` : '') + '</li>';
}
// Kontinentkarte öffnen und das Feld gleich auswählen
async function zeigeExpedition(nr, x, y) {
  await oeffneKontinent(nr);
  if (ansicht !== 'kontinent' || kNr !== nr) return;
  kFeld = { x, y }; zeichneKontinent(); zeichnePanel();
}

$('btn-kontinent').addEventListener('click', () => {
  if (ansicht === 'kontinent') { schliesseKontinent(); return; }
  // Wartet irgendwo eine Höhlen-Entscheidung, dann dorthin, sonst zum Kontinent der gezeigten Siedlung
  const frage = ((stand.expedition || {}).reisen || []).find((e) => e.hoehle && !e.entscheidung);
  oeffneKontinent(frage ? frage.nr || 0 : ortNr(stand.siedlung));
});

modul({
  name: 'kontinent',
  knoepfe: {
    truppAusbilden: () => rufe('spiel_trupp_ausbilden'),
    expedition: (b) => { const [x, y] = b.dataset.expedition.split(',').map(Number); rufe('spiel_expedition', { p_x: x, p_y: y, ...(kNr ? { p_nr: kNr } : {}) }); },
    expeditionZeigen: (b) => zeigeExpedition(...b.dataset.expeditionZeigen.split(',').map(Number)),
    hoehle: (b) => rufe('spiel_hoehle', { p_reise: +b.dataset.hoehle, p_untersuchen: b.dataset.untersuchen === '1' }),
    kapselBauen: () => rufe('spiel_kapsel_bauen'),
    kapsel: (b) => { const [x, y] = b.dataset.kapsel.split(',').map(Number); rufe('spiel_kapsel_senden', { p_x: x, p_y: y, ...(kNr ? { p_nr: kNr } : {}) }); }
  },
  zeichnen: kontinentAktualisieren,
  auftraege: () => {
    const liste = expeditionsAuftraege(), warten = liste.filter(exWartet).length;
    if (!liste.length && !(stand.expedition || {}).zentrum) return null;
    return {
      name: 'Expeditionen', anzahl: liste.length,
      html: () => `<div class="kopfzeile teil"><b>Expeditionen</b><span class="leise">${liste.length - warten} laufen${warten ? ` · ${warten} warten` : ''}</span></div>` +
        (liste.length ? '<ol>' + liste.map(expeditionZeile).join('') + '</ol>' : '<p class="leise">Kein Trupp und keine Kapsel unterwegs.</p>')
    };
  },
  faellig: () => {
    const ex = stand.expedition || {}, jetzt = spielzeitJetzt(), vorher = stand.spielzeit;
    return (ex.reisen || []).some((a) => a.ende <= jetzt || (!a.hoehle && a.ankunft > vorher && a.ankunft <= jetzt)) ||
      (ex.trupps || []).some((t) => (!t.unterwegs && t.fertig > vorher && t.fertig <= jetzt) || (t.flug_ende && t.flug_ende <= jetzt)) ||
      (ex.kapseln || []).some((k) => (k.ende != null ? k.ende : k.fertig) > vorher && (k.ende != null ? k.ende : k.fertig) <= jetzt);
  },
  ticken: () => {
    expeditionsAuftraege().forEach((a) => {
      document.querySelectorAll(`[data-exrest="${a.id}"]`).forEach((el) => (el.textContent = exRest(a)));
      document.querySelectorAll(`[data-exbalken="${a.id}"]`).forEach((el) => (el.style.width = exFortschritt(a) + '%'));
    });
    ((stand.expedition || {}).reisen || []).forEach((a) => document.querySelectorAll(`[data-krest="${a.id}"]`)
      .forEach((el) => (el.textContent = el.textContent.replace(/zurück in .*/, 'zurück in ' + dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)))));
    ((stand.expedition || {}).trupps || []).forEach((t) => document.querySelectorAll(`[data-ktrupp="${t.id}"]`)
      .forEach((el) => (el.textContent = 'in Ausbildung · noch ' + dauer((t.fertig - spielzeitJetzt()) / stand.zeitfaktor))));
    ((stand.expedition || {}).trupps || []).filter((t) => t.flug_ende).forEach((t) => document.querySelectorAll(`[data-kflug="${t.id}"]`)
      .forEach((el) => (el.textContent = el.textContent.replace(/Landung in .*/, 'Landung in ' + dauer((t.flug_ende - spielzeitJetzt()) / stand.zeitfaktor)))));
    ((stand.expedition || {}).kapseln || []).forEach((k) => {
      document.querySelectorAll(`[data-kkrest="${k.id}"]`).forEach((el) => (el.textContent = el.textContent.replace(/Ankunft in .*/, 'Ankunft in ' + dauer((k.ende - spielzeitJetzt()) / stand.zeitfaktor))));
      document.querySelectorAll(`[data-kkbau="${k.id}"]`).forEach((el) => (el.textContent = 'im Bau · noch ' + dauer((k.fertig - spielzeitJetzt()) / stand.zeitfaktor)));
    });
  }
});
