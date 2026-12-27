// Modul netz: Stromtrassen und Wege. Gerechnet wird in der Datenbank (_netz), hier nur dieselbe Rechnung
// für Vorschau und Warnungen.
'use strict';

let netzModus = null;   // { art: 'trasse' | 'weg', stufe, start: {q, r}, pfad: [{q, r}], einmal: true = nach einer Strecke fertig }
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
// Kosten und Prüfung der gezeichneten Strecke, oder null, solange es keine gibt
function netzPlan() {
  const m = netzModus;
  if (!m || !m.pfad || !m.pfad.length) return null;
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
  return { laenge: m.pfad.length, neu, k, pr };
}
const netzPlanHtml = ({ laenge, neu, k, pr }, zusatz = '') =>
  `<p>${laenge === 1 ? '1 Kachel' : laenge + ' Kacheln'}, davon ${neu} neu. Kosten: ${esc(kostenText(k) || 'nichts')}</p>` + gruendeHtml(pr) +
  `<button data-netz-bauen="1"${knopfAttr(pr)}>Bauen</button> <span class="knopf-reihe"><button class="zweit" data-netz-neu="1">Andere Strecke</button>${zusatz}</span>`;
function netzPanel() {
  const n = nz(), m = netzModus;
  let html = '<h2>Stromtrassen und Wege</h2>' +
    '<p class="leise">Gebäude arbeiten nur, wo Strom ankommt (gelbe Kacheln). Die Arche versorgt ihre Nachbarfelder, ' +
    'eine Trasse ihr eigenes Feld und die Nachbarn. Trassen dürfen über Gebäude und Wege laufen.</p>' +
    `<p class="leise">Trassen wirken höchstens ${nz().quelle_reichweite} Felder um die Arche. Wer weiter draußen baut, braucht ein Umspannwerk (im Baumenü unter Energie).</p>` +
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
  else html += netzPlanHtml(netzPlan());
  return html + '<p><button class="zweit" data-netz-ende="1">Fertig</button></p>';
}
// Trasse und Weg auf einer gewählten Kachel: Wirkung. Ausbauen und Abreißen liegen im Ringmenü (baumenue.js).
function netzKachelHtml(q, r) {
  const schl = q + ',' + r, f = netzFelder()[schl], n = nz();
  if (!f) return '';
  let html = '';
  if (f.trasse) {
    const x = n.trasse[f.trasse - 1], an = n.trassen_verbunden.includes(schl);
    html += `<h3>${esc(x.name)}</h3><p class="leise">` + (an
      ? `Versorgt ${x.reichweite > 1 ? 'alle Kacheln bis 2 Felder weit' : 'diese Kachel und ihre Nachbarn'} mit Strom.`
      : `Hängt nicht an der Arche oder liegt zu weit von Arche und Umspannwerken (höchstens ${nz().quelle_reichweite} Felder): Über diese Trasse kommt kein Strom.`) + '</p>';
  }
  if (f.weg) {
    const x = n.weg[f.weg - 1], an = n.wege_verbunden.includes(schl);
    html += `<h3>${esc(x.name)}</h3><p class="leise">` + (an
      ? `Hängt an der Arche oder einem Lager: Produktionsgebäude und Labore direkt daneben arbeiten ${Math.round(x.bonus * 100)} % besser.`
      : 'Hängt nicht an der Arche oder einem Lager: Lege Wege bis dorthin, dann gibt es den Bonus.') + '</p>';
  }
  return html;
}
// Warum geht diese Stufe noch nicht? Leer, wenn sie erforscht ist.
const netzSperre = (x) => (x.frei ? '' : 'Noch gesperrt: Braucht die Forschung ' + x.forschung_name + '.');
// Knopf: nur diese eine Kachel auf die nächste Stufe bringen
function netzAusbauHtml(art, st) {
  const x = nz()[art][st], k = netzKosten(art, st, st + 1), pr = { fehlt: [], warnung: [] };
  if (!x.frei) pr.fehlt.push(netzSperre(x));
  Object.entries(k).forEach(([rr, z]) => { const da = vorratJetzt(rr); if (da < z) pr.fehlt.push(`Es fehlen ${zahl(Math.ceil(z - da))} ${rr}.`); });
  return `<p>${esc(kostenText(k))} für diese Kachel</p>` + gruendeHtml(pr) + `<button data-netz-ausbau="${art}" data-netz-stufe="${st + 1}"${knopfAttr(pr)}>Zu ${esc(x.name)} ausbauen</button>`;
}
function netzAbrissHtml(art, st, q, r) {
  const k = netzKosten(art, 0, st), verlust = art === 'trasse' ? stromVerlust(q, r) : [];
  Object.keys(k).forEach((x) => (k[x] = Math.round(k[x] * stand.abriss_erstattung)));
  return `<p>Du bekommst ${esc(kostenText(k))} zurück.</p>` +
    (verlust.length ? `<p class="minus">Dann haben keinen Strom mehr: ${esc(mengenText(verlust))}.</p>` : '') +
    `<button class="zweit" data-netz-abriss="${art}">Abreißen</button>`;
}

// Bedingungen der gezeigten Siedlung fürs Aussehen von Wegen und Trassen (src/netzbau.js). Heute steht jede Siedlung
// auf der Heimat, nur die Klimazone unterscheidet sich. Kommen andere Planeten dazu, muss nur der Steckbrief hier wechseln.
window.NetzBau.umgebung = () => {
  const nr = ortNr(stand.siedlung), k = ((stand.raumfahrt || {}).kontinente || []).find((x) => x.nr === nr);
  return { steckbrief: regel('heimat', 'planet'), zone: nr && k ? k.zone : regel('start_zone', 'planet') };
};

const netzNeu = () => { netzModus.start = null; netzModus.ziel = null; netzModus.pfad = null; zeichneKarte(); zeichnePanel(); };
modul({
  name: 'netz',
  knoepfe: {
    netzAuf: () => { netzModus = { art: 'trasse', stufe: 1, start: gewaehlt, ziel: null, pfad: null }; zeichneKarte(); zeichnePanel(); },
    netzStrecke: (b) => { netzModus = { art: b.dataset.netzStrecke, stufe: +b.dataset.netzStufe, start: gewaehlt, ziel: null, pfad: null, einmal: true }; zeichneKarte(); zeichnePanel(); },
    netzEnde: () => { netzModus = null; zeichneKarte(); zeichnePanel(); },
    netzArt: (b) => {
      // Die gewählte Strecke bleibt: für die neue Art neu suchen
      netzModus = { ...netzModus, art: b.dataset.netzArt, stufe: +b.dataset.netzStufe };
      if (netzModus.ziel) netzModus.pfad = streckeFinden(netzModus.start, netzModus.ziel);
      zeichneKarte(); zeichnePanel();
    },
    netzNeu,
    netzBauen: () => {
      const m = netzModus, vorher = stand;
      // Aus dem Ringmenü gestartet: Nach dem Bauen ist das Verlegen vorbei, damit ein Tipp auf die Karte wieder das Menü öffnet.
      // Hat es nicht geklappt, bleibt die Strecke stehen.
      rufe('spiel_netz_bauen', { p_art: m.art, p_stufe: m.stufe, p_felder: m.pfad }).then(() => {
        if (netzModus !== m || stand === vorher) return;
        if (m.einmal) KNOEPFE.netzEnde(); else netzNeu();
      });
    },
    netzAusbau: (b) => rufe('spiel_netz_bauen', { p_art: b.dataset.netzAusbau, p_stufe: +b.dataset.netzStufe, p_felder: [gewaehlt] }),
    netzAbriss: (b) => {
      if (b.dataset.sicher) rufe('spiel_netz_abreissen', { p_art: b.dataset.netzAbriss, p_q: gewaehlt.q, p_r: gewaehlt.r });
      else { b.dataset.sicher = '1'; b.textContent = 'Wirklich abreißen? Nochmal tippen'; }
    }
  }
});
