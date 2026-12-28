// Ringmenü: Sechsecke im Kreis um einen Punkt, eine Ebene pro Ring. Diese Datei kennt das Spiel nicht, sie zeichnet nur,
// was ihr ein Modul als Baum von Einträgen gibt (für die Siedlung: src/module/baumenue.js). So lässt sich dasselbe
// Menü später auch für andere Ansichten nutzen.
//
// Ein Eintrag: { id, name, … } und wahlweise
//   kurz      kurzer Name für kleine Sechsecke      icon, farbe  Symbol aus SYMBOLE und seine Farbe
//   kinder    Einträge im nächsten Ring             ersetzt      true: die Kinder ersetzen den Ring, statt außen dazuzukommen
//   zu        Grund, warum es nicht geht (Schloss)  arm          true: geht, aber es fehlen Rohstoffe
//   an        true: ist gerade eingestellt          tun()        sofort ausführen
//   karte()   HTML mit Kosten und Knopf, wenn der Eintrag gewählt ist: im Kärtchen neben dem Ring (src/kaertchen.js)
//   mehr()    HTML mit ausführlichen Werten, nur für die Seitenleiste
//   immerKurz true: auch groß nur den kurzen Namen zeigen
//   hinweis   Text am Mauszeiger, zusätzlich zum Namen
// Mehr Einträge, als in einen Ring passen, landen hinter „Mehr“. Neue Einträge brauchen also keinen festen Platz.
(function () {
  'use strict';

  const WURZEL3 = Math.sqrt(3), GROESSE_MAX = 54, KLEIN = window.HANDY ? 48 : 44;   // Radius eines Sechsecks in Pixeln; unter KLEIN passen keine zweizeiligen Namen
  const TIPP_SPERRE = 300;   // ms: Der Tipp, der das Menü öffnet, soll nicht gleich ein Sechseck darunter treffen
  // Symbole, 24 × 24, nur Linien
  const SYMBOLE = {

  spitzhacke: 'M4 20 14 10M7 5c5-2 10 1 12 9M14 10l2-2', zahnrad: 'M12 8.5a3.5 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M18.4 5.6l-2.1 2.1M7.7 16.3l-2.1 2.1', blitz: 'M13 3 6 13h5l-1 8 8-11h-5z',
  ferritmine: 'M3 20 9 8h6l6 12zM9 20v-5h6v5M9 11h6', quarzitbohrer: 'M12 3l4 5-4 13-4-13zM8 8h8', steinbruch: 'M3 19l3-7 5-1 2 8zM13 19l1-10 4-2 3 12zM7 11l3-5 4 3', kohlemine: 'M4 9h16l-3 9H7zM7 18a1.5 1.5 0 1 0 .1 0M17 18a1.5 1.5 0 1 0 .1 0M7 9l3-4 3 3 3-2 1 3', wasserpumpe: 'M12 3c4 5 6 8 6 11a6 6 0 0 1-12 0c0-3 2-6 6-11z', gasfoerderung: 'M5 21V11h6v10M8 11V7M8 4c3-2 3 2 6 0s3 1 5 0M14 21v-6h5v6M3 21h18', oelbohrturm: 'M12 3 6 21M12 3l6 18M8 15h8M10 9h4M4 21h16', seltene_erden_mine: 'M12 3l5 6-5 12L7 9zM7 9h10M4 14l3 7M20 14l-3 7',
  stahlwerk: 'M3 21V11l6 4v-4l6 4V4h4v17zM7 18h2M12 18h2', betonmischwerk: 'M6 6l10-2 3 7-11 4zM8 15l-2 6M17 11l2 10M4 21h17', glashuette: 'M8 3h8M10 3v6l-5 9c-1 2 0 3 2 3h10c2 0 3-1 2-3l-5-9V3M8 15h8', kunststoffwerk: 'M9 3h6v4l2 3v9a2 2 0 0 1-2 2H9a2 2 0 0 1-2-2v-9l2-3zM7 14h10', siliziumschmelze: 'M7 7h10v10H7zM10 10h4v4h-4zM9 3v4M15 3v4M9 17v4M15 17v4M3 9h4M3 15h4M17 9h4M17 15h4', raffinerie: 'M4 21V9h5v12M6.500 9V4M13 21V6h6v15M9 13h4M13 11h6M3 21h18',
  windrad: 'M12 10V21M12 10 12 2M12 10l7 4M12 10l-7 4M9 21h6', kohlekraftwerk: 'M5 21c2-5 2-8 1-12h6c-1 4-1 7 1 12zM14 21v-9h6v9M8 6c0-2 3-1 3-3M3 21h18', gaskraftwerk: 'M12 3c1 4 5 6 5 11a5 5 0 0 1-10 0c0-2 1-3 2-4 0 2 1 3 2 3 1-3-1-5 1-10z', solaranlage: 'M6 9h12l3 9H3zM12 9v9M4.500 13.500h15M12 3v2M6 4l1 2M18 4l-1 2', geothermie: 'M7 13c-2-3 2-4 0-8M12 13c-2-3 2-4 0-8M17 13c-2-3 2-4 0-8M3 17h18M6 21h12', umspannwerk: 'M5 21V9h14v12M8 9V4M12 9V4M16 9V4M12.500 12l-2.500 4h4l-2.500 3M3 21h18',
  trasse1: 'M12 3 7 21M12 3l5 18M5 8h14M9.500 12h5M8 17h8', trasse2: 'M12 2 7 21M12 2l5 19M4 6h16M6 11h12M8.500 16h7', weg1: 'M9 21c-3-7 7-9 3-18M15 21c3-7 3-9 2-18', weg2: 'M7 21 10 3M17 21 14 3M12 5v3M12 11v3M12 17v3', weg3: 'M7 4h10a2 2 0 0 1 2 2v8a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3V6a2 2 0 0 1 2-2zM5 11h14M8 17l-2 4M16 17l2 4', logistikzentrum: 'M3 7h11v9H3zM14 10h4l3 3v3h-7M7 16a2 2 0 1 0 .1 0M17 16a2 2 0 1 0 .1 0',
  wohngebaeude: 'M3 12l9-8 9 8M6 10v11h12V10M10 21v-6h4v6', treibhaus: 'M4 21V12a8 8 0 0 1 16 0v9zM12 21v-8M12 15c-3 0-4-2-4-4 3 0 4 2 4 4M12 13c3 0 4-2 4-4-3 0-4 2-4 4', lager: 'M4 8l8-4 8 4v9l-8 4-8-4zM4 8l8 4 8-4M12 12v9', gastank: 'M12 4a7.500 7.500 0 1 0 0 15 7.500 7.500 0 0 0 0-15M4.500 11.500h15M7 17l-2 4M17 17l2 4',
  wirtschaftslabor: 'M10 3h4M11 3v6l-5 9c-1 2 0 3 1 3h10c1 0 2-1 1-3l-5-9V3M8 16h8', kolonielabor: 'M12 21v-9M12 14c-4 0-6-2-6-6 4 0 6 2 6 6M12 12c4 0 6-3 6-7-4 0-6 3-6 7M8 21h8', energielabor: 'M10 3h4M11 3v5l-6 11c0 1 1 2 2 2h10c1 0 2-1 2-2L13 8V3M13 11l-3 4h4l-2 4', umweltlabor: 'M5 19C4 9 10 4 20 4c0 10-5 16-14 14M5 21c2-6 5-9 9-11', raumfahrtlabor: 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6M12 5C6 5 3 9 3 12M20 12c0 3-4 7-9 6M4 18c5 4 17-6 16-13', expeditionszentrum: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18M15.500 8.500l-2 5-5 2 2-5z', startrampe: 'M12 2c3 3 4 6 4 9v5H8v-5c0-3 1-6 4-9M8 12l-3 4v3l3-3M16 12l3 4v3l-3-3M12 18v4M12 8v2',
  ausbauen: 'M12 20V6M6 12l6-7 6 7', betrieb: 'M4 7h9M17 7h3M15 5v4M4 12h3M11 12h9M9 10v4M4 17h10M18 17h2M16 15v4', umziehen: 'M4 9h14l-4-4M20 15H6l4 4', abreissen: 'M5 7h14M9 7V4h6v3M7 7l1 14h8l1-14M10 11v6M14 11v6', erkunden: 'M10.500 4a6.500 6.500 0 1 0 0 13 6.500 6.500 0 0 0 0-13M15.500 15.500 21 21', bauen: 'M14 4l6 6-3 3-6-6zM12 9l-8 9 2 2 9-8', leistung: 'M4 18a9 9 0 1 1 16 0M12 14l4-5', vorrang: 'M6 21V4M6 5h12l-3 4 3 4H6', mehr: 'M6 12h.1M12 12h.1M18 12h.1', zurueck: 'M14 6l-6 6 6 6', zu: 'M6 6l12 12M18 6 6 18'
  };
  const symbol = (n) => `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${SYMBOLE[n] || SYMBOLE.bauen}"/></svg>`;
  const SCHLOSS = '<svg class="schloss" viewBox="0 0 24 24" aria-hidden="true"><path d="M5 11h14v10H5zM8 11V7a4 4 0 0 1 8 0v4"/></svg>';
  const text = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  // Plätze eines Rings im Uhrzeigersinn, der erste rechts oben
  const RICHTUNG = [[1, -1], [1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1]];
  function platz(ring, i) {
    const n = 6 * ring; i = ((i % n) + n) % n;
    const d = Math.floor(i / ring), s = i % ring, a = RICHTUNG[d], b = RICHTUNG[(d + 2) % 6];
    const q = a[0] * ring + b[0] * s, r = a[1] * ring + b[1] * s;
    return [WURZEL3 * (q + r / 2), 1.5 * r];
  }
  // Wie viele Ringe braucht dieser Baum?
  const tiefe = (liste) => Math.max(1, ...liste.filter((e) => e.kinder).map((e) => tiefe(e.kinder) + (e.ersetzt ? 0 : 1)));

  // container: Element, über dem das Menü liegt. eintraege(): der Baum, bei jedem Zeichnen frisch.
  // geaendert(): nach jeder Wahl, z. B. um die Seitenleiste neu zu zeichnen.
  function erstelle(container, { eintraege, geaendert }) {
    const dunkel = document.createElement('div'), el = document.createElement('div');
    dunkel.className = 'ring-dunkel'; el.className = 'ringmenue'; el.hidden = true;
    el.setAttribute('role', 'group'); el.setAttribute('aria-label', 'Menü der Kachel');
    container.append(dunkel, el);
    const kaertchen = window.Kaertchen.erstelle(container);

    let offen = false, pfad = [], seite = 0, detail = null;   // pfad: ids der geöffneten Einträge, detail: id des gewählten Blatts
    let mass = 40, ringe = 2, ziel = null, zuletzt = '', neu = false, seit = 0;
    let gezeigt = { breite: 0, platz: [0, 0] };   // halbe Breite des Sichtbaren und Platz des gewählten Eintrags, für das Kärtchen

    // Je Ring die Einträge mit ihrem Platz. Kinder liegen außen neben ihrem Eintrag.
    function ebenen() {
      let ring = 1, liste = eintraege(), basis = null, aus = [];
      for (let t = 0; ; t++) {
        const max = 6 * ring, letzte = t >= pfad.length;
        let zeig = liste;
        if (liste.length > max) {
          const je = max - 1, s = letzte ? seite % Math.ceil(liste.length / je) : Math.max(0, Math.floor(liste.findIndex((e) => e.id === pfad[t]) / je));
          zeig = [...liste.slice(s * je, s * je + je), { id: '_mehr', name: 'Mehr', icon: 'mehr' }];
        }
        const nr = (i) => (basis === null ? (zeig.length > 3 ? i : i * 2) : basis - Math.floor((zeig.length - 1) / 2) + i);
        aus.push({ ring, tiefe: t, wahl: pfad[t], liste: zeig.map((e, i) => ({ e, i: nr(i) })) });
        if (letzte) break;
        const w = aus[aus.length - 1].liste.find((x) => x.e.id === pfad[t]);
        if (!w || !w.e.kinder) { pfad.length = t; aus[aus.length - 1].wahl = undefined; break; }   // den Eintrag gibt es nicht mehr
        liste = w.e.kinder;
        if (w.e.ersetzt) { aus = []; ring = 1; basis = null; } else { basis = Math.round((((w.i % max) + max) % max) * (ring + 1) / ring); ring++; }
      }
      return aus;
    }
    const aktuell = () => ebenen().pop().liste.map((x) => x.e);
    const gewaehlt = () => (offen && detail && aktuell().find((e) => e.id === detail)) || null;

    function sechseck(e, x, y, klasse, zusatz) {
      const b = WURZEL3 * mass - 3, h = 2 * mass - 3.4;
      const langesWort = (s) => Math.max(...s.split(/[\s-]/).map((w) => w.length));
      const passend = (s) => b * 0.9 / (langesWort(s) * 0.64);   // Schriftgröße, bei der das längste Wort hineinpasst
      const name = e.kurz && (e.immerKurz || passend(e.name) < 10 || e.name.length > 17 || (mass < KLEIN && e.name.includes(' '))) ? e.kurz : e.name;
      const schrift = Math.min(Math.max(10, Math.min(13.5, mass * 0.27)), passend(name));
      const hinweis = [e.name, e.zu || e.hinweis].filter((s) => s).join('\n');
      return `<button class="sechseck ${klasse}" data-eintrag="${text(e.id)}" ${zusatz} aria-label="${text([e.name, e.zu].filter((s) => s).join('. '))}" data-hinweis="${text(hinweis)}"` +
        ` style="--f:${e.farbe || '#cfd8ff'};left:${(x * mass - b / 2).toFixed(1)}px;top:${(y * mass - h / 2).toFixed(1)}px;width:${b.toFixed(1)}px;height:${h.toFixed(1)}px;font-size:${schrift.toFixed(1)}px">` +
        `<span>${symbol(e.icon || e.id)}<em>${text(name)}</em></span>${e.zu ? SCHLOSS : ''}</button>`;
    }
    function zeichne() {
      container.classList.toggle('ring-offen', offen);
      el.hidden = !offen;
      if (!offen) { el.innerHTML = zuletzt = ''; kaertchen.zeige('', null); return; }
      ringe = Math.max(2, tiefe(eintraege()));
      const [b, h] = menue.frei ? menue.frei() : [container.clientWidth, container.clientHeight];   // frei: nur in der Handy-Ansicht gesetzt
      mass = Math.min(GROESSE_MAX, (b - 8) / (WURZEL3 * (2 * ringe + 1)), (h - 8) / (3 * ringe + 2));
      const eb = ebenen(), oben = eb.length - 1;
      const html = eb.map((l, t) => l.liste.map(({ e, i }) => {
        const klasse = [l.wahl === e.id || (t === oben && detail === e.id) || e.an ? 'wahl' : '', l.wahl && l.wahl !== e.id ? 'rest' : '',
          e.zu ? 'zu' : e.arm ? 'arm' : '', neu && t === oben ? 'neu' : ''].filter((k) => k).join(' ');
        return sechseck(e, ...platz(l.ring, i), klasse, `data-tiefe="${l.tiefe}"${e.kinder ? ` aria-expanded="${l.wahl === e.id}"` : ''}`);
      }).join('')).join('') + sechseck(pfad.length ? { id: '_zurueck', name: 'Zurück', icon: 'zurueck' } : { id: '_zu', name: 'Schließen', kurz: 'Zu', icon: 'zu' }, 0, 0, 'mitte', '');
      neu = false;
      if (html !== zuletzt) {
        const fokus = el.contains(document.activeElement) ? document.activeElement.dataset.eintrag : null;
        el.innerHTML = zuletzt = html;
        if (fokus) (el.querySelector(`[data-eintrag="${CSS.escape(fokus)}"]`) || el.querySelector('.mitte')).focus({ preventScroll: true });
      }
      const oberste = eb[oben], w = oberste.liste.find((x) => x.e.id === detail && x.e.karte);
      gezeigt = { breite: Math.max(...eb.flatMap((l) => l.liste.map((x) => Math.abs(platz(l.ring, x.i)[0])))) + WURZEL3 / 2, platz: w ? platz(oberste.ring, w.i) : [0, 0] };
      kaertchen.zeige(w ? `<div class="ring-karte${w.e.zu ? ' zu' : ''}">${w.e.karte()}</div>` : '', null);
      stelle(ziel);
    }
    // Mittelpunkt in Pixeln. Das Menü bleibt immer ganz im Bild; zurück kommt der Punkt, an dem es wirklich steht.
    function stelle(punkt) {
      ziel = punkt;
      if (!offen || !punkt) return null;
      const b = container.clientWidth, h = container.clientHeight, halbB = WURZEL3 * mass * (ringe + 0.5) + 2, halbH = mass * (1.5 * ringe + 1) + 2;
      const klemme = (x, halb, ganz) => (2 * halb >= ganz ? ganz / 2 : Math.min(ganz - halb, Math.max(halb, x)));
      const ort = [klemme(punkt[0], halbB, b), klemme(punkt[1], halbH, h)];
      el.style.transform = `translate(${ort[0].toFixed(1)}px, ${ort[1].toFixed(1)}px)`;
      kaertchen.stelle({ x: ort[0], y: ort[1], halb: mass * gezeigt.breite, ziel: [ort[0] + gezeigt.platz[0] * mass, ort[1] + gezeigt.platz[1] * mass] });
      return ort;
    }
    // vorwahl: id eines Eintrags im ersten Ring, der gleich gewählt ist
    function oeffne(punkt, vorwahl) { offen = true; pfad = []; seite = 0; detail = vorwahl || null; neu = true; ziel = punkt; seit = performance.now(); zeichne(); return stelle(punkt); }
    function schliesse() { if (!offen) return; offen = false; pfad = []; detail = null; zeichne(); }

    function waehle(id, t) {
      if (id === '_zu') schliesse();
      else if (id === '_zurueck') { pfad.pop(); detail = null; seite = 0; neu = true; }
      else if (id === '_mehr' && t === pfad.length) { seite++; detail = null; neu = true; }
      else {
        pfad.length = t; detail = null;
        const e = id !== '_mehr' && aktuell().find((x) => x.id === id);
        if (e && e.kinder) { pfad.push(id); seite = 0; neu = true; } else if (e && e.tun && !e.zu) e.tun(); else if (e) detail = id;
      }
      geaendert();
    }
    el.addEventListener('click', (ev) => {
      const b = ev.target.closest('.sechseck');
      if (b && performance.now() - seit > TIPP_SPERRE) waehle(b.dataset.eintrag, +b.dataset.tiefe || 0);
    });
    document.addEventListener('keydown', (ev) => { if (offen && ev.key === 'Escape') { schliesse(); geaendert(); } });
    new ResizeObserver(() => {
      if (!offen) return;
      const war = kaertchen.sichtbar();
      zeichne();
      if (war !== kaertchen.sichtbar()) geaendert();   // die Seitenleiste übernimmt oder gibt ab
    }).observe(container);

    const menue = { oeffne, schliesse, zeichne, stelle, gewaehlt, offen: () => offen, karteSichtbar: kaertchen.sichtbar };
    return menue;
  }

  window.Ringmenue = { erstelle };
})();
