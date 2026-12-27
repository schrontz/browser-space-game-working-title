// Modul baumenue: das Ringmenü der Siedlung. Hier steht nur, WAS im Ring liegt; wie er gezeichnet wird, steht in src/ringmenue.js.
// Freie Kachel: sechs Bereiche, dann die Gebäude. Gebäude und Wege: was man damit tun kann.
// Ein Tipp auf ein Gebäude oder eine Aktion zeigt Kosten und Knopf im Kärtchen neben dem Ring (karte) und die ausführlichen
// Werte in der Seitenleiste (mehr). Ist die Karte zu schmal für das Kärtchen, steht beides in der Seitenleiste (baumenueKarte).
'use strict';

// Neues Gebäude: hier in den passenden Bereich eintragen, dazu ein Symbol in src/ringmenue.js.
// Was hier fehlt, erscheint von selbst unter „Wohnen und Lager“.
const BAU_BEREICHE = [
  { id: 'rohstoffe', name: 'Rohstoffe', icon: 'spitzhacke', typen: ['ferritmine', 'quarzitbohrer', 'steinbruch', 'kohlemine', 'wasserpumpe', 'gasfoerderung', 'oelbohrturm', 'seltene_erden_mine'] },
  { id: 'verarbeitung', name: 'Verarbeitung', kurz: 'Verarb.', icon: 'zahnrad', typen: ['stahlwerk', 'betonmischwerk', 'glashuette', 'kunststoffwerk', 'siliziumschmelze', 'raffinerie'] },
  { id: 'energie', name: 'Energie', icon: 'blitz', typen: ['windrad', 'kohlekraftwerk', 'gaskraftwerk', 'solaranlage', 'geothermie', 'umspannwerk'], netz: 'trasse' },
  { id: 'wohnen', name: 'Wohnen und Lager', kurz: 'Wohnen', icon: 'wohngebaeude', typen: ['wohngebaeude', 'treibhaus', 'lager', 'gastank'], rest: true },
  { id: 'wege', name: 'Wege und Transport', kurz: 'Wege', icon: 'weg1', typen: ['logistikzentrum'], netz: 'weg' },
  { id: 'forschung', name: 'Forschung und Raumfahrt', kurz: 'Forschung', icon: 'wirtschaftslabor', typen: ['wirtschaftslabor', 'kolonielabor', 'energielabor', 'umweltlabor', 'raumfahrtlabor', 'expeditionszentrum', 'startrampe'] }
];
// Kurznamen und Farben kommen sonst von der Karte (AUSSEHEN); hier nur, was dort fehlt oder auf dunklem Grund nicht zu sehen wäre
const RING_KURZ = { logistikzentrum: 'Logistik', gaskraftwerk: 'Gaskraft', trasse1: 'Trasse', trasse2: 'Hochsp.', weg3: 'M-Bahn' };
const RING_FARBE = { kohlemine: '#a3a3b3', oelbohrturm: '#b5a68c', logistikzentrum: '#9fc3e0', trasse1: '#f5c542', trasse2: '#ff9d3c', weg1: '#c9b48a', weg2: '#b9c0cf', weg3: '#7fd8ff' };
const RING_ROT = '#f07a70';

const ringTitel = (t) => `<h3>${esc(t)}</h3>`;
// Was fehlt und wovor gewarnt wird, lesbar in der Seitenleiste (am Handy gibt es kein Drüberfahren)
const gruendeHtml = (pr) => pr.fehlt.map((t) => `<p class="minus">${esc(t)}</p>`).join('') + pr.warnung.map((t) => `<p class="warnung">${esc(t)}</p>`).join('');
const auftragVon = (g) => stand.auftraege.find((a) => a.gebaeude_id === g.id);

// ---------- Freie Kachel: bauen ----------
function ringGebaeude(b) {
  const { q, r } = gewaehlt, vk = vorkommenAuf(q, r), sperre = sperreBau(b, vk), aus = AUSSEHEN[b.typ] || [];
  return {
    id: b.typ, name: b.name, kurz: RING_KURZ[b.typ] || aus[0], farbe: RING_FARBE[b.typ] || aus[1], hinweis: kostenText(b.kosten),
    zu: sperre[0] || '', arm: pruefeBau(b, vk).fehlt.length > 0,
    karte: () => {
      const pr = pruefeBau(b, vk);
      return ringTitel(b.name) + `<p>${esc(kostenText(b.kosten))} · ${dauer(b.bauzeit / stand.zeitfaktor)}</p>` + gruendeHtml(sperre.length ? { fehlt: sperre, warnung: [] } : pr) +
        (sperre.length ? '' : `<button data-bauen="${esc(b.typ)}"${knopfAttr(pr)}>Bauen</button>`);
    },
    mehr: () => {
      const roh = foerdert(b.werte, b.braucht_vorkommen), gk = gehaltAuf(q, r);
      return (roh && gk ? `<p class="leise">${esc(roh)}-Gehalt dieser Kachel: ${gehaltMarke(gk[roh])}</p>` : '') +
        werteListe(mitGehalt(b.werte, b.braucht_vorkommen, q, r), b.typ, 1);
    }
  };
}
// Trasse oder Weg: von dieser Kachel aus eine Strecke zeichnen
function ringStrecke(art, st) {
  const x = nz()[art][st - 1], k = netzKosten(art, 0, st), id = art + st, liegt = (netzFelder()[gewaehlt.q + ',' + gewaehlt.r] || {})[art] || 0;
  return {
    id, name: x.name, kurz: RING_KURZ[id], farbe: RING_FARBE[id], hinweis: kostenText(k) + ' je Kachel',
    zu: netzSperre(x), arm: Object.entries(k).some(([r, m]) => vorratJetzt(r) < m),
    karte: () => ringTitel(x.name) + `<p>${esc(kostenText(k))} je Kachel · wird sofort gebaut</p>` +
      `<p class="leise">${art === 'trasse' ? `Bringt Strom ${x.reichweite === 1 ? '1 Feld' : x.reichweite + ' Felder'} weit.` : `Produktionsgebäude und Labore direkt daneben arbeiten ${Math.round(x.bonus * 100)} % besser.`}</p>` +
      (x.frei ? `<button data-netz-strecke="${art}" data-netz-stufe="${st}">Strecke von hier zeichnen</button>` + (liegt && liegt === st - 1 ? netzAusbauHtml(art, liegt) : '') : gruendeHtml({ fehlt: [netzSperre(x)], warnung: [] }))
  };
}
const ringStrecken = (art) => nz()[art].map((x, i) => ringStrecke(art, i + 1));
const ringNetzAbriss = (art, st, name) => ({ id: art + 'Ab', name, kurz: 'Abreißen', icon: 'abreissen', farbe: RING_ROT, karte: () => ringTitel(name) + netzAbrissHtml(art, st, gewaehlt.q, gewaehlt.r) });
function ringBereiche(trasse) {
  const bekannt = new Set(BAU_BEREICHE.flatMap((b) => b.typen));
  return BAU_BEREICHE.map((b) => {
    const typen = b.typen.map((t) => stand.bauliste.find((x) => x.typ === t)).filter((x) => x).concat(b.rest ? stand.bauliste.filter((x) => !bekannt.has(x.typ)) : []);
    const haeuser = typen.map(ringGebaeude), strecken = b.netz ? ringStrecken(b.netz) : [];
    if (b.netz === 'trasse' && trasse) strecken.push(ringNetzAbriss('trasse', trasse, 'Trasse abreißen'));
    return { id: b.id, name: b.name, kurz: b.kurz, icon: b.icon, kinder: b.netz === 'weg' ? strecken.concat(haeuser) : haeuser.concat(strecken) };
  });
}

// ---------- Gebäude und Wege: was man damit tun kann ----------
function ringFuerGebaeude(g, trasse) {
  const a = auftragVon(g), l = [];
  if (g.stufe < 1) {
    if (a && a.abbrechbar) l.push({ id: 'abbruch', name: 'Bau abbrechen', kurz: 'Abbrechen', icon: 'zu', farbe: RING_ROT,
      karte: () => ringTitel('Bau abbrechen') + `<p>Die Kosten kommen zurück.</p><button class="zweit" data-abbrechen="${a.id}">Bau abbrechen</button>` });
  } else {
    const n = g.naechste, pr = n ? pruefe(n.kosten, unterschied(n.werte, g.werte)) : null;
    l.push({
      id: 'ausbauen', name: 'Ausbauen', arm: !!n && pr.fehlt.length > 0, hinweis: n ? `Stufe ${n.stufe}: ${kostenText(n.kosten)}` : '', zu: n ? '' : 'Höchste Stufe erreicht.',
      karte: () => (!n ? ringTitel('Ausbauen') + '<p class="leise">Höchste Stufe erreicht.</p>'
        : ringTitel(`Ausbau auf Stufe ${n.stufe}`) + `<p>${esc(kostenText(n.kosten))} · ${dauer(n.bauzeit / stand.zeitfaktor)}</p>` + gruendeHtml(pr) +
          `<button data-ausbauen="${g.id}"${knopfAttr(pr)}>In die Bauliste</button>`),
      mehrTitel: n ? `Werte auf Stufe ${n.stufe}` : '',
      mehr: () => (!n ? '' : (g.typ === 'arche' ? `<p>Bringt einen neuen Ring: ${n.stufe + 2} Ringe bebaubar.</p>` : werteListe(mitGehalt(n.werte, g.braucht_vorkommen, g.q, g.r), g.typ, n.stufe)) +
          (g.typ === 'umspannwerk' ? `<p class="leise">Trassen wirken dann bis ${uwReichweite(n.stufe)} Felder weit.</p>` : ''))
    });
    const betrieb = ringBetrieb(g);
    if (betrieb.length) l.push({ id: 'betrieb', name: 'Leistung und Vorrang', kurz: 'Betrieb', icon: 'betrieb', kinder: betrieb });
    if (istLabor(g.typ)) l.push({ id: 'forschen', name: 'Forschung öffnen', kurz: 'Forschen', icon: 'wirtschaftslabor', tun: () => { bauRing.schliesse(); KNOEPFE.forschungAuf(); } });
  }
  if (stand.netz) l.push({ id: 'strom', name: 'Strom', icon: 'trasse1', farbe: RING_FARBE.trasse1, kinder: ringStrecken('trasse').concat(trasse ? ringNetzAbriss('trasse', trasse, 'Trasse abreißen') : []) });
  const blockiert = a ? ['Erst die Bauaufträge für dieses Gebäude abbrechen.'] : [];
  if (g.umzug) {
    const fehlt = Object.entries(g.umzug).filter(([r, m]) => vorratJetzt(r) < m).map(([r, m]) => `Es fehlen ${zahl(Math.ceil(m - vorratJetzt(r)))} ${r}.`), pr = { fehlt: blockiert.concat(fehlt), warnung: [] };
    l.push({ id: 'umziehen', name: 'Umziehen', arm: pr.fehlt.length > 0, hinweis: kostenText(g.umzug),
      karte: () => ringTitel('Umziehen') + `<p>Kostet ${esc(kostenText(g.umzug))}.</p>` + gruendeHtml(pr) + `<button data-umzug="${g.id}"${knopfAttr(pr)}>Neue Kachel wählen</button>` });
  }
  if (g.abriss) {
    const pr = { fehlt: blockiert, warnung: [] };
    l.push({ id: 'abreissen', name: 'Abreißen', farbe: RING_ROT,
      karte: () => ringTitel('Abreißen') + `<p>Du bekommst ${esc(kostenText(g.abriss))} zurück.</p>` + gruendeHtml(pr) + `<button class="zweit" data-abreissen="${g.id}"${knopfAttr(pr)}>Abreißen</button>` });
  }
  return l;
}
function ringBetrieb(g) {
  const l = [];
  if (istRegelbar(g)) stand.leistung_stufen.forEach((n) => l.push({ id: 'l' + n, name: `Leistung ${n} %`, kurz: n + ' %', icon: 'leistung', an: (g.leistung ?? 100) === n, immerKurz: true,
    tun: () => rufe('spiel_leistung', { p_gebaeude: g.id, p_leistung: n }) }));
  if (zeigtLeistung(g)) [1, 2, 3].forEach((n) => l.push({ id: 'v' + n, name: `Vorrang ${PRIO[n]}`, kurz: PRIO[n][0].toUpperCase() + PRIO[n].slice(1), icon: 'vorrang', farbe: '#f2b84b', an: g.prioritaet === n, immerKurz: true,
    hinweis: 'Gilt bei Mangel an Energie oder Arbeitskräften', tun: () => rufe('spiel_prioritaet', { p_gebaeude: g.id, p_prioritaet: n }) }));
  return l;
}
function ringFuerWeg(f) {
  const x = nz().weg[f.weg], l = [{
    id: 'wegAus', name: 'Ausbauen', icon: 'ausbauen', zu: x ? netzSperre(x) : 'Höchste Stufe erreicht.', hinweis: x ? 'Zu ' + x.name : '',
    karte: () => ringTitel(x ? `Zu ${x.name} ausbauen` : 'Ausbauen') + (x ? netzAusbauHtml('weg', f.weg) : '<p class="leise">Höchste Stufe erreicht.</p>')
  }, {
    // Regel im Spiel: Auf einem Weg steht kein Gebäude. Der Eintrag sagt das und bietet gleich das Abreißen an.
    id: 'bauen', name: 'Bauen', zu: 'Hier liegt ein Weg. Reiß ihn zuerst ab, dann kannst du hier bauen.',
    karte: () => ringTitel('Gebäude bauen') + '<p class="minus">Hier liegt ein Weg. Reiß ihn zuerst ab, dann kannst du hier bauen.</p>' + netzAbrissHtml('weg', f.weg, gewaehlt.q, gewaehlt.r)
  }, { id: 'strecken', name: 'Strecke bauen', kurz: 'Strecke', icon: 'weg2', kinder: ringStrecken('weg').concat(ringStrecken('trasse')) },
  ringNetzAbriss('weg', f.weg, 'Weg abreißen')];
  if (f.trasse) l.push(ringNetzAbriss('trasse', f.trasse, 'Trasse abreißen'));
  return l;
}

// ---------- Der Baum für die gewählte Kachel ----------
function ringEintraege() {
  const g = gewaehltesGebaeude(), f = netzFelder()[gewaehlt.q + ',' + gewaehlt.r] || {};
  if (g) return ringFuerGebaeude(g, f.trasse);
  if (f.weg) return ringFuerWeg(f);
  if (kachelBekannt(gewaehlt.q, gewaehlt.r) || !stand.erkundung) return ringBereiche(f.trasse);
  return [{ id: 'erkunden', name: 'Erkunden', karte: () => erkundenText(gewaehlt.q, gewaehlt.r) },
    { id: 'bauen', name: 'Bauen', ersetzt: true, kinder: ringBereiche(f.trasse) }];
}
// Ändert sich, was auf der Kachel steht (gebaut, andere Siedlung), geht der Ring zu. Wird sie durch Abreißen frei, zeigt er gleich die Bereiche.
const ringOrt = () => JSON.stringify([stand.siedlung, gewaehlt.q, gewaehlt.r]);
const ringInhalt = () => { const g = gewaehltesGebaeude(), f = netzFelder()[gewaehlt.q + ',' + gewaehlt.r] || {}; return g ? g.id + (g.stufe > 0 ? ' fertig' : ' im Bau') : f.weg ? 'Weg' : ''; };
let ringFuer = [];   // [Ort, Inhalt], für die der Ring aufging

const bauRing = window.Ringmenue.erstelle($('karte'), { eintraege: ringEintraege, geaendert: () => { zeigeHinweis(null); zeichnePanel(); } });
function oeffneBaumenue() {
  if (!gewaehlt) return;
  ringFuer = [ringOrt(), ringInhalt()];
  const von = karte.ort(gewaehlt.q, gewaehlt.r) || [$('karte').clientWidth / 2, $('karte').clientHeight / 2], nach = bauRing.oeffne(von);
  zeichnePanel();
  schiebeKarte(karte, bauRing, nach[0] - von[0], nach[1] - von[1]);
}
// Karte sanft so verschieben, dass die Kachel unter der Mitte des Rings liegt
let schiebeNr = 0;
function schiebeKarte(karte, ring, dx, dy) {
  const nr = ++schiebeNr, start = performance.now(), dauerMs = matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 220;
  let war = 0;
  if (Math.hypot(dx, dy) < 1) return;
  const schritt = (jetzt) => {
    if (nr !== schiebeNr || !ring.offen()) return;
    const t = dauerMs ? Math.min(1, Math.max(0, (jetzt - start) / dauerMs)) : 1, x = t * (2 - t);
    karte.verschieben(dx * (x - war), dy * (x - war)); war = x;
    if (t < 1) requestAnimationFrame(schritt);
  };
  requestAnimationFrame(schritt);
}
karte.horche('klick', (kachel) => {
  const zeichnetStrecke = netzModus || umzug;   // dann gehört der Tipp der Strecke oder dem Umzug
  if (kachel && !zeichnetStrecke) queueMicrotask(oeffneBaumenue);   // erst wählt der Kern die Kachel, dann geht der Ring auf
  else if (bauRing.offen()) { bauRing.schliesse(); zeichnePanel(); }
  else if (!kachel && !zeichnetStrecke && gewaehlt) { gewaehlt = null; zeichneKarte(); zeichnePanel(); }   // daneben getippt: Übersicht der Siedlung
});
karte.horche('bild', () => {
  if (bauRing.offen() && gewaehlt) bauRing.stelle(karte.ort(gewaehlt.q, gewaehlt.r));
  schrittKaertchen.stelle(schrittOrt());
});
$('karte').addEventListener('click', aktion);   // Knöpfe in den Kärtchen

// ---------- Umzug und Strecke: der nächste Schritt auch auf der Karte ----------
// Dabei ist der Ring zu. Hinweise stehen unten in der Mitte, die fertige Strecke wird an ihrem Ende bestätigt.
const schrittKaertchen = window.Kaertchen.erstelle($('karte'));
function schrittOrt() {
  const p = netzModus && netzModus.pfad && netzModus.pfad[netzModus.pfad.length - 1], o = p && karte.ort(p.q, p.r);
  if (!o) return null;
  // Auf die Seite, die von der Strecke weg zeigt
  const s = karte.ort(netzModus.start.q, netzModus.start.r) || o;
  return { x: o[0], y: o[1], halb: 34, ziel: [o[0] + (o[0] < s[0] ? -1 : 1), o[1]] };
}
function schrittHtml() {
  if (ansicht !== 'siedlung') return '';
  const g = umzug && stand.gebaeude.find((x) => x.id === umzug.id);
  if (g) return umzugHtml(g);
  if (!netzModus) return '';
  const plan = netzPlan(), x = nz()[netzModus.art][netzModus.stufe - 1], ende = '<button class="zweit" data-netz-ende="1">Abbrechen</button>';
  return ringTitel(x.name) + (plan ? netzPlanHtml(plan, ende)
    : `<p>${!netzModus.start ? 'Tippe auf den Anfang der Strecke.' : netzModus.pfad ? 'Dahin geht keine Strecke. Tippe auf einen neuen Anfang.' : 'Tippe jetzt auf das Ende der Strecke.'}</p>` + ende);
}

// ---------- Für die Seitenleiste ----------
// Bei jedem Zeichnen der Seitenleiste: Ring nachführen oder schließen, wenn er nicht mehr passt
function baumenueAbgleich() {
  if (umzug && ansicht !== 'siedlung') umzug = null;   // wer die Ansicht wechselt, bricht den Umzug ab
  const schritt = schrittHtml();
  schrittKaertchen.zeige(schritt && `<div class="ring-karte">${schritt}</div>`, schrittOrt());
  if (!bauRing.offen()) return;
  if (ansicht !== 'siedlung' || netzModus || umzug || !gewaehlt || ringOrt() !== ringFuer[0]) { bauRing.schliesse(); return; }
  const inhalt = ringInhalt();
  if (inhalt === ringFuer[1]) bauRing.zeichne();
  else if (inhalt) bauRing.schliesse();
  else { ringFuer[1] = inhalt; bauRing.oeffne(karte.ort(gewaehlt.q, gewaehlt.r)); }
}
const baumenueZeigt = (id) => (bauRing.gewaehlt() || {}).id === id;
// Was im Ring gewählt ist: Steht das Kärtchen auf der Karte, hier nur die ausführlichen Werte, sonst alles
function ringSeite(e, sichtbar) {
  const mehr = e.mehr ? e.mehr() : '';
  if (sichtbar) return mehr ? `<section class="ring-karte">${ringTitel(e.mehrTitel || e.name)}${mehr}</section>` : '';
  return `<section class="ring-karte${e.zu ? ' zu' : ''}">${e.karte ? e.karte() + mehr : ringTitel(e.name)}</section>`;
}
// Das Gewählte, oder der Knopf, der den Ring wieder öffnet
function baumenueKarte() {
  const e = bauRing.gewaehlt();
  if (e) return ringSeite(e, bauRing.karteSichtbar());
  if (!bauRing.offen()) return '<p><button data-baumenue-auf="1">Menü der Kachel öffnen</button></p>';
  return gewaehltesGebaeude() || (netzFelder()[gewaehlt.q + ',' + gewaehlt.r] || {}).weg ? '' : `<p class="leise">${listeVoll() ? 'Die Bauliste ist voll.' : 'Was soll hier entstehen? Wähle im Ring auf der Karte.'}</p>`;
}

modul({ name: 'baumenue', knoepfe: { baumenueAuf: oeffneBaumenue } });
