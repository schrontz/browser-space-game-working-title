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
    expeditionszentrum: ['Exped.', '#c9a86a'], umspannwerk: ['Umspann.', '#f5c542'],
    stahlwerk: ['Stahl', '#7d8ea3'], betonmischwerk: ['Beton', '#a39e93'], glashuette: ['Glas', '#8fd3e8'],
    gasfoerderung: ['Gas', '#9bc47a'], gaskraftwerk: ['Gaskraftw.', '#e0a24a'], gastank: ['Tank', '#6f9c5a'],
    oelbohrturm: ['Öl', '#3d3a35'], seltene_erden_mine: ['S. Erden', '#c98fd6'], kunststoffwerk: ['Plastik', '#e8e3d0'],
    siliziumschmelze: ['Silizium', '#6c7fa8'], solaranlage: ['Solar', '#2f5fa8'], geothermie: ['Geoth.', '#d0583a']
  };

  // Farbe der Vorkommen-Markierung
  const ROH_FARBE = { Ferrit: '#c0714f', Quarzit: '#b9a3e3', Gestein: '#9aa0ad', Kohle: '#2b2b33', Wasser: '#3b82c4', Gas: '#9bc47a', 'Öl': '#3d3a35', 'Seltene Erden': '#c98fd6' };
  const PRIO = { 1: 'hoch', 2: 'normal', 3: 'niedrig' };
  // Ansicht: Siedlung (Kachelkarte) oder Kontinent (große Felder mit Nebel)
  let ansicht = 'siedlung', kontinent = null, kFeld = null;
  // Bauliste nach Kategorien (nur Anzeige). Unbekannte Gebäude landen unter Infrastruktur.
  const KATEGORIEN = [
    { name: 'Rohstoffe', unter: [
      { name: 'Grundrohstoffe', typen: ['ferritmine', 'quarzitbohrer', 'steinbruch', 'kohlemine', 'wasserpumpe', 'gasfoerderung', 'oelbohrturm', 'seltene_erden_mine'] },
      { name: 'Verarbeitet', typen: ['stahlwerk', 'betonmischwerk', 'glashuette', 'kunststoffwerk', 'siliziumschmelze'] },
      { name: 'Energie', typen: ['windrad', 'kohlekraftwerk', 'gaskraftwerk', 'solaranlage', 'geothermie'] }
    ] },
    { name: 'Infrastruktur', unter: [
      { name: 'Wohnen und Versorgung', typen: ['wohngebaeude', 'treibhaus'] },
      { name: 'Lager', typen: ['lager', 'gastank'] },
      { name: 'Strom', typen: ['umspannwerk'] },
      { name: 'Erkundung', typen: ['expeditionszentrum'] }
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
  // Für Raten und Werte: höchstens eine Nachkommastelle, gerundet (z. B. 12,3)
  const zahl1 = (x) => (Math.round(x * 10) / 10).toLocaleString('de-DE', { maximumFractionDigits: 1 });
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

  // ---------- Stromtrassen und Wege ----------
  // Gerechnet wird in der Datenbank (_netz). Hier nur dieselbe Rechnung für Vorschau und Warnungen.
  let netzModus = null;   // { art: 'trasse' | 'weg', stufe, start: {q, r}, pfad: [{q, r}] }
  const NACHBARN = [[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1]];
  const nz = () => stand.netz || { aktiv: false, felder: [], strom: [], trassen_verbunden: [], wege_verbunden: [], bonus: {}, trasse: [], weg: [] };
  const NETZ_ART = { trasse: 'Stromtrasse', weg: 'Weg' };
  function netzFelder() {
    const m = {};
    nz().felder.forEach((f) => (m[f.q + ',' + f.r] = { ...f }));
    return m;
  }
  const archePos = () => stand.gebaeude.find((g) => g.typ === 'arche') || { q: 0, r: 0 };
  function umkreis(q, r, d) {
    const a = [];
    for (let dq = -d; dq <= d; dq++) for (let dr = -d; dr <= d; dr++) {
      if ((Math.abs(dq) + Math.abs(dr) + Math.abs(dq + dr)) / 2 <= d) a.push((q + dq) + ',' + (r + dr));
    }
    return a;
  }
  // Wo kommt Strom an, welche Trassen hängen an der Arche? Trassen wirken nur bis quelle_reichweite um die Arche
  // oder um ein angeschlossenes Umspannwerk.
  const uwReichweite = (stufe) => nz().quelle_reichweite + nz().umspannwerk_plus_stufe * (stufe - 1);
  function stromBerechnen(felder) {
    const a = archePos(), strom = new Set(umkreis(a.q, a.r, 1)), vt = new Set(), uw = new Set();
    const quellen = [{ q: a.q, r: a.r, w: nz().quelle_reichweite }];
    for (let neu = true; neu;) {
      neu = false;
      stand.gebaeude.filter((g) => g.typ === 'umspannwerk' && g.stufe >= 1).forEach((g) => {
        const k = g.q + ',' + g.r;
        if (strom.has(k) && !uw.has(k)) {
          uw.add(k); neu = true;
          umkreis(g.q, g.r, 1).forEach((x) => strom.add(x));
          quellen.push({ q: g.q, r: g.r, w: uwReichweite(g.stufe) });
        }
      });
      Object.entries(felder).forEach(([k, f]) => {
        if (f.trasse > 0 && strom.has(k) && !vt.has(k) && quellen.some((x) => hexAbstand(f, x) <= x.w)) {
          vt.add(k); neu = true;
          umkreis(f.q, f.r, nz().trasse[f.trasse - 1].reichweite).forEach((x) => strom.add(x));
        }
      });
    }
    return { strom, vt };
  }
  // Welche Wege hängen (über andere Wege) an der Arche oder an einem Lager mit Strom?
  function wegeBerechnen(felder) {
    const a = archePos(), vw = new Set(), strom = new Set(nz().strom);
    const lager = stand.gebaeude.filter((g) => g.typ === 'lager' && g.stufe >= 1 && (!nz().aktiv || strom.has(g.q + ',' + g.r)));
    for (let neu = true; neu;) {
      neu = false;
      Object.entries(felder).forEach(([k, f]) => {
        if (f.weg > 0 && !vw.has(k) && (hexAbstand(f, a) === 1 || lager.some((l) => hexAbstand(f, l) === 1) || umkreis(f.q, f.r, 1).some((x) => vw.has(x)))) { vw.add(k); neu = true; }
      });
    }
    return vw;
  }
  // Kosten einer Kachel von Stufe "von" auf Stufe "bis"
  function netzKosten(art, von, bis) {
    const k = {};
    for (let i = von; i < bis; i++) Object.entries(nz()[art][i].kosten).forEach(([r, m]) => (k[r] = (k[r] || 0) + m));
    return k;
  }
  // Günstigste Strecke: Kacheln, auf denen schon genug liegt, kosten nichts. Wege gehen nicht über Gebäude.
  function streckeFinden(start, ziel) {
    const m = netzModus, felder = netzFelder();
    const besetzt = new Set(stand.gebaeude.map((g) => g.q + ',' + g.r));
    const geht = (k) => m.art === 'trasse' || !besetzt.has(k);
    const preis = (k) => ((felder[k] || {})[m.art] || 0) >= m.stufe ? 0 : 1;
    const sk = start.q + ',' + start.r, zk = ziel.q + ',' + ziel.r;
    if (!geht(sk) || !geht(zk)) return [];
    const dist = { [sk]: preis(sk) }, vor = {}, offen = [[dist[sk], 0, sk]];
    let nr = 0;
    while (offen.length) {
      offen.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
      const [d, , k] = offen.shift();
      if (d > dist[k]) continue;
      if (k === zk) break;
      const [q, r] = k.split(',').map(Number);
      NACHBARN.forEach(([dq, dr]) => {
        const q2 = q + dq, r2 = r + dr, k2 = q2 + ',' + r2;
        if (hexAbstand({ q: 0, r: 0 }, { q: q2, r: r2 }) > stand.ringe || !geht(k2)) return;
        const d2 = d + preis(k2) + 0.001;   // bei gleichen Kosten die kürzere Strecke
        if (dist[k2] === undefined || d2 < dist[k2]) { dist[k2] = d2; vor[k2] = k; offen.push([d2, ++nr, k2]); }
      });
    }
    if (dist[zk] === undefined) return [];
    const pfad = [];
    for (let k = zk; ; k = vor[k]) { const [q, r] = k.split(',').map(Number); pfad.unshift({ q, r }); if (k === sk) break; }
    return pfad;
  }
  function netzKlick(kachel) {
    if (!kachel) return;
    const m = netzModus;
    if (!m.start || m.pfad) { m.start = kachel; m.ziel = null; m.pfad = null; } else { m.ziel = kachel; m.pfad = streckeFinden(m.start, kachel); }
    zeichneKarte(); zeichnePanel();
  }
  // Gebäude, die ohne diese Trasse keinen Strom mehr hätten
  function stromVerlust(q, r) {
    if (!nz().aktiv) return [];
    const felder = netzFelder();
    felder[q + ',' + r] = { ...felder[q + ',' + r], trasse: 0 };
    const vorher = new Set(nz().strom), nachher = stromBerechnen(felder).strom;
    return stand.gebaeude.filter((g) => g.typ !== 'arche' && vorher.has(g.q + ',' + g.r) && !nachher.has(g.q + ',' + g.r)).map((g) => g.name);
  }
  const mengenText = (namen) => [...new Set(namen)].map((n) => { const z = namen.filter((x) => x === n).length; return z > 1 ? `${z}× ${n}` : n; }).join(', ');
  function netzPanel() {
    const n = nz(), m = netzModus;
    let html = '<h2>Stromtrassen und Wege</h2>' +
      '<p class="leise">Gebäude arbeiten nur, wo Strom ankommt (gelbe Kacheln). Die Arche versorgt ihre Nachbarfelder, ' +
      'eine Trasse ihr eigenes Feld und die Nachbarn. Trassen dürfen über Gebäude und Wege laufen.</p>' +
      `<p class="leise">Trassen wirken höchstens ${nz().quelle_reichweite} Felder um die Arche. Wer weiter draußen baut, braucht ein Umspannwerk (in der Bauliste unter Infrastruktur, Strom).</p>` +
      '<p class="leise">Wege brauchen eine freie Kachel. Hängen sie über andere Wege an der Arche oder an einem Lager, arbeiten Produktionsgebäude und Labore direkt daneben besser.</p>';
    if (!n.aktiv) html += `<p class="leise">Trassen braucht man erst ab Arche-Stufe ${n.ab_arche_stufe}. Bis dahin kommt der Strom überall an.</p>`;
    html += '<div class="umschalter netz-art">' + [['trasse', 1], ['trasse', 2], ['weg', 1], ['weg', 2], ['weg', 3]].map(([art, st]) => {
      const x = n[art][st - 1];
      const gesperrt = x.frei ? '' : ` aria-disabled="true" data-gesperrt="1" data-hinweis="${esc('Noch gesperrt: Braucht die Forschung ' + x.forschung_name + '.')}" data-hinweis-art="fehlt"`;
      return `<button data-netz-art="${art}" data-netz-stufe="${st}" class="${m.art === art && m.stufe === st ? 'an' : ''}"${gesperrt}>${esc(x.name)}</button>`;
    }).join('') + '</div>';
    const x = n[m.art][m.stufe - 1];
    html += `<p class="leise">${esc(x.name)}: ${esc(kostenText(netzKosten(m.art, 0, m.stufe)))} je Kachel · ` +
      (m.art === 'trasse' ? `Strom ${x.reichweite === 1 ? '1 Feld' : x.reichweite + ' Felder'} weit` : `+${Math.round(x.bonus * 100)} % für die Nachbarn`) +
      ' · wird sofort gebaut</p>';
    if (!m.start) html += '<p>Tippe auf den Anfang der Strecke.</p>';
    else if (!m.pfad) html += '<p>Tippe auf das Ende der Strecke. Für eine einzelne Kachel tippe sie noch einmal an.</p>';
    else if (!m.pfad.length) html += '<p class="minus">Dahin geht keine Strecke. Wege brauchen freie Kacheln und gehen nicht über Gebäude.</p>';
    else {
      const felder = netzFelder(), k = {};
      let neu = 0;
      m.pfad.forEach((p) => {
        const schl = p.q + ',' + p.r, alt = (felder[schl] || {})[m.art] || 0;
        if (alt < m.stufe) {
          neu++;
          Object.entries(netzKosten(m.art, alt, m.stufe)).forEach(([r, z]) => (k[r] = (k[r] || 0) + z));
          felder[schl] = { q: p.q, r: p.r, trasse: 0, weg: 0, ...felder[schl], [m.art]: m.stufe };
        }
      });
      const pr = { fehlt: [], warnung: [] };
      if (!neu) pr.fehlt.push('Auf dieser Strecke liegt schon alles.');
      Object.entries(k).forEach(([r, z]) => { const da = vorratJetzt(r); if (da < z) pr.fehlt.push(`Es fehlen ${zahl(Math.ceil(z - da))} ${r}.`); });
      if (m.art === 'trasse') {
        const vt = stromBerechnen(felder).vt;
        if (m.pfad.some((p) => !vt.has(p.q + ',' + p.r))) pr.warnung.push(`Ein Teil der Strecke hängt nicht an der Arche oder liegt weiter als ${nz().quelle_reichweite} Felder von Arche und Umspannwerken: Dort kommt kein Strom an.`);
      } else {
        const vw = wegeBerechnen(felder);
        if (m.pfad.some((p) => !vw.has(p.q + ',' + p.r))) pr.warnung.push('Der Weg hängt nicht an der Arche oder einem Lager: Er bringt noch keinen Bonus.');
      }
      html += `<p>${m.pfad.length === 1 ? '1 Kachel' : m.pfad.length + ' Kacheln'}, davon ${neu} neu. Kosten: ${esc(kostenText(k) || 'nichts')}</p>` +
        pr.warnung.map((w) => `<p class="minus">${esc(w)}</p>`).join('') +
        `<button data-netz-bauen="1"${knopfAttr(pr)}>Bauen</button> <button class="zweit" data-netz-neu="1">Andere Strecke</button>`;
    }
    return html + '<p><button class="zweit" data-netz-ende="1">Fertig</button></p>';
  }
  // Trasse und Weg auf einer gewählten Kachel: Wirkung, Ausbau, Abriss
  function netzKachelHtml(q, r) {
    const schl = q + ',' + r, f = netzFelder()[schl], n = nz();
    if (!f) return '';
    const erst = stand.abriss_erstattung;
    const zurueck = (art, st) => {
      const k = netzKosten(art, 0, st);
      Object.keys(k).forEach((x) => (k[x] = Math.round(k[x] * erst)));
      return kostenText(k);
    };
    const ausbau = (art, st) => {
      const x = n[art][st];
      if (!x) return '';
      const pr = { fehlt: [], warnung: [] }, k = netzKosten(art, st, st + 1);
      if (!x.frei) pr.fehlt.push('Noch gesperrt: Braucht die Forschung ' + x.forschung_name + '.');
      Object.entries(k).forEach(([rr, z]) => { const da = vorratJetzt(rr); if (da < z) pr.fehlt.push(`Es fehlen ${zahl(Math.ceil(z - da))} ${rr}.`); });
      return `<button data-netz-ausbau="${art}" data-netz-stufe="${st + 1}"${knopfAttr(pr)}>Zu ${esc(x.name)} ausbauen (${esc(kostenText(k))})</button> `;
    };
    let html = '';
    if (f.trasse) {
      const x = n.trasse[f.trasse - 1], an = n.trassen_verbunden.includes(schl), verlust = stromVerlust(q, r);
      html += `<h3>${esc(x.name)}</h3><p class="leise">` + (an
        ? `Versorgt ${x.reichweite > 1 ? 'alle Kacheln bis 2 Felder weit' : 'diese Kachel und ihre Nachbarn'} mit Strom.`
        : `Hängt nicht an der Arche oder liegt zu weit von Arche und Umspannwerken (höchstens ${nz().quelle_reichweite} Felder): Über diese Trasse kommt kein Strom.`) + '</p>' + ausbau('trasse', f.trasse) +
        `<button class="zweit" data-netz-abriss="trasse">Abreißen (${esc(zurueck('trasse', f.trasse))} zurück)</button>` +
        (verlust.length ? `<p class="minus">Dann haben keinen Strom mehr: ${esc(mengenText(verlust))}.</p>` : '');
    }
    if (f.weg) {
      const x = n.weg[f.weg - 1], an = n.wege_verbunden.includes(schl);
      html += `<h3>${esc(x.name)}</h3><p class="leise">` + (an
        ? `Hängt an der Arche oder einem Lager: Produktionsgebäude und Labore direkt daneben arbeiten ${Math.round(x.bonus * 100)} % besser.`
        : 'Hängt nicht an der Arche oder einem Lager: Lege Wege bis dorthin, dann gibt es den Bonus.') + '</p>' + ausbau('weg', f.weg) +
        `<button class="zweit" data-netz-abriss="weg">Abreißen (${esc(zurueck('weg', f.weg))} zurück)</button>`;
    }
    return html;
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
      z.push(`erzeugt ${zahl1(l.punkte)} Forschungspunkte/Std.`, `+${zahl(l.vorrat)} Punktevorrat`);
      if (l.schneller) z.push(`forscht ${l.schneller} % schneller`);
    }
    Object.entries(w.erzeugt || {}).forEach(([r, m]) => z.push(`erzeugt ${zahl1(m)} ${r}/Std.`));
    Object.entries(w.verbraucht || {}).forEach(([r, m]) => z.push(`verbraucht ${zahl1(m)} ${r}/Std.`));
    if (w.energie > 0) z.push(`liefert ${zahl(w.energie)} Energie`);
    if (w.energie < 0) z.push(`braucht ${zahl(-w.energie)} Energie`);
    if (w.arbeiter) z.push(`braucht ${zahl1(w.arbeiter)} Arbeitskräfte`);
    if (w.bewohner) z.push(`Platz für ${zahl1(w.bewohner)} Bewohner`);
    if (w.lagerplatz) z.push(`${zahl(w.lagerplatz)} Lagerplatz je Rohstoff (außer Gas und Öl)`);
    if (w.gasplatz) z.push(`${zahl(w.gasplatz)} Tankplatz je für Gas und Öl`);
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
      return '<h3>Erkundung</h3>' + (auftrag.ende != null && pausiert('erkundung', auftrag.id)
        ? '<p class="minus">pausiert: zu wenig Arbeiter oder Energie frei</p>'
        : auftrag.ende != null
        ? `<p class="leise" data-erest="${auftrag.id}">wird erkundet · noch ${dauer((auftrag.ende - spielzeitJetzt()) / stand.zeitfaktor)}</p>`
        : '<p class="leise">wartet in der Erkundungsliste</p>') +
        `<button class="zweit" data-eabbrechen="${auftrag.id}" data-hinweis="Abbrechen: Kosten kommen zurück.">Erkundung abbrechen</button>`;
    }
    const fehlt = [];
    // Kosten: Ring 5 wie vom Server, je weiterem Ring um den Kostenfaktor teurer (gerundet wie auf dem Server)
    const ring = (Math.abs(q) + Math.abs(r) + Math.abs(q + r)) / 2;
    const x = Math.pow(e.kosten_faktor || 1, Math.max(0, ring - e.bekannt_bis - 1));
    const punkte = Math.round(e.punkte * x), kosten = {};
    Object.entries(e.kosten).forEach(([rr, m]) => (kosten[rr] = Math.round(m * x)));
    if (!e.stufe) fehlt.push('Erst die Forschung Erkundung (Kolonielabor) erforschen.');
    if (punkteJetzt() < punkte) fehlt.push(`Es fehlen ${zahl(Math.ceil(punkte - punkteJetzt()))} Forschungspunkte.`);
    Object.entries(kosten).forEach(([rr, m]) => { const v = vorratJetzt(rr); if (v < m) fehlt.push(`Es fehlen ${zahl(Math.ceil(m - v))} ${rr}.`); });
    const wartend = e.auftraege.filter((a) => a.ende == null).length, laufend = e.auftraege.length - wartend;
    if (e.stufe && laufend >= e.gleichzeitig && wartend >= e.warteplaetze) fehlt.push('Die Erkundungsliste ist voll.');
    const d = (300 + 120 * Math.max(0, ring - e.bekannt_bis - 1)) * Math.pow(0.9, Math.max(e.stufe, 1) - 1);
    return `<h3>Erkunden</h3><p class="leise">${zahl(punkte)} Forschungspunkte, ${esc(kostenText(kosten))} · ${dauer(d / stand.zeitfaktor)}</p>` +
      (e.bedarf ? `<p class="leise">${esc(bedarfText(e.bedarf))}</p>` : '') +
      `<button data-erkunden="1"${knopfAttr({ fehlt, warnung: bedarfWarnung(e.bedarf) })}>Kachel erkunden</button>`;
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
  // Alle Aufträge in einem aufklappbaren Reiter: Bau, Forschung, Erkundung
  let auftraegeOffen = localStorage.getItem('auftraegeOffen') === '1';
  function zeichneAuftraege() {
    const pl = stand.bauliste_plaetze;
    const lauf = laufende().length, wart = stand.auftraege.length - lauf;
    const fa = fo() ? fo().auftraege : [], ek = (stand.erkundung || {}).auftraege || [];
    const zaehler = (n, wort) => n ? `<span class="zaehler">${wort} ${n}</span>` : '';
    let html = `<button class="auftraege-kopf" data-auftraege-auf="1" aria-expanded="${auftraegeOffen}">` +
      `<b>${auftraegeOffen ? '▾' : '▸'} Aufträge</b><span class="leise">` +
      ((zaehler(stand.auftraege.length, 'Bau') + zaehler(fa.length, 'Forschung') + zaehler(ek.length, 'Erkundung')) || 'keine') +
      '</span></button>';
    if (auftraegeOffen) {
      html += `<div class="kopfzeile teil"><b>Bau</b><span class="leise">${lauf}/${pl.gleichzeitig} laufen · ${wart}/${pl.warteplaetze} warten</span></div>`;
      if (!stand.auftraege.length) html += '<p class="leise">Keine Bauaufträge.</p>';
      else html += '<ol>' + stand.auftraege.map((a) =>
        `<li class="${a.bau_ende ? 'laeuft' : 'wartet'}"><div class="zeile1"><span><b>${esc(a.name)}</b> → ${a.ziel_stufe}</span>` +
        (a.abbrechbar ? `<button class="zweit mini" data-abbrechen="${a.id}" data-hinweis="Abbrechen: Die Kosten kommen zurück.">✕</button>` : '') + '</div>' +
        (a.bau_ende
          ? `<div class="balken"><i data-balken="${a.id}" style="width:${fortschritt(a)}%"></i></div><small class="leise" data-rest="${a.id}">noch ${dauer(restSek(a))}</small>`
          : `<small class="leise">wartet · dauert ${dauer(a.bauzeit / stand.zeitfaktor)}</small>`) +
        '</li>').join('') + '</ol>';
      if (fo()) {
        const fl = fa.filter((a) => a.ende != null).length;
        html += `<div class="kopfzeile teil"><b>Forschung</b><span class="leise">${fl} laufen · ${fa.length - fl}/${fo().warteplaetze} warten</span></div>`;
        if (!fa.length) html += '<p class="leise">Keine Forschung.</p>';
        else html += '<ol>' + fa.map((a) =>
          `<li class="${a.ende != null ? 'laeuft' : 'wartet'}"><div class="zeile1"><span><b>${esc(a.name)}</b>${a.ziel_stufe > 1 ? ' → ' + a.ziel_stufe : ''}</span>` +
          (a.abbrechbar ? `<button class="zweit mini" data-fabbrechen="${a.id}" data-hinweis="Abbrechen: Punkte und Rohstoffe kommen zurück.">✕</button>` : '') + '</div>' +
          fZeile(a) + '</li>').join('') + '</ol>';
      }
      if (stand.erkundung) {
        const el = ek.filter((a) => a.ende != null).length;
        html += `<div class="kopfzeile teil"><b>Erkundung</b><span class="leise">${el}/${stand.erkundung.gleichzeitig} laufen · ${ek.length - el}/${stand.erkundung.warteplaetze} warten</span></div>`;
        if (!ek.length) html += '<p class="leise">Keine Erkundung.</p>';
        else html += '<ol>' + ek.map((a) => `<li class="${a.ende != null ? 'laeuft' : 'wartet'}"><div class="zeile1"><span>Kachel ${a.q}/${a.r}</span>` +
          `<button class="zweit mini" data-eabbrechen="${a.id}" data-hinweis="Abbrechen: Kosten kommen zurück.">✕</button></div>` +
          eZeile(a) +
          '</li>').join('') + '</ol>';
      }
    }
    $('auftraege').innerHTML = html;
  }
  // Zeile für laufende, pausierte oder wartende Forschung/Erkundung
  function fZeile(a) {
    if (a.ende != null && pausiert('forschung', a.id)) return `<div class="balken pause"><i style="width:${fFortschritt(a)}%"></i></div><small class="minus">pausiert: zu wenig Arbeiter oder Energie frei</small>`;
    if (a.ende != null) return `<div class="balken"><i data-fbalken="${a.id}" style="width:${fFortschritt(a)}%"></i></div><small class="leise" data-frest="${a.id}">noch ${dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)}</small>`;
    const zuWenig = bedarfWarnung(a.bedarf).length ? ' · zu wenig Arbeiter oder Energie frei' : '';
    return `<small class="leise">wartet · dauert ${dauer(a.dauer / stand.zeitfaktor)}${zuWenig}</small>`;
  }
  function eZeile(a) {
    if (a.ende != null && pausiert('erkundung', a.id)) return `<div class="balken pause"><i style="width:${eFortschritt(a)}%"></i></div><small class="minus">pausiert: zu wenig Arbeiter oder Energie frei</small>`;
    if (a.ende != null) return `<div class="balken"><i data-ebalken="${a.id}" style="width:${eFortschritt(a)}%"></i></div><small class="leise" data-erest="${a.id}">noch ${dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)}</small>`;
    return `<small class="leise">wartet${bedarfWarnung(stand.erkundung.bedarf).length ? ' · zu wenig Arbeiter oder Energie frei' : ''}</small>`;
  }
  const eFortschritt = (a) => Math.min(100, Math.max(0, (spielzeitJetzt() - a.start) / (a.ende - a.start) * 100)).toFixed(1);
  const fortschritt = (a) => Math.min(100, Math.max(0, (spielzeitJetzt() - a.bau_start) / (a.bau_ende - a.bau_start) * 100)).toFixed(1);

  function zeichnePanel() {
    const p = $('panel');
    if (ansicht === 'kontinent') { p.innerHTML = kontinentPanel(); return; }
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
          if (wb && (LABORE.includes(g.typ) || Object.keys(g.werte.erzeugt || {}).length)) html += `<p class="plus">Weg daneben: +${Math.round(wb * 100)} % ${LABORE.includes(g.typ) ? 'Forschung' : 'Produktion'}.</p>`;
          html += werteListe(mitGehalt(g.werte, g.braucht_vorkommen, g.q, g.r), g.typ, g.stufe);
          if (LABORE.includes(g.typ)) html += '<button class="zweit" data-forschung-auf="1">Forschung öffnen</button>';
          if (g.typ === 'umspannwerk') html += `<p class="leise">Trassen wirken bis ${uwReichweite(g.stufe)} Felder um das Umspannwerk. Es braucht selbst Strom über eine Trasse` +
            (ohneStrom ? '.</p>' : ' und ist angeschlossen.</p>') + (g.naechste ? `<p class="leise">Stufe ${g.naechste.stufe}: ${uwReichweite(g.naechste.stufe)} Felder.</p>` : '');
          if (g.typ === 'wohngebaeude' && stand.gebaeude.some((n) => n.typ === 'kohlekraftwerk' && n.stufe >= 1 && hexAbstand(n, g) === 1)) {
            html += '<p class="minus">Steht neben einem Kohlekraftwerk: 20 % weniger Bewohner.</p>';
          }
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
    if (LABORE.includes(typ)) e.push('+10 Forschungspunkte/Std.');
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
    if (b.dataset.forschungAuf) { $('forschung').hidden = false; ladeBaumstufen(); zeichneForschung(); }
    if (b.dataset.forschungZu) $('forschung').hidden = true;
    if (b.dataset.zurSiedlung) zurSiedlung(b.dataset.zurSiedlung);
    if (b.dataset.kapselBauen) rufe('spiel_kapsel_bauen');
    if (b.dataset.schwerpunkt) rufe('spiel_schwerpunkt', { p_art: b.dataset.schwerpunkt });
    if (b.dataset.kapsel) { const [x, y] = b.dataset.kapsel.split(',').map(Number); rufe('spiel_kapsel_senden', { p_x: x, p_y: y }); }
    if (b.dataset.truppAusbilden) rufe('spiel_trupp_ausbilden');
    if (b.dataset.hoehle) rufe('spiel_hoehle', { p_reise: +b.dataset.hoehle, p_untersuchen: b.dataset.untersuchen === '1' });
    if (b.dataset.expedition) { const [x, y] = b.dataset.expedition.split(',').map(Number); rufe('spiel_expedition', { p_x: x, p_y: y }); }
    if (b.dataset.auftraegeAuf) { auftraegeOffen = !auftraegeOffen; localStorage.setItem('auftraegeOffen', auftraegeOffen ? '1' : '0'); zeichneAuftraege(); }
    if (b.dataset.kat !== undefined) { reiter = [+b.dataset.kat, 0]; zeichnePanel(); }
    if (b.dataset.unterkat !== undefined) { reiter[1] = +b.dataset.unterkat; zeichnePanel(); }
    if (b.dataset.gehalt !== undefined) { gehaltAnsicht = b.dataset.gehalt || null; zeichneKarte(); zeichnePanel(); }
    if (b.dataset.leistung !== undefined) {
      const g = stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
      if (g) rufe('spiel_leistung', { p_gebaeude: g.id, p_leistung: +b.dataset.leistung });
    }
    if (b.dataset.prio) {
      const g = stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
      if (g) rufe('spiel_prioritaet', { p_gebaeude: g.id, p_prioritaet: +b.dataset.prio });
    }
    if (b.dataset.netzAuf) { netzModus = { art: 'trasse', stufe: 1, start: gewaehlt, ziel: null, pfad: null }; zeichneKarte(); zeichnePanel(); }
    if (b.dataset.netzEnde) { netzModus = null; zeichneKarte(); zeichnePanel(); }
    if (b.dataset.netzArt) {
      // Die gewählte Strecke bleibt: für die neue Art neu suchen
      netzModus = { ...netzModus, art: b.dataset.netzArt, stufe: +b.dataset.netzStufe };
      if (netzModus.ziel) netzModus.pfad = streckeFinden(netzModus.start, netzModus.ziel);
      zeichneKarte(); zeichnePanel();
    }
    if (b.dataset.netzNeu) { netzModus.start = null; netzModus.ziel = null; netzModus.pfad = null; zeichneKarte(); zeichnePanel(); }
    if (b.dataset.netzBauen) {
      const m = netzModus;
      rufe('spiel_netz_bauen', { p_art: m.art, p_stufe: m.stufe, p_felder: m.pfad }).then(() => {
        if (netzModus) { netzModus.start = null; netzModus.ziel = null; netzModus.pfad = null; zeichneKarte(); zeichnePanel(); }
      });
    }
    if (b.dataset.netzAusbau) rufe('spiel_netz_bauen', { p_art: b.dataset.netzAusbau, p_stufe: +b.dataset.netzStufe, p_felder: [gewaehlt] });
    if (b.dataset.netzAbriss) {
      if (b.dataset.sicher) rufe('spiel_netz_abreissen', { p_art: b.dataset.netzAbriss, p_q: gewaehlt.q, p_r: gewaehlt.r });
      else { b.dataset.sicher = '1'; b.textContent = 'Wirklich abreißen? Nochmal tippen'; }
    }
    if (b.dataset.abreissen) {
      if (b.dataset.sicher) { rufe('spiel_abreissen', { p_gebaeude: +b.dataset.abreissen }); }
      else { b.dataset.sicher = '1'; b.textContent = 'Wirklich abreißen? Nochmal tippen'; }
    }
  }
  $('panel').addEventListener('click', aktion);
  $('forschung').addEventListener('click', (e) => { if (e.target.id === 'forschung') $('forschung').hidden = true; else aktion(e); });
  $('btn-forschung').addEventListener('click', () => { $('forschung').hidden = !$('forschung').hidden; if (stand) { ladeBaumstufen(); zeichneForschung(); } });
  $('auftraege').addEventListener('click', aktion);

  // ---------- Forschung ----------
  const fo = () => stand.forschung;
  // Stufe im Baum je Forschung (Spalte im Skilltree), einmal aus der Tabelle forschung_typen gelesen
  let baumstufen = {}, baumstufenGeladen = false;
  async function ladeBaumstufen() {
    if (baumstufenGeladen) return;
    baumstufenGeladen = true;
    const { data, error } = await db.from('forschung_typen').select('id, baumstufe');
    if (error) { baumstufenGeladen = false; return; }
    data.forEach((t) => (baumstufen[t.id] = t.baumstufe));
    zeichneForschung();
  }
  function punkteJetzt() {
    const f = fo(), rate = stand.bilanz.forschung_rate || 0;
    if (f.punkte >= f.vorrat_max) return f.punkte;
    return Math.min(f.vorrat_max, f.punkte + rate / 3600 * (spielzeitJetzt() - stand.spielzeit));
  }
  const fLaufende = () => fo().auftraege.filter((a) => a.ende != null && !pausiert('forschung', a.id));
  const fFortschritt = (a) => Math.min(100, Math.max(0, (spielzeitJetzt() - a.start) / (a.ende - a.start) * 100)).toFixed(1);
  // Forschung und Erkundung brauchen Arbeiter und Energie, solange sie laufen. Fehlt etwas: warten bzw. pausieren.
  const bedarfText = (b) => (b ? `braucht beim Laufen ${zahl1(b.arbeiter)} Arbeiter und ${zahl1(b.energie)} Energie` : '');
  function bedarfWarnung(b) {
    const frei = stand.bilanz.frei, w = [];
    if (!b || !frei) return w;
    if (frei.arbeiter + 1e-6 < b.arbeiter) w.push(`Es sind nur ${zahl1(frei.arbeiter)} Arbeiter frei (${zahl1(b.arbeiter)} nötig). Der Auftrag wartet, bis genug frei sind. Du kannst andere Gebäude drosseln.`);
    if (frei.energie + 1e-6 < b.energie) w.push(`Es ist nur ${zahl1(frei.energie)} Energie frei (${zahl1(b.energie)} nötig). Der Auftrag wartet, bis genug frei ist. Du kannst andere Gebäude drosseln.`);
    return w;
  }
  const pausiert = (art, id) => (stand.bilanz[art + '_pausiert'] || []).includes(id);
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
    return { fehlt, warnung: bedarfWarnung(x.naechste.bedarf) };
  }
  function zeichneForschung() {
    const el = $('forschung');
    if (el.hidden || !stand || !fo()) return;
    const f = fo(), rate = stand.bilanz.forschung_rate || 0;
    const wartend = f.auftraege.filter((a) => a.ende == null).length;
    let html = '<div class="fenster"><div class="kopfzeile"><h2>Forschung</h2><button class="zweit klein" data-forschung-zu="1">Schließen</button></div>' +
      `<p class="leise">Forschungspunkte: <b data-fpunkte>${zahl(punkteJetzt())}</b> / ${zahl(f.vorrat_max)} · +${zahl1(rate)} pro Std. · Warteliste ${wartend}/${f.warteplaetze}</p>`;
    if (f.auftraege.length) {
      html += '<ol class="f-auftraege">' + f.auftraege.map((a) =>
        `<li><div class="zeile1"><span><b>${esc(a.name)}</b>${a.ziel_stufe > 1 ? ' Stufe ' + a.ziel_stufe : ''}</span>` +
        (a.abbrechbar ? `<button class="zweit mini" data-fabbrechen="${a.id}" data-hinweis="Abbrechen: Punkte und Rohstoffe kommen zurück.">✕</button>` : '') + '</div>' +
        fZeile(a) + '</li>').join('') + '</ol>';
    }
    // Skilltree: Spalten = Stufe im Baum, Bänder = Labore, Linien = Voraussetzungen (auch über Labore hinweg)
    const arche = (stand.gebaeude.find((g) => g.typ === 'arche') || { stufe: 0 }).stufe;
    const spalteVon = (x) => (x.hoechststufe > 1 ? 0 : (x.baumstufe || baumstufen[x.id] || 1));
    const kopf = ['Mit Stufen', 'Stufe 1', 'Stufe 2', 'Stufe 3', 'Stufe 4'];
    const laborStufen = ['Stufe n: Labor n', 'Labor ab 1', 'Labor ab 3', 'Labor ab 6', 'Labor ab 10'];
    html += '<div class="f-baum-rahmen"><div class="f-baum">' +
      '<div class="f-spalten">' + kopf.map((k, i) => `<div><b>${k}</b><small class="leise">${laborStufen[i]}</small></div>`).join('') + '</div>' +
      f.labore.map((l) => {
        const liste = f.liste.filter((x) => x.labor === l.typ);
        const ab = l.freischaltung && arche < l.freischaltung.stufe ? ` (ab Arche Stufe ${l.freischaltung.stufe})` : '';
        // Zeilen: eine Forschung möglichst auf Höhe ihrer Voraussetzung im selben Labor
        const belegt = [new Set(), new Set(), new Set(), new Set(), new Set()], zeileVon = {};
        [...liste].sort((a, b) => spalteVon(a) - spalteVon(b)).forEach((x) => {
          const sp = spalteVon(x);
          const vor = x.voraussetzungen.map((v) => zeileVon[v.id]).filter((z) => z);
          let z = vor.length ? Math.min(...vor) : 1;
          while (belegt[sp].has(z)) z++;
          belegt[sp].add(z); zeileVon[x.id] = z;
        });
        const karten = liste.map((x) => {
          const sp = spalteVon(x), zeile = zeileVon[x.id];
          const stufen = x.hoechststufe > 1;
          const zustand = x.stufe >= x.hoechststufe ? 'fertig' : x.stufe > 0 ? 'teil' : !x.sperre ? 'offen' : 'zu';
          const stand_ = stufen ? `${x.stufe}/${x.hoechststufe}` : (x.stufe ? '✓' : '');
          const imAuftrag = f.auftraege.filter((a) => a.forschung === x.id);
          // Kompakt: Name, Stand und Knopf. Alles Weitere steht im Hinweis (Maus drüber oder antippen).
          const status = imAuftrag.length ? (imAuftrag.some((a) => a.ende != null) ? 'wird gerade erforscht' : 'wartet in der Warteliste') : '';
          const details = [x.beschreibung + (x.wirkung_aktiv ? '' : ' (Wirkung kommt später)')];
          if (x.voraussetzungen.length) details.push('Braucht: ' + x.voraussetzungen.map((v) => v.name + (v.fertig ? ' ✓' : ' ✗')).join(', '));
          if (x.naechste) {
            const n = x.naechste;
            details.push(`${stufen ? 'Stufe ' + n.stufe + ': ' : 'Kosten: '}${zahl(n.punkte)} Punkte, ${kostenText(n.kosten)}`);
            details.push('Dauer: ' + dauer(n.dauer / stand.zeitfaktor));
            if (n.bedarf) details.push(bedarfText(n.bedarf));
          } else if (x.stufe >= x.hoechststufe) details.push('Fertig erforscht.');
          if (x.sperre && x.stufe < x.hoechststufe) details.push(x.sperre);
          if (status) details.push(status.charAt(0).toUpperCase() + status.slice(1) + '.');
          let k = `<div class="f-knoten ${zustand}" data-knoten="${esc(x.id)}" data-hinweis="${esc(details.join('\n'))}" style="grid-column:${sp + 1};grid-row:${zeile}">` +
            `<div class="zeile1"><b>${esc(x.name)}</b><small class="leise">${esc(stand_)}</small></div>`;
          if (status) k += `<small class="plus">${status}</small>`;
          if (x.naechste) {
            k += `<button class="mini-knopf" data-forschen="${esc(x.id)}"${knopfAttr(pruefeForschung(x))}>${imAuftrag.length ? 'Nächste Stufe' : 'Erforschen'}</button>`;
          }
          return k + '</div>';
        }).join('');
        return `<section class="f-band"><h3>${esc(l.name)} <small class="leise">${esc(l.stufe ? 'Stufe ' + l.stufe : 'noch nicht gebaut' + ab)}</small></h3>` +
          `<div class="f-raster">${karten}</div></section>`;
      }).join('') + '<svg class="f-linien" aria-hidden="true"></svg></div></div></div>';
    el.innerHTML = html;
    requestAnimationFrame(zeichneLinien);
  }

  // Linien von jeder Voraussetzung zur Forschung, die sie braucht
  function zeichneLinien() {
    const baum = document.querySelector('#forschung .f-baum'), svg = baum && baum.querySelector('.f-linien');
    if (!svg || !fo()) return;
    const box = baum.getBoundingClientRect();
    svg.setAttribute('width', baum.scrollWidth); svg.setAttribute('height', baum.scrollHeight);
    const pos = (id) => { const k = baum.querySelector(`[data-knoten="${id}"]`); return k && k.getBoundingClientRect(); };
    let pfade = '';
    fo().liste.forEach((x) => x.voraussetzungen.forEach((v) => {
      const a = pos(v.id), b = pos(x.id);
      if (!a || !b) return;
      let d;
      if (Math.abs(a.left - b.left) < 5) {   // gleiche Spalte: von unten nach oben
        const x = a.left + a.width / 2 - box.left, y1 = a.bottom - box.top, y2 = b.top - box.top;
        d = `M${x},${y1} L${x},${y2}`;
      } else {
        const x1 = a.right - box.left, y1 = a.top + a.height / 2 - box.top;
        const x2 = b.left - box.left, y2 = b.top + b.height / 2 - box.top, mx = (x1 + x2) / 2;
        d = `M${x1},${y1} C${mx},${y1} ${mx},${y2} ${x2},${y2}`;
      }
      pfade += `<path class="${v.fertig ? 'fertig' : ''}" d="${d}"/>`;
    }));
    svg.innerHTML = pfade;
  }
  window.addEventListener('resize', () => { if (!$('forschung').hidden) zeichneLinien(); });

  // Name der Siedlung, die gerade angezeigt wird
  const siedlungsName = () => ((stand.siedlungen || []).find((x) => x.id === stand.siedlung) || {}).name || 'Siedlung';
  // Zu einer Siedlung wechseln (vom Kontinent aus)
  async function zurSiedlung(ort) {
    if (ort && ort !== stand.siedlung) { gewaehlt = null; netzModus = null; await rufe('spiel_siedlung_waehlen', { p_ort: ort }); }
    schliesseKontinent();
  }

  // ---------- Transporte zwischen Siedlungen (eigener Menüpunkt) ----------
  const ortName = (id) => ((stand.siedlungen || []).find((x) => x.id === id) || {}).name || 'Siedlung';
  function zeichneTransporte() {
    const el = $('transporte');
    if (el.hidden || !stand) return;
    // Nicht neu zeichnen, während jemand im Formular tippt
    if (el.contains(document.activeElement) && document.activeElement.matches('input, select')) return;
    const lo = stand.logistik || { stufe: 0, unterwegs: [], routen: [] }, jetzt = spielzeitJetzt();
    const ziele = (stand.siedlungen || []).filter((x) => x.id !== stand.siedlung);
    const raus = lo.unterwegs.filter((t) => t.von === stand.siedlung), rein = lo.unterwegs.filter((t) => t.nach === stand.siedlung && t.von !== stand.siedlung);
    const ladung = (l) => Object.entries(l).map(([k, v]) => `${zahl(v)} ${esc(k)}`).join(', ');
    const zielAuswahl = (name) => `<select name="${name}">${ziele.map((z) => `<option value="${z.id}">${esc(z.name)}</option>`).join('')}</select>`;
    const rohAuswahl = (name) => `<select name="${name}">${ROHSTOFFE.map((x) => `<option>${esc(x)}</option>`).join('')}</select>`;
    let html = '<div class="fenster"><div class="kopfzeile"><h2>Transporte</h2><button class="zweit klein" data-transporte-zu="1">Schließen</button></div>' +
      `<p class="leise">${esc(siedlungsName())} · Fahrzeit ${dauer(lo.fahrt_feld / stand.zeitfaktor)} pro Feld · unterwegs bindet ein Transporter ${lo.arbeiter} Arbeiter und ${lo.energie} Energie. Er fährt danach leer zurück.</p>`;
    if (!ziele.length) html += '<p>Transporte gibt es erst ab der zweiten Siedlung (Siedlerkapsel auf dem Kontinent).</p>';
    else if (lo.stufe < 1) html += '<p>Diese Siedlung braucht ein Logistikzentrum (Forschung Siedlerkapsel), um Rohstoffe zu verschicken.</p>';
    else {
      const belegt = raus.length;
      html += `<p>Transporter: ${lo.stufe - belegt} von ${lo.stufe} frei · Ladung bis ${zahl(lo.ladung_max)}</p>` +
        '<h3>Einzelne Lieferung</h3><form class="t-form" data-form="liefern">' + zielAuswahl('nach') + rohAuswahl('rohstoff') +
        `<input name="menge" type="number" min="1" max="${Math.floor(lo.ladung_max)}" value="${Math.min(1000, Math.floor(lo.ladung_max))}"><button>Losschicken</button></form>` +
        '<h3>Feste Route</h3><form class="t-form" data-form="route">' + zielAuswahl('nach') + rohAuswahl('rohstoff') +
        `<input name="menge" type="number" min="1" max="${Math.floor(lo.ladung_max)}" value="${Math.min(1000, Math.floor(lo.ladung_max))}">` +
        '<label>alle <input name="stunden" type="number" min="1" value="4" style="width:4em"> Std.</label><button>Route anlegen</button></form>';
    }
    if (lo.routen.length) {
      html += '<h3>Feste Routen</h3><ul class="k-liste">' + lo.routen.map((ro) =>
        `<li>${zahl(ro.menge)} ${esc(ro.rohstoff)} nach ${esc(ortName(ro.nach))}, alle ${zahl1(ro.intervall / 3600)} Std. · nächste in ${dauer(Math.max(0, ro.naechste - jetzt) / stand.zeitfaktor)}` +
        (ro.meldung ? `<br><span class="warnung">${esc(ro.meldung)}</span>` : '') +
        ` <button class="zweit mini" data-route-weg="${ro.id}">Löschen</button></li>`).join('') + '</ul>';
    }
    if (raus.length || rein.length) {
      html += '<h3>Unterwegs</h3><ul class="k-liste">' +
        raus.map((t) => `<li>${ladung(t.ladung)} nach ${esc(ortName(t.nach))} · ${t.geliefert ? `abgeliefert, zurück in ${dauer((t.zurueck - jetzt) / stand.zeitfaktor)}` : `Ankunft in ${dauer((t.ankunft - jetzt) / stand.zeitfaktor)}`}</li>`).join('') +
        rein.map((t) => `<li>${ladung(t.ladung)} von ${esc(ortName(t.von))} · Ankunft in ${dauer((t.ankunft - jetzt) / stand.zeitfaktor)}</li>`).join('') + '</ul>';
    }
    el.innerHTML = html + '</div>';
  }
  $('btn-transporte').addEventListener('click', () => { $('transporte').hidden = !$('transporte').hidden; zeichneTransporte(); });
  $('transporte').addEventListener('click', (e) => {
    if (e.target.id === 'transporte' || e.target.dataset.transporteZu) { $('transporte').hidden = true; return; }
    if (e.target.dataset.routeWeg) rufe('spiel_route_loeschen', { p_route: +e.target.dataset.routeWeg });
  });
  $('transporte').addEventListener('submit', (e) => {
    e.preventDefault();
    const f = new FormData(e.target), art = e.target.dataset.form;
    if (art === 'liefern') rufe('spiel_liefern', { p_nach: f.get('nach'), p_rohstoff: f.get('rohstoff'), p_menge: +f.get('menge') });
    if (art === 'route') rufe('spiel_route', { p_nach: f.get('nach'), p_rohstoff: f.get('rohstoff'), p_menge: +f.get('menge'), p_stunden: +f.get('stunden') });
  });

  // ---------- Kontinent (Schritt 1: Ansicht mit Nebel) ----------
  // Der Server schickt alle Felder, das Gelände aber nur für bekannte. Der Seed bleibt auf dem Server.
  // (ansicht, kontinent, kFeld stehen oben bei den Zuständen)
  const GELAENDE_FARBE = { Ebene: '#5f8a4a', Wald: '#2f6b3d', 'Hügel': '#8a7a4a', Gebirge: '#7d7f8c', See: '#2f5f9a' };
  async function oeffneKontinent(nachladen) {
    if (nachladen) {
      const { data, error } = await db.rpc('spiel_kontinent');
      if (!error) { data.berichte = ((stand.expedition || {}).berichte || []).map((x) => x.id).join(',') + '|' + (stand.siedlungen || []).length; kontinent = data; zeichneKontinent(); zeichnePanel(); }
      return;
    }
    ansicht = 'kontinent'; kFeld = null; netzModus = null;
    $('kontinent').hidden = false; $('karte').hidden = true; $('auftraege').hidden = true;
    $('btn-kontinent').textContent = 'Siedlung';
    zeichnePanel();
    const { data, error } = await db.rpc('spiel_kontinent');
    if (error) { fehler(error.message); return; }
    data.berichte = ((stand.expedition || {}).berichte || []).map((x) => x.id).join(',') + '|' + (stand.siedlungen || []).length;
    kontinent = data; zeichneKontinent(); zeichnePanel();
  }
  function schliesseKontinent() {
    ansicht = 'siedlung';
    $('kontinent').hidden = true; $('karte').hidden = false; $('auftraege').hidden = false;
    $('btn-kontinent').textContent = 'Kontinent';
    zeichneAlles();
  }
  // Schwerpunkt der Siedlung und reiche Lage
  function schwerpunktHtml() {
    const sp = stand.schwerpunkt;
    if (!sp) return '';
    const jetzt = spielzeitJetzt(), proz = (x) => zahl(Math.round(x * 100));
    let html = '<h3>Schwerpunkt</h3>';
    if (sp.reich) html += `<p class="leise">Reiche Lage: ${esc(sp.reich)} · Förderung hier +${proz(sp.reich_bonus)} %.</p>`;
    const zuGross = (stand.ringe || 0) > sp.ringe_max;
    if (sp.wahl) {
      const um = sp.ab > jetzt;
      html += `<p>${esc(sp.wahl)}: ${um ? `<span data-sprest="1">Umstellung · noch ${dauer((sp.ab - jetzt) / stand.zeitfaktor)}</span>`
        : zuGross ? `Bonus ruht, die Siedlung hat mehr als ${sp.ringe_max} Ringe.` : `+${proz(sp.bonus)} % Produktion`}</p>`;
    } else html += `<p class="leise">Siedlungen mit höchstens ${sp.ringe_max} Ringen können sich spezialisieren: +${proz(sp.bonus)} % Produktion in einem Bereich. Die erste Wahl ist kostenlos.</p>`;
    if (zuGross) return html + `<p class="leise">Schwerpunkte gibt es nur bis ${sp.ringe_max} Ringe.</p>`;
    const namen = { Bergbau: 'Minen, Bohrer und Förderanlagen', Industrie: 'Stahl, Beton, Glas, Kunststoff, Silizium', Landwirtschaft: 'Treibhaus und Wasserpumpe' };
    html += `<p class="leise">${Object.keys(sp.arten).map((a) => `${esc(a)}: ${esc(namen[a] || '')}`).join(' · ')}</p>`;
    Object.keys(sp.arten).filter((a) => a !== sp.wahl).forEach((a) => {
      html += `<button data-schwerpunkt="${esc(a)}">${esc(a)}${sp.wahl ? '' : ' wählen'}</button> `;
    });
    if (sp.wahl) html += `<p class="leise">Wechseln kostet ${kostenText(sp.wechsel_kosten)} und ${dauer(sp.wechsel_zeit / stand.zeitfaktor)} Umstellung ohne Bonus.</p>`;
    return html;
  }

  // Isometrische Kontinentkarte (src/karte.js), wird beim ersten Öffnen angelegt
  let kKarte = null;
  const GELAENDE_HOEHE = { See: 0.12, Ebene: 0.25, Wald: 0.3, 'Hügel': 0.5, Gebirge: 0.6 };
  function zeichneKontinent() {
    if (!kontinent) return;
    if (!kKarte) kKarte = window.IsoKarte.erstelle($('kontinent'), kontinentKlick);
    const reisen = (stand.expedition || {}).reisen || [];
    const felder = kontinent.felder.map((f) => {
      const unterwegs = reisen.some((e) => e.x === f.x && e.y === f.y);
      const frage = reisen.some((e) => e.x === f.x && e.y === f.y && e.hoehle && !e.entscheidung);
      const kapselZiel = ((stand.expedition || {}).kapseln || []).some((k) => k.ende != null && k.x === f.x && k.y === f.y);
      return {
        x: f.x, y: f.y, nebel: !f.bekannt, erreichbar: !!f.reise, gelaende: f.gelaende,
        farbe: f.bekannt ? GELAENDE_FARBE[f.gelaende] || '#555555' : '#1a2140',
        hoehe: f.bekannt ? GELAENDE_HOEHE[f.gelaende] || 0.25 : 0.2,
        symbol: f.siedlung ? '🏠' : frage ? '❗' : kapselZiel ? '🚀' : f.platz ? '⛺' : f.reich ? '💎' : unterwegs ? '🧭' : f.bekannt ? '' : '?'
      };
    });
    kKarte.zeichne({ felder, gewaehlt: kFeld ? { q: kFeld.x, r: kFeld.y } : null });
  }
  function kontinentKlick(k) {
    const f = k && kontinent.felder.find((x) => x.x === k.q && x.y === k.r);
    if (!f) return;
    if (kFeld && kFeld.x === f.x && kFeld.y === f.y && f.siedlung) { zurSiedlung(f.ort); return; }
    kFeld = { x: f.x, y: f.y }; zeichneKontinent(); zeichnePanel();
  }
  function kontinentPanel() {
    if (!kontinent) return '<h2>Kontinent</h2><p class="leise">Wird geladen …</p>';
    const ex = stand.expedition || { zentrum: 0, trupps: [], reisen: [], berichte: [] };
    const jetzt = spielzeitJetzt();
    const bereit = ex.trupps.filter((t) => !t.unterwegs && t.fertig <= jetzt);
    const bekannt = kontinent.felder.filter((f) => f.bekannt).length;
    const kach = stand.kacheln || { genutzt: 0, max: 0 };
    let html = `<h2>Kontinent</h2><p class="leise">${(stand.siedlungen || []).length} von ${ex.siedlungen_max || 4} Siedlungen · ` +
      `Kacheln ${zahl(kach.genutzt)} von ${zahl(kach.max)} vergeben.</p>` +
      `<p class="leise">${bekannt} von ${kontinent.felder.length} Feldern bekannt. ` +
      'Felder mit hellem Rand kann ein Erkundungstrupp erreichen. Ziehen dreht die Karte, Mausrad oder zwei Finger zoomen.</p>';
    const f = kFeld && kontinent.felder.find((x) => x.x === kFeld.x && x.y === kFeld.y);
    if (f) {
      const reise = ex.reisen.find((e) => e.x === f.x && e.y === f.y);
      html += `<h3>${f.siedlung ? esc(f.siedlung) : f.bekannt ? esc(f.gelaende) : 'Unerkundetes Feld'}</h3>`;
      const kapselHin = (ex.kapseln || []).find((k) => k.ende != null && k.x === f.x && k.y === f.y);
      if (f.siedlung) html += `<p class="leise">Gelände: ${esc(f.gelaende)}${f.ort === stand.siedlung ? ' · wird gerade angezeigt' : ''}</p>` +
        `<button data-zur-siedlung="${f.ort}">Zur Siedlung</button>`;
      else if (kapselHin) html += `<p class="leise" data-kkrest="${kapselHin.id}">Eine Siedlerkapsel ist unterwegs · Ankunft in ${dauer((kapselHin.ende - jetzt) / stand.zeitfaktor)}</p>`;
      else if (f.bekannt && f.platz) {
        const bereitK = (ex.kapseln || []).filter((k) => k.ende == null && k.fertig <= jetzt);
        const kach = stand.kacheln || {};
        const grund = !bereitK.length ? 'Dafür braucht es eine fertige Siedlerkapsel aus dem Expeditionszentrum.'
          : (kach.genutzt + 37 > kach.max) ? 'Der Kachelvorrat des Kontinents reicht nicht für eine neue Siedlung.' : '';
        html += '<p class="leise">Erkundetes Feld · hier ist Platz für eine neue Siedlung.</p>' +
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
        const grund = !ex.zentrum ? 'Erst ein Expeditionszentrum bauen.' : !bereit.length ? 'Kein Trupp bereit.'
          : frei + 1e-9 < r.arbeiter ? `Zu wenig freie Arbeitskräfte (${r.arbeiter} nötig, ${Math.floor(frei)} frei).` : '';
        html += `<button data-expedition="${f.x},${f.y}" ${grund ? 'disabled' : ''}>Trupp losschicken</button>` +
          (grund ? `<p class="leise">${grund}</p>` : '');
      } else html += '<p class="leise">Liegt im Nebel. Trupps erreichen nur Felder, die an erkundetes Gebiet grenzen.</p>';
      if (f.bekannt && f.reich) html += `<p class="leise">Reiche Lage: ${esc(f.reich)}. Eine Siedlung hier fördert davon mehr.</p>`;
    } else html += '<p class="leise">Tippe auf ein Feld. Tippe zweimal auf das Haus, um zur Siedlung zurückzukehren.</p>';
    // Expeditionszentrum und Trupps
    html += '<h3>Erkundungstrupps</h3>';
    if (!ex.zentrum) html += '<p class="leise">Noch kein Expeditionszentrum. Es braucht die Forschung „Erkundungstrupps“ im Kolonielabor und wird in der Siedlung gebaut.</p>';
    else {
      html += `<p class="leise">Expeditionszentrum Stufe ${ex.zentrum}: ${ex.trupps.length} von ${ex.trupps_max} Trupps.</p><ul class="k-liste">`;
      ex.trupps.forEach((t, i) => {
        const rt = ex.reisen.find((e) => e.trupp_id === t.id);
        html += `<li>Trupp ${i + 1}: ${t.unterwegs ? 'unterwegs' + (rt && !(kFeld && kFeld.x === rt.x && kFeld.y === rt.y) ? hoehleHtml(rt, ex) : '') : t.fertig > jetzt
          ? `<span data-ktrupp="${t.id}">in Ausbildung · noch ${dauer((t.fertig - jetzt) / stand.zeitfaktor)}</span>` : 'bereit'}</li>`;
      });
      html += '</ul>';
      if (ex.trupps.length < ex.trupps_max) {
        html += `<button data-trupp-ausbilden="1">Trupp ausbilden (${kostenText(ex.trupp_kosten)}, ${dauer(ex.trupp_ausbildung / stand.zeitfaktor)})</button>`;
      }
    }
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
  // Höhle entdeckt: Der Trupp fragt, ob er sie untersuchen soll. Ohne Antwort zieht er weiter.
  function hoehleHtml(reise, ex) {
    if (!reise.hoehle) return '';
    if (reise.entscheidung) return `<p class="leise">Höhle: ${reise.entscheidung === 'untersuchen' ? 'wird untersucht' : 'nicht untersucht'}</p>`;
    const [mi, ma] = ex.hoehle_menge || [500, 1500];
    return `<div class="k-hoehle"><b>Höhle entdeckt!</b> Untersuchen bringt ${zahl(mi)} bis ${zahl(ma)} eines Rohstoffs. ` +
      `Das Risiko, den Trupp zu verlieren, ist dann ${zahl1((ex.hoehle_verlust || 0) * 100)} % statt des normalen Risikos der Reise. ` +
      'Ohne Antwort zieht der Trupp weiter.<br>' +
      `<button data-hoehle="${reise.id}" data-untersuchen="1">Untersuchen</button> <button class="zweit" data-hoehle="${reise.id}" data-untersuchen="0">Weiterziehen</button></div>`;
  }
  // Nach jedem Laden: Ist ein Trupp zurück, Karte neu holen (neues Feld aufgedeckt)
  function kontinentAktualisieren() {
    // Offene Höhlen-Entscheidung: Hinweis am Knopf, auch in der Siedlung
    const frage = ((stand.expedition || {}).reisen || []).some((e) => e.hoehle && !e.entscheidung);
    $('btn-kontinent').textContent = (ansicht === 'kontinent' ? 'Siedlung' : 'Kontinent') + (frage ? ' ❗' : '');
    if (ansicht !== 'kontinent' || !kontinent) return;
    const b = ((stand.expedition || {}).berichte || []).map((x) => x.id).join(',') + '|' + (stand.siedlungen || []).length;
    if (kontinent.berichte !== undefined && kontinent.berichte !== b) { oeffneKontinent(true); return; }
    kontinent.berichte = b;
    zeichneKontinent();
  }

  $('btn-kontinent').addEventListener('click', () => (ansicht === 'kontinent' ? schliesseKontinent() : oeffneKontinent()));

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
  // Am Handy gibt es kein Drüberfahren: Antippen einer Forschung zeigt ihren Hinweis, Tippen woanders schließt ihn
  document.addEventListener('click', (e) => {
    const knoten = e.target.closest && e.target.closest('.f-knoten');
    if (knoten && !e.target.closest('button')) { zeigeHinweis(knoten, e.clientX, e.clientY, false); return; }
    if (hinweisZiel && hinweisZiel.classList.contains('f-knoten') && !e.target.closest('button')) zeigeHinweis(null);
  });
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
    return `<div class="roh ${klasse === 'minus' ? 'mangel' : ''}" data-hinweis="${esc(hinweis)}">Umwelt<b>${zahl1(u.wert)}</b><span class="rate ${klasse}">${esc(name)}${name === 'sauber' ? ' +10 %' : ''}</span></div>`;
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
      `<div class="roh" data-hinweis="Forschungspunkte aus den Laboren. Vorrat höchstens ${zahl(stand.forschung.vorrat_max)}.">Forschung<b>${zahl(punkteJetzt())}</b><span class="rate">${stand.bilanz.forschung_rate ? '+' + zahl1(stand.bilanz.forschung_rate) + '/Std.' : 'kein Labor'}</span></div>` +
      `<div class="roh" data-hinweis="Lagerplatz gilt für jeden Rohstoff einzeln. Gas und Öl lagern nur im Gastank (je ${zahl(b.gasplatz || 0)} Platz).">Lager<b>${zahl(cap)}</b><span class="rate">je Rohstoff</span></div>`;
    $('rohstoffe').innerHTML = ROHSTOFFE.map((r) => {
      const v = vorratJetzt(r), rate = stand.bilanz.raten[r] || 0;
      const platz = platzFuer(r);
      const voll = rate > 0 && v >= platz - 0.5;
      const rt = voll ? (imTank(r) ? (platz ? 'Tank voll' : 'kein Tank') : 'Lager voll') : (rate >= 0 ? '+' : '−') + zahl1(Math.abs(rate)) + '/Std.';
      return `<div class="roh ${voll ? 'voll' : ''}">${r}<b>${zahl(v)}</b><span class="rate ${rate > 0 ? 'plus' : rate < 0 ? 'minus' : ''}">${rt}</span></div>`;
    }).join('') + extra;
  }
  function zeichneStatus() {
    document.querySelectorAll('#zeitfaktor button').forEach((btn) => btn.classList.toggle('an', +btn.dataset.f === stand.zeitfaktor));
  }
  function zeichneAlles() { zeichneRohstoffe(); zeichneKarte(); zeichnePanel(); zeichneAuftraege(); zeichneStatus(); zeichneForschung(); kontinentAktualisieren(); zeichneTransporte(); }

  $('zeitfaktor').addEventListener('click', (e) => {
    const f = e.target.dataset.f;
    if (f && stand && +f !== stand.zeitfaktor) rufe('spiel_zeitfaktor', { p_faktor: +f });
  });

  // Jede Sekunde: Zahlen hochzählen. Wenn ein Bau fertig ist oder 20 Sekunden vorbei sind: neu laden.
  setInterval(() => {
    if (!stand || $('spiel').hidden) return;
    const eLaufend = ((stand.erkundung || {}).auftraege || []).filter((a) => a.ende != null && !pausiert('erkundung', a.id));
    if (laufende().some((a) => a.bau_ende <= spielzeitJetzt()) || fLaufende().some((a) => a.ende <= spielzeitJetzt()) ||
        eLaufend.some((a) => a.ende <= spielzeitJetzt()) ||
        ((stand.expedition || {}).reisen || []).some((a) => a.ende <= spielzeitJetzt() ||
          (!a.hoehle && a.ankunft > stand.spielzeit && a.ankunft <= spielzeitJetzt())) ||
        ((stand.expedition || {}).trupps || []).some((t) => !t.unterwegs && t.fertig > stand.spielzeit && t.fertig <= spielzeitJetzt()) ||
        ((stand.logistik || {}).unterwegs || []).some((t) => [t.ankunft, t.zurueck].some((z) => z > stand.spielzeit && z <= spielzeitJetzt())) ||
        ((stand.logistik || {}).routen || []).some((ro) => ro.naechste > stand.spielzeit && ro.naechste <= spielzeitJetzt()) ||
        ((stand.expedition || {}).kapseln || []).some((k) => (k.ende != null ? k.ende : k.fertig) > stand.spielzeit
          && (k.ende != null ? k.ende : k.fertig) <= spielzeitJetzt()) ||
        ((stand.schwerpunkt || {}).ab > stand.spielzeit && stand.schwerpunkt.ab <= spielzeitJetzt()) ||
        Date.now() - geladenUm > 20000) { laden(); return; }
    fLaufende().forEach((a) => {
      document.querySelectorAll(`[data-frest="${a.id}"]`).forEach((el) => (el.textContent = 'noch ' + dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)));
      document.querySelectorAll(`[data-fbalken="${a.id}"]`).forEach((bl) => (bl.style.width = fFortschritt(a) + '%'));
    });
    eLaufend.forEach((a) => {
      document.querySelectorAll(`[data-erest="${a.id}"]`).forEach((el) => {
        el.textContent = el.textContent.replace(/noch .*/, 'noch ' + dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor));
      });
      document.querySelectorAll(`[data-ebalken="${a.id}"]`).forEach((bl) => (bl.style.width = eFortschritt(a) + '%'));
    });
    ((stand.expedition || {}).reisen || []).forEach((a) => document.querySelectorAll(`[data-krest="${a.id}"]`)
      .forEach((el) => (el.textContent = el.textContent.replace(/zurück in .*/, 'zurück in ' + dauer((a.ende - spielzeitJetzt()) / stand.zeitfaktor)))));
    ((stand.expedition || {}).trupps || []).forEach((t) => document.querySelectorAll(`[data-ktrupp="${t.id}"]`)
      .forEach((el) => (el.textContent = 'in Ausbildung · noch ' + dauer((t.fertig - spielzeitJetzt()) / stand.zeitfaktor))));
    ((stand.expedition || {}).kapseln || []).forEach((k) => {
      document.querySelectorAll(`[data-kkrest="${k.id}"]`).forEach((el) => (el.textContent = el.textContent.replace(/Ankunft in .*/, 'Ankunft in ' + dauer((k.ende - spielzeitJetzt()) / stand.zeitfaktor))));
      document.querySelectorAll(`[data-kkbau="${k.id}"]`).forEach((el) => (el.textContent = 'im Bau · noch ' + dauer((k.fertig - spielzeitJetzt()) / stand.zeitfaktor)));
    });
    if (stand.schwerpunkt) document.querySelectorAll('[data-sprest]').forEach((el) => (el.textContent = 'Umstellung · noch ' + dauer((stand.schwerpunkt.ab - spielzeitJetzt()) / stand.zeitfaktor)));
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
