// Modul gebaeude: Bauen, Ausbauen, Umziehen, Abreißen, Bauliste, Leistung und Vorrang.
// Dazu die Seitenleiste einer Kachel (zeichnePanel); sie holt sich Abschnitte anderer Module dazu.
'use strict';

const PRIO = { 1: 'hoch', 2: 'normal', 3: 'niedrig' };

let umzug = null;       // Gebäude, das gerade umziehen soll
const umzugHtml = (g) => `<h3>${esc(g.name)} umziehen</h3><p>Tippe jetzt auf eine freie Kachel${g.braucht_vorkommen ? ' mit ' + esc(g.braucht_vorkommen) + '-Feld' : ''}.</p><button class="zweit" data-umzug-ab="1">Umzug abbrechen</button>`;

// Warum lässt sich das hier gar nicht bauen (egal, wie viele Rohstoffe da sind)? Leer, wenn es geht.
function sperreBau(b, vk) {
  const s = [];
  if (b.einmalig_gebaut) s.push('Dieses Gebäude gibt es nur einmal, und du hast es schon. Du kannst es ausbauen.');
  if (b.freischaltung && !stand.gebaeude.some((g) => g.name === b.freischaltung.name && g.stufe >= b.freischaltung.stufe)) {
    s.push(`Noch gesperrt: Braucht ${b.freischaltung.name} Stufe ${b.freischaltung.stufe}.`);
  }
  if (b.forschung && !b.forschung.fertig) s.push(`Noch gesperrt: Braucht die Forschung ${b.forschung.name}.`);
  if (b.braucht_vorkommen && vk !== b.braucht_vorkommen) s.push(`Geht nur auf einem ${b.braucht_vorkommen}-Feld.`);
  return s;
}
// Dazu, was an Rohstoffen, Energie und Bewohnern fehlt
function pruefeBau(b, vk) {
  const pr = pruefe(b.kosten, unterschied(b.werte));
  pr.fehlt = sperreBau(b, vk).concat(pr.fehlt);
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

// Was sich an einem laufenden Gebäude regeln lässt
const istRegelbar = (g) => !!stand.leistung_stufen && g.typ !== 'arche' && !!(g.werte.arbeiter || g.werte.energie || Object.keys(g.werte.erzeugt || {}).length);
const zeigtLeistung = (g) => stand.bilanz.leistung[g.id] !== undefined && !!(g.werte.arbeiter || g.werte.energie < 0);

// Die Seitenleiste scrollt für sich. Bei einer anderen Kachel oder Ansicht beginnt sie wieder oben,
// beim automatischen Neuzeichnen bleibt sie, wo sie ist.
let panelInhalt = '';
function zeichnePanel() {
  const p = $('panel');
  baumenueAbgleich();
  const inhalt = JSON.stringify([ansicht, stand.siedlung, gewaehlt, !!netzModus, ansicht === 'kontinent' && [kNr, kFeld], ansicht === 'sonnensystem' && sPlanet, (bauRing.gewaehlt() || {}).id]);
  if (inhalt !== panelInhalt) { p.scrollTop = 0; panelInhalt = inhalt; }
  if (ansicht === 'kontinent') { p.innerHTML = kontinentPanel(); return; }
  if (ansicht === 'planet') { p.innerHTML = planetPanel(); return; }
  if (ansicht === 'sonnensystem') { p.innerHTML = systemPanel(); return; }
  if (netzModus) { p.innerHTML = netzPanel(); return; }
  let html = '';
  const netzKnopf = '<p><button class="zweit" data-netz-auf="1">Stromtrassen und Wege</button></p>';
  if (!gewaehlt) {
    html = `<h2>${esc(siedlungsName())}</h2>` + '<p class="leise">Tippe auf eine Kachel, dann öffnet sich ihr Menü auf der Karte. Farbige Punkte sind reiche Vorkommen. Jede Kachel hat einen eigenen Rohstoffgehalt: Minen fördern dort mehr oder weniger.</p>' +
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
      html = '<h2>Freie Kachel</h2>' + vorkommenText(vk) + netzKachelHtml(gewaehlt.q, gewaehlt.r) + gehaltText(gewaehlt.q, gewaehlt.r) + netzKnopf;
    } else {
      html = `<h2>${esc(g.name)}</h2>` + vorkommenText(vk);
      const roh = foerdert(g.werte || (g.naechste && g.naechste.werte), g.braucht_vorkommen), gk = gehaltAuf(g.q, g.r);
      if (g.stufe > 0) {
        const ohneStrom = (stand.bilanz.ohne_strom || []).includes(g.id);
        html += `<p class="leise">Stufe ${g.stufe}` + (ohneStrom ? '' : zeigtLeistung(g) || (g.leistung ?? 100) < 100 ? ` · läuft mit ${Math.round((stand.bilanz.leistung[g.id] ?? 1) * (g.leistung ?? 100))} %` : '') +
          (zeigtLeistung(g) ? ` · Vorrang ${PRIO[g.prioritaet]}` : '') + '</p>';
        if (ohneStrom) html += '<p class="minus">Kein Strom: Das Gebäude steht still. Leg eine Stromtrasse bis hierher (im Menü der Kachel unter „Strom“).</p>';
        const wb = nz().bonus[g.q + ',' + g.r];
        if (wb && (istLabor(g.typ) || Object.keys(g.werte.erzeugt || {}).length)) html += `<p class="plus">Weg daneben: +${Math.round(wb * 100)} % ${istLabor(g.typ) ? 'Forschung' : 'Produktion'}.</p>`;
        html += werteListe(mitGehalt(g.werte, g.braucht_vorkommen, g.q, g.r), g.typ, g.stufe);
        if (g.typ === 'umspannwerk') html += `<p class="leise">Trassen wirken bis ${uwReichweite(g.stufe)} Felder um das Umspannwerk. Es braucht selbst Strom über eine Trasse` +
          (ohneStrom ? '.</p>' : ' und ist angeschlossen.</p>');
        html += umweltNachbarHinweis(g);
      } else {
        html += '<p class="leise">Wird gerade gebaut oder wartet in der Bauliste.</p>';
      }
      if (roh && gk) html += `<p class="leise">${esc(roh)}-Gehalt dieser Kachel: ${gehaltMarke(gk[roh])}</p>`;
      if (!kachelBekannt(g.q, g.r)) html += '<p class="leise">Die Kachel ist noch nicht ganz erkundet.</p>' + erkundenText(g.q, g.r);
      if (umzug && umzug.id === g.id) {
        html = `<section class="ring-karte">${umzugHtml(g)}</section>` + html;
      }
      html += netzKachelHtml(g.q, g.r) + netzKnopf;
    }
  }
  p.innerHTML = (gewaehlt && !umzug ? baumenueKarte() : '') + html + gehaltLeiste();
}

const gewaehltesGebaeude = () => gewaehlt && stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
modul({
  name: 'gebaeude',
  knoepfe: {
    bauen: (b) => rufe('spiel_bauen', { p_typ: b.dataset.bauen, p_q: gewaehlt.q, p_r: gewaehlt.r }),
    ausbauen: (b) => rufe('spiel_ausbauen', { p_gebaeude: +b.dataset.ausbauen }),
    abbrechen: (b) => rufe('spiel_abbrechen', { p_auftrag: +b.dataset.abbrechen }),
    umzug: (b) => { umzug = { id: +b.dataset.umzug }; zeichneKarte(); zeichnePanel(); },
    umzugAb: () => { umzug = null; zeichneKarte(); zeichnePanel(); },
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
