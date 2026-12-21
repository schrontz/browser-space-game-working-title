// Testversion: Der Browser zeigt nur an. Alles Rechnen und Prüfen passiert in der Datenbank
// (siehe supabase/migrations). Zwischen zwei Abrufen werden die Zahlen hier nur hochgezählt.
(function () {
  'use strict';

  const cfg = window.SPIEL_CONFIG;
  const db = window.supabase.createClient(cfg.supabaseUrl, cfg.supabaseKey);
  const $ = (id) => document.getElementById(id);

  const ROHSTOFFE = ['Ferrit', 'Gestein', 'Quarzit', 'Wasser', 'Kohle', 'Nahrung', 'Stahl', 'Beton', 'Glas', 'Gas', 'Öl', 'Seltene Erden', 'Plastik', 'Silizium'];
  // Kurzname und Farbe pro Gebäude auf der Karte (nur für die Testversion)
  const AUSSEHEN = {
    arche: ['Arche', '#4fc1c6'], ferritmine: ['Ferrit', '#b0603f'], quarzitbohrer: ['Quarzit', '#b9a3e3'],
    steinbruch: ['Stein', '#8a8f9c'], wasserpumpe: ['Wasser', '#3b82c4'], kohlemine: ['Kohle', '#55555f'],
    treibhaus: ['Treibh.', '#4f9a55'], kohlekraftwerk: ['Kraftw.', '#c46a2f'], windrad: ['Wind', '#d9d36a'],
    wohngebaeude: ['Wohnen', '#d78fb0'], lager: ['Lager', '#7a6a4f'],
    wirtschaftslabor: ['W-Labor', '#e2c15a'], kolonielabor: ['K-Labor', '#8fd18a'], energielabor: ['E-Labor', '#f08a4b'], umweltlabor: ['U-Labor', '#5ec98f'],
    stahlwerk: ['Stahl', '#7d8ea3'], betonmischwerk: ['Beton', '#a39e93'], glashuette: ['Glas', '#8fd3e8'],
    gasfoerderung: ['Gas', '#9bc47a'], gaskraftwerk: ['Gaskraftw.', '#e0a24a'], gastank: ['Tank', '#6f9c5a'],
    oelbohrturm: ['Öl', '#3d3a35'], seltene_erden_mine: ['S. Erden', '#c98fd6'], kunststoffwerk: ['Plastik', '#e8e3d0'],
    siliziumschmelze: ['Silizium', '#6c7fa8'], solaranlage: ['Solar', '#2f5fa8'], geothermie: ['Geoth.', '#d0583a']
  };

  // Farbe der Vorkommen-Markierung
  const ROH_FARBE = { Ferrit: '#c0714f', Quarzit: '#b9a3e3', Gestein: '#9aa0ad', Kohle: '#2b2b33', Wasser: '#3b82c4', Gas: '#9bc47a', 'Öl': '#3d3a35', 'Seltene Erden': '#c98fd6' };
  const PRIO = { 1: 'hoch', 2: 'normal', 3: 'niedrig' };
  // Bauliste nach Kategorien (nur Anzeige). Unbekannte Gebäude landen unter Infrastruktur.
  const KATEGORIEN = [
    { name: 'Rohstoffe', unter: [
      { name: 'Grundrohstoffe', typen: ['ferritmine', 'quarzitbohrer', 'steinbruch', 'kohlemine', 'wasserpumpe', 'gasfoerderung', 'oelbohrturm', 'seltene_erden_mine'] },
      { name: 'Verarbeitet', typen: ['stahlwerk', 'betonmischwerk', 'glashuette', 'kunststoffwerk', 'siliziumschmelze'] },
      { name: 'Energie', typen: ['windrad', 'kohlekraftwerk', 'gaskraftwerk', 'solaranlage', 'geothermie'] }
    ] },
    { name: 'Infrastruktur', unter: [
      { name: 'Wohnen und Versorgung', typen: ['wohngebaeude', 'treibhaus'] },
      { name: 'Lager', typen: ['lager', 'gastank'] }
    ] },
    { name: 'Forschung', unter: [
      { name: 'Labore', typen: ['wirtschaftslabor', 'kolonielabor', 'energielabor', 'umweltlabor'] }
    ] }
  ];
  const LABORE = ['wirtschaftslabor', 'kolonielabor', 'energielabor', 'umweltlabor'];
  // Labor auf Stufe n (wie in der Datenbank): Punkte/Std., Punktevorrat, Tempo
  const laborWerte = (n) => ({ punkte: 10 * Math.pow(1.32, n - 1), vorrat: 300 * Math.pow(1.5, n - 1), schneller: Math.round((1 - Math.pow(0.9, n - 1)) * 100) });

  let stand = null;       // letzter Stand vom Server
  let geladenUm = 0;      // Echtzeit (ms), zu der "stand" galt
  let gewaehlt = null;    // {q, r} der gewählten Kachel
  let beschaeftigt = false;
  let umzug = null;       // Gebäude, das gerade umziehen soll
  let reiter = [0, 0];     // gewählte Kategorie und Unterkategorie in der Bauliste
  let gehaltAnsicht = null; // Rohstoff, dessen Gehalt auf der Karte steht (null = aus)

  // ---------- Hilfen ----------
  const zahl = (x) => Math.floor(x).toLocaleString('de-DE');
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  function dauer(sek) {
    sek = Math.max(0, Math.ceil(sek));
    if (sek < 60) return sek + ' Sek.';
    if (sek < 3600) return Math.floor(sek / 60) + ' Min. ' + (sek % 60) + ' Sek.';
    if (sek < 86400) return Math.floor(sek / 3600) + ' Std. ' + Math.floor((sek % 3600) / 60) + ' Min.';
    return Math.floor(sek / 86400) + ' Tage ' + Math.floor((sek % 86400) / 3600) + ' Std.';
  }
  function fehler(text) {
    const el = $('fehler');
    el.textContent = text; el.hidden = false;
    clearTimeout(fehler.t); fehler.t = setTimeout(() => (el.hidden = true), 5000);
  }

  // Spielzeit jetzt, aus dem letzten Stand hochgerechnet
  const spielzeitJetzt = () => stand.spielzeit + ((Date.now() - geladenUm) / 1000) * stand.zeitfaktor;

  // Gas lagert nur im Gastank, alles andere im normalen Lager
  const imTank = (r) => (stand.tank_rohstoffe || ['Gas']).includes(r);
  const platzFuer = (r) => (imTank(r) ? stand.bilanz.gasplatz : stand.bilanz.lagerplatz) || 0;
  function vorratJetzt(r) {
    const dt = spielzeitJetzt() - stand.spielzeit;
    const v = stand.vorrat[r] || 0, rate = stand.bilanz.raten[r] || 0, cap = platzFuer(r);
    let x = v + (rate / 3600) * dt;
    if (rate > 0) x = Math.min(x, Math.max(cap, v));
    return Math.max(0, x);
  }

  // ---------- Server ----------
  async function rufe(funktion, args) {
    // Ein Klick während des automatischen Nachladens geht nicht verloren, sondern wartet kurz
    if (beschaeftigt && funktion !== 'spiel_laden') { for (let i = 0; i < 100 && beschaeftigt; i++) await new Promise((r) => setTimeout(r, 50)); }
    if (beschaeftigt) return;
    beschaeftigt = true;
    try {
      const { data, error } = await db.rpc(funktion, args || {});
      if (error) throw error;
      stand = data; geladenUm = Date.now();
      zeichneAlles();
    } catch (e) {
      fehler(e.message || String(e));
    } finally {
      beschaeftigt = false;
    }
  }
  const laden = () => rufe('spiel_laden');

  // ---------- Karte ----------
  // Die isometrische 3D-Karte steckt in src/karte.js. Hier nur: Daten übergeben, Klicks annehmen.
  const karte = window.IsoKarte.erstelle($('karte'), (kachel) => {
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
      gewaehlt, aussehen: AUSSEHEN, rohFarbe: ROH_FARBE, beschriftung: beschriftung()
    });
  }

  // ---------- Seitenleiste ----------
  function kostenText(kosten) {
    return Object.entries(kosten).map(([r, m]) => zahl(m) + ' ' + r).join(', ');
  }
  // Was fehlt zum Bauen? "fehlt" sperrt den Knopf, "warnung" ist nur ein Hinweis (Bauen geht trotzdem).
  function pruefe(kosten, mehr) {
    const fehlt = [], warnung = [];
    if (listeVoll()) fehlt.push('Die Bauliste ist voll (2 laufen, 5 warten).');
    Object.entries(kosten).forEach(([r, m]) => {
      const da = vorratJetzt(r);
      if (da < m) fehlt.push(`Es fehlen ${zahl(Math.ceil(m - da))} ${r}.`);
    });
    const b = stand.bilanz;
    const freieEnergie = b.energie_erzeugt - b.energie_bedarf;
    if (mehr.energie < 0 && -mehr.energie > freieEnergie + 1e-6) {
      warnung.push(`Energie reicht dann nicht: ${zahl(Math.ceil(-mehr.energie - Math.max(0, freieEnergie)))} fehlen.`);
    }
    const freieArbeiter = b.bewohner - b.arbeiter_bedarf;
    if (mehr.arbeiter > 0 && mehr.arbeiter > freieArbeiter) {
      warnung.push(`Bewohner reichen dann nicht: ${zahl(Math.ceil(mehr.arbeiter - Math.max(0, freieArbeiter)))} Arbeitskräfte fehlen.`);
    }
    return { fehlt, warnung };
  }
  // Knopf-Eigenschaften: gesperrt + Hinweistext
  function knopfAttr(pr) {
    const text = pr.fehlt.concat(pr.warnung).join('\n');
    return (pr.fehlt.length ? ' aria-disabled="true" data-gesperrt="1"' : '') +
      (text ? ` data-hinweis="${esc(text)}" data-hinweis-art="${pr.fehlt.length ? 'fehlt' : 'warnung'}"` : '');
  }
  // Zusätzlich für Neubauten: freigeschaltet? passendes Vorkommen-Feld?
  function pruefeBau(b, vk) {
    const pr = pruefe(b.kosten, unterschied(b.werte));
    if (b.braucht_vorkommen && vk !== b.braucht_vorkommen) pr.fehlt.unshift(`Geht nur auf einem ${b.braucht_vorkommen}-Feld.`);
    if (b.forschung && !b.forschung.fertig) pr.fehlt.unshift(`Noch gesperrt: Braucht die Forschung ${b.forschung.name}.`);
    if (b.freischaltung && !stand.gebaeude.some((g) => g.name === b.freischaltung.name && g.stufe >= b.freischaltung.stufe)) {
      pr.fehlt.unshift(`Noch gesperrt: Braucht ${b.freischaltung.name} Stufe ${b.freischaltung.stufe}.`);
    }
    if (b.einmalig_gebaut) pr.fehlt.unshift('Dieses Labor gibt es schon. Du kannst es ausbauen.');
    return pr;
  }
  const unterschied = (neu, alt) => ({
    energie: (neu.energie || 0) - ((alt && alt.energie) || 0),
    arbeiter: (neu.arbeiter || 0) - ((alt && alt.arbeiter) || 0)
  });

  function werteListe(w, typ, n) {
    const z = [];
    if (LABORE.includes(typ)) {
      const l = laborWerte(n || 1);
      z.push(`erzeugt ${zahl(l.punkte * 10) / 10} Forschungspunkte/Std.`, `+${zahl(l.vorrat)} Punktevorrat`);
      if (l.schneller) z.push(`forscht ${l.schneller} % schneller`);
    }
    Object.entries(w.erzeugt || {}).forEach(([r, m]) => z.push(`erzeugt ${zahl(m)} ${r}/Std.`));
    Object.entries(w.verbraucht || {}).forEach(([r, m]) => z.push(`verbraucht ${zahl(m)} ${r}/Std.`));
    if (w.energie > 0) z.push(`liefert ${zahl(w.energie)} Energie`);
    if (w.energie < 0) z.push(`braucht ${zahl(-w.energie)} Energie`);
    if (w.arbeiter) z.push(`braucht ${w.arbeiter} Arbeitskräfte`);
    if (w.bewohner) z.push(`Platz für ${w.bewohner} Bewohner`);
    if (w.lagerplatz) z.push(`${zahl(w.lagerplatz)} Lagerplatz je Rohstoff (außer Gas und Öl)`);
    if (w.gasplatz) z.push(`${zahl(w.gasplatz)} Tankplatz je für Gas und Öl`);
    if (w.umwelt) z.push(`belastet die Umwelt mit ${zahl(w.umwelt * 10) / 10}`);
    if (w.bewohner && stand.verbrauch_pro_bewohner) {
      z.push('Bewohner brauchen ' + Object.entries(stand.verbrauch_pro_bewohner).map(([r, m]) => `${zahl(m * w.bewohner)} ${r}`).join(' und ') + ' pro Std.');
    }
    return '<ul class="werte">' + z.map((t) => `<li>${esc(t)}</li>`).join('') + '</ul>';
  }
  const laufende = () => stand.auftraege.filter((a) => a.bau_ende);
  const restSek = (a) => (a.bau_ende - spielzeitJetzt()) / stand.zeitfaktor;
  const listeVoll = () => stand.auftraege.length >= stand.bauliste_plaetze.gleichzeitig + stand.bauliste_plaetze.warteplaetze;
  const vorkommenAuf = (q, r) => (stand.vorkommen.find((v) => v.q === q && v.r === r) || {}).rohstoff;

  // ---------- Rohstoffgehalt der Kacheln ----------
  const GEHALT_FARBE = { kaum: '#8a3434', wenig: '#8a6d2a', normal: '#3d6b45', reich: '#1f9a72' };
  const GEHALT_KURZ = { Ferrit: 'Fe', Quarzit: 'Qu', Gestein: 'Ge', Kohle: 'Ko', Wasser: 'Wa' };
  let gehaltFuer = null, gehaltIndex = {};
  function gehaltEintrag(q, r) {
    if (gehaltFuer !== stand) {
      gehaltFuer = stand; gehaltIndex = {};
      (stand.gehalt || []).forEach((k) => (gehaltIndex[k.q + ',' + k.r] = k));
    }
    return gehaltIndex[q + ',' + r] || null;
  }
  const gehaltAuf = (q, r) => { const k = gehaltEintrag(q, r); return k ? k.g : null; };
  // Ganz bekannt? (erste Ringe oder erkundet). Ältere Stände ohne "voll" gelten als bekannt.
  const kachelBekannt = (q, r) => { const k = gehaltEintrag(q, r); return !k || k.voll !== false; };
  const gehaltName = (f) => ((stand.gehalt_stufen || []).find((st) => Math.abs(st.faktor - f) < 1e-9) || { name: '?' }).name;
  const prozent = (f) => Math.round(f * 100) + ' %';
  // Welchen Grundrohstoff fördert dieses Gebäude aus seiner Kachel? (Gas, Öl, SE nicht: die brauchen ihr eigenes Feld)
  const foerdert = (werte, braucht) => (braucht ? null : (stand.gehalt_rohstoffe || []).find((r) => werte && werte.erzeugt && werte.erzeugt[r]) || null);
  // Werte mit dem Gehalt der Kachel verrechnet
  function mitGehalt(werte, braucht, q, r) {
    const roh = foerdert(werte, braucht), g = gehaltAuf(q, r);
    if (!roh || !g || g[roh] === undefined) return werte;
    return Object.assign({}, werte, { erzeugt: Object.assign({}, werte.erzeugt, { [roh]: werte.erzeugt[roh] * g[roh] }) });
  }
  function gehaltMarke(f) {
    if (f === undefined || f === null) return '<span class="gehalt-k" style="background:#4a5070">unbekannt</span>';
    const n = gehaltName(f);
    return `<span class="gehalt-k" style="background:${GEHALT_FARBE[n] || '#555'}">${esc(n)} ${prozent(f)}</span>`;
  }
  function gehaltText(q, r) {
    const g = gehaltAuf(q, r);
    if (!g) return '';
    const bekannt = kachelBekannt(q, r);
    return `<p class="leise">${bekannt ? 'Rohstoffgehalt dieser Kachel:' : 'Unerkundete Kachel. Rohstoffgehalt und Sonderfelder sind noch unbekannt.'}</p>` +
      '<ul class="gehalt-liste">' +
      (stand.gehalt_rohstoffe || []).map((roh) => `<li><span>${esc(roh)}</span>${gehaltMarke(g[roh])}</li>`).join('') + '</ul>' +
      (bekannt ? '' : erkundenText(q, r));
  }
  function gehaltLeiste() {
    const auto = umzugRohstoff();
    const an = auto || gehaltAnsicht;
    return '<div class="gehalt-leiste"><span class="leise">Gehalt auf der Karte (in %):</span><div class="umschalter">' +
      `<button data-gehalt="" class="${an ? '' : 'an'}">aus</button>` +
      (stand.gehalt_rohstoffe || []).map((roh) =>
        `<button data-gehalt="${esc(roh)}" class="${an === roh ? 'an' : ''}" data-hinweis="${esc(roh)}: Gehalt jeder freien Kachel anzeigen">${esc(GEHALT_KURZ[roh] || roh)}</button>`).join('') +
      '</div></div>';
  }
  // Beim Umziehen einer Mine automatisch den passenden Gehalt zeigen
  function umzugRohstoff() {
    if (!umzug) return null;
    const g = stand.gebaeude.find((x) => x.id === umzug.id);
    return g ? foerdert(g.werte, g.braucht_vorkommen) : null;
  }
  function beschriftung() {
    const roh = umzugRohstoff() || gehaltAnsicht;
    const b = {};
    const inErkundung = new Set(((stand.erkundung || {}).auftraege || []).map((e) => e.q + ',' + e.r));
    (stand.gehalt || []).forEach((k) => {
      const schl = k.q + ',' + k.r;
      const f = roh ? k.g[roh] : undefined;
      if (roh && f !== undefined) b[schl] = { text: String(Math.round(f * 100)), farbe: GEHALT_FARBE[gehaltName(f)] || '#555' };
      else if (k.voll === false) b[schl] = { text: inErkundung.has(schl) ? '…' : '?', farbe: '#4a5070' };
    });
    return b;
  }
  // Erkunden einer Kachel (eigene Liste, braucht die Forschung Erkundung)
  function erkundenText(q, r) {
    const e = stand.erkundung;
    if (!e) return '';
    const auftrag = e.auftraege.find((a) => a.q === q && a.r === r);
    if (auftrag) {
      return '<h3>Erkundung</h3>' + (auftrag.ende != null
        ? `<p class="leise" data-erest="${auftrag.id}">wird erkundet · noch ${dauer((auftrag.ende - spielzeitJetzt()) / stand.zeitfaktor)}</p>`
        : '<p class="leise">wartet in der Erkundungsliste</p>') +
        `<button class="zweit" data-eabbrechen="${auftrag.id}" data-hinweis="Abbrechen: Kosten kommen zurück.">Erkundung abbrechen</button>`;
    }
    const fehlt = [];
    if (!e.stufe) fehlt.push('Erst die Forschung Erkundung (Kolonielabor) erforschen.');
    if (punkteJetzt() < e.punkte) fehlt.push(`Es fehlen ${zahl(Math.ceil(e.punkte - punkteJetzt()))} Forschungspunkte.`);
    Object.entries(e.kosten).forEach(([rr, m]) => { const v = vorratJetzt(rr); if (v < m) fehlt.push(`Es fehlen ${zahl(Math.ceil(m - v))} ${rr}.`); });
    const wartend = e.auftraege.filter((a) => a.ende == null).length, laufend = e.auftraege.length - wartend;
    if (e.stufe && laufend >= e.gleichzeitig && wartend >= e.warteplaetze) fehlt.push('Die Erkundungsliste ist voll.');
    const ring = (Math.abs(q) + Math.abs(r) + Math.abs(q + r)) / 2;
    const d = (300 + 120 * Math.max(0, ring - e.bekannt_bis - 1)) * Math.pow(0.9, Math.max(e.stufe, 1) - 1);
    return `<h3>Erkunden</h3><p class="leise">${zahl(e.punkte)} Forschungspunkte, ${esc(kostenText(e.kosten))} · ${dauer(d / stand.zeitfaktor)}</p>` +
      `<button data-erkunden="1"${knopfAttr({ fehlt, warnung: [] })}>Kachel erkunden</button>`;
  }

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

  function vorkommenText(vk) {
    if (!vk || (stand.gehalt_rohstoffe || []).includes(vk)) return '';
    return `<p class="vk-hinweis"><span class="punkt" style="background:${ROH_FARBE[vk]}"></span>${esc(vk)}-Feld: Nur hier kann ${esc(vk)} gefördert werden.</p>`;
  }

  // Bauaufträge: eigene Box über der Karte, immer sichtbar
  function zeichneAuftraege() {
    const pl = stand.bauliste_plaetze;
    const lauf = laufende().length, wart = stand.auftraege.length - lauf;
    let html = `<div class="kopfzeile"><b>Bauaufträge</b><span class="leise">${lauf}/${pl.gleichzeitig} laufen · ${wart}/${pl.warteplaetze} warten</span></div>`;
    if (!stand.auftraege.length) html += '<p class="leise">Keine Bauaufträge.</p>';
    else html += '<ol>' + stand.auftraege.map((a) =>
      `<li class="${a.bau_ende ? 'laeuft' : 'wartet'}"><div class="zeile1"><span><b>${esc(a.name)}</b> → ${a.ziel_stufe}</span>` +
      (a.abbrechbar ? `<button class="zweit mini" data-abbrechen="${a.id}" data-hinweis="Abbrechen: Die Kosten kommen zurück.">✕</button>` : '') + '</div>' +
      (a.bau_ende
        ? `<div class="balken"><i data-balken="${a.id}" style="width:${fortschritt(a)}%"></i></div><small class="leise" data-rest="${a.id}">noch ${dauer(restSek(a))}</small>`
        : `<small class="leise">wartet · dauert ${dauer(a.bauzeit / stand.zeitfaktor)}</small>`) +
      '</li>').join('') + '</ol>';
    const ek = (stand.erkundung || {}).auftraege || [];
    if (ek.length) {
      html += `<div class="kopfzeile"><b>Erkundungen</b><span class="leise">${ek.filter((a) => a.ende != null).length}/${stand.erkundung.gleichzeitig} laufen</span></div><ol>` +
        ek.map((a) => `<li class="${a.ende != null ? 'laeuft' : 'wartet'}"><div class="zeile1"><span>Kachel ${a.q}/${a.r}</span>` +
          `<button class="zweit mini" data-eabbrechen="${a.id}" data-hinweis="Abbrechen: Kosten kommen zurück.">✕</button></div>` +
          (a.ende != null ? `<small class="leise" data-erest="${a.id}">noch ${dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)}</small>` : '<small class="leise">wartet</small>') +
          '</li>').join('') + '</ol>';
    }
    $('auftraege').innerHTML = html;
  }
  const fortschritt = (a) => Math.min(100, Math.max(0, (spielzeitJetzt() - a.bau_start) / (a.bau_ende - a.bau_start) * 100)).toFixed(1);

  function zeichnePanel() {
    const p = $('panel');
    let html = '';
    if (!gewaehlt) {
      html = '<h2>Siedlung</h2><p class="leise">Tippe auf eine Kachel, um dort zu bauen oder ein Gebäude anzusehen. Farbige Punkte sind reiche Vorkommen. Jede Kachel hat einen eigenen Rohstoffgehalt: Minen fördern dort mehr oder weniger.</p>';
    } else {
      const g = stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
      const vk = vorkommenAuf(gewaehlt.q, gewaehlt.r);
      if (!g) {
        html = '<h2>Freie Kachel</h2>' + vorkommenText(vk) + gehaltText(gewaehlt.q, gewaehlt.r) +
          (listeVoll() ? '<p class="leise">Die Bauliste ist voll.</p>' : '<p class="leise">Was soll hier entstehen?</p>') +
          baulisteReiter() +
          '<div class="bauliste">' + baulisteAuswahl().map((b) => {
            const roh = foerdert(b.werte, b.braucht_vorkommen), g = gehaltAuf(gewaehlt.q, gewaehlt.r);
            return `<button class="bau-eintrag" data-bauen="${esc(b.typ)}"${knopfAttr(pruefeBau(b, vk))}>` +
              `<strong>${esc(b.name)}${roh && g ? ' ' + gehaltMarke(g[roh]) : ''}</strong>` +
              `<small>${esc(kostenText(b.kosten))} · ${dauer(b.bauzeit / stand.zeitfaktor)}</small>` +
              `<small>${esc(kurzWirkung(mitGehalt(b.werte, b.braucht_vorkommen, gewaehlt.q, gewaehlt.r), b.typ))}</small></button>`;
          }).join('') + '</div>';
      } else {
        html = `<h2>${esc(g.name)}</h2>` + vorkommenText(vk);
        const roh = foerdert(g.werte || (g.naechste && g.naechste.werte), g.braucht_vorkommen), gk = gehaltAuf(g.q, g.r);
        if (g.stufe > 0) {
          const leistung = stand.bilanz.leistung[g.id];
          const zeigtLeistung = leistung !== undefined && (g.werte.arbeiter || g.werte.energie < 0);
          html += `<p class="leise">Stufe ${g.stufe}` + (zeigtLeistung ? ` · läuft mit ${Math.round(leistung * 100)} %` : '') + '</p>';
          html += werteListe(mitGehalt(g.werte, g.braucht_vorkommen, g.q, g.r), g.typ, g.stufe);
          if (LABORE.includes(g.typ)) html += '<button class="zweit" data-forschung-auf="1">Forschung öffnen</button>';
          if (g.typ === 'wohngebaeude' && stand.gebaeude.some((n) => n.typ === 'kohlekraftwerk' && n.stufe >= 1 && hexAbstand(n, g) === 1)) {
            html += '<p class="minus">Steht neben einem Kohlekraftwerk: 20 % weniger Bewohner.</p>';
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
        if (g.abriss) {
          html += `<h3>Abreißen</h3><p class="leise">Du bekommst ${esc(kostenText(g.abriss))} zurück.</p>` +
            `<button class="zweit" data-abreissen="${g.id}"${knopfAttr({ fehlt: stand.auftraege.some((a) => a.gebaeude_id === g.id) ? ['Erst die Bauaufträge für dieses Gebäude abbrechen.'] : [], warnung: [] })}>Abreißen</button>`;
        }
      }
    }
    p.innerHTML = gehaltLeiste() + html;
  }
  function kurzWirkung(w, typ) {
    const e = Object.entries(w.erzeugt || {}).map(([r, m]) => `+${zahl(m)} ${r}/Std.`);
    if (LABORE.includes(typ)) e.push('+10 Forschungspunkte/Std.');
    if (w.energie > 0) e.push(`+${zahl(w.energie)} Energie`);
    if (w.bewohner) e.push(`${w.bewohner} Bewohner`);
    if (w.lagerplatz) e.push(`+${zahl(w.lagerplatz)} Lager`);
    if (w.gasplatz) e.push(`+${zahl(w.gasplatz)} Gas-Platz`);
    Object.entries(w.verbraucht || {}).forEach(([r, m]) => e.push(`braucht ${zahl(m)} ${r}/Std.`));
    if (w.energie < 0) e.push(`−${zahl(-w.energie)} Energie`);
    if (w.arbeiter) e.push(`${w.arbeiter} Arbeiter`);
    if (w.umwelt) e.push(`Umwelt +${zahl(w.umwelt * 10) / 10}`);
    return e.join(' · ');
  }

  function aktion(e) {
    const b = e.target.closest('button');
    if (!b || b.disabled) return;
    if (b.dataset.gesperrt) { zeigeHinweis(b, e.clientX, e.clientY, true); return; }
    if (b.dataset.bauen) rufe('spiel_bauen', { p_typ: b.dataset.bauen, p_q: gewaehlt.q, p_r: gewaehlt.r });
    if (b.dataset.ausbauen) rufe('spiel_ausbauen', { p_gebaeude: +b.dataset.ausbauen });
    if (b.dataset.abbrechen) rufe('spiel_abbrechen', { p_auftrag: +b.dataset.abbrechen });
    if (b.dataset.umzug) { umzug = { id: +b.dataset.umzug }; zeichneKarte(); zeichnePanel(); }
    if (b.dataset.umzugAb) { umzug = null; zeichneKarte(); zeichnePanel(); }
    if (b.dataset.erkunden) rufe('spiel_erkunden', { p_q: gewaehlt.q, p_r: gewaehlt.r });
    if (b.dataset.eabbrechen) rufe('spiel_erkundung_abbrechen', { p_auftrag: +b.dataset.eabbrechen });
    if (b.dataset.forschen) rufe('spiel_forschen', { p_forschung: b.dataset.forschen });
    if (b.dataset.fabbrechen) rufe('spiel_forschung_abbrechen', { p_auftrag: +b.dataset.fabbrechen });
    if (b.dataset.forschungAuf) { $('forschung').hidden = false; zeichneForschung(); }
    if (b.dataset.forschungZu) $('forschung').hidden = true;
    if (b.dataset.kat !== undefined) { reiter = [+b.dataset.kat, 0]; zeichnePanel(); }
    if (b.dataset.unterkat !== undefined) { reiter[1] = +b.dataset.unterkat; zeichnePanel(); }
    if (b.dataset.gehalt !== undefined) { gehaltAnsicht = b.dataset.gehalt || null; zeichneKarte(); zeichnePanel(); }
    if (b.dataset.prio) {
      const g = stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
      if (g) rufe('spiel_prioritaet', { p_gebaeude: g.id, p_prioritaet: +b.dataset.prio });
    }
    if (b.dataset.abreissen) {
      if (b.dataset.sicher) { rufe('spiel_abreissen', { p_gebaeude: +b.dataset.abreissen }); }
      else { b.dataset.sicher = '1'; b.textContent = 'Wirklich abreißen? Nochmal tippen'; }
    }
  }
  $('panel').addEventListener('click', aktion);
  $('forschung').addEventListener('click', (e) => { if (e.target.id === 'forschung') $('forschung').hidden = true; else aktion(e); });
  $('btn-forschung').addEventListener('click', () => { $('forschung').hidden = !$('forschung').hidden; if (stand) zeichneForschung(); });
  $('auftraege').addEventListener('click', aktion);

  // ---------- Forschung ----------
  const fo = () => stand.forschung;
  function punkteJetzt() {
    const f = fo(), rate = stand.bilanz.forschung_rate || 0;
    if (f.punkte >= f.vorrat_max) return f.punkte;
    return Math.min(f.vorrat_max, f.punkte + rate / 3600 * (spielzeitJetzt() - stand.spielzeit));
  }
  const fLaufende = () => fo().auftraege.filter((a) => a.ende != null);
  const fFortschritt = (a) => Math.min(100, Math.max(0, (spielzeitJetzt() - a.start) / (a.ende - a.start) * 100)).toFixed(1);
  function pruefeForschung(x) {
    const fehlt = [];
    if (x.sperre) fehlt.push(x.sperre);
    if (!x.naechste) return { fehlt, warnung: [] };
    const da = punkteJetzt();
    if (da < x.naechste.punkte) fehlt.push(`Es fehlen ${zahl(Math.ceil(x.naechste.punkte - da))} Forschungspunkte.`);
    Object.entries(x.naechste.kosten).forEach(([r, m]) => { const v = vorratJetzt(r); if (v < m) fehlt.push(`Es fehlen ${zahl(Math.ceil(m - v))} ${r}.`); });
    const wartend = fo().auftraege.filter((a) => a.ende == null).length;
    const laborFrei = !fo().auftraege.some((a) => a.labor === x.labor && a.ende != null);
    if (!x.sperre && !laborFrei && wartend >= fo().warteplaetze) fehlt.push(`Die Warteliste ist voll (${fo().warteplaetze} Plätze).`);
    return { fehlt, warnung: [] };
  }
  function zeichneForschung() {
    const el = $('forschung');
    if (el.hidden || !stand || !fo()) return;
    const f = fo(), rate = stand.bilanz.forschung_rate || 0;
    const wartend = f.auftraege.filter((a) => a.ende == null).length;
    let html = '<div class="fenster"><div class="kopfzeile"><h2>Forschung</h2><button class="zweit klein" data-forschung-zu="1">Schließen</button></div>' +
      `<p class="leise">Forschungspunkte: <b data-fpunkte>${zahl(punkteJetzt())}</b> / ${zahl(f.vorrat_max)} · +${zahl(rate * 10) / 10} pro Std. · Warteliste ${wartend}/${f.warteplaetze}</p>`;
    if (f.auftraege.length) {
      html += '<ol class="f-auftraege">' + f.auftraege.map((a) =>
        `<li><div class="zeile1"><span><b>${esc(a.name)}</b>${a.ziel_stufe > 1 ? ' Stufe ' + a.ziel_stufe : ''}</span>` +
        (a.abbrechbar ? `<button class="zweit mini" data-fabbrechen="${a.id}" data-hinweis="Abbrechen: Punkte und Rohstoffe kommen zurück.">✕</button>` : '') + '</div>' +
        (a.ende != null
          ? `<div class="balken"><i data-fbalken="${a.id}" style="width:${fFortschritt(a)}%"></i></div><small class="leise" data-frest="${a.id}">noch ${dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)}</small>`
          : `<small class="leise">wartet · dauert ${dauer(a.dauer / stand.zeitfaktor)}</small>`) + '</li>').join('') + '</ol>';
    }
    html += '<div class="f-labore">' + f.labore.map((l) => {
      const liste = f.liste.filter((x) => x.labor === l.typ);
      const arche = (stand.gebaeude.find((g) => g.typ === 'arche') || { stufe: 0 }).stufe;
      const ab = l.freischaltung && arche < l.freischaltung.stufe ? ` (ab Arche Stufe ${l.freischaltung.stufe})` : '';
      const kopf = l.stufe ? `Stufe ${l.stufe}` : 'noch nicht gebaut' + ab;
      return `<section class="f-labor"><h3>${esc(l.name)} <small class="leise">${esc(kopf)}</small></h3>` + liste.map((x) => {
        const stufen = x.hoechststufe > 1;
        const stand_ = stufen ? `Stufe ${x.stufe}/${x.hoechststufe}` : (x.stufe ? '✓ erforscht' : '');
        let k = `<div class="f-karte ${x.stufe >= x.hoechststufe ? 'fertig' : ''}"><div class="zeile1"><b>${esc(x.name)}</b><small class="leise">${esc(stand_)}</small></div>` +
          `<small>${esc(x.beschreibung)}${x.wirkung_aktiv ? '' : ' <i class="leise">(Wirkung kommt später)</i>'}</small>`;
        const imAuftrag = f.auftraege.filter((a) => a.forschung === x.id);
        if (imAuftrag.length) k += `<small class="plus">${imAuftrag.some((a) => a.ende != null) ? 'wird gerade erforscht' : 'wartet in der Warteliste'}</small>`;
        if (x.voraussetzungen.length) k += '<small class="leise">Braucht: ' + x.voraussetzungen.map((v) => `<span class="${v.fertig ? 'plus' : 'minus'}">${esc(v.name)}</span>`).join(', ') + '</small>';
        if (x.naechste) {
          const n = x.naechste;
          k += `<small class="leise">${stufen ? 'Stufe ' + n.stufe + ': ' : ''}${zahl(n.punkte)} Punkte, ${esc(kostenText(n.kosten))} · ${dauer(n.dauer / stand.zeitfaktor)}</small>` +
            `<button class="mini-knopf" data-forschen="${esc(x.id)}"${knopfAttr(pruefeForschung(x))}>${f.auftraege.some((a) => a.forschung === x.id) ? 'Nächste Stufe einreihen' : 'Erforschen'}</button>`;
        }
        return k + '</div>';
      }).join('') + '</section>';
    }).join('') + '</div></div>';
    el.innerHTML = html;
  }

  // ---------- Hinweis am Mauszeiger ----------
  let hinweisZiel = null;
  function zeigeHinweis(el, x, y, kurz) {
    const h = $('hinweis');
    if (!el || !el.dataset.hinweis) { h.hidden = true; hinweisZiel = null; return; }
    hinweisZiel = el;
    h.textContent = el.dataset.hinweis;
    h.className = 'hinweis ' + (el.dataset.hinweisArt || '');
    h.hidden = false;
    const r = h.getBoundingClientRect();
    const links = Math.min(x + 16, window.innerWidth - r.width - 8);
    const oben = y + 18 + r.height > window.innerHeight ? y - r.height - 12 : y + 18;
    h.style.left = Math.max(8, links) + 'px'; h.style.top = Math.max(8, oben) + 'px';
    clearTimeout(zeigeHinweis.t);
    if (kurz) zeigeHinweis.t = setTimeout(() => { h.hidden = true; hinweisZiel = null; }, 3500);
  }
  document.addEventListener('pointermove', (e) => {
    if (e.pointerType === 'touch') return;
    const el = e.target.closest && e.target.closest('[data-hinweis]');
    if (el || hinweisZiel) zeigeHinweis(el, e.clientX, e.clientY, false);
  });

  const hexAbstand = (a, b) => (Math.abs(a.q - b.q) + Math.abs(a.r - b.r) + Math.abs(a.q + a.r - b.q - b.r)) / 2;
  const UMWELT_TEXT = {
    sauber: '+10 % Leistung für alle Gebäude', belastet: 'keine Auswirkung',
    verschmutzt: 'Bewohner arbeiten 10 % schlechter, Treibhaus und Wasserpumpe −20 %',
    kritisch: 'Bewohner arbeiten 25 % schlechter, Treibhaus und Wasserpumpe −50 %'
  };
  function umweltChip() {
    const u = stand.bilanz.umwelt;
    if (!u) return '';
    const name = u.stufe.name;
    const hinweis = `Umweltbelastung: Ausstoß ${zahl(u.ausstoss)} minus Natur ${zahl(u.natur)} = ${zahl(u.wert)}. ` +
      `Stufen: sauber unter 10, belastet ab 10, verschmutzt ab 30, kritisch ab 60. Jetzt: ${UMWELT_TEXT[name] || ''}.` +
      (u.nachbarn ? ` ${u.nachbarn} Wohngebäude stehen neben einem Kohlekraftwerk (−20 % Bewohner).` : '');
    const klasse = name === 'sauber' ? 'plus' : name === 'belastet' ? '' : 'minus';
    return `<div class="roh ${klasse === 'minus' ? 'mangel' : ''}" data-hinweis="${esc(hinweis)}">Umwelt<b>${zahl(u.wert)}</b><span class="rate ${klasse}">${esc(name)}${name === 'sauber' ? ' +10 %' : ''}</span></div>`;
  }

  // ---------- Kopfzeile und Status ----------
  function zeichneRohstoffe() {
    const cap = stand.bilanz.lagerplatz, b = stand.bilanz;
    const versorgt = b.versorgung === undefined ? 1 : b.versorgung;
    const energieFrei = b.energie_erzeugt - b.energie_bedarf, bewFrei = b.bewohner * versorgt - b.arbeiter_bedarf;
    const extra =
      `<div class="roh trenner ${energieFrei < -0.5 ? 'mangel' : ''}" data-hinweis="Energie: ${zahl(b.energie_erzeugt)} erzeugt, ${zahl(b.energie_bedarf)} gebraucht.${b.energie_anteil < 1 ? ' Verbraucher laufen nur mit ' + Math.round(b.energie_anteil * 100) + ' %.' : ''}">` +
        `Energie<b>${zahl(b.energie_erzeugt)} / ${zahl(b.energie_bedarf)}</b><span class="rate ${energieFrei < -0.5 ? 'minus' : 'plus'}">${energieFrei < -0.5 ? 'nur ' + Math.round(b.energie_anteil * 100) + ' %' : zahl(energieFrei) + ' frei'}</span></div>` +
      `<div class="roh ${bewFrei < 0 || versorgt < 1 ? 'mangel' : ''}" data-hinweis="Bewohner: ${zahl(b.bewohner)}, Arbeitsplätze: ${zahl(b.arbeiter_bedarf)}.${b.arbeiter_anteil < 1 ? ' Gebäude sind nur zu ' + Math.round(b.arbeiter_anteil * 100) + ' % besetzt.' : ''}${versorgt < 1 ? ' Es fehlt Nahrung oder Wasser: nur ' + Math.round(versorgt * 100) + ' % der Bewohner können arbeiten.' : ''}">` +
        `Bewohner<b>${zahl(b.bewohner)}</b><span class="rate ${bewFrei < 0 || versorgt < 1 ? 'minus' : 'plus'}">${versorgt < 1 ? 'hungern/dursten' : bewFrei < 0 ? zahl(-bewFrei) + ' Arbeiter fehlen' : zahl(bewFrei) + ' frei'}</span></div>` +
      umweltChip() +
      `<div class="roh" data-hinweis="Forschungspunkte aus den Laboren. Vorrat höchstens ${zahl(stand.forschung.vorrat_max)}.">Forschung<b>${zahl(punkteJetzt())}</b><span class="rate">${stand.bilanz.forschung_rate ? '+' + zahl(stand.bilanz.forschung_rate * 10) / 10 + '/Std.' : 'kein Labor'}</span></div>` +
      `<div class="roh" data-hinweis="Lagerplatz gilt für jeden Rohstoff einzeln. Gas und Öl lagern nur im Gastank (je ${zahl(b.gasplatz || 0)} Platz).">Lager<b>${zahl(cap)}</b><span class="rate">je Rohstoff</span></div>`;
    $('rohstoffe').innerHTML = ROHSTOFFE.map((r) => {
      const v = vorratJetzt(r), rate = stand.bilanz.raten[r] || 0;
      const platz = platzFuer(r);
      const voll = rate > 0 && v >= platz - 0.5;
      const rt = voll ? (imTank(r) ? (platz ? 'Tank voll' : 'kein Tank') : 'Lager voll') : (rate >= 0 ? '+' : '−') + zahl(Math.abs(rate)) + '/Std.';
      return `<div class="roh ${voll ? 'voll' : ''}">${r}<b>${zahl(v)}</b><span class="rate ${rate > 0 ? 'plus' : rate < 0 ? 'minus' : ''}">${rt}</span></div>`;
    }).join('') + extra;
  }
  function zeichneStatus() {
    document.querySelectorAll('#zeitfaktor button').forEach((btn) => btn.classList.toggle('an', +btn.dataset.f === stand.zeitfaktor));
  }
  function zeichneAlles() { zeichneRohstoffe(); zeichneKarte(); zeichnePanel(); zeichneAuftraege(); zeichneStatus(); zeichneForschung(); }

  $('zeitfaktor').addEventListener('click', (e) => {
    const f = e.target.dataset.f;
    if (f && stand && +f !== stand.zeitfaktor) rufe('spiel_zeitfaktor', { p_faktor: +f });
  });

  // Jede Sekunde: Zahlen hochzählen. Wenn ein Bau fertig ist oder 20 Sekunden vorbei sind: neu laden.
  setInterval(() => {
    if (!stand || $('spiel').hidden) return;
    const eLaufend = ((stand.erkundung || {}).auftraege || []).filter((a) => a.ende != null);
    if (laufende().some((a) => a.bau_ende <= spielzeitJetzt()) || fLaufende().some((a) => a.ende <= spielzeitJetzt()) ||
        eLaufend.some((a) => a.ende <= spielzeitJetzt()) ||
        Date.now() - geladenUm > 20000) { laden(); return; }
    fLaufende().forEach((a) => {
      const el = document.querySelector(`[data-frest="${a.id}"]`);
      if (el) el.textContent = 'noch ' + dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor);
      const bl = document.querySelector(`[data-fbalken="${a.id}"]`);
      if (bl) bl.style.width = fFortschritt(a) + '%';
    });
    eLaufend.forEach((a) => document.querySelectorAll(`[data-erest="${a.id}"]`).forEach((el) => {
      el.textContent = el.textContent.replace(/noch .*/, 'noch ' + dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor));
    }));
    const fp = document.querySelector('[data-fpunkte]');
    if (fp) fp.textContent = zahl(punkteJetzt());
    zeichneRohstoffe(); zeichneStatus();
    laufende().forEach((a) => {
      const el = document.querySelector(`[data-rest="${a.id}"]`);
      if (el) el.textContent = 'noch ' + dauer(restSek(a));
      const bl = document.querySelector(`[data-balken="${a.id}"]`);
      if (bl) bl.style.width = fortschritt(a) + '%';
    });
  }, 1000);

  // ---------- Anmeldung ----------
  async function zeigeSpiel(session) {
    $('login').hidden = !!session;
    $('spiel').hidden = !session;
    if (session) { $('menue-user').textContent = session.user.email || ''; await laden(); }
  }
  $('login-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    $('login-meldung').textContent = '';
    const { error } = await db.auth.signInWithPassword({ email: $('email').value, password: $('passwort').value });
    if (error) $('login-meldung').textContent = 'Einloggen fehlgeschlagen: ' + error.message;
  });
  $('btn-registrieren').addEventListener('click', async () => {
    $('login-meldung').textContent = '';
    const { data, error } = await db.auth.signUp({ email: $('email').value, password: $('passwort').value });
    if (error) $('login-meldung').textContent = 'Konto anlegen fehlgeschlagen: ' + error.message;
    else if (!data.session) $('login-meldung').textContent = 'Fast geschafft: Bitte bestätige den Link in der E-Mail, die gerade kam. Danach hier einloggen.';
  });
  $('btn-menue').addEventListener('click', () => ($('menue').hidden = !$('menue').hidden));
  $('btn-logout').addEventListener('click', () => db.auth.signOut());
  $('btn-neustart').addEventListener('click', () => {
    const b = $('btn-neustart');
    if (b.dataset.sicher) { delete b.dataset.sicher; b.textContent = 'Spiel neu starten'; gewaehlt = null; rufe('spiel_neustart'); }
    else { b.dataset.sicher = '1'; b.textContent = 'Wirklich? Nochmal tippen'; }
  });

  db.auth.onAuthStateChange((_ereignis, session) => { setTimeout(() => zeigeSpiel(session), 0); });
})();
