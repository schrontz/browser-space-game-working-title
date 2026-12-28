// Modul handy: die Handy-Ansicht. Karte im Vollbild, Leiste unten, darüber ein Blatt für alles, was zum Gewählten gehört,
// und eigene Seiten für Produktion, Aufträge, Forschung und Mehr. Reine Anzeige: Gerechnet und geprüft wird wie bisher.
//
// Alles steht in einem Block, der nur am Handy läuft (window.HANDY, src/handy-weiche.js). Am Laptop ändert diese Datei nichts.
// Deshalb ersetzt sie die drei Funktionen, die am Handy anders sein müssen (oeffneBaumenue, netzKlick, zeichnePanel), hier
// und nicht in deren Modulen. Die Kopfzeile und die Seitenleiste laufen unsichtbar weiter, Inhalte werden von dort übernommen.
'use strict';

if (window.HANDY) {

const H_ICON = { karte: 'M12 3l7.500 4.300v8.700L12 20.300 4.500 16V7.300zM12 11.700v8.600M12 11.700 4.500 7.300M12 11.700l7.500-4.400', produktion: 'M3 21V11l6 4v-4l6 4V4h4v17zM7 18h2M12 18h2', auftraege: 'M9 6h11M9 12h11M9 18h11M4 6h.5M4 12h.5M4 18h.5',
  forschung: 'M10 3h4M11 3v6l-5 9c-1 2 0 3 1 3h10c1 0 2-1 1-3l-5-9V3M8 16h8', mehr: 'M5 12h.1M12 12h.1M19 12h.1', ab: 'M6 9l6 6 6-6', re: 'M9 6l6 6-6 6', zu: 'M6 6l12 12M18 6 6 18', blitz: 'M13 3 6 13h5l-1 8 8-11h-5z',
  mensch: 'M12 4a3.500 3.500 0 1 0 0 7 3.500 3.500 0 0 0 0-7M5 21c0-5 3-7 7-7s7 2 7 7', warn: 'M12 4 2.500 20h19zM12 10v5M12 17.500v.1', kontinent: 'M3 7l6-3 6 3 6-3v13l-6 3-6-3-6 3zM9 4v13M15 7v13',
  planet: 'M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16M4 12h16M12 4c-5 5-5 11 0 16M12 4c5 5 5 11 0 16', sonnensystem: 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6M12 3c5 0 9 4 9 9s-4 9-9 9-9-4-9-9 4-9 9-9M19 6h.1',
  transporte: 'M3 7h11v9H3zM14 10h4l3 3v3h-7M7 16a2 2 0 1 0 .1 0M17 16a2 2 0 1 0 .1 0', funde: 'M5 4h11l3 3v13H5zM8 9h8M8 13h8M8 17h5', uhr: 'M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16M12 8v4l3 2', bild: 'M4 5h16v14H4zM4 16l5-5 4 4 2-2 5 4', konto: 'M12 4a3.500 3.500 0 1 0 0 7 3.500 3.500 0 0 0 0-7M5 21c0-5 3-7 7-7s7 2 7 7', neu: 'M4 12a8 8 0 1 0 3-6M4 4v4h4' };
const hIcon = (n) => `<svg class="h-i" viewBox="0 0 24 24" aria-hidden="true"><path d="${H_ICON[n]}"/></svg>`;
const hMerke = (k, w) => { try { if (w) localStorage.setItem(k, w); return localStorage.getItem(k); } catch { return '1'; } };
let hSeite = 'karte', hOrtOffen = false, hWillkommen = !hMerke('handyHinweis'), hGross = false, hVorigerModus = null;
const hAuf = new Set();   // aufgeklappte Rohstoffe

const flaeche = document.querySelector('.flaeche');
flaeche.insertAdjacentHTML('beforeend', '<div id="h-dunkel" hidden></div><div id="h-oben"></div><button id="h-warn" data-h-seite="produktion" hidden></button><p id="h-tipp" role="status" hidden></p>' +
  '<div id="h-start" hidden>Start</div><svg id="h-kreuz" viewBox="0 0 84 84" aria-hidden="true" hidden><circle cx="42" cy="42" r="27"/><path d="M42 4v16M42 64v16M4 42h16M64 42h16"/></svg>' +
  '<section id="h-blatt" aria-label="Auswahl" hidden></section><section id="h-seite" hidden></section><nav id="h-leiste" aria-label="Menü"></nav>');
['h-oben', 'h-warn', 'h-blatt', 'h-seite', 'h-leiste'].forEach((id) => $(id).addEventListener('click', aktion));
$('h-dunkel').addEventListener('click', () => { hOrtOffen = false; hGelesen(); hZeichne(); });
let hDruck = false;
addEventListener('pointerdown', () => { hDruck = true; }, true);
['pointerup', 'pointercancel'].forEach((e) => addEventListener(e, () => setTimeout(() => { hDruck = false; }, 60), true));
function hGelesen() { if (hWillkommen) { hWillkommen = false; hMerke('handyHinweis', '1'); } }
$('panel').insertAdjacentHTML('beforebegin', '<button id="h-griff" data-h-griff="1" aria-label="Mehr oder weniger zeigen"></button>');
$('h-griff').addEventListener('click', aktion);

// Nur schreiben, wenn sich etwas ändert: Eine Nachfrage wie „Wirklich abreißen?“, Aufgeklapptes und die Scrollstelle bleiben
const hAlt = {};
function hSetze(id, html) {
  const el = $(id); el.hidden = !html; if (hAlt[id] === html) return;
  const y = el.scrollTop, auf = [...el.querySelectorAll('details')].filter((d) => d.open).map((d) => d.dataset.id);
  hAlt[id] = el.innerHTML = html;
  el.querySelectorAll('details').forEach((d) => { d.open = auf.includes(d.dataset.id); });
  el.scrollTop = y;
}

const hVz = (x) => (x > 0 ? '+' : x < 0 ? '−' : '') + zahl(Math.abs(x));
const hRestSek = (r) => (stand.bilanz.raten[r] < -0.05 ? vorratJetzt(r) / -stand.bilanz.raten[r] * 3600 / stand.zeitfaktor : Infinity);
const hRest = (r) => { const m = Math.floor(hRestSek(r) / 60); return m < 1 ? (vorratJetzt(r) < 1 ? 'leer' : 'unter 1 Min.') : m < 60 ? m + ' Min.' : m < 1440 ? `${Math.floor(m / 60)} Std. ${m % 60} Min.` : Math.floor(m / 1440) + ' Tage'; };
const hKnapp = () => rohstoffe().filter((r) => rohstoffSichtbar(r) && hRestSek(r) < 6 * 3600).sort((a, b) => hRestSek(a) - hRestSek(b));

// ---------- Oben ----------
function hOben() {
  const b = stand.bilanz, e = b.energie_erzeugt - b.energie_bedarf, a = b.bewohner - b.arbeiter_bedarf, karteAn = hSeite === 'karte';
  const name = { siedlung: siedlungsName(), kontinent: kontinentName(kNr), planet: 'Planet', sonnensystem: 'Sonnensystem' }[ansicht];
  hSetze('h-oben', !karteAn || netzModus || hEng() ? '' : `<button class="h-ort" data-h-ort="1" aria-expanded="${hOrtOffen}">${esc(name)}${hIcon('ab')}</button>` +
    `<button class="h-werte" data-h-seite="produktion" aria-label="Frei: ${zahl(e)} Energie, ${zahl(a)} Arbeiter"><span class="${e < 0 ? 'minus' : ''}">${hIcon('blitz')}${hVz(e).replace('+', '')}</span><span class="${a < 0 ? 'minus' : ''}">${hIcon('mensch')}${hVz(a).replace('+', '')}</span></button>`);
  const k = hKnapp()[0], dunkel = (b.ohne_strom || []).length;
  const warnung = dunkel ? (dunkel === 1 ? '1 Gebäude hat keinen Strom' : dunkel + ' Gebäude haben keinen Strom') : k ? `${esc(k)} ${hRest(k) === 'leer' ? 'ist leer' : 'reicht noch ' + hRest(k)}` : '';
  hSetze('h-warn', warnung && karteAn && ansicht === 'siedlung' && !netzModus && !bauRing.offen() && !umzug ? `${hIcon('warn')}<span>${warnung}</span>${hIcon('re')}` : '');
}
function hLeiste() {
  const n = beiModulen('auftraege').reduce((s, x) => s + (x ? x.anzahl : 0), 0), k = hKnapp().length;
  hSetze('h-leiste', [['karte', 'Karte'], ['produktion', 'Produktion', k && `<em class="w">${k}</em>`], ['auftraege', 'Aufträge', n && `<em>${n}</em>`], ['forschung', 'Forschung'], ['mehr', 'Mehr']]
    .filter(([id]) => id !== 'forschung' || ansichtOffen('forschung'))
    .map(([id, t, z]) => `<button data-h-seite="${id}" ${id === hSeite ? 'aria-current="page"' : ''}>${hIcon(id)}${t}${z || ''}</button>`).join(''));
}

// ---------- Blatt über der Leiste ----------
function hBlattHtml() {
  if (hSeite !== 'karte') return '';
  if (hWillkommen) return '<h3>Neue Handy-Ansicht</h3><ul class="h-liste"><li>Karte mit einem Finger schieben, mit zweien zoomen und drehen</li><li>Kachel antippen, dann öffnet sich ihr Menü</li>' +
    '<li>Oben links wechselst du zu Kontinent, Planet und anderen Siedlungen</li></ul><p class="leise">Unter „Mehr“ kommst du zur alten Ansicht zurück.</p><button data-h-los="1">Los geht’s</button>';
  if (hOrtOffen) {
    const reihe = (id, name) => `<button class="h-reihe ${ansicht === id ? 'an' : ''}" data-h-ansicht="${id}">${hIcon(id === 'siedlung' ? 'karte' : id)}<span>${name}</span>${ansicht === id ? '<small>Du bist hier</small>' : ''}</button>`;
    return '<h3>Wohin?</h3>' + reihe('siedlung', 'Siedlung') + [['kontinent', 'Kontinent'], ['planet', 'Planet'], ['sonnensystem', 'Sonnensystem']].filter(([id]) => ansichtOffen(id)).map((x) => reihe(...x)).join('') +
      (mehrereSiedlungen() ? '<h4>Andere Siedlungen</h4>' : '') + stand.siedlungen.filter((s) => s.id !== stand.siedlung).map((s) => `<button class="h-reihe" data-h-siedlung="${s.id}"><span>${esc(s.name)}</span><small>${esc(kontinentName(s.nr || 0))}</small></button>`).join('');
  }
  if (ansicht !== 'siedlung') return '';
  if (umzug) return umzugHtml(hHaus(umzug.id));
  if (netzModus) return hStreckeHtml();
  if (!bauRing.offen() || !gewaehlt) return '';
  const g = gewaehltesGebaeude(), e = bauRing.gewaehlt(), vk = vorkommenAuf(gewaehlt.q, gewaehlt.r);
  if (e && e.id === 'ausbauen' && g && g.naechste) return hAusbauHtml(g, e);
  if (e) return hKurz(e.karte ? e.karte() : ringTitel(e.name)) + (e.mehr && e.mehr() ? hFach('werte', 'Werte', e.mehr()) : '') + (g ? hFach('kachel', 'Alles zu diesem Gebäude', hAusPanel()) : '');
  if (g) return `<h3>${esc(g.name)} <span class="leise">${g.stufe ? 'Stufe ' + g.stufe : 'wird gebaut'}</span></h3><p class="leise">Was möchtest du tun? Wähle im Ring.</p>` + hFach('kachel', 'Alles zu diesem Gebäude', hAusPanel());
  const weg = (netzFelder()[gewaehlt.q + ',' + gewaehlt.r] || {}).weg;
  return `<h3>${weg ? esc(nz().weg[weg - 1].name) : kachelBekannt(gewaehlt.q, gewaehlt.r) ? 'Freie Kachel' : 'Unerkundete Kachel'}</h3>` + (vk ? `<p>Hier liegt ${esc(vk)}: gut für ${esc(vk)}-Förderung.</p>` : '') + `<p class="leise">${weg ? 'Was möchtest du tun? Wähle im Ring.' : 'Was soll hier entstehen? Wähle im Ring.'}</p>` + hFach('kachel', 'Alles zu dieser Kachel', hAusPanel());
}
const hFach = (id, titel, html) => (html ? `<details data-id="${id}"><summary>${titel}</summary>${html}</details>` : '');
// Die Seitenleiste ist am Handy unsichtbar, weiß aber alles über die Kachel. Ohne das, was das Blatt schon zeigt.
function hAusPanel() {
  const p = $('panel').cloneNode(true);
  p.querySelectorAll('.ring-karte, .gehalt-leiste, h2').forEach((x) => x.remove());
  p.querySelectorAll('[data-netz-auf], [data-baumenue-auf]').forEach((x) => x.closest('p').remove());
  return p.innerHTML;
}
// Fehlende Rohstoffe in einer Zeile statt je Rohstoff eine, damit das Blatt niedrig bleibt
const hKurz = (html) => html.replace(/(<p class="minus">Es fehlen [\d.]+ [^<.]+\.<\/p>){2,}/g, (x) => `<p class="minus">Es fehlen ${x.match(/fehlen [\d.]+ [^<.]+/g).map((t) => t.slice(7)).join(', ')}.</p>`);
const hHaus = (id) => stand.gebaeude.find((g) => g.id === id);
// Ausbau: in einer Zeile, was er bringt
function hAusbauHtml(g, e) {
  const n = g.naechste, a = mitGehalt(g.werte, g.braucht_vorkommen, g.q, g.r), b = mitGehalt(n.werte, g.braucht_vorkommen, g.q, g.r), z = [];
  const zeile = (t, x, y, einheit) => z.push(`<p>${t} ${zahl(x)} → <b class="plus">${zahl(y)} ${einheit}</b></p>`);
  Object.keys(b.erzeugt || {}).forEach((r) => zeile('Fördert', (a.erzeugt || {})[r] || 0, b.erzeugt[r], esc(r) + '/Std.'));
  if (n.werte.energie > 0) zeile('Liefert', g.werte.energie, n.werte.energie, 'Energie');
  if (n.werte.bewohner > 0) zeile('Platz für', g.werte.bewohner, n.werte.bewohner, 'Bewohner');
  if (n.werte.lagerplatz > 0) zeile('Lagert', g.werte.lagerplatz, n.werte.lagerplatz, 'je Rohstoff');
  if (istLabor(g.typ)) zeile('Bringt', laborWerte(g.stufe).punkte, laborWerte(n.stufe).punkte, 'Forschungspunkte/Std.');
  if (g.typ === 'arche') z.push(`<p>Bringt einen neuen Ring: <b class="plus">${n.stufe + 2} Ringe bebaubar</b></p>`);
  const pr = pruefe(n.kosten, unterschied(n.werte, g.werte)), schon = auftragVon(g);
  return `<h3>${esc(g.name)} <span class="leise">Stufe ${g.stufe} → ${n.stufe}</span></h3>` + z.join('') + `<p class="leise">${esc(kostenText(n.kosten))} · ${dauer(n.bauzeit / stand.zeitfaktor)}</p>` +
    (schon ? '<p class="plus">Steht schon in der Bauliste.</p>' : hKurz(gruendeHtml(pr)) + `<button data-ausbauen="${g.id}"${knopfAttr(pr)}>Ausbauen</button>`) + hFach('werte', `Werte auf Stufe ${n.stufe}`, e.mehr()) + hFach('kachel', 'Alles zu diesem Gebäude', hAusPanel());
}
function hStreckeHtml() {
  const x = nz()[netzModus.art][netzModus.stufe - 1], p = netzPlan(), ende = '<button class="zweit" data-netz-ende="1">Abbrechen</button>';
  if (!p) return `<h3>${esc(x.name)}</h3><p class="minus">Dahin geht keine Strecke. Wege brauchen freie Kacheln.</p><div class="h-zwei">${ende}</div>`;
  return `<h3>${esc(x.name)}</h3><p>${p.laenge === 1 ? '1 Kachel' : p.laenge + ' Kacheln'}, davon ${p.neu} neu <span class="leise">· ${esc(kostenText(p.k) || 'kostet nichts')}</span></p>` + hKurz(gruendeHtml(p.pr)) +
    `<div class="h-zwei">${ende}<button data-netz-bauen="1"${knopfAttr(p.pr)}>Bauen</button></div>`;
}

// ---------- Seiten ----------
function hProduktion() {
  const a = produktionRechnen(), dunkel = stand.bilanz.ohne_strom || [], knapp = hKnapp().filter((r) => a[r]);
  const karte = (r) => {
    const x = a[r], v = vorratJetzt(r), c = platzFuer(r), voll = x.netto > 0 && v >= c - 0.5, k = knapp.includes(r), auf = hAuf.has(r), null_ = Math.abs(x.netto) < 0.05;
    const zeile = (t, m, kl) => `<dt>${esc(t)}</dt><dd class="${kl || (m > 0 ? 'plus' : 'minus')}">${kl === 'neutral' ? zahl(m) : hVz(m)}</dd>`;
    const namen = { kachel: 'Bonus der Kachel', weg: 'Weg daneben' };
    return `<button class="h-r ${k ? 'w' : ''}" data-h-roh="${esc(r)}" aria-expanded="${auf}"><span class="o"><b>${esc(r)}</b><span class="${x.netto < -0.05 ? 'minus' : null_ ? 'leise' : 'plus'}">${null_ ? '±0' : hVz(x.netto)} /Std.</span></span>` +
      `<span class="bk"><i class="${voll || k ? 'v' : ''}" style="width:${c ? Math.min(100, v / c * 100) : 0}%"></i></span><span class="u"><span>${zahl(v)} von ${zahl(c)}</span><span>${voll ? 'Lager voll' : hRest(r) === 'leer' && k ? 'leer' : x.netto < -0.05 ? 'reicht noch ' + hRest(r) : ''}</span></span>` +
      (auf ? '<dl>' + (x.teile.length ? zeile(x.teile.length === 1 ? `${x.teile[0].g.name} Stufe ${x.teile[0].g.stufe}` : `${x.teile.length} Gebäude`, x.grund, 'neutral') : '<dt>Kein Gebäude erzeugt das</dt><dd></dd>') +
        [...PRODUKTION_BONI, { id: 'sonstiges', name: 'Sonstiges' }].filter((b) => Math.abs(x.boni[b.id]) >= 0.5).map((b) => zeile(namen[b.id] || b.name, x.boni[b.id])).join('') +
        (x.abnehmer || []).reduce((l, y) => { const s = l.find((z) => z.n === y.name); if (s) { s.m += y.menge; s.z++; } else l.push({ n: y.name, m: y.menge, z: 1 }); return l; }, []).filter((y) => y.m >= 0.5).map((y) => zeile(y.z > 1 ? `${y.z}× ${y.n}` : y.n, -y.m)).join('') + '</dl>' : '') + '</button>';
  };
  const rest = Object.keys(a).filter((r) => !knapp.includes(r));
  return `<h2>Produktion</h2><p class="unter">${esc(siedlungsName())} · Tippe auf einen Rohstoff für Einzelheiten</p>` +
    (dunkel.length ? `<p class="warnung">Ohne Strom: ${dunkel.map((id) => esc((hHaus(id) || { name: '?' }).name)).join(', ')}. Diese Gebäude brauchen eine Stromtrasse.</p>` : '') + (knapp.length ? '<h4>Wird knapp</h4>' + knapp.map(karte).join('') + '<h4>Alles andere</h4>' : '') + rest.map(karte).join('');
}
function hAuftraege() {
  const l = beiModulen('auftraege').filter((x) => x);
  return '<h2>Aufträge</h2><p class="unter">Was gerade läuft und was wartet</p><div class="auftraege-box h-auftraege">' + l.map((x) => x.html()).join('') + '</div>';
}
function hForschung() {
  const f = fo(), offen = [], zu = [], fertig = [];
  f.liste.forEach((x) => (!x.naechste ? fertig : x.sperre ? zu : offen).push(x));
  const karte = (x) => {
    const n = x.naechste, laeuft = f.auftraege.find((a) => a.forschung === x.id), pr = pruefeForschung(x), labor = f.labore.find((l) => l.typ === x.labor);
    return `<div class="h-f"><div class="o"><b>${esc(x.name)}</b><span class="leise">${x.hoechststufe > 1 ? `Stufe ${x.stufe} von ${x.hoechststufe}` : ''}</span></div><p>${esc(x.beschreibung)}${x.wirkung_aktiv ? '' : ' (Wirkung kommt später)'}</p><p class="leise">${esc(labor.name)}${n ? ` · ${zahl(n.punkte)} Punkte, ${esc(kostenText(n.kosten))} · ${dauer(n.dauer / stand.zeitfaktor)}` : ''}</p>` +
      (n && n.rabatt ? `<p class="plus">Ein Fund aus einer Höhle hilft: ${Math.round(n.rabatt * 100)} % billiger, gilt einmal.</p>` : '') +
      (x.sperre && n ? `<p class="warnung">${esc(x.sperre)}</p>` : laeuft ? `<div>${fZeile(laeuft)}</div>` : n ? hKurz(gruendeHtml(pr)) + `<button data-forschen="${esc(x.id)}"${knopfAttr(pr)}>Erforschen</button>` : '') + '</div>';
  };
  const fach = (t, l) => hFach(t, `${t} (${l.length})`, l.map(karte).join(''));
  return `<h2>Forschung</h2><p class="unter"><b data-fpunkte>${zahl(punkteJetzt())}</b> von ${zahl(f.vorrat_max)} Punkten · +${zahl1(stand.bilanz.forschung_rate)} pro Std.</p><h4>Jetzt möglich</h4>` + (offen.map(karte).join('') || `<p class="leise">${f.vorrat_max ? 'Gerade nichts.' : 'Du brauchst zuerst ein Labor: Tippe auf der Karte auf eine freie Kachel und wähle „Forschung“.'}</p>`) + fach('Noch gesperrt', zu) + fach('Fertig erforscht', fertig);
}
function hMehr() {
  const seg = (l, an, attr) => '<span class="h-seg">' + l.map(([w, t]) => `<button data-${attr}="${w}" aria-pressed="${w === an}">${t}</button>`).join('') + '</span>';
  return '<h2>Mehr</h2><p class="unter">Alles, was man seltener braucht</p>' +
    (ansichtOffen('transporte') ? `<button class="h-reihe" data-h-fenster="transporte">${hIcon('transporte')}<span>Transporte<small>zwischen deinen Siedlungen</small></span>${hIcon('re')}</button>` : '') +
    (ansichtOffen('funde') ? `<button class="h-reihe" data-h-fenster="funde">${hIcon('funde')}<span>Funde<small>${stand.funde.neu ? stand.funde.neu + ' neu' : 'aus den Höhlen'}</small></span>${hIcon('re')}</button>` : '') +
    `<h4>Einstellungen</h4><div class="h-reihe">${hIcon('uhr')}<span>Zeit</span>${seg([[1, '1×'], [10, '10×'], [100, '100×']], stand.zeitfaktor, 'h-zeit')}</div>` +
    `<div class="h-reihe">${hIcon('bild')}<span>Grafik</span>${seg([['detailliert', 'Detailliert'], ['einfach', 'Einfach']], window.Einfach.an ? 'einfach' : 'detailliert', 'h-grafik')}</div>` +
    `<div class="h-reihe">${hIcon('karte')}<span>Handy-Ansicht</span>${seg([['neu', 'Neu'], ['klassisch', 'Alt']], 'neu', 'h-ansichtart')}</div>` +
    `<h4>${esc(siedlungsName())}</h4><div class="h-kasten">${hSiedlung()}</div>` +
    `<h4>Konto</h4><button class="h-reihe" data-h-abmelden="1">${hIcon('konto')}<span>Ausloggen<small>${esc($('menue-user').textContent)}</small></span></button>` +
    `<button class="h-reihe" data-h-neustart="1">${hIcon('neu')}<span>Spiel neu starten</span></button>`;
}
// Was am Laptop in der Kopfzeile und in der Übersicht der Siedlung steht
function hSiedlung() {
  const b = stand.bilanz, u = b.umwelt;
  return `<p>Bewohner: <b>${zahl(b.bewohner)}</b> · Lager: <b>${zahl(b.lagerplatz)}</b> je Rohstoff</p>` +
    (u && ansichtOffen('umwelt') ? `<p>Umwelt: <b>${zahl1(u.wert)}</b>, ${esc(u.stufe.name)}<span class="leise"> · ${esc(umweltWirkung(u.stufe))}</span></p>` : '') + schwerpunktHtml() + '<h3>Karte</h3>' + gehaltLeiste();
}
const H_SEITEN = { produktion: hProduktion, auftraege: hAuftraege, forschung: hForschung, mehr: hMehr };

// ---------- Kreuz: Ziel der Strecke ----------
// Freie Fläche der Karte zwischen Leiste, Kopf und Blatt: [links, oben, rechts, unten]. quer: Leiste links, Blatt rechts.
const hQuer = () => matchMedia('(orientation: landscape)').matches;
function hFrei(blatt = $('h-blatt')) {
  const b = flaeche.clientWidth, h = flaeche.clientHeight, l = $('h-leiste');
  return hQuer() ? [l.offsetWidth, 0, b - blatt.offsetWidth, h] : [0, hNiedrig() ? 0 : 62, b, h - l.offsetHeight - blatt.offsetHeight];
}
// Niedriger Bildschirm (kleines Handy oder quer): Solange der Ring offen ist, macht ihm die Kopfzeile Platz
const hNiedrig = () => flaeche.clientHeight < 700;
const hEng = () => ansicht === 'siedlung' && bauRing.offen() && hNiedrig();
// Platz für den Ring, damit er nicht unter das Blatt reicht (rund 200 Pixel hoch)
bauRing.frei = () => (hQuer() ? [flaeche.clientWidth - $('h-leiste').offsetWidth - $('h-blatt').offsetWidth, flaeche.clientHeight]
  : [flaeche.clientWidth, flaeche.clientHeight - $('h-leiste').offsetHeight - 200 - (hNiedrig() ? 0 : 62)]);
// Das Kreuz steht fest, auch wenn das Blatt durch eine Warnung höher wird
const hKreuzOrt = () => (hQuer() ? [(hFrei()[0] + hFrei()[2]) / 2, flaeche.clientHeight / 2 + 20] : [flaeche.clientWidth / 2, Math.max(150, (flaeche.clientHeight - 76 - 190) / 2 + 20)]);
function hGleite(k, dx, dy) {
  const start = performance.now(), ms = matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 220; let war = 0;
  const schritt = (jetzt) => { const t = ms ? Math.min(1, Math.max(0, (jetzt - start) / ms)) : 1, x = t * (2 - t); k.verschieben(dx * (x - war), dy * (x - war)); war = x; if (t < 1) requestAnimationFrame(schritt); };
  requestAnimationFrame(schritt);
}
const hZumKreuz = (f) => { const o = karte.ort(f.q, f.r), k = hKreuzOrt(); if (o) hGleite(karte, k[0] - o[0], k[1] - o[1]); };
function hFeldImKreuz() {
  const [x, y] = hKreuzOrt(), R = stand.ringe; let best = null, nah = Infinity;
  for (let q = -R; q <= R; q++) for (let r = -R; r <= R; r++) {
    if (hexAbstand({ q: 0, r: 0 }, { q, r }) > R) continue;
    const o = karte.ort(q, r), d = o ? (o[0] - x) ** 2 + ((o[1] - y) * 1.25) ** 2 : Infinity;
    if (d < nah) { nah = d; best = { q, r }; }
  }
  return best;
}
let hWartet = 0;
function hKreuzPruefen() {
  hWartet = 0;
  if (!netzModus || !netzModus.start) return;
  const z = hFeldImKreuz(), alt = netzModus.ziel;
  if (!z || (alt && alt.q === z.q && alt.r === z.r)) return;
  netzModus.ziel = z; netzModus.pfad = streckeFinden(netzModus.start, z);
  zeichneKarte(); zeichnePanel();
}
karte.horche('bild', () => {
  const an = !!(netzModus && netzModus.start) && ansicht === 'siedlung' && hSeite === 'karte', st = $('h-start');
  st.hidden = !an;
  if (!an) return;
  const o = karte.ort(netzModus.start.q, netzModus.start.r);
  if (o) st.style.transform = `translate(${o[0]}px, ${o[1]}px) translate(-50%, -50%)`;
  if (!hWartet) hWartet = setTimeout(hKreuzPruefen, 90);
});
// Antippen geht auch: Die Kachel wandert unter das Kreuz
netzKlick = (kachel) => { if (kachel) hZumKreuz(kachel); };

// Ring in die freie Fläche zwischen Kopf und Blatt legen und die Karte mitnehmen
oeffneBaumenue = () => {
  if (!gewaehlt) return;
  hOrtOffen = false; hGelesen();
  ringFuer = [ringOrt(), ringInhalt()];
  const g = gewaehltesGebaeude(), von = karte.ort(gewaehlt.q, gewaehlt.r) || [0, 0];
  bauRing.oeffne(von, g && g.stufe > 0 ? 'ausbauen' : null);
  zeichnePanel();
  // Freie Kacheln brauchen Platz für den zweiten Ring
  const [l, o, r, u] = hFrei(), ziel = [(l + r) / 2, hQuer() ? (o + u) / 2 : g ? Math.max(o + 116, (o + u) / 2) : o + bauRing.frei()[1] / 2];
  schiebeKarte(karte, bauRing, ziel[0] - von[0], ziel[1] - von[1]);
};

// ---------- Zusammen ----------
function hZeichne() {
  if (!stand) return;
  if (netzModus && netzModus !== hVorigerModus && netzModus.start) { const s = netzModus.start; hSeite = 'karte'; requestAnimationFrame(() => hZumKreuz(s)); }
  hVorigerModus = netzModus;
  document.body.dataset.ansicht = ansicht; document.body.dataset.seite = hSeite; document.body.classList.toggle('h-gross', hGross);
  hOben(); hLeiste();
  hSetze('h-blatt', hBlattHtml());
  $('h-dunkel').hidden = !(hSeite === 'karte' && (hOrtOffen || hWillkommen));
  const n = !!netzModus && hSeite === 'karte', [x, y] = hKreuzOrt();
  $('h-tipp').hidden = !n; $('h-tipp').innerHTML = 'Schieb die Karte, bis dein <b>Ziel</b> im Kreuz liegt';
  $('h-kreuz').toggleAttribute('hidden', !n); $('h-kreuz').style.left = x + 'px'; $('h-kreuz').style.top = y + 'px';
  if (H_SEITEN[hSeite]) hSetze('h-seite', H_SEITEN[hSeite]()); else $('h-seite').hidden = true;
}
{ const alt = zeichnePanel; zeichnePanel = () => { alt(); hZeichne(); }; }
const hFensterZu = () => ['transporte', 'funde', 'forschung', 'produktion'].forEach((id) => { $(id).hidden = true; });
modul({
  name: 'handy',
  knoepfe: {
    hSeite: (b) => {
      const gleich = hSeite === b.dataset.hSeite; hSeite = b.dataset.hSeite; hOrtOffen = false; hGelesen(); hFensterZu(); $('h-seite').scrollTop = 0; hAlt['h-seite'] = null;   // neu aufbauen: ein begonnenes „Wirklich?“ gilt nicht weiter
      if (gleich && hSeite === 'karte') { if (ansicht !== 'siedlung') zurSiedlung(stand.siedlung); else if (bauRing.offen()) bauRing.schliesse(); }
      zeichnePanel();
    },
    hOrt: () => { hOrtOffen = !hOrtOffen; bauRing.schliesse(); hZeichne(); },
    hLos: () => { hGelesen(); hZeichne(); },
    hSiedlung: (b) => { hOrtOffen = false; zurSiedlung(b.dataset.hSiedlung); },
    hAnsichtart: (b) => { if (b.dataset.hAnsichtart === 'klassisch') window.handyUmschalten(false); },
    hAbmelden: () => $('btn-logout').click(),
    // Wie im Menü ⋯: erst beim zweiten Tippen
    hNeustart: (b) => { if (b.dataset.sicher) { gewaehlt = null; hSeite = 'karte'; rufe('spiel_neustart'); } else { b.dataset.sicher = '1'; b.querySelector('span').textContent = 'Wirklich? Nochmal tippen'; } },
    hGriff: () => { hGross = !hGross; hZeichne(); },
    hRoh: (b) => { const r = b.dataset.hRoh; if (!hAuf.delete(r)) hAuf.add(r); hZeichne(); },
    hAnsicht: (b) => {
      const id = b.dataset.hAnsicht; hOrtOffen = false; hGross = false;
      if (id !== ansicht) { if (id === 'siedlung') zurSiedlung(stand.siedlung); else ANSICHTEN[id].zeigen(); }
      hZeichne();
    },
    hFenster: (b) => ANSICHTEN[b.dataset.hFenster].zeigen(),
    hZeit: (b) => rufe('spiel_zeitfaktor', { p_faktor: +b.dataset.hZeit }),
    hGrafik: (b) => { KNOEPFE.grafik({ dataset: { grafik: b.dataset.hGrafik } }); hZeichne(); }
  },
  zeichnen: hZeichne,
  // Jede Sekunde: Restzeiten und Vorräte. Nicht, während ein Finger drückt, sonst ginge sein Tippen ins Leere, und nicht
  // auf „Mehr“, damit „Wirklich?“ stehen bleibt.
  ticken: () => { if (hDruck) return; hOben(); if (hSeite !== 'karte' && hSeite !== 'mehr') hZeichne(); }
});
new ResizeObserver(hZeichne).observe(flaeche);
// Hinweise „Neu: …“ führen zu den Seiten der Handy-Ansicht statt zu den Fenstern
const hZurKarte = () => { hSeite = 'karte'; hOrtOffen = false; bauRing.schliesse(); };
Object.entries(ANSICHTEN).forEach(([id, a]) => {
  const alt = a.zeigen;
  if (id === 'forschung') a.zeigen = () => { hSeite = 'forschung'; hZeichne(); };
  else if (alt && a.schliessen) a.zeigen = () => { hZurKarte(); alt(); };
});
} else if (window.HANDY_GERAET) {
  // Alte Ansicht am Handy: im Menü ⋯ zurück zur neuen
  const b = document.createElement('button');
  b.className = 'zweit klein'; b.textContent = 'Neue Handy-Ansicht';
  b.addEventListener('click', () => window.handyUmschalten(true));
  $('menue').prepend(b);
}
