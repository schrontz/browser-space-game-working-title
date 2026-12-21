// Testversion: Der Browser zeigt nur an. Alles Rechnen und Prüfen passiert in der Datenbank
// (siehe supabase/migrations). Zwischen zwei Abrufen werden die Zahlen hier nur hochgezählt.
(function () {
  'use strict';

  const cfg = window.SPIEL_CONFIG;
  const db = window.supabase.createClient(cfg.supabaseUrl, cfg.supabaseKey);
  const $ = (id) => document.getElementById(id);

  const ROHSTOFFE = ['Ferrit', 'Gestein', 'Quarzit', 'Wasser', 'Kohle', 'Nahrung'];
  // Kurzname und Farbe pro Gebäude auf der Karte (nur für die Testversion)
  const AUSSEHEN = {
    arche: ['Arche', '#4fc1c6'], ferritmine: ['Ferrit', '#b0603f'], quarzitbohrer: ['Quarzit', '#b9a3e3'],
    steinbruch: ['Stein', '#8a8f9c'], wasserpumpe: ['Wasser', '#3b82c4'], kohlemine: ['Kohle', '#55555f'],
    treibhaus: ['Treibh.', '#4f9a55'], kohlekraftwerk: ['Kraftw.', '#c46a2f'], windrad: ['Wind', '#d9d36a'],
    wohngebaeude: ['Wohnen', '#d78fb0'], lager: ['Lager', '#7a6a4f']
  };

  let stand = null;       // letzter Stand vom Server
  let geladenUm = 0;      // Echtzeit (ms), zu der "stand" galt
  let gewaehlt = null;    // {q, r} der gewählten Kachel
  let beschaeftigt = false;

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

  function vorratJetzt(r) {
    const dt = spielzeitJetzt() - stand.spielzeit;
    const v = stand.vorrat[r] || 0, rate = stand.bilanz.raten[r] || 0, cap = stand.bilanz.lagerplatz;
    let x = v + (rate / 3600) * dt;
    if (rate > 0) x = Math.min(x, Math.max(cap, v));
    return Math.max(0, x);
  }

  // ---------- Server ----------
  async function rufe(funktion, args) {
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
  const GROESSE = 34;
  function hexPunkt(q, r) {
    return [GROESSE * Math.sqrt(3) * (q + r / 2), GROESSE * 1.5 * r];
  }
  function hexEcken(x, y) {
    const p = [];
    for (let i = 0; i < 6; i++) {
      const w = (Math.PI / 180) * (60 * i - 30);
      p.push((x + (GROESSE - 1) * Math.cos(w)).toFixed(1) + ',' + (y + (GROESSE - 1) * Math.sin(w)).toFixed(1));
    }
    return p.join(' ');
  }
  const abstand = (q, r) => (Math.abs(q) + Math.abs(r) + Math.abs(q + r)) / 2;

  function zeichneKarte() {
    const sichtbar = stand.ringe + 1; // ein Ring mehr, ausgegraut, als Ausblick
    const proKachel = {};
    stand.gebaeude.forEach((g) => (proKachel[g.q + ',' + g.r] = g));
    let svg = '';
    for (let q = -sichtbar; q <= sichtbar; q++) {
      for (let r = -sichtbar; r <= sichtbar; r++) {
        const d = abstand(q, r);
        if (d > sichtbar) continue;
        const [x, y] = hexPunkt(q, r);
        const g = proKachel[q + ',' + r];
        const gesperrt = d > stand.ringe;
        const klassen = ['kachel'];
        if (gesperrt) klassen.push('gesperrt');
        if (gewaehlt && gewaehlt.q === q && gewaehlt.r === r) klassen.push('gewaehlt');
        if (g && g.ziel_stufe) klassen.push('bau');
        let inhalt = '';
        if (g) {
          const [kurz, farbe] = AUSSEHEN[g.typ] || [g.name, '#888'];
          inhalt = `<text x="${x}" y="${y - 2}">${esc(kurz)}</text>` +
            `<text class="stufe" x="${x}" y="${y + 12}">${g.ziel_stufe ? 'Bau → ' + g.ziel_stufe : 'Stufe ' + g.stufe}</text>`;
          svg += `<g class="${klassen.join(' ')}" data-q="${q}" data-r="${r}"><polygon points="${hexEcken(x, y)}" style="fill:${farbe}33"/>${inhalt}</g>`;
        } else {
          svg += `<g class="${klassen.join(' ')}" data-q="${q}" data-r="${r}"><polygon points="${hexEcken(x, y)}"/></g>`;
        }
      }
    }
    const el = $('karte');
    const rand = GROESSE * Math.sqrt(3) * (sichtbar + 0.6);
    el.setAttribute('viewBox', `${-rand} ${-rand} ${rand * 2} ${rand * 2}`);
    el.innerHTML = svg;
  }

  $('karte').addEventListener('click', (e) => {
    const k = e.target.closest('.kachel');
    if (!k || k.classList.contains('gesperrt')) return;
    gewaehlt = { q: +k.dataset.q, r: +k.dataset.r };
    zeichneKarte(); zeichnePanel();
  });

  // ---------- Seitenleiste ----------
  function kostenText(kosten) {
    return Object.entries(kosten).map(([r, m]) => zahl(m) + ' ' + r).join(', ');
  }
  function bezahlbar(kosten) {
    return Object.entries(kosten).every(([r, m]) => vorratJetzt(r) >= m);
  }
  function werteListe(w) {
    const z = [];
    Object.entries(w.erzeugt || {}).forEach(([r, m]) => z.push(`erzeugt ${zahl(m)} ${r}/Std.`));
    Object.entries(w.verbraucht || {}).forEach(([r, m]) => z.push(`verbraucht ${zahl(m)} ${r}/Std.`));
    if (w.energie > 0) z.push(`liefert ${zahl(w.energie)} Energie`);
    if (w.energie < 0) z.push(`braucht ${zahl(-w.energie)} Energie`);
    if (w.arbeiter) z.push(`braucht ${w.arbeiter} Arbeitskräfte`);
    if (w.bewohner) z.push(`Platz für ${w.bewohner} Bewohner`);
    if (w.lagerplatz) z.push(`${zahl(w.lagerplatz)} Lagerplatz je Rohstoff`);
    return '<ul class="werte">' + z.map((t) => `<li>${esc(t)}</li>`).join('') + '</ul>';
  }
  const imBau = () => stand.gebaeude.find((g) => g.ziel_stufe);

  function zeichnePanel() {
    const p = $('panel');
    if (!gewaehlt) {
      p.innerHTML = '<h2>Siedlung</h2><p class="leise">Tippe auf eine Kachel, um dort zu bauen oder ein Gebäude anzusehen.</p>';
      return;
    }
    const g = stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
    const laufend = imBau();
    if (!g) {
      p.innerHTML = '<h2>Freie Kachel</h2>' +
        (laufend ? `<p class="leise">Es wird gerade gebaut (${esc(laufend.name)}). In der Testversion geht nur ein Bauauftrag gleichzeitig.</p>` : '<p class="leise">Was soll hier entstehen?</p>') +
        '<div class="bauliste">' + stand.bauliste.map((b) =>
          `<button class="bau-eintrag" data-bauen="${esc(b.typ)}" ${laufend || !bezahlbar(b.kosten) ? 'disabled' : ''}>` +
          `<strong>${esc(b.name)}</strong><small>${esc(kostenText(b.kosten))} · ${dauer(b.bauzeit)}</small>` +
          `<small>${esc(kurzWirkung(b.werte))}</small></button>`).join('') + '</div>';
      return;
    }
    let html = `<h2>${esc(g.name)}</h2>`;
    if (g.stufe > 0) {
      const leistung = stand.bilanz.leistung[g.id];
      html += `<p class="leise">Stufe ${g.stufe}` + (leistung !== undefined && (g.werte.arbeiter || g.werte.energie) ? ` · läuft mit ${Math.round(leistung * 100)} %` : '') + '</p>';
      html += werteListe(g.werte);
    }
    if (g.ziel_stufe) {
      const rest = (g.bau_ende - spielzeitJetzt()) / stand.zeitfaktor;
      html += `<p>Wird gebaut auf Stufe ${g.ziel_stufe}: noch <b id="restzeit">${dauer(rest)}</b></p>`;
    } else if (g.naechste) {
      const n = g.naechste;
      html += `<h3>Ausbau auf Stufe ${n.stufe}</h3><p class="leise">${esc(kostenText(n.kosten))} · ${dauer(n.bauzeit)}</p>` +
        werteListe(n.werte) +
        `<button data-ausbauen="${g.id}" ${laufend || !bezahlbar(n.kosten) ? 'disabled' : ''}>Ausbauen</button>`;
      if (laufend) html += '<p class="leise">Erst wenn der laufende Bau fertig ist.</p>';
    } else if (g.typ === 'arche') {
      html += '<p class="leise">Die Arche kann in der Testversion noch nicht ausgebaut werden.</p>';
    }
    p.innerHTML = html;
  }
  function kurzWirkung(w) {
    const e = Object.entries(w.erzeugt || {}).map(([r, m]) => `+${zahl(m)} ${r}/Std.`);
    if (w.energie > 0) e.push(`+${zahl(w.energie)} Energie`);
    if (w.bewohner) e.push(`${w.bewohner} Bewohner`);
    if (w.lagerplatz) e.push(`+${zahl(w.lagerplatz)} Lager`);
    if (w.energie < 0) e.push(`−${zahl(-w.energie)} Energie`);
    if (w.arbeiter) e.push(`${w.arbeiter} Arbeiter`);
    return e.join(' · ');
  }

  $('panel').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b || b.disabled) return;
    if (b.dataset.bauen) rufe('spiel_bauen', { p_typ: b.dataset.bauen, p_q: gewaehlt.q, p_r: gewaehlt.r });
    if (b.dataset.ausbauen) rufe('spiel_ausbauen', { p_gebaeude: +b.dataset.ausbauen });
  });

  // ---------- Kopfzeile und Status ----------
  function zeichneRohstoffe() {
    const cap = stand.bilanz.lagerplatz;
    $('rohstoffe').innerHTML = ROHSTOFFE.map((r) => {
      const v = vorratJetzt(r), rate = stand.bilanz.raten[r] || 0;
      const voll = rate > 0 && v >= cap - 0.5;
      const rt = voll ? 'Lager voll' : (rate >= 0 ? '+' : '−') + zahl(Math.abs(rate)) + '/Std.';
      return `<div class="roh ${voll ? 'voll' : ''}">${r}<b>${zahl(v)}</b><span class="rate ${rate > 0 ? 'plus' : rate < 0 ? 'minus' : ''}">${rt}</span></div>`;
    }).join('');
  }
  function zeichneStatus() {
    const b = stand.bilanz;
    const laufend = imBau();
    const teile = [
      `Energie ${zahl(b.energie_erzeugt)} / ${zahl(b.energie_bedarf)}` + (b.energie_anteil < 1 ? ` (nur ${Math.round(b.energie_anteil * 100)} %)` : ''),
      `Bewohner ${zahl(b.bewohner)} · Arbeitsplätze ${zahl(b.arbeiter_bedarf)}` + (b.arbeiter_anteil < 1 ? ` (nur ${Math.round(b.arbeiter_anteil * 100)} % besetzt)` : ''),
      `Lagerplatz ${zahl(b.lagerplatz)} je Rohstoff`
    ];
    if (laufend) teile.push(`Im Bau: ${laufend.name} → Stufe ${laufend.ziel_stufe}, noch ${dauer((laufend.bau_ende - spielzeitJetzt()) / stand.zeitfaktor)}`);
    $('status').textContent = teile.join('  ·  ');
    document.querySelectorAll('#zeitfaktor button').forEach((btn) => btn.classList.toggle('an', +btn.dataset.f === stand.zeitfaktor));
  }
  function zeichneAlles() { zeichneRohstoffe(); zeichneKarte(); zeichnePanel(); zeichneStatus(); }

  $('zeitfaktor').addEventListener('click', (e) => {
    const f = e.target.dataset.f;
    if (f && stand && +f !== stand.zeitfaktor) rufe('spiel_zeitfaktor', { p_faktor: +f });
  });

  // Jede Sekunde: Zahlen hochzählen. Wenn ein Bau fertig ist oder 20 Sekunden vorbei sind: neu laden.
  setInterval(() => {
    if (!stand || $('spiel').hidden) return;
    const laufend = imBau();
    if ((laufend && laufend.bau_ende <= spielzeitJetzt()) || Date.now() - geladenUm > 20000) { laden(); return; }
    zeichneRohstoffe(); zeichneStatus();
    const rz = $('restzeit');
    if (rz && laufend) rz.textContent = dauer((laufend.bau_ende - spielzeitJetzt()) / stand.zeitfaktor);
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
