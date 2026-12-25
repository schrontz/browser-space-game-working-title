// Modul gebaeude: Bauen, Ausbauen, Umziehen, Abreißen, Bauliste, Leistung und Vorrang.
// Dazu die Seitenleiste einer Kachel (zeichnePanel); sie holt sich Abschnitte anderer Module dazu.
'use strict';

const PRIO = { 1: 'hoch', 2: 'normal', 3: 'niedrig' };

// Bauliste nach Kategorien (nur Anzeige). Unbekannte Gebäude landen unter Infrastruktur.
const KATEGORIEN = [
  { name: 'Rohstoffe', unter: [
    { name: 'Grundrohstoffe', typen: ['ferritmine', 'quarzitbohrer', 'steinbruch', 'kohlemine', 'wasserpumpe', 'gasfoerderung', 'oelbohrturm', 'seltene_erden_mine'] },
    { name: 'Verarbeitet', typen: ['stahlwerk', 'betonmischwerk', 'glashuette', 'kunststoffwerk', 'siliziumschmelze', 'raffinerie'] },
    { name: 'Energie', typen: ['windrad', 'kohlekraftwerk', 'gaskraftwerk', 'solaranlage', 'geothermie'] }
  ] },
  { name: 'Infrastruktur', unter: [
    { name: 'Wohnen und Versorgung', typen: ['wohngebaeude', 'treibhaus'] },
    { name: 'Lager', typen: ['lager', 'gastank'] },
    { name: 'Strom', typen: ['umspannwerk'] },
    { name: 'Erkundung', typen: ['expeditionszentrum'] },
    { name: 'Raumfahrt', typen: ['startrampe'] }
  ] },
  { name: 'Forschung', unter: [
    { name: 'Labore', typen: ['wirtschaftslabor', 'kolonielabor', 'energielabor', 'umweltlabor', 'raumfahrtlabor'] }
  ] }
];

let umzug = null;       // Gebäude, das gerade umziehen soll
let reiter = [0, 0];    // gewählte Kategorie und Unterkategorie in der Bauliste

// Zusätzlich für Neubauten: freigeschaltet? passendes Vorkommen-Feld?
function pruefeBau(b, vk) {
  const pr = pruefe(b.kosten, unterschied(b.werte));
  if (b.braucht_vorkommen && vk !== b.braucht_vorkommen) pr.fehlt.unshift(`Geht nur auf einem ${b.braucht_vorkommen}-Feld.`);
  if (b.forschung && !b.forschung.fertig) pr.fehlt.unshift(`Noch gesperrt: Braucht die Forschung ${b.forschung.name}.`);
  if (b.freischaltung && !stand.gebaeude.some((g) => g.name === b.freischaltung.name && g.stufe >= b.freischaltung.stufe)) {
    pr.fehlt.unshift(`Noch gesperrt: Braucht ${b.freischaltung.name} Stufe ${b.freischaltung.stufe}.`);
  }
  if (b.einmalig_gebaut) pr.fehlt.unshift('Dieses Gebäude gibt es nur einmal, und du hast es schon. Du kannst es ausbauen.');
  return pr;
}

const unterschied = (neu, alt) => ({
  energie: (neu.energie || 0) - ((alt && alt.energie) || 0),
  arbeiter: (neu.arbeiter || 0) - ((alt && alt.arbeiter) || 0)
});

function werteListe(w, typ, n) {
  const z = [];
  if (istLabor(typ)) {
    const l = laborWerte(n || 1);
    z.push(`erzeugt ${zahl1(l.punkte)} Forschungspunkte/Std.`, `+${zahl(l.vorrat)} Punktevorrat`);
    if (l.schneller) z.push(`forscht ${l.schneller} % schneller`);
  }
  Object.entries(w.erzeugt || {}).forEach(([r, m]) => z.push(`erzeugt ${zahl1(m)} ${r}/Std.`));
  Object.entries(w.verbraucht || {}).forEach(([r, m]) => z.push(`verbraucht ${zahl1(m)} ${r}/Std.`));
  if (w.energie > 0) z.push(`liefert ${zahl(w.energie)} Energie`);
  if (w.energie < 0) z.push(`braucht ${zahl(-w.energie)} Energie`);
  if (w.arbeiter) z.push(`braucht ${zahl1(w.arbeiter)} Arbeitskräfte`);
  if (w.bewohner) z.push(`Platz für ${zahl1(w.bewohner)} Bewohner`);
  if (w.lagerplatz) z.push(`${zahl(w.lagerplatz)} Lagerplatz je Rohstoff (außer Gas, Öl und Treibstoff)`);
  if (w.gasplatz) z.push(`${zahl(w.gasplatz)} Tankplatz je für Gas, Öl und Treibstoff`);
  if (w.umwelt) z.push(`belastet die Umwelt mit ${zahl1(w.umwelt)}`);
  if (w.bewohner && stand.verbrauch_pro_bewohner) {
    z.push('Bewohner brauchen ' + Object.entries(stand.verbrauch_pro_bewohner).map(([r, m]) => `${zahl1(m * w.bewohner)} ${r}`).join(' und ') + ' pro Std.');
  }
  return '<ul class="werte">' + z.map((t) => `<li>${esc(t)}</li>`).join('') + '</ul>';
}

const laufende = () => stand.auftraege.filter((a) => a.bau_ende);
const restSek = (a) => (a.bau_ende - spielzeitJetzt()) / stand.zeitfaktor;
const listeVoll = () => stand.auftraege.length >= stand.bauliste_plaetze.gleichzeitig + stand.bauliste_plaetze.warteplaetze;
const vorkommenAuf = (q, r) => (stand.vorkommen.find((v) => v.q === q && v.r === r) || {}).rohstoff;

const fortschritt = (a) => Math.min(100, Math.max(0, (spielzeitJetzt() - a.bau_start) / (a.bau_ende - a.bau_start) * 100)).toFixed(1);

// ---------- Bauliste nach Kategorien ----------
function kategorieVon(typ) {
  for (let k = 0; k < KATEGORIEN.length; k++)
    for (let u = 0; u < KATEGORIEN[k].unter.length; u++)
      if (KATEGORIEN[k].unter[u].typen.includes(typ)) return [k, u];
  return [KATEGORIEN.length - 1, 0];
}
function baulisteAuswahl() {
  return stand.bauliste.filter((b) => { const [k, u] = kategorieVon(b.typ); return k === reiter[0] && u === reiter[1]; });
}
function baulisteReiter() {
  const anzahl = (k, u) => stand.bauliste.filter((b) => { const [k2, u2] = kategorieVon(b.typ); return k2 === k && u2 === u; }).length;
  return '<div class="umschalter kat">' + KATEGORIEN.map((kat, k) =>
    `<button data-kat="${k}" class="${reiter[0] === k ? 'an' : ''}">${esc(kat.name)}</button>`).join('') + '</div>' +
    '<div class="umschalter kat unter">' + KATEGORIEN[reiter[0]].unter.map((un, u) =>
    `<button data-unterkat="${u}" class="${reiter[1] === u ? 'an' : ''}">${esc(un.name)} <small>${anzahl(reiter[0], u)}</small></button>`).join('') + '</div>';
}

// Die Seitenleiste scrollt für sich. Bei einer anderen Kachel oder Ansicht beginnt sie wieder oben,
// beim automatischen Neuzeichnen bleibt sie, wo sie ist.
let panelInhalt = '';
function zeichnePanel() {
  const p = $('panel');
  const inhalt = JSON.stringify([ansicht, stand.siedlung, gewaehlt, !!netzModus, ansicht === 'kontinent' && [kNr, kFeld], ansicht === 'sonnensystem' && sPlanet]);
  if (inhalt !== panelInhalt) { p.scrollTop = 0; panelInhalt = inhalt; }
  if (ansicht === 'kontinent') { p.innerHTML = kontinentPanel(); return; }
  if (ansicht === 'planet') { p.innerHTML = planetPanel(); return; }
  if (ansicht === 'sonnensystem') { p.innerHTML = systemPanel(); return; }
  if (netzModus) { p.innerHTML = netzPanel(); return; }
  let html = '';
  const netzKnopf = '<p><button class="zweit" data-netz-auf="1">Stromtrassen und Wege</button></p>';
  if (!gewaehlt) {
    html = `<h2>${esc(siedlungsName())}</h2>` + '<p class="leise">Tippe auf eine Kachel, um dort zu bauen oder ein Gebäude anzusehen. Farbige Punkte sind reiche Vorkommen. Jede Kachel hat einen eigenen Rohstoffgehalt: Minen fördern dort mehr oder weniger.</p>' +
      ((stand.bilanz.ohne_strom || []).length ? `<p class="minus">${stand.bilanz.ohne_strom.length === 1 ? '1 Gebäude hat' : stand.bilanz.ohne_strom.length + ' Gebäude haben'} keinen Strom und ${stand.bilanz.ohne_strom.length === 1 ? 'steht' : 'stehen'} still.</p>` : '') +
      netzKnopf + schwerpunktHtml();
  } else {
    const g = stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
    const vk = vorkommenAuf(gewaehlt.q, gewaehlt.r);
    const nf = netzFelder()[gewaehlt.q + ',' + gewaehlt.r];
    if (!g && nf && nf.weg) {
      html = `<h2>${esc(nz().weg[nf.weg - 1].name)}</h2>` + vorkommenText(vk) + '<p class="leise">Auf einem Weg steht kein Gebäude.</p>' +
        netzKachelHtml(gewaehlt.q, gewaehlt.r) + netzKnopf;
    } else if (!g) {
      html = '<h2>Freie Kachel</h2>' + vorkommenText(vk) + netzKachelHtml(gewaehlt.q, gewaehlt.r) + gehaltText(gewaehlt.q, gewaehlt.r) +
        (listeVoll() ? '<p class="leise">Die Bauliste ist voll.</p>' : '<p class="leise">Was soll hier entstehen?</p>') +
        baulisteReiter() +
        '<div class="bauliste">' + baulisteAuswahl().map((b) => {
          const roh = foerdert(b.werte, b.braucht_vorkommen), g = gehaltAuf(gewaehlt.q, gewaehlt.r);
          return `<button class="bau-eintrag" data-bauen="${esc(b.typ)}"${knopfAttr(pruefeBau(b, vk))}>` +
            `<strong>${esc(b.name)}${roh && g ? ' ' + gehaltMarke(g[roh]) : ''}</strong>` +
            `<small>${esc(kostenText(b.kosten))} · ${dauer(b.bauzeit / stand.zeitfaktor)}</small>` +
            `<small>${esc(kurzWirkung(mitGehalt(b.werte, b.braucht_vorkommen, gewaehlt.q, gewaehlt.r), b.typ))}</small></button>`;
        }).join('') + '</div>' + netzKnopf;
    } else {
      html = `<h2>${esc(g.name)}</h2>` + vorkommenText(vk);
      const roh = foerdert(g.werte || (g.naechste && g.naechste.werte), g.braucht_vorkommen), gk = gehaltAuf(g.q, g.r);
      if (g.stufe > 0) {
        const leistung = stand.bilanz.leistung[g.id];
        const ohneStrom = (stand.bilanz.ohne_strom || []).includes(g.id);
        const zeigtLeistung = leistung !== undefined && (g.werte.arbeiter || g.werte.energie < 0);
        html += `<p class="leise">Stufe ${g.stufe}` + (ohneStrom ? '' : zeigtLeistung || (g.leistung ?? 100) < 100 ? ` · läuft mit ${Math.round((leistung ?? 1) * (g.leistung ?? 100))} %` : '') + '</p>';
        if (ohneStrom) html += '<p class="minus">Kein Strom: Das Gebäude steht still. Leg eine Stromtrasse bis hierher (Knopf „Stromtrassen und Wege“ unten).</p>';
        const wb = nz().bonus[g.q + ',' + g.r];
        if (wb && (istLabor(g.typ) || Object.keys(g.werte.erzeugt || {}).length)) html += `<p class="plus">Weg daneben: +${Math.round(wb * 100)} % ${istLabor(g.typ) ? 'Forschung' : 'Produktion'}.</p>`;
        html += werteListe(mitGehalt(g.werte, g.braucht_vorkommen, g.q, g.r), g.typ, g.stufe);
        if (istLabor(g.typ)) html += '<button class="zweit" data-forschung-auf="1">Forschung öffnen</button>';
        if (g.typ === 'umspannwerk') html += `<p class="leise">Trassen wirken bis ${uwReichweite(g.stufe)} Felder um das Umspannwerk. Es braucht selbst Strom über eine Trasse` +
          (ohneStrom ? '.</p>' : ' und ist angeschlossen.</p>') + (g.naechste ? `<p class="leise">Stufe ${g.naechste.stufe}: ${uwReichweite(g.naechste.stufe)} Felder.</p>` : '');
        html += umweltNachbarHinweis(g);
        const regelbar = stand.leistung_stufen && g.typ !== 'arche' &&
          (g.werte.arbeiter || g.werte.energie || Object.keys(g.werte.erzeugt || {}).length);
        if (regelbar) {
          html += '<p class="leise">Leistung (Produktion, Verbrauch, Arbeiter und Energie sinken gleich stark):</p><div class="umschalter leistung">' +
            stand.leistung_stufen.map((n) => `<button data-leistung="${n}" class="${(g.leistung ?? 100) === n ? 'an' : ''}">${n} %</button>`).join('') + '</div>';
        }
        if (zeigtLeistung) {
          html += '<p class="leise">Vorrang bei Mangel an Energie oder Arbeitskräften:</p><div class="umschalter prio">' +
            [1, 2, 3].map((n) => `<button data-prio="${n}" class="${g.prioritaet === n ? 'an' : ''}">${PRIO[n]}</button>`).join('') + '</div>';
        }
      } else {
        html += '<p class="leise">Wird gerade gebaut oder wartet in der Bauliste.</p>';
      }
      if (roh && gk) html += `<p class="leise">${esc(roh)}-Gehalt dieser Kachel: ${gehaltMarke(gk[roh])}</p>`;
      if (!kachelBekannt(g.q, g.r)) html += '<p class="leise">Die Kachel ist noch nicht ganz erkundet.</p>' + erkundenText(g.q, g.r);
      if (g.naechste) {
        const n = g.naechste;
        html += `<h3>Ausbau auf Stufe ${n.stufe}</h3><p class="leise">${esc(kostenText(n.kosten))} · ${dauer(n.bauzeit / stand.zeitfaktor)}</p>` +
          (g.typ === 'arche' ? `<p>Bringt einen neuen Ring: ${n.stufe + 2} Ringe bebaubar.</p>` : werteListe(mitGehalt(n.werte, g.braucht_vorkommen, g.q, g.r), g.typ, n.stufe)) +
          `<button data-ausbauen="${g.id}"${knopfAttr(pruefe(n.kosten, unterschied(n.werte, g.werte)))}>In die Bauliste</button>`;
        if (listeVoll()) html += '<p class="leise">Die Bauliste ist voll.</p>';
      } else if (g.typ === 'arche') {
        html += '<p class="leise">Die Arche hat ihre höchste Stufe erreicht.</p>';
      }
      if (g.umzug) {
        const pr = { fehlt: [], warnung: [] };
        if (stand.auftraege.some((a) => a.gebaeude_id === g.id)) pr.fehlt.push('Erst die Bauaufträge für dieses Gebäude abbrechen.');
        Object.entries(g.umzug).forEach(([r, m]) => { const da = vorratJetzt(r); if (da < m) pr.fehlt.push(`Es fehlen ${zahl(Math.ceil(m - da))} ${r}.`); });
        html += `<h3>Umziehen</h3>` + (umzug && umzug.id === g.id
          ? `<p>Tippe jetzt auf eine freie Kachel${g.braucht_vorkommen ? ' mit ' + esc(g.braucht_vorkommen) + '-Feld' : ''}.</p><button class="zweit" data-umzug-ab="1">Umzug abbrechen</button>`
          : `<p class="leise">Kostet ${esc(kostenText(g.umzug))}.</p><button class="zweit" data-umzug="${g.id}"${knopfAttr(pr)}>Umziehen</button>`);
      }
      html += netzKachelHtml(g.q, g.r) + netzKnopf;
      if (g.abriss) {
        html += `<h3>Abreißen</h3><p class="leise">Du bekommst ${esc(kostenText(g.abriss))} zurück.</p>` +
          `<button class="zweit" data-abreissen="${g.id}"${knopfAttr({ fehlt: stand.auftraege.some((a) => a.gebaeude_id === g.id) ? ['Erst die Bauaufträge für dieses Gebäude abbrechen.'] : [], warnung: [] })}>Abreißen</button>`;
      }
    }
  }
  p.innerHTML = gehaltLeiste() + html;
}

function kurzWirkung(w, typ) {
  const e = Object.entries(w.erzeugt || {}).map(([r, m]) => `+${zahl1(m)} ${r}/Std.`);
  if (istLabor(typ)) e.push(`+${zahl1(laborWerte(1).punkte)} Forschungspunkte/Std.`);
  if (typ === 'umspannwerk' && stand.netz) e.push(`Trassen bis ${stand.netz.quelle_reichweite} Felder weit`);
  if (w.energie > 0) e.push(`+${zahl(w.energie)} Energie`);
  if (w.bewohner) e.push(`${zahl1(w.bewohner)} Bewohner`);
  if (w.lagerplatz) e.push(`+${zahl(w.lagerplatz)} Lager`);
  if (w.gasplatz) e.push(`+${zahl(w.gasplatz)} Gas-Platz`);
  Object.entries(w.verbraucht || {}).forEach(([r, m]) => e.push(`braucht ${zahl1(m)} ${r}/Std.`));
  if (w.energie < 0) e.push(`−${zahl(-w.energie)} Energie`);
  if (w.arbeiter) e.push(`${zahl1(w.arbeiter)} Arbeiter`);
  if (w.umwelt) e.push(`Umwelt +${zahl1(w.umwelt)}`);
  return e.join(' · ');
}

const gewaehltesGebaeude = () => stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
modul({
  name: 'gebaeude',
  knoepfe: {
    bauen: (b) => rufe('spiel_bauen', { p_typ: b.dataset.bauen, p_q: gewaehlt.q, p_r: gewaehlt.r }),
    ausbauen: (b) => rufe('spiel_ausbauen', { p_gebaeude: +b.dataset.ausbauen }),
    abbrechen: (b) => rufe('spiel_abbrechen', { p_auftrag: +b.dataset.abbrechen }),
    umzug: (b) => { umzug = { id: +b.dataset.umzug }; zeichneKarte(); zeichnePanel(); },
    umzugAb: () => { umzug = null; zeichneKarte(); zeichnePanel(); },
    kat: (b) => { reiter = [+b.dataset.kat, 0]; zeichnePanel(); },
    unterkat: (b) => { reiter[1] = +b.dataset.unterkat; zeichnePanel(); },
    leistung: (b) => { const g = gewaehltesGebaeude(); if (g) rufe('spiel_leistung', { p_gebaeude: g.id, p_leistung: +b.dataset.leistung }); },
    prio: (b) => { const g = gewaehltesGebaeude(); if (g) rufe('spiel_prioritaet', { p_gebaeude: g.id, p_prioritaet: +b.dataset.prio }); },
    abreissen: (b) => {
      if (b.dataset.sicher) { rufe('spiel_abreissen', { p_gebaeude: +b.dataset.abreissen }); }
      else { b.dataset.sicher = '1'; b.textContent = 'Wirklich abreißen? Nochmal tippen'; }
    }
  },
  auftraege: () => {
    const pl = stand.bauliste_plaetze;
    const lauf = laufende().length, wart = stand.auftraege.length - lauf;
    return {
      name: 'Bau', anzahl: stand.auftraege.length,
      html: () => {
        let html = '';
        html += `<div class="kopfzeile teil"><b>Bau</b><span class="leise">${lauf}/${pl.gleichzeitig} laufen · ${wart}/${pl.warteplaetze} warten</span></div>`;
        if (!stand.auftraege.length) html += '<p class="leise">Keine Bauaufträge.</p>';
        else html += '<ol>' + stand.auftraege.map((a) =>
          `<li class="${a.bau_ende ? 'laeuft' : 'wartet'}"><div class="zeile1"><span><b>${esc(a.name)}</b> → ${a.ziel_stufe}</span>` +
          (a.abbrechbar ? `<button class="zweit mini" data-abbrechen="${a.id}" data-hinweis="Abbrechen: Die Kosten kommen zurück.">✕</button>` : '') + '</div>' +
          (a.bau_ende
            ? `<div class="balken"><i data-balken="${a.id}" style="width:${fortschritt(a)}%"></i></div><small class="leise" data-rest="${a.id}">noch ${dauer(restSek(a))}</small>`
            : `<small class="leise">wartet · dauert ${dauer(a.bauzeit / stand.zeitfaktor)}</small>`) +
          '</li>').join('') + '</ol>';
        return html;
      }
    };
  },
  faellig: () => laufende().some((a) => a.bau_ende <= spielzeitJetzt()),
  ticken: () => laufende().forEach((a) => {
    const el = document.querySelector(`[data-rest="${a.id}"]`);
    if (el) el.textContent = 'noch ' + dauer(restSek(a));
    const bl = document.querySelector(`[data-balken="${a.id}"]`);
    if (bl) bl.style.width = fortschritt(a) + '%';
  })
});
