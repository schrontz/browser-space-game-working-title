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

  // Farbe der Vorkommen-Markierung
  const ROH_FARBE = { Ferrit: '#c0714f', Quarzit: '#b9a3e3', Gestein: '#9aa0ad', Kohle: '#2b2b33', Wasser: '#3b82c4' };
  const PRIO = { 1: 'hoch', 2: 'normal', 3: 'niedrig' };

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
    const proKachel = {}, vorkommen = {}, imAuftrag = {};
    stand.gebaeude.forEach((g) => (proKachel[g.q + ',' + g.r] = g));
    stand.vorkommen.forEach((v) => (vorkommen[v.q + ',' + v.r] = v.rohstoff));
    stand.auftraege.forEach((a) => (imAuftrag[a.gebaeude_id] = imAuftrag[a.gebaeude_id] || a));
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
        const auftrag = g && imAuftrag[g.id];
        if (auftrag) klassen.push('bau');
        const vk = vorkommen[q + ',' + r];
        const vkMarke = vk && !gesperrt ? `<circle class="vk" cx="${x}" cy="${y - GROESSE * 0.62}" r="7" style="fill:${ROH_FARBE[vk]}"/>` +
          `<text class="vk-text" x="${x}" y="${y - GROESSE * 0.62 + 3.5}">${vk[0]}</text>` : '';
        let inhalt = '';
        if (g) {
          const [kurz, farbe] = AUSSEHEN[g.typ] || [g.name, '#888'];
          inhalt = `<text x="${x}" y="${y - 2}">${esc(kurz)}</text>` +
            `<text class="stufe" x="${x}" y="${y + 12}">${g.stufe === 0 ? (auftrag.bau_ende ? 'im Bau' : 'geplant') : 'Stufe ' + g.stufe + (auftrag ? ' ↑' : '')}</text>`;
          svg += `<g class="${klassen.join(' ')}" data-q="${q}" data-r="${r}"><polygon points="${hexEcken(x, y)}" style="fill:${farbe}33"/>${inhalt}${vkMarke}</g>`;
        } else {
          svg += `<g class="${klassen.join(' ')}" data-q="${q}" data-r="${r}"><polygon points="${hexEcken(x, y)}"/>${vkMarke}</g>`;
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
  const laufende = () => stand.auftraege.filter((a) => a.bau_ende);
  const restSek = (a) => (a.bau_ende - spielzeitJetzt()) / stand.zeitfaktor;
  const listeVoll = () => stand.auftraege.length >= stand.bauliste_plaetze.gleichzeitig + stand.bauliste_plaetze.warteplaetze;
  const vorkommenAuf = (q, r) => (stand.vorkommen.find((v) => v.q === q && v.r === r) || {}).rohstoff;

  function vorkommenText(vk) {
    if (!vk) return '';
    const plus = Math.round((stand.vorkommen_bonus - 1) * 100);
    return `<p class="vk-hinweis"><span class="punkt" style="background:${ROH_FARBE[vk]}"></span>Reiches ${esc(vk)}-Vorkommen: ein Gebäude, das ${esc(vk)} fördert, bringt hier +${plus} %.</p>`;
  }

  function zeichneBauliste() {
    const pl = stand.bauliste_plaetze;
    const lauf = laufende().length, wart = stand.auftraege.length - lauf;
    let html = `<h3>Bauliste <span class="leise">· ${lauf}/${pl.gleichzeitig} laufen · ${wart}/${pl.warteplaetze} warten</span></h3>`;
    if (!stand.auftraege.length) return html + '<p class="leise">Keine Bauaufträge.</p>';
    html += '<ol class="auftraege">' + stand.auftraege.map((a) =>
      `<li><span><b>${esc(a.name)}</b> → Stufe ${a.ziel_stufe}<br><small class="leise" data-rest="${a.id}">` +
      (a.bau_ende ? 'noch ' + dauer(restSek(a)) : 'wartet · dauert ' + dauer(a.bauzeit / stand.zeitfaktor)) + '</small></span>' +
      (a.abbrechbar ? `<button class="zweit klein" data-abbrechen="${a.id}" title="Abbrechen, Kosten kommen zurück">✕</button>` : '') +
      '</li>').join('') + '</ol>';
    return html;
  }

  function zeichnePanel() {
    const p = $('panel');
    let html = '';
    if (!gewaehlt) {
      html = '<h2>Siedlung</h2><p class="leise">Tippe auf eine Kachel, um dort zu bauen oder ein Gebäude anzusehen. Farbige Punkte sind reiche Vorkommen.</p>';
    } else {
      const g = stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
      const vk = vorkommenAuf(gewaehlt.q, gewaehlt.r);
      if (!g) {
        html = '<h2>Freie Kachel</h2>' + vorkommenText(vk) +
          (listeVoll() ? '<p class="leise">Die Bauliste ist voll.</p>' : '<p class="leise">Was soll hier entstehen?</p>') +
          '<div class="bauliste">' + stand.bauliste.map((b) =>
            `<button class="bau-eintrag" data-bauen="${esc(b.typ)}" ${listeVoll() || !bezahlbar(b.kosten) ? 'disabled' : ''}>` +
            `<strong>${esc(b.name)}${vk && b.werte.erzeugt[vk] ? ' <span class="plus">+' + Math.round((stand.vorkommen_bonus - 1) * 100) + ' %</span>' : ''}</strong>` +
            `<small>${esc(kostenText(b.kosten))} · ${dauer(b.bauzeit / stand.zeitfaktor)}</small>` +
            `<small>${esc(kurzWirkung(b.werte))}</small></button>`).join('') + '</div>';
      } else {
        html = `<h2>${esc(g.name)}</h2>` + vorkommenText(vk);
        if (g.stufe > 0) {
          const leistung = stand.bilanz.leistung[g.id];
          const zeigtLeistung = leistung !== undefined && (g.werte.arbeiter || g.werte.energie < 0);
          html += `<p class="leise">Stufe ${g.stufe}` + (zeigtLeistung ? ` · läuft mit ${Math.round(leistung * 100)} %` : '') + '</p>';
          html += werteListe(g.werte);
          if (vk && g.werte.erzeugt[vk]) html += `<p class="plus">Vorkommen-Bonus: +${Math.round((stand.vorkommen_bonus - 1) * 100)} % ${esc(vk)}</p>`;
          if (zeigtLeistung) {
            html += '<p class="leise">Vorrang bei Mangel an Energie oder Arbeitskräften:</p><div class="umschalter prio">' +
              [1, 2, 3].map((n) => `<button data-prio="${n}" class="${g.prioritaet === n ? 'an' : ''}">${PRIO[n]}</button>`).join('') + '</div>';
          }
        } else {
          html += '<p class="leise">Wird gerade gebaut oder wartet in der Bauliste.</p>';
        }
        if (g.naechste) {
          const n = g.naechste;
          html += `<h3>Ausbau auf Stufe ${n.stufe}</h3><p class="leise">${esc(kostenText(n.kosten))} · ${dauer(n.bauzeit / stand.zeitfaktor)}</p>` +
            (g.typ === 'arche' ? `<p>Bringt einen neuen Ring: ${n.stufe + 2} Ringe bebaubar.</p>` : werteListe(n.werte)) +
            `<button data-ausbauen="${g.id}" ${listeVoll() || !bezahlbar(n.kosten) ? 'disabled' : ''}>In die Bauliste</button>`;
          if (listeVoll()) html += '<p class="leise">Die Bauliste ist voll.</p>';
        } else if (g.typ === 'arche') {
          html += '<p class="leise">Die Arche hat ihre höchste Stufe erreicht.</p>';
        }
        if (g.abriss) {
          html += `<h3>Abreißen</h3><p class="leise">Du bekommst ${esc(kostenText(g.abriss))} zurück.</p>` +
            `<button class="zweit" data-abreissen="${g.id}" ${stand.auftraege.some((a) => a.gebaeude_id === g.id) ? 'disabled' : ''}>Abreißen</button>`;
        }
      }
    }
    p.innerHTML = html + zeichneBauliste();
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
    if (b.dataset.abbrechen) rufe('spiel_abbrechen', { p_auftrag: +b.dataset.abbrechen });
    if (b.dataset.prio) {
      const g = stand.gebaeude.find((x) => x.q === gewaehlt.q && x.r === gewaehlt.r);
      if (g) rufe('spiel_prioritaet', { p_gebaeude: g.id, p_prioritaet: +b.dataset.prio });
    }
    if (b.dataset.abreissen) {
      if (b.dataset.sicher) { rufe('spiel_abreissen', { p_gebaeude: +b.dataset.abreissen }); }
      else { b.dataset.sicher = '1'; b.textContent = 'Wirklich abreißen? Nochmal tippen'; }
    }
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
    const teile = [
      `Energie ${zahl(b.energie_erzeugt)} / ${zahl(b.energie_bedarf)}` + (b.energie_anteil < 1 ? ` (nur ${Math.round(b.energie_anteil * 100)} %)` : ''),
      `Bewohner ${zahl(b.bewohner)} · Arbeitsplätze ${zahl(b.arbeiter_bedarf)}` + (b.arbeiter_anteil < 1 ? ` (nur ${Math.round(b.arbeiter_anteil * 100)} % besetzt)` : ''),
      `Lagerplatz ${zahl(b.lagerplatz)} je Rohstoff`
    ];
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
    if (laufende().some((a) => a.bau_ende <= spielzeitJetzt()) || Date.now() - geladenUm > 20000) { laden(); return; }
    zeichneRohstoffe(); zeichneStatus();
    laufende().forEach((a) => {
      const el = document.querySelector(`[data-rest="${a.id}"]`);
      if (el) el.textContent = 'noch ' + dauer(restSek(a));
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
